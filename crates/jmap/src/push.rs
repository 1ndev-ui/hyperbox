//! Push: the session's EventSource (RFC 8620 §7.3), one stream for the whole account.
//!
//! The stream asks for Email and Mailbox changes, never closes after a change
//! (`closeafter=no`), and asks for a ping every [`PING`] seconds. Its opening and each `state`
//! event call `changed` once with the Inbox's id: the engine then syncs the account (the
//! opening catches up what changed while no stream was open), and `Email/changes` brings what
//! changed in every mailbox. No ping or event for [`SILENT`]
//! seconds is a dead stream: it ends `Offline`, and the engine opens a new one.
//!
//! The stream's text is untrusted: a line longer than [`MAX_LINE`] ends it as `Server`, and
//! only the event name is read, never its data (the next sync reads the state).

use std::time::Duration;

use hyperbox_core::contract::{Error, Result};
use hyperbox_net::Lane;

use crate::api::Api;
use crate::body::fill;

/// Seconds between the server's pings.
const PING: u64 = 30;
/// No byte for this long: the stream is dead.
const SILENT: Duration = Duration::from_secs(PING * 3);
/// The longest line read; an event's data is short.
const MAX_LINE: usize = 64 << 10;

pub(crate) async fn watch(
    api: &Api,
    inbox: &str,
    changed: &(dyn Fn(&str) + Send + Sync),
) -> Result<()> {
    let session = api.session_in(Lane::Sync).await?;
    let ping = PING.to_string();
    let url = fill(
        &session.event_source,
        &[
            ("types", "Email,Mailbox"),
            ("closeafter", "no"),
            ("ping", &ping),
        ],
    )?;
    let mut answer = api.open_stream(&url).await?;
    // A change made while no stream was open said nothing: one sync catches it up.
    changed(inbox);
    let mut lines = Lines::default();
    loop {
        let chunk = match tokio::time::timeout(SILENT, answer.chunk()).await {
            Err(_) => return Err(Error::Offline("the JMAP push stream went silent".into())),
            Ok(Err(_)) => return Err(Error::Offline("the JMAP push stream was cut".into())),
            Ok(Ok(None)) => {
                return Err(Error::Offline(
                    "the JMAP server closed the push stream".into(),
                ));
            }
            Ok(Ok(Some(chunk))) => chunk,
        };
        for event in lines.push(&chunk)? {
            if event == "state" {
                changed(inbox);
            }
        }
    }
}

/// Splits the stream into lines and gives the name of each event that ends (a blank line).
/// An event without `event:` is a `message` (the SSE default).
#[derive(Default)]
struct Lines {
    line: Vec<u8>,
    name: Option<String>,
    fields: bool,
}

impl Lines {
    fn push(&mut self, bytes: &[u8]) -> Result<Vec<String>> {
        let mut ended = Vec::new();
        for &byte in bytes {
            if byte != b'\n' {
                if self.line.len() >= MAX_LINE {
                    return Err(Error::Server {
                        message: "the JMAP push stream sent a line too long".into(),
                        retry_after: None,
                    });
                }
                self.line.push(byte);
                continue;
            }
            let line = std::mem::take(&mut self.line);
            let line = line.strip_suffix(b"\r").unwrap_or(&line);
            if line.is_empty() {
                if self.fields {
                    ended.push(self.name.take().unwrap_or_else(|| "message".into()));
                }
                self.fields = false;
                continue;
            }
            if line.starts_with(b":") {
                continue; // A comment.
            }
            self.fields = true;
            if let Some(name) = line.strip_prefix(b"event:") {
                let name = String::from_utf8_lossy(name).trim().to_owned();
                self.name = Some(name);
            }
        }
        Ok(ended)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn events_end_at_a_blank_line_in_any_chunking() {
        let stream = b": hello\r\n\r\nevent: state\r\ndata: {\"changed\":{}}\r\n\r\nevent: ping\ndata: {\"interval\":30}\n\ndata: x\n\n";
        for size in 1..stream.len() {
            let mut lines = Lines::default();
            let mut names = Vec::new();
            for chunk in stream.chunks(size) {
                names.extend(lines.push(chunk).unwrap());
            }
            assert_eq!(names, ["state", "ping", "message"], "chunks of {size}");
        }
    }

    #[test]
    fn a_line_without_end_is_refused_before_it_fills_the_memory() {
        let mut lines = Lines::default();
        let long = vec![b'a'; MAX_LINE + 1];
        assert!(matches!(lines.push(&long), Err(Error::Server { .. })));
    }
}
