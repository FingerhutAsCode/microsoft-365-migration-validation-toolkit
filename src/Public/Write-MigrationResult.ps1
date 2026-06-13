function Write-MigrationResult {
    <#
    .SYNOPSIS
        Writes result objects to the long-format SharePoint tracker list.
    .DESCRIPTION
        Uses the Target-tenant Graph token (no separate PnP app registration needed).
        Append-only by default: every run adds rows stamped with RunId + Timestamp,
        which is the friendliest shape for Power BI (you get full history and can add
        a "latest per Upn+TestId" measure on top).

        For a current-state-only list, switch to -Mode Upsert (matches on Upn+TestId
        and patches the existing item). Append is recommended for trend reporting.

        The list's internal column names must match the property names below
        (Upn, TestId, Phase, Type, ShortName, Status, Detail, Expected, Actual,
        RunId, RunBy, Timestamp, DurationMs). See README for the list schema.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Context,
        [Parameter(Mandatory)][object[]]$Results,
        [ValidateSet('Append','Upsert')][string]$Mode = 'Append'
    )

    $siteId = $Context.SharePoint.SiteId
    $listId = $Context.SharePoint.ListId
    if (-not $siteId -or -not $listId) { throw "SharePoint SiteId/ListId not configured on the context." }

    $base = "/v1.0/sites/$siteId/lists/$listId/items"

    foreach ($r in $Results) {
        # Title is mandatory on SharePoint lists; make it scannable.
        $fields = @{
            Title      = "$($r.Upn) | $($r.TestId)"
            Upn        = $r.Upn
            TestId     = $r.TestId
            Phase      = $r.Phase
            TestType       = $r.Type
            ShortName  = $r.ShortName
            Status     = $r.Status
            Detail     = $r.Detail
            Expected   = $r.Expected
            Actual     = $r.Actual
            RunId      = $r.RunId
            RunBy      = $r.RunBy
            Timestamp  = $r.Timestamp
            DurationMs = $r.DurationMs
        }

        try {
            if ($Mode -eq 'Upsert') {
                # Find an existing item for this Upn+TestId (requires those columns to be indexed).
                $filter   = "fields/Upn eq '$($r.Upn)' and fields/TestId eq '$($r.TestId)'"
                $escaped  = [uri]::EscapeDataString($filter)
                $existing = Invoke-MigGraphRequest -Context $Context -Tenant Target `
                                -Uri "$base`?`$expand=fields&`$filter=$escaped&`$top=1"
                $item = $existing.value | Select-Object -First 1

                if ($item) {
                    Invoke-MigGraphRequest -Context $Context -Tenant Target -Method PATCH `
                        -Uri "$base/$($item.id)/fields" -Body $fields | Out-Null
                    continue
                }
            }

            Invoke-MigGraphRequest -Context $Context -Tenant Target -Method POST `
                -Uri $base -Body @{ fields = $fields } | Out-Null
        }
        catch {
            Write-Warning "Failed to write result $($r.Upn)/$($r.TestId): $($_.Exception.Message) | $($_.ErrorDetails.Message)"
        }
    }
}
