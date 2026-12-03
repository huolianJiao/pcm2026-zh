$ErrorActionPreference='Stop'
try {. (Join-Path $PSScriptRoot 'Update.ps1');Show-UpdateNotice}
catch {Write-Host 'Update check unavailable; game files unchanged.'}
