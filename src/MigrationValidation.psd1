@{
    RootModule        = 'MigrationValidation.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'b3f1c0a2-5d4e-4a7b-9c8d-0e1f2a3b4c5d'
    Author            = 'Migration Team'
    Description       = 'M365 tenant-to-tenant migration validation framework (Quest ODM). Atomic tests + orchestrator + SharePoint writeback, built for unattended execution.'
    PowerShellVersion = '7.2'

    # Required at runtime where the relevant tests execute. Graph is called via REST
    # (no module). EXO and Quest modules are needed only when those tests run.
    # RequiredModules = @('ExchangeOnlineManagement','OdmApi')

    FunctionsToExport = @(
        'Connect-MigrationContext',
        'Invoke-MigrationTest',
        'Write-MigrationResult',
        'Add-MigrationManualResult',
        'New-MigrationTestResult'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
}
