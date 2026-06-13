# Diagnose-MigrationTest.ps1
# Run from the repo root: .\Diagnose-MigrationTest.ps1
# This script checks each layer of the orchestrator to find where only 1 result is coming from.

Write-Host "`n=== STEP 1: Reload module ===" -ForegroundColor Cyan
. ./Import-DotEnv.ps1
Import-DotEnv
Remove-Module MigrationValidation -Force -ErrorAction SilentlyContinue
Import-Module ./src/MigrationValidation.psd1 -Force
Write-Host "Module version loaded: $((Get-Module MigrationValidation).Version)"

# Confirm we have the UPDATED Invoke-MigrationTest (should mention 'Pipeline collection')
$src = (Get-Module MigrationValidation).Path -replace 'psd1','psm1'
$invokeFile = Join-Path (Split-Path $src) 'Public\Invoke-MigrationTest.ps1'
if (Select-String -Path $invokeFile -Pattern 'Pipeline collection' -Quiet) {
    Write-Host "Invoke-MigrationTest: UPDATED version confirmed." -ForegroundColor Green
} else {
    Write-Host "Invoke-MigrationTest: OLD version detected - replace the file and re-run." -ForegroundColor Red
    exit
}

Write-Host "`n=== STEP 2: Registry check ===" -ForegroundColor Cyan
$regResults = & (Get-Module MigrationValidation) {
    $reg = Get-MigrationTestRegistry
    [PSCustomObject]@{
        TotalCount   = $reg.Count
        RegType      = $reg.GetType().Name
        FirstEntry   = $reg[0].GetType().Name
        PRE001       = ($reg | Where-Object { $_.TestId -eq 'PRE-001' }).TestId
        PRE002       = ($reg | Where-Object { $_.TestId -eq 'PRE-002' }).TestId
        PRE003       = ($reg | Where-Object { $_.TestId -eq 'PRE-003' }).TestId
    }
}
$regResults | Format-List

Write-Host "`n=== STEP 3: Filter check ===" -ForegroundColor Cyan
$filterResults = & (Get-Module MigrationValidation) {
    $reg = Get-MigrationTestRegistry
    $ids = @('PRE-001','PRE-002','PRE-003')
    $filtered = @($reg | Where-Object { $_.TestId -in $ids } | Where-Object { $_.Enabled })
    Write-Host "Filtered count: $($filtered.Count)  (type: $($filtered.GetType().Name))"
    foreach ($t in $filtered) {
        Write-Host "  - TestId=$($t.TestId)  Function=$($t.Function)  Enabled=$($t.Enabled)"
    }
    $filtered.Count
}

Write-Host "`n=== STEP 4: Run without SharePoint (count results) ===" -ForegroundColor Cyan
$tgt = @{ TenantId=$env:TARGET_TENANT_ID; ClientId=$env:TARGET_CLIENT_ID; ClientSecret=$env:TARGET_CLIENT_SECRET }
$ctx = Connect-MigrationContext -SourceGraph $tgt -TargetGraph $tgt -SharePoint @{ SiteId=$env:SP_SITE_ID; ListId=$env:SP_LIST_ID }

$results = Invoke-MigrationTest -Context $ctx -TestId PRE-001,PRE-002,PRE-003 `
               -Upn 'brandon.fingerhut@unifiedhc.com' -Verbose

Write-Host "`nResult count : $($results.Count)  (type: $($results.GetType().Name))"
Write-Host "Results:"
$results | Format-Table TestId, Status, Actual, Detail -Auto
