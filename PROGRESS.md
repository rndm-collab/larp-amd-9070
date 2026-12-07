# Progress — larp-release-v1.2.0

Branch: `main` (copy of `feature/controls-direct-binding` from `port/v121-upstream-fixes`).
Repos consulted: `larpcity-larp` (upstream), `ReVIctory` (working dynamic-prompt implementation).

## Done

- Based on `port/v121-perf`; 13 upstream fixes + AMD wave32 translation fallback (`7400ea9`) applied.
  - Zero dropped draws/frame; zero "does not translate" warnings.
  - First launch after the wave32 patch recompiled once; later launches are fast.
- `LARP_COPY_MEMO=0` permanent in `Launch-AutoFix.cmd` — fixes intermittent low shadow resolution.
- Controls: removed all preset/profile machinery. F10 Controls lists individual actions with corrected labels:
  `Jump / climb (A)=Space`, `Run / sprint (L3)=Shift`, `Crouch / cancel (B)=Ctrl`, `Melee / switch weapon (X)=Mouse3`.
  Gamepad remains on stock Xbox defaults.
- Mouse smoothing: opt-in/residual-carrying filter, default `0.25`, F10 row with steps
  `0 / 0.1 / 0.2 / 0.25 / 0.4 / 0.6 / 0.9`, saved as `smoothing` in `controls.ini`; env
  `LARP_MOUSE_SMOOTHING` supported. Total rotation conserved.
- Keyboard driving now on by default (`keyboard_driving = 1`).
- Startup prompt style now follows active input, so an MnK-only start gets key caps rather than
  console art from an unused connected pad.
- Light boiling / grainy shadows: investigated thoroughly; unaffected by TAA, FSR, RT settings,
  translator fixes, shadow quality, or camera hook. Treated as game/driver-side.

## Done — dynamic prompt icons (real-time)

- Found the working mechanism in `D:\XBOXTrans\ReVIctory` commit `6132897`
  ("prompts: live mid-game Xbox/PlayStation/KBM auto-swapping"): build **one movie with three
  frames per icon sprite** (0 Xbox, 1 PlayStation, 2 KeyCaps) and hook
  `GFx::Sprite::AdvanceFrame` to `GotoFrame` the active device's frame. This swaps the decoded
  sprite live, without reloading the movie. Earlier attempts here (runtime style watcher and
  style-tagged movie address) failed because the title caches the decoded icon texture.
- Offsets for this exact build (`b99f876b…`): `sprite_advance_frame` pointer `0x66372c8`,
  `sprite_goto_frame` code `0xb57320`.
- Ported so far:
  - `crates/larp-formats/src/gfx.rs`: `ShapeBody::id()/with_id()`, `Movie::used_ids()`,
    `Movie::multi_frame()` (3-frame movie builder), with unit tests.
  - `crates/larp-core/src/pad.rs`: `ActiveDevice { Xbox=0, PlayStation=1, KeyboardMouse=2 }`,
    `active_device()`, `set_active_device()`, `note_input_device()` (180 ms debounce).
  - `crates/larp-game/src/prompts.rs`: `Style::Auto`, `auto_movie()`, `IconEntry` refactor,
    `key_caps_bodies()`, two extra `HookOffsets` fields.
  - `crates/larp-game/src/prompts/playstation.rs`: `playstation_bodies()` exposed.
  - `crates/larp-game/src/prompts/hook.rs`: sprite layout constants, `Title` with
    `advance_frame`/`goto_frame`, `install()` hooking the vtable slot when style is Auto;
    `cache_insert` / `movie_def_is_ours` / `sprite_advance_frame` still to add.
- Completed: hook.rs sprite functions + Auto log arms + test fix; offsets in `KNOWN_BUILDS`;
  `run.rs` chooses `Style::Auto` for auto and seeds the active device; `gameinput.rs` calls
  `note_input_device()` from real pad/key/mouse activity; docs updated.
- Tests: 62 `larp-game`, 24 `larp-core`, 148 `larp-hle`, 43 `larp-formats` all pass.
- Commit `580551a`; binary refreshed. In-game verification showed the 3-frame movie built and
  loaded, but icons did not switch. Fix `0045646` gave `Auto` its own style code (it had been
  decoded back as Xbox). Diagnostics then showed the `AdvanceFrame` hook was called, but the
  3-frame sprites it saw belonged to a different, 825 KB movie
  (`memory:$…,824949,0:str:00048(1063843)`), so our movie was never recognised.
- Root cause: `ReVIctory` commit `6132897` was only the first of **six** commits needed. The
  later ones (`947659b`, `8931a6d`, `ac11d13`, `f15fc27`, `df6b5f7`) add the parts that actually
  make live swapping work; we had ported only the first. Ported the full final mechanism:
  - `gfx.rs`: treat a sprite with no `SHOW_FRAME` as having 1 frame, so every icon gets 3.
  - `HookOffsets` + `KNOWN_BUILDS`: `CreateCharacterInstance` `0x6634c40`, `~Sprite` `0x6637080`,
    `ExecuteFrame0Events` `0x6637410`, SpriteDef vtable `0x66374b0`, MovieDataDef vtable
    `0x66365e0`, LoadTaskData vtable `0x6636690`, `SetPlayState` `0xb57270`.
  - `hook.rs`: vtable-verified `MovieDataDef -> LoadTaskData -> FileURL` check for our
    `:darner:` movie; SpriteDef vtable + 3-frame check; register every icon sprite at AS3
    construction and at frame-0 execution; unregister at destruction; set timeline bit
    `0x0800` so `GotoFrame` works; keep `PlayState` stopped; sweep sprites on their owning
    `MovieImpl`'s `Advance` thread when the active device changes.
- Verified in-game: `prompts: registered first live 3-frame icon sprite via
  CreateCharacterInstance … cur=0 want=2`, then `prompts: live icon sprite switched frame
  from=0 to=2 after=2`. Zero dropped draws, no prompt errors.
- Scratch worktree `D:\XBOXTrans\auto-prompts` is no longer needed.

## Warnings and ignored errors cleaned up

- SDL3: official `SDL3-3.4.22-win32-x64.zip` downloaded from the libsdl-org/SDL release
  (archive SHA-256 verified), `SDL3.dll` extracted to `target-autofix\release`. The XInput-only
  warning is gone; non-Xbox pads (DualSense/DS4, Switch Pro, 8BitDo) can now be read.
- Three dead-code build warnings removed: unused `cpusample::alone`, test-only
  `playstation::slots` gated behind `cfg(test)`, RAII `Guard.renamed` marked intentionally unread.
- Ported upstream Anti-Lag 2 (`3d11933`, `61577a4`, `d341e2c`, cherry-picked as `f5756f0`,
  `ba6f3af`, `c5ba935`): `LARP_ANTILAG2` / `settings.ini antilag2` / F10 row, driver pacing at
  the title's game tick, off during frame generation, with status text in all nine locales.
  This also removes the "unknown key antilag2" warning; the user's `settings.ini` has it `on`.
- Fixed a pre-existing `cargo test --workspace` failure in `xtask/src/cpu.rs`: a test called a
  removed `written_to` helper and expected `find()` to accept a directory. Restored the parser
  and aligned the assertions (`4a59f7d`).
- Build: zero warnings. Tests: `cargo test --workspace` all green (206 hle-core, 149 formats,
  62 game, 48 shader, 43 formats-lib, 24 core, 6 xtask, plus the rest).
- Remaining runtime warnings are benign and intentional: an AMD driver pipeline previously
  known to crash the compiler, an unordered buffer view left null, and `rpcrt4.dll` refused by
  host policy. Ignored tests need hardware, external files, or are benchmarks.

## Known-good state

- Last committed: full dynamic-prompt port above; `target-autofix\release\larp.exe` rebuilt
  and launched, with in-game confirmation that a live icon sprite switched from frame 0 to 2.
- `PLAY.ps1`: `LARP_MOUSE_CAMERA=direct`, `LARP_MOUSE_SMOOTHING=0.40`,
  `LARP_COPY_MEMO=0`, `LARP_AUTO_CONFIRM=0`, `LARP_FRAME_RATE=60`,
  `LARP_FRAME_GENERATOR=fsr` (generation stays off), `LARP_REFLEX=off`,
  `LARP_ANTILAG2=1`, `LARP_PROMPTS=auto`.
- Shared source copy in `D:\XBOXTrans\latest-share` (source-only, prebuilt option,
  `setup.cmd` / `setup.ps1` with game-file picker, runtime downloads and the same defaults).
