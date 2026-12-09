# Downloads the third-party runtime files this build needs. Nothing here is
# redistributed with the source: each user fetches it from the vendor's own
# GitHub / NuGet release and it is verified before it is kept.
param(
    [string]$OutDir = (Join-Path $PSScriptRoot 'bin'),
    [string]$PrebuiltUrl = '',
    [string]$PrebuiltHash = '',          # optional; when empty, verify from ChecksumsUrl
    [string]$ChecksumsUrl = '',          # SHA256SUMS.txt from the same verified release
    [string]$ShadersUrl = '',            # shader-replace.zip from that release
    [string]$VerifyRepo = ''             # owner/repo for the signed-provenance check
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest's bar is very slow in a console.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-File([string]$Url, [string]$To, [string]$ExpectedHash) {
    New-Item -ItemType Directory -Force (Split-Path $To) | Out-Null
    $part = "$To.part"
    try {
        if (Get-Command curl.exe -ErrorAction SilentlyContinue) {
            & curl.exe --location --fail --silent --show-error --progress-bar --output $part $Url
            if ($LASTEXITCODE -ne 0) { throw "could not download $Url" }
        } else {
            Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing -TimeoutSec 900
        }
        if ($ExpectedHash) {
            $hash = (Get-FileHash $part -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($hash -ne $ExpectedHash) { throw "SHA-256 mismatch for $Url ($hash)" }
        }
        Move-Item -LiteralPath $part -Destination $To -Force
    } finally {
        Remove-Item $part -Force -ErrorAction SilentlyContinue
    }
}

function Test-SignedBy([string]$Path, [string]$SubjectPattern) {
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    $sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match $SubjectPattern
}

# --- D3D12 Agility SDK 1.620.2 (Microsoft's NuGet package) -------------------
$dir = Join-Path $OutDir 'D3D12'
New-Item -ItemType Directory -Force $dir | Out-Null
$core = Join-Path $dir 'D3D12Core.dll'
$coreHash = '70a6d47d335b4a15180544c01a35b84474522a369dc582d85fe057313a3aeaa0'
if ((Test-Path -LiteralPath $core) -and (Get-FileHash $core -Algorithm SHA256).Hash.ToLowerInvariant() -eq $coreHash) {
    Write-Host '  D3D12Core.dll 1.620.2: already there'
} else {
    Write-Host '  Microsoft D3D12 Agility SDK 1.620.2 from nuget.org:'
    $packageHash = '70489669c2bbeaf318b62d72b0ac3e753d521387bfc848c9763791c4e920bfcc'
    $url = 'https://api.nuget.org/v3-flatcontainer/microsoft.direct3d.d3d12/1.620.2/microsoft.direct3d.d3d12.1.620.2.nupkg'
    $pkg = Join-Path $env:TEMP 'larp-d3d12-1.620.2.nupkg'
    Get-File $url $pkg $packageHash
    try {
        $zip = [IO.Compression.ZipFile]::OpenRead($pkg)
        try {
            foreach ($name in 'D3D12Core.dll', 'd3d12SDKLayers.dll', 'D3D12StateObjectCompiler.dll') {
                $entry = $zip.Entries | Where-Object FullName -eq "build/native/bin/x64/$name" | Select-Object -First 1
                if (-not $entry) { throw "the package has no $name" }
                [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $dir $name), $true)
            }
            $lic = $zip.Entries | Where-Object FullName -eq 'LICENSE.txt' | Select-Object -First 1
            if ($lic) { [IO.Compression.ZipFileExtensions]::ExtractToFile($lic, (Join-Path $dir 'microsoft-d3d12-license.txt'), $true) }
        } finally { $zip.Dispose() }
    } finally { Remove-Item $pkg -Force -ErrorAction SilentlyContinue }
    if ((Get-FileHash $core -Algorithm SHA256).Hash.ToLowerInvariant() -ne $coreHash) {
        Remove-Item $core -Force
        throw 'D3D12Core.dll is not the tested 1.620.2 file; removed again'
    }
    if (-not (Test-SignedBy $core 'CN=Microsoft Corporation')) {
        Remove-Item $core -Force
        throw 'D3D12Core.dll is not signed by Microsoft; removed again'
    }
    Write-Host ('    D3D12Core.dll {0:N1} MB, signed by Microsoft' -f ((Get-Item $core).Length / 1MB))
}

# --- AMD FidelityFX (FSR upscaling and frame generation) --------------------
$fsr = Join-Path $OutDir 'fsr'
$base = 'https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/v2.4.0/Kits/FidelityFX/signedbin'
Write-Host '  AMD FidelityFX 2.4.0 from github.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK (about 85 MB):'
foreach ($dll in 'amd_fidelityfx_loader_dx12.dll', 'amd_fidelityfx_upscaler_dx12.dll', 'amd_fidelityfx_framegeneration_dx12.dll') {
    $to = Join-Path $fsr $dll
    if ((Test-Path -LiteralPath $to) -and (Test-SignedBy $to 'Advanced Micro Devices')) {
        Write-Host "    $dll`: already there"
        continue
    }
    Get-File "$base/$dll" $to
    if (-not (Test-SignedBy $to 'Advanced Micro Devices')) {
        Remove-Item $to -Force
        throw "$dll is not signed by AMD; removed again"
    }
    Write-Host ('    {0} {1:N1} MB, signed by AMD' -f $dll, ((Get-Item $to).Length / 1MB))
}
try {
    Get-File 'https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/v2.4.0/docs/license.md' (Join-Path $fsr 'amd-fidelityfx-license.md')
} catch {
    Write-Host '    The AMD licence text could not be fetched; it is on the URL above.'
}

# --- SDL3 (gamepads XInput does not see) ------------------------------------
$sdl = Join-Path $OutDir 'SDL3.dll'
if (Test-Path -LiteralPath $sdl) {
    Write-Host '  SDL3.dll: already there'
} else {
    Write-Host '  SDL3 3.4.22 from github.com/libsdl-org/SDL:'
    $zip = Join-Path $env:TEMP 'SDL3-3.4.22-win32-x64.zip'
    $hash = '274a51d063f1e66dc4a529af80e52e5f9de382be3f045b84f0560d76b277f417'
    Get-File 'https://github.com/libsdl-org/SDL/releases/download/release-3.4.22/SDL3-3.4.22-win32-x64.zip' $zip $hash
    try {
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            $entry = $archive.Entries | Where-Object FullName -eq 'SDL3.dll' | Select-Object -First 1
            if (-not $entry) { throw 'the SDL3 archive has no SDL3.dll' }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $sdl, $true)
        } finally { $archive.Dispose() }
    } finally { Remove-Item $zip -Force -ErrorAction SilentlyContinue }
    Write-Host ('    SDL3.dll {0:N1} MB' -f ((Get-Item $sdl).Length / 1MB))
}

# --- Prebuilt larp.exe from a verified workflow release ---------------------
if ($PrebuiltUrl) {
    $exe = Join-Path $OutDir 'larp.exe'
    $expected = $PrebuiltHash
    $sums = ''
    $sumLines = @()

    if (-not $expected) {
        if (-not $ChecksumsUrl) { throw 'No PrebuiltHash and no ChecksumsUrl: the prebuilt exe cannot be verified' }
        $sums = Join-Path $env:TEMP 'larp-verified-SHA256SUMS.txt'
        Write-Host "  SHA256SUMS.txt from $ChecksumsUrl"
        Get-File $ChecksumsUrl $sums
        $sumLines = @([IO.File]::ReadLines($sums))
        foreach ($line in $sumLines) {
            if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?\s*(?:dist/)?larp\.exe\s*$') {
                $expected = $Matches[1].ToLowerInvariant()
                break
            }
        }
        if (-not $expected) { throw "SHA256SUMS.txt has no larp.exe entry: $ChecksumsUrl" }
    }

    if ((Test-Path -LiteralPath $exe) -and (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant() -eq $expected) {
        Write-Host '  larp.exe: already there, SHA-256 matches the release'
    } else {
        Write-Host "  larp.exe from $PrebuiltUrl :"
        $download = Join-Path $env:TEMP 'larp-verified.exe'
        Get-File $PrebuiltUrl $download ''
        $actual = (Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $expected) {
            Remove-Item $download -Force -ErrorAction SilentlyContinue
            throw "larp.exe SHA-256 mismatch: got $actual, release says $expected; removed again"
        }
        Move-Item -LiteralPath $download -Destination $exe -Force
        Write-Host ('    larp.exe {0:N1} MB, SHA-256 matches the release' -f ((Get-Item $exe).Length / 1MB))
    }

    # The checksum file and the exe both come from the release; the attestation
    # is what binds that exe to the source commit and the workflow that built it.
    if ($VerifyRepo) {
        $gh = Get-Command gh -ErrorAction SilentlyContinue
        if ($gh) {
            & gh attestation verify $exe -R $VerifyRepo
            if ($LASTEXITCODE -ne 0) {
                Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
                throw "signed provenance check failed for $exe (repo $VerifyRepo); removed again"
            }
            Write-Host '    signed build provenance verified against the source commit'
        } else {
            Write-Host '    gh not installed: signed provenance not checked (SHA-256 matched)'
        }
    }

    # larp run refuses to start without the compiled replacement shaders. The
    # release carries them as a zip; a fresh checkout has no local copy.
    $shaderDir = Join-Path $OutDir 'shader-replace'
    if (-not (Test-Path -LiteralPath $shaderDir)) {
        if (-not $ShadersUrl) { throw 'shader-replace is missing and no ShadersUrl was given; larp cannot start without it' }
        $shaderHash = ''
        foreach ($line in $sumLines) {
            if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?\s*(?:dist/)?shader-replace\.zip\s*$') {
                $shaderHash = $Matches[1].ToLowerInvariant()
                break
            }
        }
        if (-not $shaderHash) { throw "SHA256SUMS.txt has no shader-replace.zip entry: $ChecksumsUrl" }
        $zip = Join-Path $env:TEMP 'larp-verified-shaders.zip'
        Write-Host "  shader-replace.zip from $ShadersUrl"
        Get-File $ShadersUrl $zip $shaderHash
        New-Item -ItemType Directory -Force -Path $shaderDir | Out-Null
        $archive = [IO.Compression.ZipFile]::OpenRead($zip)
        try {
            [IO.Compression.ZipFileExtensions]::ExtractToDirectory($archive, $shaderDir)
        } finally {
            $archive.Dispose()
        }
        Remove-Item -LiteralPath $zip -Force -ErrorAction SilentlyContinue
        Write-Host ('    shaders extracted: {0} files' -f (Get-ChildItem -LiteralPath $shaderDir -Recurse -File).Count)
    }

    if ($sums) { Remove-Item -LiteralPath $sums -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host "Runtime files are in $OutDir"
