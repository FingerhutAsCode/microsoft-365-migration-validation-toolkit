function New-MigrationTestResult {
    <#
    .SYNOPSIS
        Builds the standard result object that EVERY test returns.
    .DESCRIPTION
        This single shape is what makes the output story simple: tests only
        ever produce this object, so exporting to CSV/Excel or writing to the
        SharePoint list is a uniform operation. The long-format SharePoint list
        has one column per property here.
    .NOTES
        Status values:
          Pass     - met the expected condition
          Fail     - did not meet it
          Warning  - met it, but something is off (e.g. close to a threshold)
          Manual   - cannot be scripted; awaiting / recording a human result
          Skipped  - test not run (disabled, no implementation, wrong system)
          Error    - the test itself threw (network, auth, bad data)
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$RunId,
        [Parameter(Mandatory)][string]$Upn,
        [Parameter(Mandatory)][string]$TestId,
        [Parameter(Mandatory)][string]$Phase,
        [Parameter(Mandatory)][string]$Type,
        [Parameter(Mandatory)][string]$ShortName,
        [Parameter(Mandatory)][ValidateSet('Pass','Fail','Warning','Manual','Skipped','Error')][string]$Status,
        [string]$Detail   = '',
        [string]$Expected = '',
        [string]$Actual   = '',
        [string]$RunBy    = 'MigrationValidation',
        [int]$DurationMs  = 0
    )

    [PSCustomObject]@{
        RunId      = $RunId
        Timestamp  = [DateTime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ss') + 'Z'
        Upn        = $Upn
        TestId     = $TestId
        Phase      = $Phase
        Type       = $Type
        ShortName  = $ShortName
        Status     = $Status
        Detail     = $Detail
        Expected   = $Expected
        Actual     = $Actual
        RunBy      = $RunBy
        DurationMs = $DurationMs
    }
}
