function Test-HiddenFromSourceGal {
    # Class: Exchange Online (SOURCE tenant). Connected with -Prefix Src, so the
    # cmdlet is Get-SrcMailbox (keeps source vs target unambiguous in one session).
    #
    # NOTE on identity: $Upn is the lookup key (target UPN). Source-side checks need
    # the SOURCE identity. Many T2T migrations preserve the alias/primary SMTP, so
    # Get-SrcMailbox often resolves on the same value - but the correct long-term
    # answer is to resolve source identity via the mapping layer (see README).
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    if (-not $Context.Exo.SourceConnected) {
        return New-MigrationTestResult @TestMeta -Status 'Error' `
            -Detail 'Source EXO connection not established (Connect-MigrationContext -ConnectExo with SourceExo).'
    }

    $mbx = Get-SrcMailbox -Identity $Upn -ErrorAction Stop
    $hidden = [bool]$mbx.HiddenFromAddressListsEnabled

    if ($hidden) {
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected 'Hidden from source GAL' -Actual 'Hidden'
    }
    return New-MigrationTestResult @TestMeta -Status 'Fail' `
        -Expected 'Hidden from source GAL' -Actual 'Visible'
}
