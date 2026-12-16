//! Energy saver (battery saver) stands in for the Linux power-saver profile: the background
//! calendar sync and attachment prefetch wait while it is on. Windows reports it in the power
//! status; a change is read at the next start.

use windows_sys::Win32::System::Power::{GetSystemPowerStatus, SYSTEM_POWER_STATUS};

pub async fn watch_power_saver(changed: impl Fn(bool) + Send) {
    // SAFETY: a zeroed struct is valid to fill.
    let mut status: SYSTEM_POWER_STATUS = unsafe { std::mem::zeroed() };
    // SAFETY: fills the struct, no other effect.
    let saver = unsafe { GetSystemPowerStatus(&mut status) } != 0 && status.SystemStatusFlag == 1;
    changed(saver);
}
