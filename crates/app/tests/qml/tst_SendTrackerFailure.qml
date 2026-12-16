// env: HYPERBOX_DEMO_STATE=send-reject
import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs. The demo server refuses every send for good. A reply counts down,
// then fails: its failure shows once, as the error toast with Edit draft, and the sidebar counts
// it; no second toast of the same failure comes after. Edit draft gives the reply box back with
// its text, and no record is left.
Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property var compose: shell.compose
    readonly property var reply: compose.replyEditor
    readonly property var toast: compose.toast
    readonly property var rows: JSON.parse(Composer.outboxJson)
    property real outbox: -1
    property var shown: []

    function check(ok, what) { if (!ok) console.error("FAIL: " + what) }
    TestEvent { id: events }
    function key(k, modifiers) { events.keyClick(k, modifiers ?? Qt.NoModifier, -1) }
    function find(item, match) {
        for (const c of item.children) {
            if (match(c)) return c
            const found = find(c, match)
            if (found) return found
        }
        return null
    }
    // Every error toast that showed, by its message: one more show of a failure is a second toast.
    Connections {
        target: test.toast
        function onAboutToShow() { if (test.toast.error) test.shown = test.shown.concat([test.toast.message]) }
        function onMessageChanged() { if (test.toast.visible && test.toast.error) test.shown = test.shown.concat([test.toast.message]) }
    }
    Settings { id: composeFile; location: AppInfo.settingsFile; category: "compose" }
    Item {
        width: 1280
        height: 800
        AppShell { id: shell; anchors.fill: parent; Component.onCompleted: sidebarExpanded = true }
    }

    StepDriver {
        id: driver
        timeout: 15000
        steps: [
            { what: "the demo thread opens", until: () => shell.thread?.subject === "Flight change for Friday" && compose.message >= 0,
              then: () => {
                  composeFile.setValue("undoSend", 5)
                  test.key(Qt.Key_R)
              } },
            { what: "a reply", until: () => compose.replying && reply.editor.activeFocus, then: () => {
                reply.editor.insert(0, "Not for this server.")
                test.key(Qt.Key_Return, Qt.ControlModifier)
            } },
            { what: "its countdown", until: () => toast.opened && toast.countdown && test.rows.length === 1,
              then: () => test.outbox = test.rows[0].id },
            { what: "its failure shows", until: () => toast.opened && toast.error && test.rows[0]?.state === "failed", then: () => {
                test.check(toast.message.startsWith("“Re: Flight change for Friday” · ") && toast.action === "Edit draft",
                           "the failure toast, got " + toast.message)
                test.check(shell.sidebarOutbox.count === 1, "the sidebar counts it, got " + shell.sidebarOutbox.count)
            } },
            { what: "once", until: () => driver.waited >= 1500, then: () => {
                test.check(test.shown.length === 1, "one failure toast, got " + JSON.stringify(test.shown))
                const edit = test.find(toast.contentItem, i => i.text === "Edit draft" && i.clicked !== undefined)
                events.mouseClick(edit, edit.width / 2, edit.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
            } },
            { what: "Edit draft gives the box back", until: () => compose.replying && test.rows.length === 0 && compose.sends.records.length === 0,
              then: () => {
                  test.check(reply.editor.content().text.startsWith("Not for this server."), "with its text, got " + reply.editor.content().text)
                  test.check(test.shown.length === 1, "still one failure toast, got " + JSON.stringify(test.shown))
                  composeFile.setValue("undoSend", 10)
                  reply.discardClicked()
              } },
            { what: "the toast closes", until: () => toast.visible && !compose.toastClosing, then: () => toast.close() },
            { what: "closed", until: () => !toast.visible },
        ]
    }
}
