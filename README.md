# MigrationValidation

A PowerShell framework for validating users through phases of an M365 → M365
tenant-to-tenant migration (Quest On Demand Migration). Built for **unattended
execution** (Azure Functions invoked by Power Automate) with results landing in
a **long-format SharePoint list** for Power BI.

## The shape of it

- **Atomic tests** — each check is one function with an identical signature
  (`-Context`, `-Upn`, `-TestMeta`) that returns one **standard result object**.
- **A registry** (`src/Config/TestRegistry.psd1`) — the data-driven manifest that
  mirrors the migration test spreadsheet. It decides what runs; the orchestrator
  reads it. *Adding a test = adding a registry row + a `Test-*` function. Nothing
  else changes.*
- **A thin orchestrator** (`Invoke-MigrationTest`) — runs tests by phase, by user,
  or by a single test id. "Run all Pre-Cutover for these 12 users" is just a filter.
- **One writeback** (`Write-MigrationResult`) — pushes results to the SharePoint
  list via **Microsoft Graph using the target-tenant app** (no separate PnP app
  registration; PnP now requires its own Entra app since the shared one was retired).

```
src/
  MigrationValidation.psd1 / .psm1     module manifest + loader
  Public/                              exported surface
    Connect-MigrationContext.ps1       one context, all connections, no prompts
    Invoke-MigrationTest.ps1           orchestrator
    Write-MigrationResult.ps1          SharePoint writeback (Graph)
    Add-MigrationManualResult.ps1      record human-verified results
    New-MigrationTestResult.ps1        the standard result contract
  Private/
    GraphHelpers.ps1                   per-tenant token cache + Invoke-GraphRequest
    Get-MigrationTestRegistry.ps1      loads the manifest
    Tests/                             one file per Test-* function
  Config/TestRegistry.psd1             the manifest
azure-function/                        unattended HTTP entry point for Power Automate
```

## What's implemented vs scaffolded

Six worked examples cover every connection class, so each new test is copy-and-adapt:

| TestId   | Function                       | Connection class      |
|----------|--------------------------------|-----------------------|
| PRE-001  | Test-EnterpriseUserExists      | Graph (Target)        |
| PRE-002  | Test-UpnCorrect                | Graph (Target)        |
| PRE-003  | Test-AccountLicensed           | Graph (Target)        |
| PRE-004  | Test-UserMatchedInQuest        | Quest OdmApi (stub)   |
| POST-003 | Test-HiddenFromSourceGal       | EXO (Source, prefix)  |
| POST-006 | Test-LitigationHoldConfigured  | EXO (Target, prefix)  |

Everything else is in the registry with `Enabled=$false` and a `Note` describing
the intended check. **Device/endpoint tests are disabled** (`Automation='Endpoint'`)
pending the Endpoint Central API decision — they're documented, not deleted, and
can be recorded manually via `Add-MigrationManualResult`.

## Prerequisites (the real-world setup gating this)

1. **Two Entra app registrations** — one in source, one in target.
   - Graph application permissions (admin-consented): `User.Read.All`,
     `Directory.Read.All`, `Sites.ReadWrite.All` (target, for the list writeback).
   - Dev path uses a **client secret**. Production / Azure Functions should use a
     **certificate** (the secret path is the only one wired in this skeleton; the
     cert/client-assertion path is stubbed in `GraphHelpers.ps1`).
2. **Exchange Online app-only** — EXO app-only **requires a certificate** (no secret).
   Grant the app the Exchange admin role / `Exchange.ManageAsApp`. Source and target
   connect in the same session via `-Prefix Src` / `-Prefix Tgt` (→ `Get-SrcMailbox`,
   `Get-TgtMailbox`).
3. **Quest ODM** — `Install-Module OdmApi -Repository PSGallery`; the service account
   needs the **Migration Administrator** role. Confirm exact cmdlets with
   `Get-Command -Module OdmApi` and wire them into `Test-UserMatchedInQuest`.
4. **SharePoint list** (see schema below).

## SharePoint list schema (long format)

One row per (user, test, run). Create these columns with **internal names matching
exactly** (the Graph writeback maps to them):

| Column     | Type                  |
|------------|-----------------------|
| Title      | Single line (auto: `UPN | TestId`) |
| Upn        | Single line (index)   |
| TestId     | Single line (index)   |
| Phase      | Choice                |
| Type       | Choice                |
| ShortName  | Single line           |
| Status     | Choice (Pass/Fail/Warning/Manual/Skipped/Error) |
| Detail     | Multiple lines        |
| Expected   | Single line           |
| Actual     | Single line           |
| RunId      | Single line           |
| RunBy      | Single line           |
| Timestamp  | Date and Time         |
| DurationMs | Number                |

Append-only is the default (full history → ideal for Power BI; add a "latest per
Upn+TestId" measure). Switch to `Write-MigrationResult -Mode Upsert` for current-
state-only.

## Quick start (local / interactive dev)

```powershell
Import-Module .\src\MigrationValidation.psd1 -Force

$ctx = Connect-MigrationContext `
    -SourceGraph @{ TenantId='<src>'; ClientId='<id>'; ClientSecret='<secret>' } `
    -TargetGraph @{ TenantId='<tgt>'; ClientId='<id>'; ClientSecret='<secret>' } `
    -SharePoint  @{ SiteId='<host,siteGuid,webGuid>'; ListId='<list-guid>' }

# Run a phase for a batch
$results = Invoke-MigrationTest -Context $ctx -Phase Pre-Cutover `
              -Upn 'u1@target.com','u2@target.com'

$results | Format-Table Upn,TestId,Status,Actual
$results | Export-Csv .\batch.csv -NoTypeInformation     # snapshot
# or push to the tracker: add -WriteToSharePoint to the call above

# Re-check one test for one user
Invoke-MigrationTest -Context $ctx -Upn 'u1@target.com' -TestId POST-006

# Record a manual/endpoint result
Add-MigrationManualResult -Context $ctx -Upn 'u1@target.com' -TestId CUT-011 `
    -Status Pass -Detail 'Verified on device' -RunBy 'tech1' -WriteToSharePoint
```

## Unattended (Azure Functions + Power Automate)

Deploy `azure-function/` and copy `src/` into
`azure-function/Modules/MigrationValidation/`. Credentials come from app settings
(use **Key Vault references**). Power Automate POSTs:

```json
{ "phase": "Pre-Cutover", "users": ["u1@target.com"], "writeToSharePoint": true }
```

The function returns a JSON summary (`runId`, status counts, full results) so the
flow can branch on failures and also writes to the list.

## Adding a test (the extension pattern)

1. Add a row to `TestRegistry.psd1` with a new `TestId`, set `Automation='Auto'`,
   `Function='Test-MyThing'`, `Enabled=$true`.
2. Create `src/Private/Tests/Test-MyThing.ps1` with the standard signature,
   returning `New-MigrationTestResult @TestMeta -Status ...`.
3. Done — the orchestrator picks it up by phase automatically.

## Known extension point: identity mapping

The orchestrator keys on the **target UPN**. Source-side tests need the **source
identity**. This skeleton resolves source lookups on the same value (often fine
when alias/SMTP is preserved), but the durable answer is a small mapping layer
(CSV, or read from Quest) translating target↔source identities. Worth deciding
before scaling past test batches.
```
