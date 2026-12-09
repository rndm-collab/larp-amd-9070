# PLAY.ps1 - launch the installed build with only the paths set.
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File .\PLAY.ps1
# Set LARP_GAME_DIR (or keep the game folder beside this one) to change the title.
# Frame rate, resolution, upscaler, frame generation, Reflex, Anti-Lag, mouse,
# licences and switch defaults are intentionally left to the user.

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$gameDir = $env:LARP_GAME_DIR
if (-not $gameDir) { $gameDir = Join-Path (Split-Path -Parent $root) 'dump' }
$base = Join-Path $env:LOCALAPPDATA 'larp-amd-9070'

$env:LARP_GAME_DIR = $gameDir
$env:LARP_SHADER_REPLACE = Join-Path $root 'bin\shader-replace'
$env:LARP_FSR_PATH = Join-Path $root 'bin\fsr'
$env:LARP_CACHE_DIR = Join-Path $base 'cache'
$env:LARP_DATA_DIR = Join-Path $base 'data'

$exe = Join-Path $root 'bin\larp.exe'
$game = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path -LiteralPath $exe)) { throw "Build first or run setup: $exe" }
if (-not (Test-Path -LiteralPath $game)) { throw "Game executable not found: $game" }

& $exe run $game --console series-x --execute
exit $LASTEXITCODE
