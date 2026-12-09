# Modified Fork Based on CNF / larp 1.2

[![Verified Build](https://github.com/rndm-collab/larp-amd-9070/actions/workflows/verified-build.yml/badge.svg)](https://github.com/rndm-collab/larp-amd-9070/actions/workflows/verified-build.yml)
[![Latest Release](https://img.shields.io/github/v/release/rndm-collab/larp-amd-9070?label=latest%20stable)](https://github.com/rndm-collab/larp-amd-9070/releases/latest)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)

A compatibility layer that runs an Xbox Series title natively on Windows using
files you supply. This is a **modified fork based on CNF / larp 1.2**, developed
and tested on AMD Radeon (RX 9070 XT, Ryzen 7 9800X3D, Windows 11) with the
`series-x` console profile. Upstream `larp` is itself based on **CNF's work** —
the original `larp` release (`1c2a608`, `GPL-3.0-or-later`) — and this fork
continues that lineage. It is not an official `larp` release.

**This repository contains no game files, code or assets.** You need your own
copy of the game. It is not affiliated with or endorsed by the game's developer
or publisher.

## What is different here

- **CNF / larp 1.2 base** (`port/v121-perf` plus the 1.2.1 upstream fixes), with
  AMD stability work: `amdxc64` compiler-crash guarding, WaveSize(32) translation
  fallback and known-bad pipeline handling.
- **Corrected controls** that match the real binds, live Xbox / PlayStation /
  key-cap button prompts, SDL3 gamepad support, and an F10 controls editor.
- **AMD Anti-Lag 2** and DirectStorage per-worker file handles. The latter is an
  opt-in switch, `LARP_DSTORAGE_READERS`: same-route A/B showed no average FPS
  gain but better worst frames / 1% lows (details are in local research notes,
  not published with this repository).
- **`LARP_OWNED`** durable-licence allowlist, also opt-in and unset by default.
- **Neutral launchers** — `PLAY.ps1` and the generated `Play.cmd` set paths only.
  Frame rate, resolution, upscaler, frame generation, Reflex, Anti-Lag, input,
  licences and opt-in switches are left for each user to choose.
- **Verifiable builds** — a manual GitHub Actions workflow signs the exe's build
  provenance, so a download can be tied back to the exact source commit.

## Install and run

You need your own game dump containing `game_scarlett_master.exe`.

1. Run the setup helper:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\setup.ps1
   ```

   `setup.cmd` does the same thing from a plain command prompt. Both ask for the
   game executable, whether to keep this build's saves/cache separate, whether
   to copy saves from a shared `larp` folder, and how to obtain `larp.exe`:

   - **Mode 1 — prebuilt (default).** Downloads the verified `larp.exe`,
     `SHA256SUMS.txt` and `shader-replace.zip` from the latest release of
     `rndm-collab/larp-amd-9070`, checks each SHA-256, and checks the signed
     provenance with `gh attestation verify` when GitHub CLI is installed.
     No Rust, Visual Studio or SDK is needed.
   - **Mode 2 — build from source.** Runs `cargo build --release -p larp --locked`
     with the pinned Rust 1.98.1 toolchain; needs Visual Studio 2022 C++ build
     tools and the Windows SDK (`dxc.exe`), which `build.rs` uses to compile the
     replacement shaders.

   Either mode also fetches the D3D12 Agility SDK, AMD FidelityFX and SDL3 from
   their vendors' releases, with signature/hash checks.

2. Launch with **`Play.cmd`** or double-click **`Play.lnk`**. You can also run:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\PLAY.ps1
   ```

   `PLAY.ps1` looks for the game in `LARP_GAME_DIR`, falling back to the `dump`
   folder beside this one. The launchers set no performance or input defaults.

For unattended setup, `setup.ps1` accepts `-GameExe`, `-Separate`, `-CopyData`,
`-Mode`, `-ReleaseRepo`, `-ReleaseTag` and `-PrebuiltUrl`. The release repo and
tag can also be set with `LARP_RELEASE_REPO` / `LARP_RELEASE_TAG`.

## Files and data

| Location | Contents |
|---|---|
| `bin\larp.exe` | The executable used by both launchers. |
| `bin\D3D12\`, `bin\fsr\`, `bin\SDL3.dll` | Vendor runtimes fetched by setup. |
| `bin\shader-replace\` | Compiled replacement shaders. `larp run` refuses to start without them; setup downloads or compiles them for you. |
| `%LOCALAPPDATA%\larp-amd-9070\cache` | Derived data (translated shaders, pipelines). Safe to delete; the first launch after doing so is slow. |
| `%LOCALAPPDATA%\larp-amd-9070\data` | Saves and settings. Keep this. |

Choosing the shared profile in setup uses `%LOCALAPPDATA%\larp\cache` and
`%LOCALAPPDATA%\larp\data` instead. `controls.ini` is optional; copy
[`docs/controls.example.ini`](docs/controls.example.ini) into `bin\` or edit the
bindings in the in-game F10 menu. All environment switches are listed in
[`docs/environment-variables.md`](docs/environment-variables.md).

## Verified builds

[`.github/workflows/verified-build.yml`](.github/workflows/verified-build.yml)
is **manual only** — ordinary pushes and tags cost no runner minutes. Run it
from the Actions tab with a version input (default `1.0.2`), or:

```sh
gh workflow run verified-build.yml -R rndm-collab/larp-amd-9070 --ref <tag> -f version=1.0.2
```

### Versioning

Versions are `MAJOR.MINOR.PATCH` and **must change whenever the code changes**:

| Kind of change | Bump | Example |
|---|---|---|
| Minor change — fix, tweak, docs or tooling | Last number | `1.0.1` → `1.0.2` |
| Major change — new feature, port or visible behaviour change | Second number | `1.0.2` → `1.1.0` |
| Absolute overhaul or complete change of direction | First number | `1.1.0` → `2.0.0` |

The workflow rejects a version that is not newer than the latest published
release. Publish the result under tag `v<version>` so the tag, `BUILD_INFO.txt`
and the signed attestation all name the same build.

It checks out one commit, builds with the pinned toolchain and the committed
`Cargo.lock`, then signs a **SLSA build-provenance attestation** for `larp.exe`.
The artifact name and `BUILD_INFO.txt` carry `larp-amd-9070-<version>`; the
release assets keep stable names (`larp.exe`, `BUILD_INFO.txt`, `SHA256SUMS.txt`,
`shader-replace.zip`). Selecting a tag as the ref attaches them to that release.

Verify a downloaded exe really came from this source:

```sh
gh attestation verify larp.exe -R rndm-collab/larp-amd-9070
```

The output names the source commit and the workflow that built it. Compare those
with `BUILD_INFO.txt` and compare the SHA-256 with the file you downloaded.
A failed check means the binary is not this build — do not run it.

## If something fails

- **Game executable not found** — point `LARP_GAME_DIR` at the folder containing
  `game_scarlett_master.exe`, or rerun setup.
- **No replacement shaders** — rerun setup, or copy `target\shader-replace` into
  `bin\shader-replace`. Only set `LARP_SHADER_REPLACE=0` when debugging a fault;
  the layer otherwise needs those files at startup.
- **Verification failure** — check your connection and `gh auth status`. Setup
  refuses to keep a binary whose hash or provenance does not match.
- **The first launch is slow** — pipeline compilation happens once per cache;
  wait for the counter to finish before judging performance.
- **A crash** — run `bin\larp.exe zip-logs` and attach the generated archive,
  your GPU/driver/OS and the steps to reproduce in an issue on the share
  repository. Older upstream error-code notes are in
  [`docs/troubleshooting-and-crashes.md`](docs/troubleshooting-and-crashes.md).

The porting research, A/B measurements and decisions are kept as local notes
and are not part of this published repository.

## Credits, Contributors & License

### Upstream Foundations
- **CNF (`larp` commit `1c2a608`, `GPL-3.0-or-later`)** — the original work **`larp` is based on**. Preserved as the stock source on the [`stock-original`](https://github.com/larpcity/larp/tree/stock-original) branch.
- **[VIctory](https://github.com/Marvisak/VIctory)** by Marvisak and contributors (`GPL-3.0-or-later`).
- **[Darner](https://github.com/tyr0nsur/Darner)** and contributors (`GPL-3.0-or-later`) for DualSense HID, button prompts, `nv-profile`, HDR10, exposure, AMD `amdxc64` fixes, phone audio, direct mouse camera, and Z-ROX controller hold.
- **[XCL](https://github.com/ivall/xcl)** by ivall and contributors (`GPL-2.0-only`) as behavioral reference.

### Community Contributors & Maintainers
Huge thanks to everyone whose PRs, debugging, DRED/RGD captures, and hardware testing made this fork possible:
- **Core Reviewers, GPU, Shaders, Memory & Stability:** `@vanya890`, `@ZerefDragnee1l`, `@Kal0s-design`, `@weidana678-star`, `@snakeed`, `@erdtreefaithful`, `@yyc160`, `@kadiratesdev`, `@ambrosia-works`, `@Lakanya`, `@smacket-dev`, `@prikhi`, `@SteamEngineAmur`, `@ExzoTikStyle`, `@unluckiestly`, `@mikakod`, `@az1111mb`, `@HolyRoses`, `@DriifterSelf`, `@Logan1h`, `@iws322112`, `@rtho782`, `@kirksw`, `@talfour`, `@Sans0001010`, `@owsware`, `@Bud-Open`, **Mitto** (`drawn-pipelines.txt` hot-PSO residency design).
- **AMD RDNA Debugging, Live-Quads Breakthrough & Community Forks:** `@Dyll-Dot`, `@Skilletz-ttv`, `@Spo7ty`, `@iceboerg00` (`larp-amd`), `@Bov3rs` (`larp-amd`), `@Zelbrad` (`VIda-LARP`), `@StormicK` (`larp-amd-linux`), `@MrStuffnStuff` ([`MrStuffnStuff/larp-amd-linux`](https://github.com/MrStuffnStuff/larp-amd-linux)).
- **Linux / SteamOS / Proton:** `@cadae`, `@r32601366`.
- **Controls, Input, Ultrawide, UI & Localisation:** `@greedtv92`, `@IndianStalker`, `@Kassadd`, `@860776819`, `@Logard0`, `@Lynat1k`, `@Wraithstalker90`, `@H-Bole`, `@Magn-coder`, `@SheppardX`, `@Omnicrash`, `@compl3xity1337`.
- **Fluxer Community Moderators:** **Xinsys** (`Xinsys#6772`) and **NotPecunia** (`9soqko#7988`).

### Credits Specific to This Build

- **[ReVIctory](https://github.com/zeex64/ReVIctory)** — `zeex64` and contributors for the live three-frame Xbox/PlayStation/key-cap prompt mechanism (commit `6132897` and its five follow-ups), ported into this build.
- **Anti-Lag 2** — upstream larp work by **gabrielcorreabsb / SnakeD**, ported from **RedHex** (`9ef8e0d3`) and originally **eikkapine / jaxe** (`09023980`).
- **Gamepad-only cursor handling (#1538)** — `vanya890` (`b7e2063`, `1a66310`).
- **SDL3 non-Xbox controller support documentation (#1081)** — `sulcov`.
- **Every commit author in this repository's history** (the CNF / larp 1.2 base plus this build), deduplicated by name:

  ABDULKADİR ATEŞ (Kadir Ates), Arno, az1111mb, biega-dev, Bov3rs, BrandonCasa, Bud-Open,
  Bruno Magalhães, c4k3ss, Callimann8, cadae, compl3xity1337, Christopher Helmbold,
  DriifterSelf, Dyll-Dot, eikkapine, erdtreefaithful, ExzoTikStyle, eyyun, feng,
  gamingwithhomie, gabrielcorreabsb (SnakeD), greedtv92, gunvalk, H-Bole, hederbrian,
  Helkio, HolyRoses, iceboerg00, IndianStalker, iws322112, Iván, jaxe, Kal0s-design,
  Kassadd, Kirk Sweeney (`kirksw`), ktaylor9200, Lakanya, Logan (`Logan1h`), Logard0,
  Lynat1k, Magn-coder, Maia, Mathi5, mikakod, Mitto, Molier, morphberry, MrStuffnStuff,
  nathan, niiniiniintje, NotPecunia, notaxeltv, nvdw1, Oliwier Kulczycki, Omnicrash,
  owsware, P2xe1, Pavan Rikhi (`prikhi`), Pooldead, PrincessStellar, r32601366,
  RedactedMule, Reece, RedHex, Robbie Groenewoudt, rtho782, Sanjeev Kumar, Sans0001010,
  SheppardX, sh3nw4ld, skid, smacket (`smacket-dev`), snakeed, SophieTheDoe, Spo7ty,
  Ssionn, SteamEngineAmur, StormicK, sulcov, susu (`860776819`), talfour, unluckiestly,
  vanya890, viceframe, Wraithstalker90, weidana678-star, XueRuoMi, Xinsys, Yve,
  yyc160, zackorenberg, zeex64, Zelbrad, ZerefDragnee1l (`Zeref`), ZOT.

  Automated and local test identities (`OpenCode Agent`, `local`, `John Doe`, `j`) are
  not counted as contributors.

Licensed under **GPL-3.0-or-later**. See [LICENSE](LICENSE).
