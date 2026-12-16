//! The single instance on Windows. The profile's lock is a file in its data folder
//! (`launcher.lock`, `LockFileEx` through `File::try_lock`): Windows cannot lock a folder, and
//! the system drops the lock when the process ends, also when it was killed. A second start
//! hands its launch to the owner through a local named pipe (`ipc::pipe_name`), as a Unix start
//! does through the launcher socket: the same payload, read on a thread of the owner.

use std::fs::{self, File};
use std::io::{self, ErrorKind, Write};
use std::path::Path;
use std::time::{Duration, Instant};

use windows_sys::Win32::Foundation::{
    CloseHandle, ERROR_NO_DATA, ERROR_PIPE_CONNECTED, GetLastError, HANDLE, INVALID_HANDLE_VALUE,
};
use windows_sys::Win32::Storage::FileSystem::{PIPE_ACCESS_INBOUND, ReadFile};
use windows_sys::Win32::System::Pipes::{
    ConnectNamedPipe, CreateNamedPipeW, DisconnectNamedPipe, PIPE_READMODE_MESSAGE,
    PIPE_REJECT_REMOTE_CLIENTS, PIPE_TYPE_MESSAGE, PIPE_WAIT,
};

use super::{SOCKET, ffi, payload};
use hyperbox_desktop::launch::Launch;

/// The lock file's name in the profile's data folder.
const LOCK: &str = "launcher.lock";
/// The longest launch the owner reads: a payload is at most about 33 KiB (`payload`).
const MAX_PAYLOAD: usize = 64 * 1024;

pub struct Instance {
    // Keep the lock until the process ends, with the mail service and its SQLite connections.
    _lock: File,
    pipe: Pipe,
}

/// The pipe instance that waits for the next launch.
struct Pipe(HANDLE);

// SAFETY: a pipe handle can be used from any thread; only the launcher thread reads it.
unsafe impl Send for Pipe {}
unsafe impl Sync for Pipe {}

impl Instance {
    /// Returns None once the owner has the launch. `launch`: what this start asks for
    /// (`--compose`, a `mailto:` link).
    pub fn acquire(data: &Path, launch: &Launch) -> io::Result<Option<Self>> {
        fs::create_dir_all(data)?;
        let lock = File::options()
            .read(true)
            .write(true)
            .create(true)
            .truncate(false)
            .open(data.join(LOCK))?;
        let name = hyperbox_core::ipc::pipe_name(data, SOCKET);
        let deadline = Instant::now() + Duration::from_secs(3);
        loop {
            match lock.try_lock() {
                Ok(()) => {
                    let pipe = Pipe::create(&name)?;
                    return Ok(Some(Self { _lock: lock, pipe }));
                }
                Err(fs::TryLockError::Error(e)) => return Err(e),
                Err(fs::TryLockError::WouldBlock) => {}
            }
            match send(&name, &payload(launch)) {
                Ok(()) => return Ok(None),
                // The owner is making its pipe, exiting, or reading an earlier launch. Retry
                // the lock as well as the send, so a start can take over after a cut one.
                Err(e)
                    if matches!(e.kind(), ErrorKind::NotFound | ErrorKind::ResourceBusy)
                        && Instant::now() < deadline =>
                {
                    std::thread::sleep(Duration::from_millis(10));
                }
                Err(e) => return Err(e),
            }
        }
    }

    /// Shows the launches that come on the pipe, on this engine's main window. The pipe exists
    /// from `acquire` on, so a launch that came while the window loaded waits in it.
    pub fn watch(&self, engine: std::pin::Pin<&mut cxx_qt_lib::QQmlApplicationEngine>) {
        ffi::hyperbox_app_watch_launcher(engine, -1);
        let pipe = self.pipe.0 as usize;
        std::thread::Builder::new()
            .name("launcher".into())
            .spawn(move || serve(pipe as HANDLE))
            .ok();
    }

    /// The pipe goes with the process; a launch that comes after the windows closed waits until
    /// the process ends, then starts a new owner.
    pub fn stop_accepting(&self) {}
}

impl Pipe {
    /// The one instance of the pipe: message mode, local clients only. Its default access list
    /// lets only this user (and the system) write to it.
    fn create(name: &str) -> io::Result<Self> {
        let wide: Vec<u16> = name.encode_utf16().chain([0]).collect();
        // SAFETY: a NUL-terminated name; no security attributes.
        let handle = unsafe {
            CreateNamedPipeW(
                wide.as_ptr(),
                PIPE_ACCESS_INBOUND,
                PIPE_TYPE_MESSAGE | PIPE_READMODE_MESSAGE | PIPE_WAIT | PIPE_REJECT_REMOTE_CLIENTS,
                1,
                0,
                MAX_PAYLOAD as u32,
                0,
                std::ptr::null(),
            )
        };
        if handle == INVALID_HANDLE_VALUE {
            return Err(io::Error::last_os_error());
        }
        Ok(Self(handle))
    }
}

impl Drop for Pipe {
    fn drop(&mut self) {
        // SAFETY: the handle is this instance's own, closed once.
        unsafe { CloseHandle(self.0) };
    }
}

/// A second start's side: one message with the launch. A plain start has an empty payload, and
/// a pipe carries no empty message: it sends `open`, which the owner reads as a plain launch.
fn send(name: &str, payload: &[u8]) -> io::Result<()> {
    let mut pipe = File::options().write(true).open(name)?;
    pipe.write_all(if payload.is_empty() {
        b"open\n"
    } else {
        payload
    })
}

/// Reads one launch after another until the process ends.
fn serve(pipe: HANDLE) {
    let mut buffer = vec![0u8; MAX_PAYLOAD];
    loop {
        // SAFETY: waits for a client on the pipe this instance made. A client that connected
        // before the call is reported as ERROR_PIPE_CONNECTED, and one that connected, wrote its
        // launch and closed before it as ERROR_NO_DATA: the read takes what is there, and the
        // pipe serves the next launch either way.
        let connected = unsafe { ConnectNamedPipe(pipe, std::ptr::null_mut()) } != 0
            || matches!(
                unsafe { GetLastError() },
                ERROR_PIPE_CONNECTED | ERROR_NO_DATA
            );
        if !connected {
            log::warn!("the launcher pipe stopped: {}", io::Error::last_os_error());
            return;
        }
        let mut read = 0u32;
        // SAFETY: reads at most the buffer's length into it.
        let ok = unsafe {
            ReadFile(
                pipe,
                buffer.as_mut_ptr(),
                buffer.len() as u32,
                &mut read,
                std::ptr::null_mut(),
            )
        } != 0;
        // SAFETY: ends this client's connection, so the next can connect.
        unsafe { DisconnectNamedPipe(pipe) };
        if ok {
            dispatch(&buffer[..read as usize]);
        }
    }
}

/// Shows the window for one launch: `compose\n` starts a new message, `mailto\n` and a JSON
/// line one from a link (the payload of `instance::payload`; Windows has no activation token),
/// anything else (`open\n`) only shows it.
fn dispatch(payload: &[u8]) {
    let text = String::from_utf8_lossy(payload);
    let (compose, mailto) = if text.starts_with("compose\n") {
        (true, String::new())
    } else if let Some(rest) = text.strip_prefix("mailto\n") {
        let Some((json, _)) = rest.split_once('\n') else {
            return;
        };
        (false, json.to_owned())
    } else {
        (false, String::new())
    };
    ffi::hyperbox_app_launch(
        &cxx_qt_lib::QString::default(),
        compose,
        &cxx_qt_lib::QString::from(&mailto),
    );
}
