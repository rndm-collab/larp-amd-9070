# larp — AMD 1.2.0 build (source)

A source-only copy of a local build based on **larp 1.2.0**, with upstream fixes and
AMD-specific enhancements. It contains no game files or assets; you must supply your
own copy of the game. It is not affiliated with or endorsed by the game's developer.

## What is here

| Path | Purpose |
|---|---|
| `Cargo.toml`, `Cargo.lock`, `apps\`, `crates\`, `xtask\` | Rust workspace and all source needed to build `larp.exe` |
| `shaders\replace\` | HLSL sources compiled into replacement shaders during the build |
| `locales\` | UI translations compiled into the executable |
| `.cargo\`, `rust-toolchain.toml`, `rustfmt.toml`, `.larp-root` | Build configuration and source-tree marker |
| `runtime\shader-replace\` | Precompiled shaders used by the prebuilt executable |
| `runtime\controls.ini` | Copied into `bin\` by setup |
| `get-runtime.ps1` | Downloads and verifies D3D12, FSR and SDL3 from their vendors |
| `PLAY.ico` | Icon used by the generated shortcut |
| `setup.cmd` | Asks for your game folder, fetches the runtime files and prepares everything |
| `LICENSE` | GPL-3.0-or-later |

Debug symbols, old build variants, documentation and the git history are intentionally
not included.

## Requirements

- Windows 10/11 x64
- An internet connection if you choose the **prebuilt executable** in setup — it is
  downloaded from this repository's GitHub Release and SHA-256 verified.
- To compile from source: Rust `stable` (the toolchain file is included), Visual Studio
  2022 C++ Build Tools, and the Windows 10/11 SDK including `dxc.exe` (the build script
  compiles the replacement shaders).

## Build from source

Open a terminal in this folder and run:

```powershell
cargo build --release -p larp
```

The first build compiles the HLSL shaders into `target\shader-replace\` and produces:

- `target\release\larp.exe`
- `target\release\D3D12\` (Agility SDK)
- `target\release\controls.ini`

## Set up and launch

Run **`setup.cmd`**, or **`setup.ps1`** (`powershell -ExecutionPolicy Bypass -File .\setup.ps1`)
to pick `game_scarlett_master.exe` in a Windows file dialog. `setup.ps1` also accepts
`-GameExe`, `-Separate y|n` and `-Mode 1|2` for unattended runs. Both ask whether to use
the included prebuilt `larp.exe` (option 1, the default) or compile from source (option 2),
then ask for the folder containing
`game_scarlett_master.exe`
(or accept that folder as its first argument), then asks whether to keep this build's
saves, settings and shader cache separate from other larp builds. The default is **yes** —
`%LOCALAPPDATA%\larp-120-amd\{data,cache}-experimental` — so another build's saves and
compiled shaders are untouched. Answer `n` to use the shared `larp` folders instead. With separate folders, setup
offers to copy your saves, storage, settings and shader cache from the shared
`larp` folders first, so progress is kept and the shaders do not recompile.
It then verifies the game, builds the executable if needed, and creates:

- `bin\larp.exe`, `bin\shader-replace\`, `bin\controls.ini`, and downloaded/verified
  `bin\D3D12\`, `bin\fsr\` and `bin\SDL3.dll` (each vendor's licence is saved beside them)
- **`Play.cmd`** — the launcher, with the game path and tested settings
- **`Play.lnk`** — a desktop-style shortcut using `PLAY.ico`

At the end of setup you can answer `Y` to launch the game immediately, or `n` to close
later — either way the window stays open with a reminder that you can start it with
`Play.cmd` (or by double-clicking `Play.lnk`). Wait for the shader compilation bar to
finish — input is intentionally held until then.

You can also pass the game folder directly:

```cmd
setup.cmd "D:\Games\MyGame"
```

## Settings and optional files

- The launcher defaults to a 60 FPS cap, FSR as the frame generator (generation itself
  stays off), Reflex off, Anti-Lag 2 on, mouse smoothing 0.40 and auto-confirm off. If you
  enable frame generation later in F10, FSR will generate the frames and Anti-Lag 2 will
  yield while it runs.
- Game settings live in `%LOCALAPPDATA%\larp\data-experimental\7952987A\settings.ini`.
- Key binds live in `bin\controls.ini` and can be edited live from the F10 menu.
- Mouse smoothing, direct camera, auto prompts, keyboard driving and Anti-Lag 2 are
  already configured by the generated launcher.
- FSR (AMD FidelityFX 2.4.0) and SDL3 3.4.22 are fetched and signature-verified by
  `get-runtime.ps1`; `Play.cmd` points `LARP_FSR_PATH` at `bin\fsr`. XInput is the
  fallback if SDL3 is absent. Close Steam Input / DS4Windows so pads are not seen twice.
- D3D12 Agility SDK 1.620.2 is fetched from Microsoft's NuGet package and hash-checked;
  it provides `ID3D12Device15` for byte-offset buffer views.
- DLSS/Streamline files for NVIDIA frame generation are not redistributed or downloaded
  here; if you have them, set `LARP_DLSS_PATH` in `Play.cmd`.

## Credits

Based on larp by gamingwithhomie and its community contributors, originally VIctory
(Marvisak and contributors) and Darner (tyr0nsur and contributors). The live prompt
mechanism is from ReVIctory (zeex64 and contributors); Anti-Lag 2 comes from upstream
larp work by gabrielcorreabsb/SnakeD, RedHex, and eikkapine/jaxe. See the source tree
and its commit history for the full list of contributors.

Licensed under GPL-3.0-or-later. See [LICENSE](LICENSE).
