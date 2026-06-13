using namespace System.Net

# Power Automate POSTs a JSON body like:
#   { "phase": "Pre-Cutover", "users": ["u1@target.com","u2@target.com"], "writeToSharePoint": true }
# or for a single re-check:
#   { "testIds": ["POST-006"], "users": ["u1@target.com"] }
param($Request, $TriggerMetadata)

$ErrorActionPreference = 'Stop'

try {
    $body  = $Request.Body
    $users = @($body.users)
    if (-not $users) { throw "Request must include a non-empty 'users' array." }

    # --- credentials from app settings (use Key Vault references in production) ---
    $sourceGraph = @{ TenantId=$env:SOURCE_TENANT_ID; ClientId=$env:SOURCE_CLIENT_ID; ClientSecret=$env:SOURCE_CLIENT_SECRET }
    $targetGraph = @{ TenantId=$env:TARGET_TENANT_ID; ClientId=$env:TARGET_CLIENT_ID; ClientSecret=$env:TARGET_CLIENT_SECRET }

    $sourceExo = if ($env:SOURCE_EXO_ORG) { @{ Organization=$env:SOURCE_EXO_ORG; AppId=$env:SOURCE_EXO_APPID; CertThumbprint=$env:SOURCE_EXO_CERT } } else { $null }
    $targetExo = if ($env:TARGET_EXO_ORG) { @{ Organization=$env:TARGET_EXO_ORG; AppId=$env:TARGET_EXO_APPID; CertThumbprint=$env:TARGET_EXO_CERT } } else { $null }

    $sharePoint = @{ SiteId=$env:SP_SITE_ID; ListId=$env:SP_LIST_ID }
    $quest      = if ($env:QUEST_TENANT_ID) {
        @{ TenantId=$env:QUEST_TENANT_ID; OrganizationId=$env:QUEST_ORGANIZATION_ID; ProjectName=$env:QUEST_PROJECT }
    } else { $null }

    $ctx = Connect-MigrationContext -SourceGraph $sourceGraph -TargetGraph $targetGraph `
                -SourceExo $sourceExo -TargetExo $targetExo -SharePoint $sharePoint -Quest $quest `
                -ConnectExo:([bool]($sourceExo -or $targetExo)) -ConnectQuest:([bool]$quest)

    # --- run ---
    $runArgs = @{ Context = $ctx; Upn = $users; RunBy = ($body.runBy ?? 'PowerAutomate') }
    if ($body.phase)             { $runArgs.Phase             = $body.phase }
    if ($body.testIds)           { $runArgs.TestId            = @($body.testIds) }
    if ($body.writeToSharePoint) { $runArgs.WriteToSharePoint = $true }
    if ($body.includeActive)     { $runArgs.IncludeActive     = $true }

    $results = Invoke-MigrationTest @runArgs

    # Return the results to Power Automate as JSON (so it can branch on pass/fail too).
    $payload = @{
        runId   = ($results | Select-Object -First 1).RunId
        count   = $results.Count
        summary = $results | Group-Object Status | ForEach-Object { @{ status=$_.Name; count=$_.Count } }
        results = $results
    }

    Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
        StatusCode  = [HttpStatusCode]::OK
        ContentType = 'application/json'
        Body        = ($payload | ConvertTo-Json -Depth 6)
    })
}
catch {
    Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
        StatusCode  = [HttpStatusCode]::InternalServerError
        ContentType = 'application/json'
        Body        = (@{ error = $_.Exception.Message } | ConvertTo-Json)
    })
}
