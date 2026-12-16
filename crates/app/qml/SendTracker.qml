import QtQuick

// The sends of this run, one record each (docs/adr/0028). ComposeFlow makes a record at Send,
// Send later too, and hands it the engine's answers. Each record's phase comes from the engine's
// facts only: the Outbox rows, how each Message left the Outbox (outboxDoneJson), the Accounts'
// states and the wall clock, which is the engine's clock too. A signal that comes late, early or
// never changes nothing: the next read gives the same phase. The tracker never calls the engine:
// it asks the flow (`undoWanted`, `holdWanted`), which acts only for a person's action.
// `records` is never changed in place: each change sets a new array and counts `revision`, so
// every binding that reads it hears of the change. The outputs that heavy bindings read are set
// only when their value changes. An Item, not a QtObject: Qt 6.12.0's garbage collector can drop
// the declared properties of a non-visual object (QTBUG-152364).
Item {
    id: tracker

    // The Outbox rows that are not scheduled (Composer.outboxJson), how this run's Messages left
    // the Outbox (Composer.outboxDoneJson), the Accounts' states (MailService.accountStatesJson)
    // and the Accounts (MailService.accountsJson).
    property var rows: []
    property var done: []
    property var accountStates: []
    property var accounts: []
    // The messages of the thread on screen (view::MessageView).
    property var messages: []
    // The Outbox Message whose pill the pointer or the focus holds, -1 for none.
    property real hoverOutbox: -1
    // The quit question shows: every countdown waits for the person's answer.
    property bool quitHold: false

    // One record per send:
    //   key, mode (now | later), origin (reply | sheet | window), slot (the flow or a window),
    //   kind, account, thread, replyTo, draftId, state (the composition as sent),
    //   options { archive, at }, undoMs (0: Undo send is off), outbox (-1 until the ack),
    //   newerThan (the newest Outbox row at Send), deadline and heldMs (the row's sendAtMs and
    //   heldMs, -1 for none), held (the hold this run asked the engine for),
    //   undoing ("" | toast | z | card | outbox | delete), undoneDraft, refusedText, seenRow,
    //   rowState, sendingSince, attempts, launchedAt, messageId, reply (the row's), sentDate,
    //   deliveredAt, archived, detached (the composer let the composition go), phase (ep),
    //   shown (what the flow shows of it).
    property var records: []
    property int revision: 0
    // Undo requests of Outbox Messages that no record has (an earlier run's), by Outbox id.
    property var asked: ({})

    // The mirror drafts that the sends cover, as their sorted ids ("3,17").
    property string coveredIds: ""
    // By thread: the send status its list row shows, { status: countdown | sending | queued |
    // notSent, seconds } (seconds only for a countdown that runs).
    property var rowStatus: ({})
    // By thread: the person's own messages on their way, as the reader's stack items.
    property var outgoing: ({})

    // The newest send whose countdown this run holds, -1 for none.
    readonly property real heldOutbox: {
        for (let i = records.length - 1; i >= 0; --i)
            if (records[i].held && records[i].phase === "pending") return records[i].outbox
        return -1
    }
    // What Z takes back when no toast offers an undo: the newest send that counts down or is on
    // its way to the Outbox, or null.
    readonly property var undoable: {
        for (let i = records.length - 1; i >= 0; --i) {
            const r = records[i]
            if (r.mode === "now" && !r.undoing && target(r) === "pending") return r
        }
        return null
    }
    // Sends on their way to the Outbox that its rows do not show yet: the quit question counts
    // them. A row that is not linked yet may be one of them.
    readonly property int unackedWaiting: {
        const live = records.filter(r => r.mode === "now")
        const acked = live.filter(r => r.outbox >= 0 && r.phase === "submitting").length
        const unacked = live.filter(r => r.outbox < 0)
        return acked + Math.max(0, unacked.length - unlinkedRows(unacked).length)
    }
    // Outbox rows that the sidebar leaves out: a send that counts down or leaves shows itself.
    // A row that is not linked yet is one of the sends on their way, up to their number.
    readonly property int quietCount: {
        const quiet = rows.filter(row => {
            const r = records.find(x => x.outbox === row.id)
            return !!r && ["pending", "sending"].includes(target(r))
        }).length
        const unacked = records.filter(r => r.mode === "now" && r.outbox < 0)
        return quiet + Math.min(unacked.length, unlinkedRows(unacked).length)
    }
    // Offline, each try of the backoff shows Sending for a moment: a Sending shorter than this is
    // such a probe, not a send on its way, and it is no new try.
    readonly property int offlineProbe: 400

    // The flow takes the send back (Composer.undo), or holds or resumes its undo window
    // (Composer.setUndoHeld).
    signal undoWanted(real outbox)
    signal holdWanted(real outbox, bool held)
    // A record went: it left, was taken back elsewhere or was refused. `record` is its last state.
    signal released(var record)

    // With no send, the facts change nothing: each sync phase of an Account costs no work.
    onRowsChanged: if (records.length) schedule()
    onDoneChanged: if (records.length) schedule()
    onAccountStatesChanged: if (records.length) schedule()
    onAccountsChanged: if (records.length) schedule()
    onMessagesChanged: if (records.length) schedule()
    onHoverOutboxChanged: if (records.length) schedule()

    // Undo analytics' Via names (docs/adr/0026). A Delete draft is no undo: it counts nothing.
    function viaFor(how) {
        return { toast: "toast", z: "shortcut", card: "message_card", outbox: "button" }[how] ?? ""
    }
    function isReply(kind) { return kind === "reply" || kind === "replyAll" || kind === "replyList" }

    // The engine phase of `r`, from its Outbox row, its outcome, its Account's state (null when
    // the Account is gone) and the time `at`. The first rule that holds wins.
    function ep(r, row, outcome, account, at) {
        if (r.refusedText) return "refused"
        if (outcome?.how === "undone" || r.undoneDraft !== null || account === null) return "undone"
        if (outcome?.how === "sent" || r.deliveredAt > 0) return "sent"
        if (r.mode === "later") return r.outbox < 0 ? "submitting" : "scheduled"
        if (r.outbox < 0) return "submitting"
        // A row seen once and gone with no outcome left in this run: its outcome was pruned.
        if (!row) return r.seenRow && !r.undoing ? "sent" : "submitting"
        if (row.state === "failed") return "failed"
        const offline = account.state === "offline"
        if (row.state === "sending") return offline && at - r.sendingSince < offlineProbe ? "queued" : "sending"
        if (r.undoMs > 0 && row.undoWindow && (heldOf(row) >= 0 || at < row.sendAtMs)) return "pending"
        // Past its window. The Account's loop sends nothing while it waits for a sign-in or for a
        // blocked submission, and says nothing of the row.
        if (account.state === "signIn") return "auth"
        if (account.blocked?.submit) return "blocked"
        if (offline) return "queued"
        if (r.attempts >= 1) return "retrying"
        // The loop sends due mail between the pages of a sync: a healthy send can wait a moment.
        return r.undoMs > 0 ? "overdue" : "waiting"
    }
    // What shows for a record's phase.
    function target(r) {
        switch (r.phase) {
        case "submitting": case "pending": case "overdue": return "pending"
        case "waiting": case "sending": case "retrying": return "sending"
        case "queued": return "queued"
        case "auth": case "blocked": case "failed": return "failed"
        case "sent": return "delivered"
        case "undone": return r.undoing ? "unfolding" : "removed"
        case "scheduled": return "scheduled"
        default: return "gone"
        }
    }
    function heldOf(row) { return row.heldMs === null || row.heldMs === undefined ? -1 : row.heldMs }
    // How long `r`'s undo window has left now, in ms: its held rest, else until its deadline. The
    // engine's clock is the wall clock too.
    function leftMs(r) {
        if (r.undoMs <= 0) return 0
        return r.heldMs >= 0 ? r.heldMs : Math.max(0, r.deadline - Date.now())
    }
    function secondsLeft(r) { return Math.ceil(leftMs(r) / 1000) }

    function recordFor(key) { return records.find(r => r.key === key) ?? null }
    function recordOf(outbox) { return outbox >= 0 ? records.find(r => r.outbox === outbox) ?? null : null }
    function tracks(outbox) { return recordOf(outbox) !== null }
    // The composition with `key` is on its way and its composer still holds it: a second Send of
    // it, an edit's save or a close waits.
    function submitting(key) { return records.some(r => r.key === key && !r.detached) }
    // The send whose pill `slot` shows: its newest countdown.
    function pillFor(slot) {
        for (let i = records.length - 1; i >= 0; --i) {
            const r = records[i]
            if (r.slot === slot && r.mode === "now" && r.phase === "pending" && !r.undoing) return r
        }
        return null
    }
    function outgoingFor(thread) { return outgoing[thread] ?? [] }
    // The Outbox rows that no record has and that came after the oldest of `unacked` began: one
    // of them may be the row of a send whose ack has not come.
    function unlinkedRows(unacked) {
        if (!unacked.length) return []
        const after = Math.min(...unacked.map(r => r.newerThan))
        return rows.filter(row => row.id > after && !records.some(r => r.outbox === row.id))
    }

    // `state` leaves its composer for the Outbox: in `undoMs` ms (0: at once), or at `options.at`
    // (Send later).
    function begin(state, options, origin, slot, undoMs) {
        const r = {
            key: state.key, mode: options.at ? "later" : "now", origin, slot,
            kind: state.kind, account: state.account, thread: state.thread ?? -1,
            replyTo: isReply(state.kind) ? state.message : -1, draftId: state.draftId ?? "", state,
            options: { archive: !!options.archive, at: options.at ?? null },
            undoMs: options.at ? 0 : undoMs, outbox: -1,
            newerThan: rows.reduce((n, row) => Math.max(n, row.id), -1),
            deadline: -1, heldMs: -1, held: false,
            undoing: "", undoneDraft: null, refusedText: "",
            seenRow: false, rowState: "", sendingSince: 0, attempts: 0, launchedAt: 0,
            messageId: "", reply: -1, sentDate: 0, deliveredAt: 0, archived: false,
            detached: false, phase: "submitting", shown: "submitting"
        }
        // send-lane rows begin
        // The server's copy, once the sync named it: copyId, copyThread, copyLoading (its body is
        // not in yet).
        Object.assign(r, { copyId: -1, copyThread: -1, copyLoading: false })
        // send-lane rows end
        setRecords(records.concat([r]))
        return r
    }
    // The ack: the send is Outbox Message `outbox`, which leaves at `sendAtMs`. An Undo asked
    // before the ack goes now. Null for a key this run did not send, or a second ack.
    function acked(key, outbox, sendAtMs) {
        const r = recordFor(key)
        if (!r || r.outbox >= 0) return null
        change(r, { outbox, deadline: sendAtMs })
        if (r.undoing) undoWanted(outbox)
        return recordFor(key)
    }
    // The send never reached the Outbox: its record goes. Null for an unknown key.
    function refused(key, text) {
        const r = recordFor(key)
        if (!r) return null
        const last = Object.assign({}, r, { refusedText: text, phase: "refused" })
        retire(last)
        return last
    }
    // Takes Outbox Message `outbox` back for `via`. False when it is on its way back already.
    function undo(outbox, via) {
        const r = recordOf(outbox)
        if (r) {
            if (r.undoing) return false
            change(r, { undoing: via })
        } else {
            if (asked[outbox] !== undefined) return false
            asked = Object.assign({}, asked, { [outbox]: via })
        }
        undoWanted(outbox)
        return true
    }
    // Takes back the send with `key` that has no Outbox id yet: at its ack.
    function undoSubmitting(key, via) {
        const r = recordFor(key)
        if (!r || r.undoing || r.outbox >= 0) return false
        change(r, { undoing: via })
        return true
    }
    // Outbox Message `outbox` is a draft again (`draft`: its JSON): { record, via }.
    function undone(outbox, draft) {
        const r = recordOf(outbox)
        if (!r) {
            const via = asked[outbox] ?? ""
            forget(outbox)
            return { record: null, via }
        }
        change(r, { undoneDraft: draft })
        return { record: recordFor(r.key), via: r.undoing }
    }
    // Taking back, retrying or rescheduling `outbox` failed: an undo that was on its way is over.
    // The record as it was, or null.
    function undoFailed(outbox) {
        forget(outbox)
        const r = recordOf(outbox)
        if (r?.undoing) change(r, { undoing: "" })
        return r
    }
    // `outbox` left Hyperbox. False for an Outbox Message no record has.
    function delivered(outbox) {
        const r = recordOf(outbox)
        if (!r) return false
        change(r, { deliveredAt: Date.now() })
        return true
    }
    function detach(key) { change(recordFor(key), { detached: true }) }
    function markShown(key, shown) { change(recordFor(key), { shown }) }
    function markArchived(key) { change(recordFor(key), { archived: true }) }
    // The send's pill, its Undo and its failures show in `slot` from now on.
    function moveSlot(key, slot) {
        change(recordFor(key), { slot })
        return recordFor(key)
    }
    // The composition is back in its composer, or the flow is done with the send.
    function release(key) {
        const r = recordFor(key)
        if (r) setRecords(records.filter(x => x !== r))
    }
    // The quit question holds every countdown, also one that starts while it shows.
    function holdForQuit() {
        quitHold = true
        sync()
    }
    // The quit question closed: the countdowns it held go on. The releases go out now, before
    // the quit's own wait for the engine. Returns the sends that count down again.
    function releaseQuitHolds() {
        if (!quitHold) return []
        quitHold = false
        const held = records.filter(r => r.held && r.phase === "pending" && r.outbox !== hoverOutbox)
        sync()
        return held.map(r => recordFor(r.key)).filter(r => r !== null)
    }
    function heldOutboxes() { return records.filter(r => r.held && r.phase === "pending").map(r => r.outbox) }

    function setRecords(list) {
        records = list
        revision++
        schedule()
    }
    function change(r, fields) {
        const current = r ? recordFor(r.key) : null
        if (!current) return
        const next = Object.assign({}, current, fields)
        if (Object.keys(fields).every(k => next[k] === current[k])) return
        setRecords(records.map(x => x === current ? next : x))
    }
    function retire(last) {
        setRecords(records.filter(r => r.key !== last.key))
        released(last)
    }
    function forget(outbox) {
        if (asked[outbox] === undefined) return
        const rest = Object.assign({}, asked)
        delete rest[outbox]
        asked = rest
    }
    function schedule() { Qt.callLater(tracker.sync) }

    function accountFor(id) {
        if (!accounts.some(a => a.id === id)) return null
        return accountStates.find(s => s.id === id) ?? {}
    }
    // `r` with what the rows, the outcomes and the Accounts say at `at`; `r` itself when nothing
    // changed.
    function observe(r, at) {
        const row = r.outbox >= 0 ? rows.find(x => x.id === r.outbox) ?? null : null
        const outcome = r.outbox >= 0 ? done.find(o => o.id === r.outbox) ?? null : null
        const account = accountFor(r.account)
        const u = {}
        if (row) {
            if (!r.seenRow) u.seenRow = true
            if (row.sendAtMs !== r.deadline) u.deadline = row.sendAtMs
            if (heldOf(row) !== r.heldMs) u.heldMs = heldOf(row)
            if (row.messageId !== r.messageId) u.messageId = row.messageId
            if (row.reply !== r.reply) u.reply = row.reply
            if (row.sentDate && row.sentDate !== r.sentDate) u.sentDate = row.sentDate
            if (row.state !== r.rowState) {
                u.rowState = row.state
                if (row.state === "sending") u.sendingSince = at
                // A try that ended back in the queue, unless it was an offline probe.
                else if (r.rowState === "sending" && row.state === "queued"
                         && !(account?.state === "offline" && at - r.sendingSince < offlineProbe))
                    u.attempts = r.attempts + 1
            }
        }
        if (outcome?.how === "sent" && outcome.date && outcome.date !== r.sentDate) u.sentDate = outcome.date
        // send-lane rows begin
        const copy = outcome?.copy ?? null
        if ((copy?.message ?? -1) !== r.copyId) u.copyId = copy?.message ?? -1
        if ((copy?.thread ?? -1) !== r.copyThread) u.copyThread = copy?.thread ?? -1
        if ((copy?.loading ?? false) !== r.copyLoading) u.copyLoading = copy?.loading ?? false
        // send-lane rows end
        const seen = Object.keys(u).length ? Object.assign({}, r, u) : r
        const phase = ep(seen, row, outcome, account, at)
        if (phase === seen.phase) return seen
        const next = Object.assign({}, seen, { phase })
        if (!next.launchedAt && ["sending", "queued", "failed", "delivered"].includes(target(next))) next.launchedAt = at
        return next
    }
    // A countdown waits while its pill is held, or while the quit question shows. The engine
    // hears of a change only while the send counts down: after its window a hold means nothing.
    function withHolds(r) {
        if (r.mode !== "now" || r.outbox < 0) return r
        if (r.phase !== "pending") return r.held ? Object.assign({}, r, { held: false }) : r
        const want = r.outbox === hoverOutbox || quitHold
        if (want === r.held) return r
        holdWanted(r.outbox, want)
        return Object.assign({}, r, { held: want })
    }
    // A send that left, or that left the Outbox while this run did not take it back, needs
    // nothing more of the flow.
    function over(r) { return r.phase === "sent" || (r.phase === "undone" && !r.undoing) }

    function sync() {
        const at = Date.now()
        if (records.length) {
            const seen = records.map(r => withHolds(observe(r, at)))
            if (seen.some((r, i) => r !== records[i])) {
                records = seen
                revision++
            }
            for (const r of records.filter(over)) retire(r)
        }
        publish()
        plan()
    }

    // The outputs, each set only when its value changed.
    function publish() {
        const live = records.filter(r => r.mode === "now")
        const covered = messages.filter(m => m.draft && !!m.draft_key && live.some(r => r.draftId === m.draft_key))
            .map(m => m.id).sort((a, b) => a - b).join(",")
        if (covered !== coveredIds) coveredIds = covered
        const status = rowsOf(live)
        if (JSON.stringify(status) !== JSON.stringify(rowStatus)) rowStatus = status
        const out = {}
        for (const r of live) {
            if (!isReply(r.kind) || r.reply < 0 || !r.launchedAt || r.phase === "undone") continue
            if (!out[r.thread]) out[r.thread] = []
            out[r.thread].push({ kind: "outgoing", key: "o" + r.outbox, messageId: -(r.outbox + 1) })
        }
        if (JSON.stringify(out) !== JSON.stringify(outgoing)) outgoing = out
    }
    // A reply's thread shows the strongest status of its sends: not sent, sending, queued, then
    // the countdown that ends first.
    function rowsOf(live) {
        const rank = { notSent: 4, sending: 3, queued: 2, countdown: 1 }
        const names = { pending: "countdown", sending: "sending", queued: "queued", failed: "notSent" }
        const out = {}
        for (const r of live) {
            const status = names[target(r)]
            if (!status || !isReply(r.kind) || r.thread < 0 || r.phase === "submitting") continue
            const item = status !== "countdown" ? { status }
                : { status, seconds: r.phase === "pending" ? secondsLeft(r) : null }
            const old = out[r.thread]
            const sooner = old?.status === "countdown" && status === "countdown" && (item.seconds ?? 0) < (old.seconds ?? 0)
            if (!old || rank[status] > rank[old.status] || sooner) out[r.thread] = item
        }
        return out
    }

    // The next time a phase changes with no event: a countdown's end, or the end of an offline
    // probe. A countdown that runs ticks on each of its seconds; the tick changes no record.
    function plan() {
        const at = Date.now()
        let edge = Infinity
        let pill = null
        for (const r of records) {
            if (r.mode !== "now" || r.outbox < 0) continue
            if (r.phase === "pending" && r.heldMs < 0) {
                edge = Math.min(edge, r.deadline)
                pill = r
            }
            if (r.rowState === "sending" && r.phase === "queued") edge = Math.min(edge, r.sendingSince + offlineProbe)
        }
        if (edge < Infinity) {
            edges.interval = Math.max(1, edge - at + 1)
            edges.restart()
        } else {
            edges.stop()
        }
        if (pill) {
            const left = Math.max(0, pill.deadline - at)
            ticks.interval = Math.max(16, left - (Math.ceil(left / 1000) - 1) * 1000)
            ticks.restart()
        } else {
            ticks.stop()
        }
    }
    Timer { id: edges; onTriggered: tracker.sync() }
    Timer {
        id: ticks
        onTriggered: {
            tracker.publish()
            tracker.plan()
        }
    }

    // send-lane rows begin
    // Your replies on their way in the list (ThreadListModel.setSending), from their launch: each
    // one's thread shows as the store will list it once the reply's copy is in. An entry stays
    // after its record went, until the list says that the store lists the thread so
    // (listConverged), a day at most: the copy keeps the preview and files that left, so the row
    // does not change when the sync brings it.
    property string listSending: "[]"
    // By Outbox id: { entry, at, known } (at: its launch, ms; known: the preview that left is in),
    // kept past their records.
    property var listKept: ({})
    // By Outbox id: the preview and files of what left, from the reader's parse of the bytes the
    // send built ({ snippet, files }); the parses asked for; the entries the list is done with.
    property var listParts: ({})
    property var listAsked: ({})
    property var listDone: ({})
    readonly property int listLife: 24 * 60 * 60 * 1000
    // A launched reply waits this long at most for the preview that left (asked for at the ack,
    // so it is in by then unless Undo send is off): its row moves once, with that preview.
    readonly property int listWait: 400
    // The reader is to parse what left (ThreadReader.previewOutbox).
    signal listPreviewWanted(real outbox)

    Connections {
        target: tracker
        function onRecordsChanged() { tracker.listSync() }
        function onDoneChanged() { tracker.listSync() }
    }
    Timer {
        id: listTimer
        onTriggered: tracker.listSync()
    }
    // A reply of this account that launched: the list moves its thread.
    function listed(r) {
        return (r.reply >= 0 || r.replyTo >= 0) && r.thread >= 0 && r.launchedAt > 0 && !listDone[r.outbox]
    }
    // The preview and files of what `r` left with, from the reader's parse of the bytes the send
    // built: the copy gets the same preview. Null until the parse is in.
    function partsOf(r) {
        const view = r.preview?.view ?? null
        return listParts[r.outbox] ?? (view ? { snippet: view.snippet ?? "", files: (view.attachments ?? []).length > 0 } : null)
    }
    // What the list shows of the launched reply `r`. Its date is its launch until it left, then the
    // Date it left with: a new try does not move its row.
    function listEntry(r) {
        const parts = partsOf(r)
        const outcome = done.find(o => o.id === r.outbox) ?? null
        return {
            thread: r.thread, account: r.account,
            date: r.phase === "sent" && r.sentDate > 0 ? r.sentDate : Math.floor(r.launchedAt / 1000),
            snippet: parts?.snippet ?? "",
            files: parts ? parts.files : (r.state.attachments ?? []).length > 0,
            messageId: r.messageId || (outcome?.messageId ?? ""),
            draftKey: r.draftId
        }
    }
    function listSync() {
        const at = Date.now()
        const kept = Object.assign({}, listKept)
        const asked = []
        for (const r of records) {
            if (r.outbox < 0 || r.mode !== "now" || !isReply(r.kind)) continue
            // Taken back, refused, or its account went: the thread's row is the store's again.
            if (r.phase === "undone" || r.phase === "refused") {
                delete kept[r.outbox]
                continue
            }
            if (!partsOf(r) && !listAsked[r.outbox]) asked.push(r.outbox)
            if (listed(r)) kept[r.outbox] = { entry: listEntry(r), at: r.launchedAt, known: !!partsOf(r) }
        }
        let next = Infinity
        const shown = []
        for (const id of Object.keys(kept)) {
            const outcome = done.find(o => o.id === Number(id))
            // The list is done with it, it is a day old, or the sync put its copy in another
            // thread: the thread's row is the store's again.
            if (listDone[id] || at - kept[id].at >= listLife || outcome?.how === "undone"
                    || (outcome?.copy && outcome.copy.thread !== kept[id].entry.thread)) {
                delete kept[id]
                continue
            }
            // The parse can come after the record went.
            const parts = listParts[id]
            if (parts && !kept[id].known)
                kept[id] = { entry: Object.assign({}, kept[id].entry, parts), at: kept[id].at, known: true }
            if (kept[id].known || at - kept[id].at >= listWait) shown.push(kept[id].entry)
            else next = Math.min(next, kept[id].at + listWait)
            next = Math.min(next, kept[id].at + listLife)
        }
        const live = new Set(records.map(r => String(r.outbox)))
        const keep = map => {
            const out = {}
            for (const id of Object.keys(map)) if (kept[id] || live.has(id)) out[id] = map[id]
            return Object.keys(out).length === Object.keys(map).length ? map : out
        }
        listParts = keep(listParts)
        listDone = keep(listDone)
        if (asked.length) {
            const more = {}
            for (const id of asked) more[id] = true
            listAsked = Object.assign({}, keep(listAsked), more)
        } else {
            listAsked = keep(listAsked)
        }
        if (JSON.stringify(kept) !== JSON.stringify(listKept)) listKept = kept
        const json = JSON.stringify(shown)
        if (json !== listSending) listSending = json
        if (next < Infinity) {
            listTimer.interval = Math.max(1, next - at)
            listTimer.restart()
        } else {
            listTimer.stop()
        }
        for (const id of asked) listPreviewWanted(id)
    }
    // The reader parsed what left: the list shows its preview.
    function listPreviewed(outbox, json) {
        const view = JSON.parse(json).view
        if (!view || listParts[outbox]) return
        const parts = { snippet: view.snippet ?? "", files: (view.attachments ?? []).length > 0 }
        listParts = Object.assign({}, listParts, { [outbox]: parts })
        listSync()
    }
    // The store lists `thread` as the send `messageId` shows it: its entry is no longer needed.
    function listConverged(thread, messageId) {
        const id = Object.keys(listKept).find(k => listKept[k].entry.thread === thread && listKept[k].entry.messageId === messageId)
        if (id === undefined) return
        listDone = Object.assign({}, listDone, { [id]: true })
        listSync()
    }
    // send-lane rows end
}
