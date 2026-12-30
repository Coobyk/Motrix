# Builds the Blotrix Blood port binaries on Windows (requires Blood 0.0.24 + clang/lld on PATH).
# Usage (from the repo root): pwsh packaging\windows\build-windows.ps1
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$Blood = Join-Path $Root "blood"
$Dist = Join-Path $Root "dist\win"
New-Item -ItemType Directory -Force -Path $Dist | Out-Null
Push-Location $Blood
try {
    blood build --release blotrix.cli.main -o "$Dist\blotrix.exe"
    blood build --release blotrix.ui.main -o "$Dist\blotrix-ui.exe"
    blood build --release aria2.cli.main -o "$Dist\aria2c.exe"
    blood build --release blotrix.cli.bt.main -o "$Dist\blotrix-bt.exe"
    blood build --release blotrix.cli.bt_seed.main -o "$Dist\blotrix-bt-seed.exe"
} finally {
    Pop-Location
}
Write-Host "Binaries in $Dist — run: iscc packaging\windows\blotrix.iss to create the installer."
