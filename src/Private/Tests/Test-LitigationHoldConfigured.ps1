function Test-LitigationHoldConfigured {
    # Class: Exchange Online (TARGET tenant). Connected with -Prefix Tgt -> Get-TgtMailbox.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Exo.TargetConnected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Target EXO connection not established (Connect-MigrationContext -ConnectExo with TargetExo).'
    }

    $mbx = Get-TgtMailbox -Identity $Upn -ErrorAction Stop

    if ($mbx.LitigationHoldEnabled) {
        $dur = if ($mbx.LitigationHoldDuration) { $mbx.LitigationHoldDuration } else { 'unlimited' }
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected 'Litigation hold enabled' -Actual "Enabled (duration: $dur)"
    }
    return New-MigrationTestResult @TestMeta -Status 'Fail' `
        -Expected 'Litigation hold enabled' -Actual 'Disabled'
}
