function Test-VisibleInEnterpriseGal {
    # Class: Exchange Online (TARGET tenant). Connected with -Prefix Tgt -> Get-TgtMailbox.
    # Mirror of Test-HiddenFromSourceGal: post-cutover, the migrated user should be
    # VISIBLE in the enterprise (target) GAL, i.e. HiddenFromAddressListsEnabled = $false.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Exo.TargetConnected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Target EXO connection not established (Connect-MigrationContext -ConnectExo with TargetExo).'
    }

    $mbx = Get-TgtMailbox -Identity $Upn -ErrorAction Stop
    $hidden = [bool]$mbx.HiddenFromAddressListsEnabled

    if (-not $hidden) {
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected 'Visible in enterprise GAL' -Actual 'Visible'
    }
    return New-MigrationTestResult @TestMeta -Status 'Fail' `
        -Expected 'Visible in enterprise GAL' -Actual 'Hidden'
}
