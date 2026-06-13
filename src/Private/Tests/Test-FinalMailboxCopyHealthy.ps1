function Test-FinalMailboxCopyHealthy {
    # Class: Quest On Demand Migration (OdmApi module, mailbox migration progress).
    # Cutover bar (registry: "Same logic as PRE-009, final-pass threshold"):
    # the migration must have finished (not just be progressing), with no item
    # errors. See Test-OdmMailMigrationHealth -RequireCompletion in QuestHelpers.ps1.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Completed, no item errors' -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmMailMigrationHealth -Object $obj -TestMeta $TestMeta -RequireCompletion
}
