//! Startup auto-confirm behind `LARP_AUTO_CONFIRM=1` (default off): presses
//! pad A at the title's startup / player-select screens until a world-sized
//! frame has been drawn, then stops.
//!
//! This is in-process gamepad input only. There is no `SendInput`, no mouse
//! click, no `SetForegroundWindow` and no mouse capture: the press is merged
//! into the title's own GameInput readings for one short hold. It cannot take
//! focus away from another window or disturb work outside the game.

use std::sync::OnceLock;
use std::time::{Duration, Instant};

use crate::modules::gameinput;

/// First press, measured from when GameInput is first created (early in the
/// title's start), so logos and the first loading screen get a moment.
const FIRST_PRESS: Duration = Duration::from_secs(4);
/// A press is held just long enough for a GameInput reading to see it down.
const HOLD: Duration = Duration::from_millis(140);
/// Space between presses, matching ReVIctory's benchmark `wait_world` step.
const INTERVAL: Duration = Duration::from_millis(1_600);
/// Give up rather than press A through hours of gameplay on a broken start.
const TIMEOUT: Duration = Duration::from_secs(180);

/// Parse the switch, keeping malformed and unset values off.
fn parse(raw: Option<&str>) -> bool {
    raw.map(str::trim)
        .is_some_and(|v| matches!(v.to_ascii_lowercase().as_str(), "1" | "on" | "true" | "yes"))
}

/// Read once, before the title has resolved its imports.
fn enabled() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| {
        let on = parse(std::env::var("LARP_AUTO_CONFIRM").ok().as_deref());
        if on {
            tracing::info!(
                "auto-confirm: LARP_AUTO_CONFIRM=1; A will be pressed at startup until the world loads (no host input or focus change)"
            );
        }
        on
    })
}

/// Start the helper, if enabled. Called once when the GameInput hub is made.
pub(crate) fn maybe_start() {
    if !enabled() {
        return;
    }
    let spawned = std::thread::Builder::new()
        .name("larp-auto-confirm".into())
        .spawn(run);
    if let Err(e) = spawned {
        tracing::warn!(error = %e, "auto-confirm: helper thread could not start");
    }
}

/// Press A every [`INTERVAL`] until a world-sized frame is drawn or
/// [`TIMEOUT`] passes. The state is always released before returning.
fn run() {
    let started = Instant::now();
    gameinput::auto_confirm_active(true);
    std::thread::sleep(FIRST_PRESS);
    loop {
        if larp_gpu::capture::world_reached() {
            tracing::info!(
                elapsed_s = format_args!("{:.1}", started.elapsed().as_secs_f64()),
                "auto-confirm: the world is drawing, helper stopped"
            );
            break;
        }
        if started.elapsed() >= TIMEOUT {
            tracing::warn!(
                elapsed_s = format_args!("{:.1}", started.elapsed().as_secs_f64()),
                "auto-confirm: timed out before the world loaded, helper stopped"
            );
            break;
        }
        gameinput::auto_confirm_a(true);
        std::thread::sleep(HOLD);
        gameinput::auto_confirm_a(false);
        std::thread::sleep(INTERVAL - HOLD);
    }
    gameinput::auto_confirm_a(false);
    // One clean device removal when the helper ends, not one per press.
    gameinput::auto_confirm_active(false);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn switch_is_off_unset_or_malformed_and_on_for_the_known_words() {
        assert!(!parse(None));
        assert!(!parse(Some("")));
        assert!(!parse(Some("0")));
        assert!(!parse(Some("off")));
        assert!(!parse(Some("yes please")));
        for on in ["1", "on", "ON", "true", "TRUE", " yes "] {
            assert!(parse(Some(on)), "{on} should enable it");
        }
    }

    #[test]
    fn hold_fits_in_the_press_interval() {
        assert!(HOLD < INTERVAL);
    }
}
