function Test-TeamsMeetingsUpdated {
    # Class: Quest On Demand Migration (OdmApi module, Meeting Link Migration task).
    #
    # 'Teams Meetings Updated' has no per-user signal on OdmObject itself - the
    # registry note ("confirm meeting migration / re-stamp completed") points at
    # the per-object task link instead. OdmApi 2.1.365 exposes a real
    # 'Meeting Link Migration' task type ($QmmpTaskTypeToTaskType in
    # OdmAPI.CommonFunctions.ps1, backed by [OdmMeetingLinkMigrationTask] - see
    # OdmAPI.Types.Accounts.ps1) - that's the re-stamp job that updates a user's
    # existing Teams/Outlook meeting invites to point at their new mailbox.
    # Get-OdmTargetObject -IncludeAllProperties populates .Tasks (Id+Status link
    # list); Test-OdmLinkedTaskHealth cross-references those ids against
    # Get-OdmTask -Type 'Meeting Link Migration' to resolve this user's task status.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn -IncludeAllProperties
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected "Linked to a completed 'Meeting Link Migration' task" -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmLinkedTaskHealth -Object $obj -TestMeta $TestMeta -TaskType 'Meeting Link Migration'
}
