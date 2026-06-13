function Test-FinalOneDriveSyncHealthy {
    # Class: Quest On Demand Migration (OdmApi module, OneDrive migration progress).
    # Cutover bar (registry: "Same logic as PRE-010, final-pass threshold"):
    # the migration must have finished. See
    # Test-OdmOneDriveMigrationHealth -RequireCompletion in QuestHelpers.ps1.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Completed' -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmOneDriveMigrationHealth -Object $obj -TestMeta $TestMeta -RequireCompletion
}
