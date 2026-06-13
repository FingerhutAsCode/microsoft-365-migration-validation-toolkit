function Invoke-MigrationTest {
    <#
    .SYNOPSIS
        Runs validation tests for a set of users, selected by phase and/or test id.
    .DESCRIPTION
        This is the single entry point. Selecting "all Pre-Cutover tests for these
        12 users" is just a filter over the registry - the per-phase behaviour is
        emergent, not hand-coded. Returns an array of standard result objects and,
        optionally, writes them to the SharePoint list.

        Tests that are disabled, manual, endpoint-only, or have no implementation
        are emitted as Skipped/Manual results so the tracker stays complete - holes
        are visible rather than silently missing.
    .EXAMPLE
        $r = Invoke-MigrationTest -Context $ctx -Upn user1@target.com,user2@target.com -Phase Pre-Cutover
    .EXAMPLE
        # Re-run a single check against one user
        Invoke-MigrationTest -Context $ctx -Upn user1@target.com -TestId POST-006
    .EXAMPLE
        # Run an active (action-performing) test deliberately
        Invoke-MigrationTest -Context $ctx -Upn user1@target.com -TestId PRE-007 -IncludeActive
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Context,
        [Parameter(Mandatory)][string[]]$Upn,
        [ValidateSet('Pre-Cutover','Cutover','Post-Cutover','Hypercare')][string]$Phase,
        [string[]]$TestId,
        [string]$RunBy = 'MigrationValidation',
        [switch]$IncludeDisabled,   # also run entries marked Enabled=$false
        [switch]$IncludeActive,     # also run Automation='Active' (action-performing) tests
        [switch]$WriteToSharePoint
    )

    $registry = Get-MigrationTestRegistry

    # ---- select tests ----
    # @() ensures $selected is always an array - without it, a single match returns
    # a scalar hashtable and foreach iterates its key-value pairs instead of test entries.
    $selected = @($registry | Where-Object {
        ($PSBoundParameters.ContainsKey('Phase')  ? ($_.Phase  -eq $Phase)  : $true) -and
        ($PSBoundParameters.ContainsKey('TestId') ? ($_.TestId -in $TestId) : $true)
    })
    if (-not $IncludeDisabled) { $selected = @($selected | Where-Object { $_.Enabled }) }

    if ($selected.Count -eq 0) {
        Write-Warning "No tests matched the given Phase/TestId selection."
        return @()
    }

    Write-Verbose "Running $($selected.Count) test(s) for $($Upn.Count) user(s)."

    $runId = [guid]::NewGuid().ToString()

    # Pipeline collection: let foreach emit each result and capture the whole array.
    # Avoids Generic.List quirks and is idiomatic PowerShell.
    $output = foreach ($u in $Upn) {
        foreach ($t in $selected) {

            $meta = @{
                RunId     = $runId
                Upn       = $u
                TestId    = $t.TestId
                Phase     = $t.Phase
                Type      = $t.Type
                ShortName = $t.ShortName
                RunBy     = $RunBy
            }

            # ---- decide whether this test actually executes ----
            $skipReason = $null
            switch ($t.Automation) {
                'Manual'   { $skipReason = 'Manual test - record with Add-MigrationManualResult.' }
                'Endpoint' { $skipReason = 'Client-side test - needs Endpoint Central / manual confirmation.' }
                'Active'   { if (-not $IncludeActive) { $skipReason = 'Active (action-performing) test - re-run with -IncludeActive.' } }
            }
            if (-not $t.Function -and -not $skipReason) { $skipReason = 'No implementation yet.' }

            if ($skipReason) {
                $status = if ($t.Automation -eq 'Manual') { 'Manual' } else { 'Skipped' }
                New-MigrationTestResult @meta -Status $status -Detail $skipReason
                continue
            }

            # ---- execute ----
            $sw = [System.Diagnostics.Stopwatch]::StartNew()
            try {
                $r = & $t.Function -Context $Context -Upn $u -TestMeta $meta
            }
            catch {
                $r = New-MigrationTestResult @meta -Status 'Error' -Detail $_.Exception.Message
            }
            $sw.Stop()

            if ($r) { $r.DurationMs = [int]$sw.ElapsedMilliseconds }
            $r   # emit to pipeline - captured by the $output = foreach(...) assignment
        }
    }

    # Ensure $output is always an array even when only one test ran
    $output = @($output)

    if ($WriteToSharePoint) {
        if (-not $Context.SharePoint.Enabled) {
            Write-Warning "WriteToSharePoint requested but no SharePoint target is configured on the context."
        } else {
            Write-MigrationResult -Context $Context -Results $output
        }
    }

    return $output
}