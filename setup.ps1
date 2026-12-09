# setup.ps1 - prepare this build with a graphical picker for the game EXE.
# Optional parameters make it scriptable: -GameExe, -Separate y/n, -CopyData y/n, -Mode 1/2,
# and for Mode 1 the verified release: -ReleaseRepo owner/repo [-ReleaseTag tag],
# -BuildVersion 1.2.0 (the larp-amd-9070-<version> asset name), or -PrebuiltUrl url.
param(
    [string]$GameExe = '',
    [string]$Separate = '',
    [string]$CopyData = '',
    [ValidateSet(0, 1, 2)]
    [int]$Mode = 0,
    [string]$ReleaseRepo = '',
    [string]$ReleaseTag = '',
    [string]$BuildVersion = '',
    [string]$PrebuiltUrl = ''
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
Set-Location -LiteralPath $root

function Pick-GameExe {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Select game_scarlett_master.exe'
    $dlg.Filter = 'game_scarlett_master.exe|game_scarlett_master.exe'
    $dlg.CheckFileExists = $true
    $dlg.Multiselect = $false
    $dlg.InitialDirectory = [Environment]::GetFolderPath('Desktop')
    try {
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dlg.FileName }
    } finally {
        $dlg.Dispose()
    }
    return ''
}

try {
    Write-Host 'larp - AMD 1.2.0 build setup' -ForegroundColor Cyan
    Write-Host ''

    if (-not $GameExe) {
        $picked = Pick-GameExe
        if ($picked) {
            $GameExe = $picked
        } else {
            $GameExe = (Read-Host 'No file picked. Full path to game_scarlett_master.exe').Trim().Trim('"')
        }
    }
    $exePath = (Resolve-Path -LiteralPath $GameExe -ErrorAction Stop).Path
    if ((Split-Path -Leaf $exePath) -ne 'game_scarlett_master.exe') {
        throw "Selected file is not game_scarlett_master.exe: $exePath"
    }
    $gameDir = Split-Path -Parent $exePath
    Write-Host "Game: $gameDir"

    if ($Separate -eq '') {
        $answer = Read-Host "Keep this build's saves/shaders separate from other larp builds? [Y/n]"
        $useSeparate = $answer -notmatch '^(n|no)$'
    } else {
        $useSeparate = $Separate -notmatch '^(n|no|0|false)$'
    }
    $base = if ($useSeparate) { Join-Path $env:LOCALAPPDATA 'larp-120-amd' } else { Join-Path $env:LOCALAPPDATA 'larp' }
    $cacheDir = Join-Path $base 'cache-experimental'
    $dataDir = Join-Path $base 'data-experimental'
    Write-Host "Data:  $dataDir"
    Write-Host "Cache: $cacheDir"
    Write-Host ''

    $doCopy = $false
    if ($useSeparate) {
        if ($CopyData -eq '') {
            $answer = Read-Host 'Copy only saves from the shared larp folder? [Y/n]'
            $doCopy = $answer -notmatch '^(n|no)$'
        } else {
            $doCopy = $CopyData -notmatch '^(n|no|0|false)$'
        }
        if ($doCopy) {
            $oldSaves = Join-Path $env:LOCALAPPDATA 'larp\data-experimental\7952987A\saves'
            $newSaves = Join-Path $dataDir '7952987A\saves'
            if (Test-Path -LiteralPath $oldSaves) {
                New-Item -ItemType Directory -Force -Path $newSaves | Out-Null
                Write-Host "Copying saves from $oldSaves"
                Copy-Item (Join-Path $oldSaves '*') $newSaves -Recurse -Force
            }
        }
        Write-Host ''
    }

    if ($Mode -eq 0) {
        Write-Host 'Choose how to get larp.exe:'
        Write-Host '  1 = use the included prebuilt executable (no Rust, SDK or dxc needed)'
        Write-Host '  2 = compile from source (Rust stable + VS 2022 C++ tools + Windows SDK)'
        $answer = Read-Host 'Enter 1 or 2 [1]'
        $Mode = if ($answer -eq '2') { 2 } elseif ($answer -in @('', '1')) { 1 } else { throw "Invalid choice: $answer" }
    }

    $bin = Join-Path $root 'bin'
    $d3d = Join-Path $bin 'D3D12'
    $shaders = Join-Path $bin 'shader-replace'
    New-Item -ItemType Directory -Force -Path $bin, $d3d | Out-Null
    Copy-Item (Join-Path $root 'runtime\controls.ini') (Join-Path $bin 'controls.ini') -Force

    if ($Mode -eq 2) {
        if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
            throw 'cargo not found. Install Rust stable from https://rustup.rs, or rerun with -Mode 1.'
        }
        $built = Join-Path $root 'target\release\larp.exe'
        if (-not (Test-Path -LiteralPath $built)) {
            Write-Host 'Building larp. The first build also compiles the replacement shaders.'
            & cargo build --release -p larp
            if ($LASTEXITCODE -ne 0) { throw "cargo build failed ($LASTEXITCODE)" }
        }
        if (-not (Test-Path -LiteralPath $built)) { throw "build did not produce $built" }
        if (-not (Test-Path -LiteralPath $shaders)) {
            $sourceShaders = Join-Path $root 'target\shader-replace'
            if (-not (Test-Path -LiteralPath $sourceShaders)) { throw "target\shader-replace is missing; rebuild from source" }
            Copy-Item $sourceShaders $shaders -Recurse -Force
        }
        Copy-Item $built (Join-Path $bin 'larp.exe') -Force
    } else {
        Write-Host 'The prebuilt larp.exe will be downloaded from the GitHub release'
        if (-not (Test-Path -LiteralPath $shaders)) {
            $prebuiltShaders = Join-Path $root 'runtime\shader-replace'
            if (-not (Test-Path -LiteralPath $prebuiltShaders)) { throw "runtime\shader-replace is missing from this copy" }
            Copy-Item $prebuiltShaders $shaders -Recurse -Force
        }
    }

    Write-Host 'Fetching D3D12, FSR, SDL3 and the verified larp.exe from their official releases'
    $rtArgs = @{ OutDir = $bin }
    if ($Mode -eq 1) {
        if (-not $ReleaseRepo) { $ReleaseRepo = $env:LARP_RELEASE_REPO }
        if (-not $ReleaseRepo) { $ReleaseRepo = 'rndm-collab/larp-amd-9070' }
        if (-not $ReleaseTag) { $ReleaseTag = $env:LARP_RELEASE_TAG }
        if (-not $BuildVersion) { $BuildVersion = $env:LARP_BUILD_VERSION }
        if (-not $BuildVersion) { $BuildVersion = '1.2.0' }
        if (-not $PrebuiltUrl) { $PrebuiltUrl = $env:LARP_PREBUILT_URL }
        if (-not $ReleaseTag) { $ReleaseTag = 'latest' }
        if ($BuildVersion -notmatch '^[0-9]+\.[0-9]+(\.[0-9]+)?(-[0-9A-Za-z.]+)?$') {
            throw "Invalid LARP_BUILD_VERSION: $BuildVersion"
        }
        $buildName = "larp-amd-9070-$BuildVersion"

        if ($PrebuiltUrl) {
            $rtArgs['PrebuiltUrl'] = $PrebuiltUrl
            if ($PrebuiltUrl -match '^https://github\.com/([^/]+)/([^/]+)/') {
                $rtArgs['VerifyRepo'] = ('{0}/{1}' -f $Matches[1], $Matches[2])
            }
            $assetName = [IO.Path]::GetFileName($PrebuiltUrl)
            $rtArgs['AssetName'] = $assetName
            $sumsName = $assetName -replace '\.exe$', '-SHA256SUMS.txt'
            $base = $PrebuiltUrl -replace '/download/[^/]+$', ''
            if ($base -eq $PrebuiltUrl) {
                throw 'PrebuiltUrl must be a GitHub release asset URL (.../releases/<tag>/download/<name>.exe) so its checksums can be checked, or use -ReleaseRepo.'
            }
            $rtArgs['ChecksumsUrl'] = "$base/download/$sumsName"
            Write-Host "Verified release asset: $PrebuiltUrl"
        } elseif ($ReleaseRepo) {
            $assetName = "$buildName.exe"
            $rtArgs['PrebuiltUrl'] = "https://github.com/$ReleaseRepo/releases/$ReleaseTag/download/$assetName"
            $rtArgs['ChecksumsUrl'] = "https://github.com/$ReleaseRepo/releases/$ReleaseTag/download/$buildName-SHA256SUMS.txt"
            $rtArgs['AssetName'] = $assetName
            $rtArgs['VerifyRepo'] = $ReleaseRepo
            Write-Host "Verified release: $ReleaseRepo ($ReleaseTag), build $buildName"
        } else {
            throw 'Mode 1 needs a verified release: pass -ReleaseRepo owner/repo [-ReleaseTag tag] [-BuildVersion 1.2.0] or -PrebuiltUrl <url>, or set LARP_RELEASE_REPO / LARP_PREBUILT_URL / LARP_BUILD_VERSION. Use -Mode 2 to build from source.'
        }
    }
    & (Join-Path $root 'get-runtime.ps1') @rtArgs

    $play = @"
@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "LARP_GAME_DIR=$gameDir"
set "LARP_SHADER_REPLACE=%~dp0bin\shader-replace"
set "LARP_FSR_PATH=%~dp0bin\fsr"
set "LARP_CACHE_DIR=$cacheDir"
set "LARP_DATA_DIR=$dataDir"
set "LARP_CONTROLS=auto"
set "LARP_PROMPTS=auto"
set "LARP_FRAME_RATE=60"
set "LARP_FRAME_GENERATOR=fsr"
set "LARP_REFLEX=off"
set "LARP_ANTILAG2=1"
set "LARP_MOUSE_CAMERA=direct"
set "LARP_MOUSE_SMOOTHING=0.40"
set "LARP_AUTO_CONFIRM=0"
set "LARP_COPY_MEMO=0"
set "LARP_OWNED=9PN4LLBR8RCH,9PLVSSH8849X"
set "LARP_TEXTURE_AT_CACHE=1"
set "LARP_DSTORAGE_READERS=1"
"%~dp0bin\larp.exe" run "%LARP_GAME_DIR%\game_scarlett_master.exe" --console series-x --execute
exit /b %errorlevel%
"@
    $playPath = Join-Path $root 'Play.cmd'
    [IO.File]::WriteAllText($playPath, $play, (New-Object Text.UTF8Encoding $false))

    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut((Join-Path $root 'Play.lnk'))
    $sc.TargetPath = $playPath
    $sc.IconLocation = (Join-Path $root 'PLAY.ico') + ',0'
    $sc.WorkingDirectory = $root
    $sc.Description = 'Launch larp 1.2.0 AMD build'
    $sc.Save()

    Write-Host ''
    Write-Host 'Setup is ready.' -ForegroundColor Green
    Write-Host 'Launch later with Play.cmd, or double-click Play.lnk.'
    $answer = Read-Host 'Launch the game now? [Y/n]'
    if ($answer -notmatch '^(n|no)$') {
        Write-Host 'Starting the game...'
        & (Join-Path $root 'Play.cmd')
    }
    Write-Host ''
    Write-Host 'To play again: Play.cmd or Play.lnk'
    Read-Host 'Press Enter to close this window' | Out-Null
    exit 0
} catch {
    Write-Error $_
    exit 1
}
