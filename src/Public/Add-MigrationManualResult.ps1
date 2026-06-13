function Add-MigrationManualResult {
    <#
    .SYNOPSIS
        Records a manually verified result into the same result store / tracker.
    .DESCRIPTION
        For tests that cannot be scripted (Endpoint/Manual ones such as Windows
        Hello or Outlook profile mapping), a human confirms and this writes the
        same standard result object - so the SharePoint tracker has no holes and
        Power BI sees every test for every user.
    .EXAMPLE
        Add-MigrationManualResult -Context $ctx -Upn user1@target.com -TestId CUT-011 `
            -Status Pass -Detail 'Confirmed on device by desk-side tech' -RunBy 'b.fingerhut' -WriteToSharePoint
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Context,
        [Parameter(Mandatory)][string]$Upn,
        [Parameter(Mandatory)][string]$TestId,
        [Parameter(Mandatory)][ValidateSet('Pass','Fail','Warning','Manual','Skipped','Error')][string]$Status,
        [string]$Detail = '',
        [Parameter(Mandatory)][string]$RunBy,
        [switch]$WriteToSharePoint
    )

    $entry = Get-MigrationTestRegistry | Where-Object { $_.TestId -eq $TestId } | Select-Object -First 1
    if (-not $entry) { throw "Unknown TestId '$TestId'." }

    $result = New-MigrationTestResult `
        -RunId ([guid]::NewGuid().ToString()) `
        -Upn $Upn -TestId $entry.TestId -Phase $entry.Phase -Type $entry.Type `
        -ShortName $entry.ShortName -Status $Status -Detail $Detail -RunBy $RunBy

    if ($WriteToSharePoint) {
        Write-MigrationResult -Context $Context -Results @($result)
    }

    return $result
}
