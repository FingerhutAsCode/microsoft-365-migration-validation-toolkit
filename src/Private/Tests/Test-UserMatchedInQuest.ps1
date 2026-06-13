function Test-UserMatchedInQuest {
    # Class: Quest On Demand Migration (OdmApi module, Accounts workload).
    #
    # Verified against the installed OdmApi 2.1.365 (OdmAPI.Types.Accounts.ps1):
    #   Get-OdmObject -All  -> [OdmObject[]] with .TargetUserPrincipalName
    #   (json 'targetUserPrincipalName') and .ObjectStatus (json 'objectStatus').
    # 'Matched'/'Mapped'/'Discovered' are real status strings the module itself
    # compares object state against (see the .State checks in
    # OdmAPI.WriteFunctions.SharePoint.ps1) - the same vocabulary applies here.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Quest.Connected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Quest ODM connection not established (Connect-MigrationContext -ConnectQuest).'
    }

    $obj = Get-OdmTargetObject -Upn $Upn

    if (-not $obj) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Matched/Mapped' -Actual 'Not found in Quest ODM' `
            -Detail "No ODM object with TargetUserPrincipalName = $Upn"
    }

    if ($obj.ObjectStatus -in @('Matched', 'Mapped')) {
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected 'Matched/Mapped' -Actual $obj.ObjectStatus
    }
    return New-MigrationTestResult @TestMeta -Status 'Fail' `
        -Expected 'Matched/Mapped' -Actual $obj.ObjectStatus
}
