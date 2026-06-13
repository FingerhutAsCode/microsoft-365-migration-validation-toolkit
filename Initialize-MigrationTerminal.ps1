[CmdletBinding()]
param(
    [switch]$VerboseModuleImport,
    [switch]$ConnectQuest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSCommandPath
Push-Location $repoRoot

try {
    . "$repoRoot\Import-DotEnv.ps1"
    Import-DotEnv

    Remove-Module MigrationValidation -Force -ErrorAction SilentlyContinue

    $importModuleParams = @{
        Name  = "$repoRoot\src\MigrationValidation.psd1"
        Force = $true
    }
    if ($VerboseModuleImport) {
        $importModuleParams.Verbose = $true
    }
    Import-Module @importModuleParams

    $requiredEnvVars = @(
        'TARGET_TENANT_ID',
        'TARGET_CLIENT_ID',
        'TARGET_CLIENT_SECRET',
        'SP_SITE_ID',
        'SP_LIST_ID',
        'QUEST_TENANT_ID',
        'QUEST_ORGANIZATION_ID',
        'QUEST_PROJECT'
    )
    $missing = $requiredEnvVars.Where({ [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($_)) })
    if ($missing.Count -gt 0) {
        throw "Missing required env vars: $($missing -join ', ')"
    }

    $Global:tgt = @{
        TenantId     = $env:TARGET_TENANT_ID
        ClientId     = $env:TARGET_CLIENT_ID
        ClientSecret = $env:TARGET_CLIENT_SECRET
        SiteId       = $env:SP_SITE_ID
        ListId       = $env:SP_LIST_ID
    }

    $Global:quest = @{
        TenantId       = $env:QUEST_TENANT_ID
        OrganizationId = $env:QUEST_ORGANIZATION_ID
        ProjectName    = $env:QUEST_PROJECT
    }

    $connectParams = @{
        SourceGraph = $Global:tgt
        TargetGraph = $Global:tgt
        SharePoint  = $Global:tgt
        Quest       = $Global:quest
    }
    if ($ConnectQuest) {
        $connectParams.ConnectQuest = $true
    }

    $Global:ctx = Connect-MigrationContext @connectParams

    Write-Host 'Migration terminal is ready.' -ForegroundColor Green
    Write-Host 'Session variables set: $tgt, $quest, and $ctx' -ForegroundColor Green
    if (-not $ConnectQuest) {
        Write-Host 'Quest variables validated from .env (ODM connection skipped). Use -ConnectQuest to connect to Quest.' -ForegroundColor Yellow
    }

    $Global:ctx
}
finally {
    Pop-Location
}
