function Test-AccountLicensed {
    # Class: server-side, Graph (Target tenant).
    # Optionally enforce a specific SKU by setting $requiredSkuId (the SKU GUID).
    [CmdletBinding()]
    param($Context, [string]$Upn, [hashtable]$TestMeta)

    $requiredSkuId = $null   # e.g. '6fd2c87f-b296-42f0-b197-1e91e994b900' (O365 E3). $null = any license counts.

    $resp = Invoke-MigGraphRequest -Context $Context -Tenant Target -Uri "/v1.0/users/$Upn/licenseDetails"
    $skus = @($resp.value)

    if ($skus.Count -eq 0) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected 'At least one license assigned' -Actual 'No licenses'
    }

    $skuList = ($skus.skuPartNumber -join ', ')

    if ($requiredSkuId -and ($skus.skuId -notcontains $requiredSkuId)) {
        return New-MigrationTestResult @TestMeta -Status 'Fail' `
            -Expected "SKU $requiredSkuId" -Actual $skuList `
            -Detail 'Required SKU not present.'
    }

    return New-MigrationTestResult @TestMeta -Status 'Pass' `
        -Expected 'Licensed' -Actual $skuList
}
