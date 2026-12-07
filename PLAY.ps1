# PLAY.ps1 - launch the main release build with the tested settings.
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File .\PLAY.ps1

$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
$runner = Join-Path $root 'target\release\larp.exe'

# Input and prompts
$env:LARP_GAME_DIR = 'D:\XBOXTrans\dump'
$game = Join-Path $env:LARP_GAME_DIR 'game_scarlett_master.exe'
$env:LARP_CONTROLS_INI = Join-Path $root 'target\release\controls.ini'
$env:LARP_MOUSE_CAMERA = 'direct'
$env:LARP_MOUSE_SMOOTHING = '0.40'
$env:LARP_AUTO_CONFIRM = '0'
$env:LARP_COPY_MEMO = '0'
$env:LARP_TEXTURE_AT_CACHE = '1'
$env:LARP_PROMPTS = 'auto'

# Frame pacing and latency defaults (FSR is the generator if FG is enabled later)
$env:LARP_FRAME_RATE = '60'
$env:LARP_FRAME_GENERATOR = 'fsr'
$env:LARP_REFLEX = 'off'
$env:LARP_ANTILAG2 = '1'

# Libraries, shaders and title data
$env:LARP_SHADER_REPLACE = Join-Path $root 'target\shader-replace'
$env:LARP_FSR_PATH = 'D:\XBOXTrans\fidelityfx-2.4.0'
$env:LARP_DLSS_PATH = 'D:\XBOXTrans\ReVIctory\bin\streamline'
$env:LARP_CACHE_DIR = 'C:\Users\check\AppData\Local\larp\cache-experimental'
$env:LARP_DATA_DIR = 'C:\Users\check\AppData\Local\larp\data-experimental'

foreach ($item in @(
    @{ Path = $runner; Problem = 'Build first: cargo build --release -p larp' },
    @{ Path = $game; Problem = "Game executable not found: $game" },
    @{ Path = (Join-Path $root 'target\release\D3D12\D3D12Core.dll'); Problem = 'Agility SDK missing: copy D3D12\ beside larp.exe' }
)) {
    if (-not (Test-Path -LiteralPath $item.Path)) {
        Write-Host $item.Problem -ForegroundColor Red
        exit 2
    }
}

Write-Host "Launching $runner (Series X)"
& $runner run $game --console series-x --execute
exit $LASTEXITCODE
