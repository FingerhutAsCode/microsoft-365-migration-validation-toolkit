function Test-TeamsMappedToEnterpriseUser {
    # Class: Quest On Demand Migration (OdmApi module, Group Membership Migration task).
    #
    # 'Teams mapped to Enterprise User' has no per-user signal on OdmObject
    # itself - the registry note ("confirm team membership remap in ODM")
    # points at the per-object task link instead. The Teams workload classes
    # (MstObject/GroupObject/ChatObject in OdmAPI.Types.Teams.ps1) carry only a
    # team-wide .Status (json 'tm_teamStatus'), with no UPN linkage to test
    # against per source user. OdmApi 2.1.365 does expose a real
    # 'Group Membership Migration' task type ($QmmpTaskTypeToTaskType in
    # OdmAPI.CommonFunctions.ps1, backed by [OdmGroupMembershipMigrationTask] -
    # see OdmAPI.Types.Accounts.ps1) - that's the job that remaps a user's Teams
    # memberships from their source identity to their new target identity, which
    # is exactly the per-user signal this test needs. Same Get-OdmTargetObject /
    # Test-OdmLinkedTaskHealth cross-reference pattern as CUT-004.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn -IncludeAllProperties
    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected "Linked to a completed 'Group Membership Migration' task" -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    return Test-OdmLinkedTaskHealth -Object $obj -TestMeta $TestMeta -TaskType 'Group Membership Migration'
}
