function Get-MigrationTestRegistry {
    <#
    .SYNOPSIS
        Loads the test registry (the manifest) from Config/TestRegistry.psd1.
    .NOTES
        Uses Invoke-Expression rather than Import-PowerShellDataFile because
        Import-PowerShellDataFile expects a root hashtable (@{...}) and silently
        misbehaves when the file contains a root array (@(...)) - returning only
        the first entry. Invoke-Expression evaluates the file as normal PowerShell
        and correctly returns the full array of test entries.
    #>
    [CmdletBinding()]
    param([switch]$Force)

    if ($script:MigrationTestRegistry -and -not $Force) {
        return $script:MigrationTestRegistry
    }

    # Join-Path with separate segments is cross-platform safe (no hardcoded backslashes)
    $path = Join-Path $PSScriptRoot '..' 'Config' 'TestRegistry.psd1'
    if (-not (Test-Path $path)) {
        throw "Test registry not found at '$path'."
    }

    $script:MigrationTestRegistry = Invoke-Expression (Get-Content -Path $path -Raw)

    Write-Verbose "Loaded $($script:MigrationTestRegistry.Count) test entries from registry."
    return $script:MigrationTestRegistry
}