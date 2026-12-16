//! Windows: no notifier yet. Toast notifications need the app's AppUserModelID on its Start menu
//! shortcut, which the installer makes; until then [`connect`] fails, and the app runs on with
//! no notifications, as on a desktop with no notification service.

use super::{
    BackgroundPermission, Capabilities, Error, Notice, NoticeEvent, NoticeId, Notifier, Result,
};

/// The notifier for this desktop. It has no value: [`connect`] never makes one.
pub enum System {}

pub async fn connect() -> Result<System> {
    Err(Error(
        "Hyperbox shows no notifications on Windows yet".into(),
    ))
}

pub fn allowed() -> bool {
    false
}

impl Notifier for System {
    fn kind(&self) -> &'static str {
        match *self {}
    }

    async fn capabilities(&mut self) -> Result<Capabilities> {
        match *self {}
    }

    async fn show(&mut self, _: Option<&NoticeId>, _: &Notice<'_>) -> Result<NoticeId> {
        match *self {}
    }

    async fn close(&mut self, _: &NoticeId) -> Result<()> {
        match *self {}
    }

    async fn close_all(&mut self) {
        match *self {}
    }

    async fn next_event(&mut self) -> Option<NoticeEvent> {
        match *self {}
    }
}

/// A Windows app may run on with no window. A start at login is not offered yet.
pub async fn request_background(_autostart: bool) -> Result<BackgroundPermission> {
    read_background(false).await
}

pub async fn read_background(_stored: bool) -> Result<BackgroundPermission> {
    Ok(BackgroundPermission {
        background: true,
        autostart: false,
    })
}
