# profile.ps1 runs once per worker cold start.

# Authenticate Managed Identity to Azure resources (used for Key Vault references in
# app settings). Cross-tenant Graph/EXO still use app registrations - see run.ps1.
if ($env:MSI_SECRET) {
    Disable-AzContextAutosave -Scope Process | Out-Null
}

# Import the validation framework. Deploy the module's src\ contents into a
# Modules\MigrationValidation\ folder in the Function app (or adjust this path).
$modulePath = Join-Path $PSScriptRoot 'Modules\MigrationValidation\MigrationValidation.psd1'
if (Test-Path $modulePath) {
    Import-Module $modulePath -Force
}
else {
    Write-Warning "MigrationValidation module not found at $modulePath"
}
