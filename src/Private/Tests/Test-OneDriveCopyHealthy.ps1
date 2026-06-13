function Test-OneDriveCopyHealthy {
    # Class: Quest On Demand Migration (OdmApi module, OneDrive migration progress).
    # Pre-cutover bar: not failed and making measurable progress. See
    # Test-OdmOneDriveMigrationHealth in QuestHelpers.ps1 for the shared logic
    # (also used by CUT-007 at the stricter "final pass" threshold per the registry note).
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Progressing' -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmOneDriveMigrationHealth -Object $obj -TestMeta $TestMeta
}
