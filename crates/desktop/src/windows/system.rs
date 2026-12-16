//! What Windows allows Hyperbox, for Settings: not read yet. Every check is `None`, so Settings
//! shows none of them.

use crate::system::{Page, State};

pub fn read() -> State {
    State::default()
}

pub fn ask_notifications() {}

pub fn make_mail_handler() -> Result<(), String> {
    Err("Hyperbox cannot open mailto: links on Windows yet".into())
}

pub fn has_settings_page(_page: Page) -> bool {
    false
}

pub fn open_settings(_page: Page) {}
