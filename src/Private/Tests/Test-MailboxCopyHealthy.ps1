function Test-MailboxCopyHealthy {
    # Class: Quest On Demand Migration (OdmApi module, mailbox migration progress).
    # Pre-cutover bar: progressing, no item errors. See Test-OdmMailMigrationHealth
    # in QuestHelpers.ps1 for the shared logic (also used by CUT-002 at the
    # stricter "final pass" threshold per the registry note).
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Progressing, no item errors' -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmMailMigrationHealth -Object $obj -TestMeta $TestMeta
}
