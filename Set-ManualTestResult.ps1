<#
.SYNOPSIS
    Records a hand-verified test result into the SharePoint tracker.
.DESCRIPTION
    For tests with no implementation yet (Function = $null in the registry) or
    Manual/Endpoint tests that can never be scripted, this is the structured way
    to get a result into the same tracker the automated tests write to - so the
    Power BI report has no holes while the programmatic coverage is still growing.

    Looks the TestId up in the registry (so ShortName/Phase/Type always match the
    spreadsheet), shows what's about to be written, and confirms before calling
    Add-MigrationManualResult -WriteToSharePoint.

    Requires the migration terminal to already be initialized:
        . .\Initialize-MigrationTerminal.ps1
.EXAMPLE
    .\Set-ManualTestResult.ps1 -Upn user1@target.com -TestId CUT-011 -Status Pass `
        -Detail 'Confirmed Windows Hello enrolled by desk-side tech'
.EXAMPLE
    # Skip the confirmation prompt (e.g. when looping over a list of UPNs)
    .\Set-ManualTestResult.ps1 -Upn user1@target.com -TestId PRE-009 -Status Fail `
        -Detail 'Mailbox migration shows item errors in ODM console' -Force
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Upn,
    [Parameter(Mandatory)][string]$TestId,
    [Parameter(Mandatory)][ValidateSet('Pass', 'Fail', 'Warning', 'Manual', 'Skipped', 'Error')][string]$Status,
    [string]$Detail = '',
    [string]$RunBy = $env:USERNAME,
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $Global:ctx) {
    throw "No migration context found. Run '. .\Initialize-MigrationTerminal.ps1' first."
}

$entry = & (Get-Module MigrationValidation) { Get-MigrationTestRegistry } | Where-Object { $_.TestId -eq $TestId } | Select-Object -First 1
if (-not $entry) { throw "Unknown TestId '$TestId' - check src\Config\TestRegistry.psd1." }

Write-Host ''
Write-Host 'About to record a manual result:' -ForegroundColor Cyan
[PSCustomObject]@{
    TestId    = $entry.TestId
    ShortName = $entry.ShortName
    Phase     = $entry.Phase
    Type      = $entry.Type
    Upn       = $Upn
    Status    = $Status
    Detail    = $Detail
    RunBy     = $RunBy
} | Format-List | Out-String | Write-Host

if (-not $Force) {
    $answer = Read-Host 'Write this result to SharePoint? [Y/n]'
    if ($answer -and $answer -notmatch '^[Yy]') {
        Write-Host 'Cancelled - nothing written.' -ForegroundColor Yellow
        return
    }
}

$result = Add-MigrationManualResult -Context $Global:ctx -Upn $Upn -TestId $TestId `
    -Status $Status -Detail $Detail -RunBy $RunBy -WriteToSharePoint

Write-Host "Recorded $($result.Status) for $($result.Upn) / $($result.TestId) ($($result.ShortName))." -ForegroundColor Green
$result
