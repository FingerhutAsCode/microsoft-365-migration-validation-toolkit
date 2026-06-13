# MigrationValidation.psm1
$publicDir  = Join-Path $PSScriptRoot 'Public'
$privateDir = Join-Path $PSScriptRoot 'Private'

$public  = @( Get-ChildItem -Path $publicDir  -Filter '*.ps1' -Recurse -ErrorAction SilentlyContinue )
$private = @( Get-ChildItem -Path $privateDir -Filter '*.ps1' -Recurse -ErrorAction SilentlyContinue )

foreach ($file in @($private + $public)) {
    try   { . $file.FullName }
    catch { Write-Error "Failed to import $($file.FullName): $_" }
}

Export-ModuleMember -Function $public.BaseName