function Test-EnterpriseUserExists {
    # Class: server-side, Graph (Target tenant). Signature is identical for every test:
    #   -Context (connections)  -Upn (the user)  -TestMeta (hashtable -> New-MigrationTestResult)
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    try {
        $u = Invoke-MigGraphRequest -Context $Context -Tenant Target `
                -Uri "/v1.0/users/$Upn`?`$select=id,userPrincipalName,accountEnabled"

        if ($u.accountEnabled) {
            return New-MigrationTestResult @TestMeta -Status 'Pass' `
                -Expected 'Account present and enabled' -Actual 'Enabled' `
                -Detail "id=$($u.id)"
        }
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'Account present and enabled' -Actual 'Present but disabled' `
            -Detail "id=$($u.id)"
    }
    catch {
        # Graph returns 404 when the user does not exist in the target tenant.
        if ($_.Exception.Response.StatusCode.value__ -eq 404) {
            return New-MigrationTestResult @TestMeta -Status 'Fail' `
                -Expected 'Account present' -Actual 'Not found' `
                -Detail 'No matching user in target tenant.'
        }
        throw   # let the orchestrator record a real Error for anything else
    }
}
