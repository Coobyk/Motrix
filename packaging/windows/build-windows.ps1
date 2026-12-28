# Builds the Motrix Blood port binaries on Windows (requires Blood 0.0.24 + clang/lld on PATH).
# Usage (from the repo root): pwsh packaging\windows\build-windows.ps1
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Blood = Join-Path $Root "blood"
$Dist = Join-Path $Root "dist\win"
New-Item -ItemType Directory -Force -Path $Dist | Out-Null
Push-Location $Blood
try {
    blood build motrix.cli.main -o "$Dist\motrix.exe"
    blood build motrix.ui.main -o "$Dist\motrix-ui.exe"
    blood build aria2.cli.main -o "$Dist\aria2c.exe"
    blood build motrix.cli.bt.main -o "$Dist\motrix-bt.exe"
} finally {
    Pop-Location
}
Write-Host "Binaries in $Dist — run: iscc packaging\windows\motrix.iss to create the installer."
