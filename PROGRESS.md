# Progress — larp-release-v1.2.0

Branch: `feature/controls-direct-binding` (from `port/v121-upstream-fixes`).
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

## In progress — dynamic prompt icons (real-time)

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
- Still to do:
  - Add `cache_insert`, `movie_def_is_ours` (check tag `darner:`), `sprite_advance_frame` to hook.rs.
  - Add Auto log arms and update the two tests that construct `Title`.
  - `crates/larp-game/src/lib.rs`: add the two offsets to `KNOWN_BUILDS`.
  - `apps/larp/src/run.rs`: choose `Style::Auto` when `LARP_PROMPTS` is auto; keep explicit
    `xbox/keys/playstation`; remove the old runtime watcher; keep seeded bound keys.
  - `crates/larp-hle/src/modules/gameinput.rs`: replace `watch_prompt_style()` with
    `larp_core::pad::note_input_device(...)` on real pad/key activity; seed at startup.
  - Build, test, refresh `target-autofix`, launch, verify live switching.
- Commit so far for the port: `980f194` (gfx helpers). Scratch worktree: `D:\XBOXTrans\auto-prompts`.

## Known-good state

- Last committed: `964097a` + `980f194`; `target-autofix\release\larp.exe` rebuilt after
  `964097a` (the gfx helper commit is source-only, binary unchanged).
- `Launch-AutoFix.cmd`: `LARP_MOUSE_CAMERA=direct`, `LARP_MOUSE_SMOOTHING=0.25`,
  `LARP_COPY_MEMO=0`, `LARP_AUTO_CONFIRM=1`.
