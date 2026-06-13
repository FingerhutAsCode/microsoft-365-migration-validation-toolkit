function Test-UpnCorrect {
    # Class: server-side, Graph (Target tenant).
    # Skeleton check: the resolved UPN exactly equals what we asked for (no stale/alias mismatch).
    # In production, compare against the migration MAPPING (expected target UPN per source user),
    # not against the lookup key - see the "identity mapping layer" note in the README.
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    $u = Invoke-MigGraphRequest -Context $Context -Tenant Target `
            -Uri "/v1.0/users/$Upn`?`$select=userPrincipalName"

    if ($u.userPrincipalName -eq $Upn) {
        return New-MigrationTestResult @TestMeta -Status 'Pass' `
            -Expected $Upn -Actual $u.userPrincipalName
    }
    return New-MigrationTestResult @TestMeta -Status 'Fail' `
        -Expected $Upn -Actual $u.userPrincipalName `
        -Detail 'Resolved UPN does not match expected.'
}
