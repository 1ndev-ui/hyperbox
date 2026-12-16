import QtCore
import QtQuick
import QtTest
import QtQuick.Templates as T
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The states of a send on the real window (Main.qml) in the demo, walked with real keys and
// clicks, for a reply in the reader and for a new message from the sheet. The out file's name
// picks the walk, the theme, the window size and the motion. Each state is saved beside it as
// <state>-<theme>-<w>x<h>[-reduced].png, after what LayoutAudit finds wrong ("layout: …" lines):
//   TMPDIR=$(mktemp -d) HYPERBOX_DEMO_STATE=send-reject hyperbox-capture \
//       file://$PWD/crates/app/tests/capture/SendStates.qml <dir>/reject-dark-1280x800.png 1280 800 dark
// Each run takes its own TMPDIR (the capture's settings live there) and the demo stage of its walk:
// - walk (no stage): the reply box, its countdown, Undo by its button and by Z, Z right after
//   Ctrl Enter, the quit question that holds the countdown, and its Cancel; the sheet, its
//   countdown and Undo; a compose window's own countdown, its pill in the main window once the
//   window is closed (the window manager's close), and Undo back in the window.
// - off (no stage): Undo send off, for the reply and the sheet.
// - reject (send-reject): the failure toast, Edit draft, and a new message's failure.
//   offline (send-offline): the queued toast. signin, blocked, busy and slow (send-signin,
//   send-blocked, send-busy, send-slow): what shows while the send waits, retries or leaves.
// A "-reduced" out name walks at motion 0. Undo send is 5 s, the shortest choice.
Item {
    id: test
    readonly property bool busy: true
    // The host's own limit: a walk waits for several countdowns.
    readonly property int timeout: 150000
    readonly property var args: Qt.application.arguments.filter(a => !a.startsWith("-qmljsdebugger="))
    readonly property string out: args[2]
    readonly property string dir: out.slice(0, out.lastIndexOf("/") + 1)
    readonly property var parts: out.split("/").pop().replace(/\.png$/, "").match(/^(\w+)-(dark|light)-(\d+)x(\d+)(-reduced)?$/)
    readonly property string walk: parts[1]
    readonly property string theme: parts[2]
    readonly property int windowWidth: Number(parts[3])
    readonly property int windowHeight: Number(parts[4])
    readonly property bool reduced: !!parts[5]
    readonly property string suffix: "-" + theme + "-" + windowWidth + "x" + windowHeight + (reduced ? "-reduced" : "")

    // Main reads these at start. A Settings property is written later, on a timer: setValue()
    // writes at once.
    Settings { id: look; location: AppInfo.settingsFile; category: "appearance" }
    Settings { id: placement; location: AppInfo.settingsFile; category: "window" }
    Settings { id: composeFile; location: AppInfo.settingsFile; category: "compose" }
    Component.onCompleted: {
        look.setValue("mode", test.theme)
        look.setValue("theme", "hyperbox")
        look.setValue("motion", test.reduced ? "reduced" : "full")
        placement.setValue("normalBounds", Qt.rect(0, 0, test.windowWidth, test.windowHeight))
        placement.setValue("maximized", false)
        composeFile.setValue("undoSend", test.walk === "off" ? 0 : 5)
        look.sync()
        loader.active = true
    }
    Loader { id: loader; active: false; sourceComponent: Main { width: test.windowWidth; height: test.windowHeight } }
    readonly property var main: loader.item
    TestEvent { id: input }
    LayoutAudit { id: audit }
    Component { id: probeMaker; Item { readonly property var overlay: T.Overlay.overlay } }

    // Found once, in a step: a binding that walks the tree runs again on every change of it.
    property var shell: null
    property var flow: null
    readonly property var reply: flow?.replyEditor ?? null
    readonly property var toast: flow?.toast ?? null
    readonly property var sheet: flow?.sheet ?? null
    property var window: null
    property var saved: []

    function find(item, match) {
        if (!item || !item.visible) return null
        if (match(item)) return item
        for (const c of item.children ?? []) {
            const hit = find(c, match)
            if (hit) return hit
        }
        return null
    }
    function control(item, text) { return find(item, i => i.clicked !== undefined && i.text === text && i.enabled) }
    function key(k, modifiers) { input.keyClick(k, modifiers ?? Qt.NoModifier, -1) }
    function type(text) { for (const c of text) input.keyClickChar(c, Qt.NoModifier, -1) }
    function click(item) {
        if (!item) throw new Error("nothing to click")
        input.mouseClick(item, item.width / 2, item.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function phase() { return test.flow.sends.records[0]?.phase ?? "" }
    // No popup is on its way in or out.
    function settled() {
        const done = p => !p.visible || p.opened
        return done(test.toast) && done(test.sheet) && done(test.flow.quitDialog) && !test.flow.toastClosing
            && (!test.window || done(test.window.toast))
    }
    // `ok` held for 450 ms: the motion it started had time to end, and what reacts to it did.
    property real since: 0
    function stable(ok) {
        if (!ok) {
            test.since = 0
            return false
        }
        if (!test.since) test.since = Date.now()
        return Date.now() - test.since >= 450
    }
    // What a frame that waits too long sees.
    function why(name) {
        console.warn(name + ": the send is " + test.phase() + ", the toast " + (test.toast.visible ? test.toast.message : "closed")
                     + (test.flow.toastClosing ? " (closing)" : "") + ", accounts " + MailService.accountStatesJson.slice(0, 200))
        return false
    }
    function shoot(name, win) {
        const probe = probeMaker.createObject(win.contentItem)
        audit.run(win, probe.overlay)
        probe.destroy()
        win.contentItem.grabToImage(r => {
            if (!r.saveToFile(test.dir + name + test.suffix + ".png")) console.error("cannot write " + name)
            test.saved = test.saved.concat([name])
        })
    }
    // A state: it settles, then it is saved. `win` gives the window to grab.
    function frame(name, ready, win) {
        return [
            { what: name, until: () => test.stable(test.settled() && (!ready || ready())) || (driver.waited === 18000 && test.why(name)),
              then: () => {
                  test.since = 0
                  test.shoot(name, win ? win() : test.main)
              } },
            { what: name + " saved", until: () => test.saved.includes(name) },
        ]
    }
    function end() {
        test.flow.quitting = true
        for (const w of test.flow.windows.slice()) test.flow.releaseWindow(w)
        for (const w of test.flow.windowPool) { w.sentOutbox = -1; w.state = null; w.hide() }
        Qt.quit()
    }

    // The thread is open, in the reader page of a narrow window.
    function openSteps() { return [
        { what: "the window", until: () => !!test.main && test.main.visible, then: () => {
            test.main.width = test.windowWidth
            test.main.height = test.windowHeight
        } },
        { what: "the mail", until: () => test.main.width === test.windowWidth
              && !!(test.shell = test.find(test.main.contentItem, i => i.compose !== undefined && i.go !== undefined)),
          then: () => test.flow = test.shell.compose },
        { what: "the first thread", until: () => test.shell.compact ? !!test.shell.listPane.listView.itemAtIndex(0) : !!test.shell.thread,
          then: () => { if (test.shell.compact) test.click(test.shell.listPane.listView.itemAtIndex(0)) } },
        { what: "the thread shows", until: () => !!test.shell.thread && (!test.shell.compact || test.shell.page === 2) && test.flow.message >= 0 },
    ] }
    function replySteps() { return [
        { what: "R", until: () => test.stable(!test.flow.replying && test.settled()), then: () => { test.since = 0; test.key(Qt.Key_R) } },
        { what: "the reply box", until: () => test.flow.replying && test.reply.editor.activeFocus,
          then: () => test.type("Booked the car for 10.") },
    ] }
    function sheetSteps() { return [
        { what: "C", until: () => test.stable(!test.flow.replying && !test.sheet.visible && test.settled()), then: () => { test.since = 0; test.key(Qt.Key_C) } },
        { what: "the sheet", until: () => test.sheet.opened && test.sheet.toInput.activeFocus, then: () => {
            test.type("lina@example.com")
            test.key(Qt.Key_Return)
        } },
        { what: "the recipient", until: () => test.sheet.recipients.length === 1,
          then: () => test.click(test.find(test.sheet.contentItem, i => i.label === "Subject" && i.labelFor !== undefined).labelFor) },
        { what: "the subject", until: () => test.main.activeFocusItem?.text === "" && test.main.activeFocusItem.cursorPosition !== undefined, then: () => {
            test.type("Car for Friday")
            test.click(test.sheet.bodyEditor)
        } },
        { what: "the text", until: () => test.sheet.bodyEditor.activeFocus, then: () => test.type("Booked the car for 10.") },
    ] }
    function sendKey() { return { what: "Ctrl Enter", then: () => test.key(Qt.Key_Return, Qt.ControlModifier) } }
    function countdown(win) {
        const t = () => win ? win().toast : test.toast
        return () => t().opened && t().countdown
    }
    function undoButton(win) { return { what: "Undo", then: () => test.click(test.control((win ? win().toast : test.toast).contentItem, "Undo")) } }

    readonly property var steps: {
        const main = () => test.main
        const back = () => test.flow.replying && test.reply.editor.content().text.startsWith("Booked the car for 10.") && !test.toast.visible
        if (test.walk === "walk") return [].concat(
            test.openSteps(), test.replySteps(),
            test.frame("reply-open"),
            [test.sendKey()],
            test.frame("reply-countdown", test.countdown()),
            [test.undoButton()],
            test.frame("reply-undo", back),
            [test.sendKey(), { what: "the countdown again", until: test.countdown(), then: () => test.key(Qt.Key_Z) }],
            test.frame("reply-undo-z", back),
            [{ what: "Ctrl Enter, then Z at once", then: () => { test.key(Qt.Key_Return, Qt.ControlModifier); test.key(Qt.Key_Z) } }],
            test.frame("reply-undo-fast", back),
            [test.sendKey(), { what: "the countdown, then Ctrl Q", until: test.countdown(), then: () => test.key(Qt.Key_Q, Qt.ControlModifier) }],
            test.frame("quit-hold", () => test.flow.quitDialog.opened && test.flow.heldOutbox >= 0),
            [{ what: "Cancel", then: () => test.click(test.control(test.flow.quitDialog.contentItem, qsTr("Cancel"))) }],
            test.frame("quit-cancel", () => !test.flow.quitDialog.visible && test.countdown()() && test.flow.heldOutbox < 0),
            [{ what: "Z, and the box closes", then: () => test.key(Qt.Key_Z) },
             { what: "the box is back", until: back, then: () => test.key(Qt.Key_Escape) }],
            test.sheetSteps(),
            test.frame("sheet-open"),
            [test.sendKey()],
            test.frame("sheet-countdown", test.countdown()),
            [test.undoButton()],
            test.frame("sheet-undo", () => test.sheet.opened && test.sheet.subject === "Car for Friday" && !test.toast.visible),
            [{ what: "pop out", then: () => test.key(Qt.Key_Return, Qt.ControlModifier | Qt.ShiftModifier) },
             { what: "its window", until: () => test.flow.windows.length === 1 && test.flow.windows[0].active,
               then: () => { test.window = test.flow.windows[0]; test.key(Qt.Key_Return, Qt.ControlModifier) } }],
            test.frame("window-countdown", test.countdown(() => test.window), () => test.window),
            // The window manager's close: a sent window has no control that closes it.
            [{ what: "the window closes", then: () => test.window.close() }],
            test.frame("window-handover", () => !test.window.visible && test.countdown()()),
            [test.undoButton()],
            test.frame("window-undo", () => test.window.visible && test.window.active && test.window.state !== null
                                            && test.window.form.subject === "Car for Friday", () => test.window),
            [{ what: "the end", then: () => test.end() }])
        if (test.walk === "off") return [].concat(
            test.openSteps(), test.replySteps(), [test.sendKey()],
            test.frame("off-reply-sending", () => test.toast.opened && !test.toast.countdown && test.toast.message.startsWith("Sending")),
            [{ what: "the toast goes", then: () => test.toast.close() }],
            test.sheetSteps(), [test.sendKey()],
            test.frame("off-sheet-sending", () => test.toast.opened && test.toast.message === "Sending “Car for Friday”"),
            [{ what: "the end", then: () => test.end() }])
        // The stages: a reply's send, then what shows while it waits, retries, leaves or fails.
        const after = {
            reject: test.frame("reject-failure", () => test.toast.opened && test.toast.error),
            offline: test.frame("offline-queued", () => test.toast.opened && test.toast.message.startsWith("Queued")),
            signin: test.frame("signin-waiting", () => test.phase() === "auth"),
            blocked: test.frame("blocked-waiting", () => test.phase() === "blocked"),
            // A server that refuses at once can end the try before a read of the Outbox sees it:
            // the Account's state says the server refused.
            busy: test.frame("busy-retrying", () => test.phase() === "retrying"
                             || ["overdue", "retrying"].includes(test.phase()) && MailService.accountStatesJson.includes('"busy"')),
            slow: test.frame("slow-sending", () => test.phase() === "sending"),
        }[test.walk]
        const more = test.walk !== "reject" ? [] : [].concat(
            [{ what: "Edit draft", then: () => test.click(test.control(test.toast.contentItem, qsTr("Edit draft"))) }],
            test.frame("reject-edit", back),
            [{ what: "the box closes", then: () => test.key(Qt.Key_Escape) }],
            test.sheetSteps(), [test.sendKey()],
            test.frame("reject-sheet-failure", () => test.toast.opened && test.toast.error && test.toast.message.includes("Car for Friday")))
        return [].concat(test.openSteps(), test.replySteps(), [test.sendKey()], after, more, [{ what: "the end", then: () => test.end() }])
    }

    StepDriver {
        id: driver
        windows: test.main ? [test.main].concat(test.flow?.windowPool ?? []) : []
        // A countdown is 5.9 s, and a send of a stage waits for its server.
        timeout: 20000
        steps: test.steps
    }
}
