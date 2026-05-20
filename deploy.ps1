<#
.SYNOPSIS
    Deploy PnF MT5 files to MetaTrader 5 data directory.

.DESCRIPTION
    Auto-detects MT5 terminal data paths under %AppData%\MetaQuotes\Terminal\
    and copies project files to the correct subdirectories.

.PARAMETER WhatIf
    Dry-run mode — show what would be copied without actually copying.

.EXAMPLE
    .\deploy.ps1
    .\deploy.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = "Stop"
$projectRoot = $PSScriptRoot

# --- Discover MT5 terminal data paths ---
$mqBase = Join-Path $env:APPDATA "MetaQuotes\Terminal"
if (-not (Test-Path $mqBase)) {
    Write-Error "MetaQuotes terminal directory not found: $mqBase"
    exit 1
}

$terminalDirs = Get-ChildItem -Path $mqBase -Directory | Where-Object {
    Test-Path (Join-Path $_.FullName "MQL5")
}

if ($terminalDirs.Count -eq 0) {
    Write-Error "No MT5 terminal data directories found under $mqBase"
    exit 1
}

# If multiple terminals, let user pick
$targetDir = $null
if ($terminalDirs.Count -eq 1) {
    $targetDir = $terminalDirs[0].FullName
    Write-Host "Found MT5 data path: $targetDir" -ForegroundColor Cyan
} else {
    Write-Host "Multiple MT5 terminals found:" -ForegroundColor Yellow
    for ($i = 0; $i -lt $terminalDirs.Count; $i++) {
        Write-Host "  [$i] $($terminalDirs[$i].FullName)"
    }
    $choice = Read-Host "Select terminal (0-$($terminalDirs.Count - 1))"
    $targetDir = $terminalDirs[[int]$choice].FullName
}

Write-Host ""

# --- File mapping: source (relative to project) → destination (relative to terminal data) ---
$fileMappings = @(
    @{ Src = "mql5\Include\PnF_Core.mqh";              Dst = "MQL5\Include\PnF_Core.mqh" }
    @{ Src = "mql5\Indicators\PnF_Engine.mq5";         Dst = "MQL5\Indicators\PnF_Engine.mq5" }
    @{ Src = "mql5\Experts\PnF_Toolbar.mq5";           Dst = "MQL5\Experts\PnF_Toolbar.mq5" }
    @{ Src = "mql5\Scripts\PnF_TemplateApply.mq5";     Dst = "MQL5\Scripts\PnF_TemplateApply.mq5" }
    @{ Src = "tests\PnF_Validation.mq5";               Dst = "MQL5\Scripts\PnF_Validation.mq5" }
    @{ Src = "templates\PnF_50_2.tpl";                  Dst = "templates\PnF_50_2.tpl" }
    @{ Src = "templates\Candlestick_Default.tpl";       Dst = "templates\Candlestick_Default.tpl" }
)

$copied = 0
$skipped = 0

foreach ($map in $fileMappings) {
    $srcPath = Join-Path $projectRoot $map.Src
    $dstPath = Join-Path $targetDir $map.Dst

    if (-not (Test-Path $srcPath)) {
        Write-Host "  SKIP  $($map.Src) (not found)" -ForegroundColor DarkGray
        $skipped++
        continue
    }

    # Ensure destination directory exists
    $dstDir = Split-Path $dstPath -Parent
    if (-not (Test-Path $dstDir)) {
        if ($PSCmdlet.ShouldProcess($dstDir, "Create directory")) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
    }

    if ($PSCmdlet.ShouldProcess($dstPath, "Copy from $($map.Src)")) {
        Copy-Item -Path $srcPath -Destination $dstPath -Force
        Write-Host "  COPY  $($map.Src) -> $($map.Dst)" -ForegroundColor Green
        $copied++
    }
}

Write-Host ""
Write-Host "Done! Copied: $copied, Skipped: $skipped" -ForegroundColor Cyan
Write-Host "Open MetaEditor and press F7 to compile." -ForegroundColor Yellow
