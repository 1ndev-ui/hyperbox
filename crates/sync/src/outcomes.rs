//! How each Outbox Message of this run left the Outbox. A view of a send reads it with the rows
//! ([`Engine::outbox_snapshot`](crate::Engine::outbox_snapshot)), so a Message that is no longer
//! in the Outbox is known as sent or taken back, also when its event was late or lost.
//!
//! It is kept in memory beside the rows (`Queue::outcomes`), and each change is made in the
//! store call that changes the row: no reader sees a row gone without its outcome.

use std::collections::{HashMap, VecDeque};

use hyperbox_core::contract::model::{AccountId, MessageId, ThreadId, Timestamp};

use crate::OutboxId;
use crate::clock::Clock;

// The newest outcomes are kept, from the last day: a view of a send waits that long at most
// for the server's copy.
const MOST: usize = 64;
const KEEP_MS: i64 = 24 * 60 * 60 * 1000;

/// How an Outbox Message of this run left the Outbox.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OutboxOutcome {
    pub id: OutboxId,
    pub account: AccountId,
    /// Its Message-ID header, without angle brackets.
    pub message_id: String,
    /// The Message-ID it answers (its In-Reply-To header), without angle brackets.
    pub replied_message_id: Option<String>,
    pub how: OutboxEnd,
    /// Where the sync stored the server's copy of a sent Message, once it is known.
    pub copy: Option<SyncedCopy>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum OutboxEnd {
    /// It left Hyperbox at `at_ms` (Unix milliseconds) with the Date header `date` (Unix
    /// seconds).
    Sent { at_ms: i64, date: Timestamp },
    /// It left the Outbox unsent at `at_ms`: taken back, replaced by a newer answer to an
    /// invitation, or its Account was removed.
    Undone { at_ms: i64 },
}

/// The server's copy of a sent Message, as the sync stored it.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct SyncedCopy {
    pub message: MessageId,
    pub thread: ThreadId,
    /// Its body is not downloaded yet.
    pub body_missing: bool,
}

/// An Outbox row that leaves now.
pub(crate) struct Ending {
    pub id: OutboxId,
    pub account: AccountId,
    pub message_id: String,
    pub replied_message_id: Option<String>,
}

/// The outcomes, and the Date header of each Outbox row's last claim in this run.
pub(crate) struct Outcomes {
    /// The engine's clock: a test that moves wall time ages the outcomes too.
    clock: Clock,
    ended: VecDeque<OutboxOutcome>,
    /// The Date header (Unix seconds) that the last claim of each row built its Message with.
    /// It goes with the row.
    claims: HashMap<OutboxId, Timestamp>,
}

impl Outcomes {
    pub(crate) fn new(clock: Clock) -> Self {
        Self {
            clock,
            ended: VecDeque::new(),
            claims: HashMap::new(),
        }
    }

    /// The row `id` is claimed: its Message is built with the Date header `date`.
    pub(crate) fn claimed(&mut self, id: OutboxId, date: Timestamp) {
        self.claims.insert(id, date);
    }

    pub(crate) fn claim_date(&self, id: OutboxId) -> Option<Timestamp> {
        self.claims.get(&id).copied()
    }

    /// The Message of `row` left Hyperbox with the Date header `date`. Recorded before its row
    /// goes, so it holds also when the store fails to drop the row.
    pub(crate) fn sent(&mut self, row: Ending, date: Timestamp) {
        let at_ms = self.clock.now_ms();
        self.push(row, OutboxEnd::Sent { at_ms, date });
    }

    /// The row is gone and its Message was not sent.
    pub(crate) fn undone(&mut self, row: Ending) {
        self.claims.remove(&row.id);
        let at_ms = self.clock.now_ms();
        self.push(row, OutboxEnd::Undone { at_ms });
    }

    /// The row of a sent Message is gone.
    pub(crate) fn left(&mut self, id: OutboxId) {
        self.claims.remove(&id);
    }

    /// The outcomes of the last day, oldest first.
    pub(crate) fn list(&self) -> Vec<OutboxOutcome> {
        self.kept().cloned().collect()
    }

    /// The outcome of the Outbox row `id`, as [`Outcomes::list`] has it.
    pub(crate) fn get(&self, id: OutboxId) -> Option<OutboxOutcome> {
        self.kept().find(|o| o.id == id).cloned()
    }

    fn kept(&self) -> impl Iterator<Item = &OutboxOutcome> {
        let oldest = self.clock.now_ms().saturating_sub(KEEP_MS);
        self.ended.iter().filter(move |o| at_ms(o) >= oldest)
    }

    fn push(&mut self, row: Ending, how: OutboxEnd) {
        // A Message that left stays sent: a row the store failed to drop after the send can
        // still be removed later (with its Account), and that does not make it undone.
        if self.ended.iter().any(|o| o.id == row.id) {
            return;
        }
        let oldest = self.clock.now_ms().saturating_sub(KEEP_MS);
        while self.ended.front().is_some_and(|o| at_ms(o) < oldest) {
            self.ended.pop_front();
        }
        self.ended.push_back(OutboxOutcome {
            id: row.id,
            account: row.account,
            message_id: row.message_id,
            replied_message_id: row.replied_message_id,
            how,
            copy: None,
        });
        if self.ended.len() > MOST {
            self.ended.pop_front();
        }
    }
}

fn at_ms(outcome: &OutboxOutcome) -> i64 {
    match outcome.how {
        OutboxEnd::Sent { at_ms, .. } | OutboxEnd::Undone { at_ms } => at_ms,
    }
}
