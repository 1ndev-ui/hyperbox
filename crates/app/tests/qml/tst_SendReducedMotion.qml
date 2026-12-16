// env: QSG_USE_SIMPLE_ANIMATION_DRIVER=1
import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs. At reduced motion a send moves nothing: no SendShell is made in
// the window, and the card comes with 200 ms crossfades. A reply's pill gives way to its card,
// which fades in over 200 ms; with Undo send off the box crossfades into the card in 200 ms.
Item {
    id: test
    readonly property bool busy: driver.busy
    // The host's time limit: these steps run longer than its default on a loaded machine.
    readonly property int timeout: 40000
    readonly property var compose: shell.compose
    readonly property var reply: compose.replyEditor
    readonly property var toast: compose.toast
    readonly property var sends: compose.sends
    readonly property var cards: compose.stage?.cards ?? null
    readonly property var stack: shell.messageStack

    function check(ok, what) { if (!ok) console.error("FAIL: " + what) }
    TestEvent { id: events }
    function key(k, modifiers) { events.keyClick(k, modifiers ?? Qt.NoModifier, -1) }
    Settings { id: composeFile; location: AppInfo.settingsFile; category: "compose" }
    // Reduced motion before the shell exists: nothing may make a shell.
    Component.onCompleted: Theme.motionScale = 0
    Item {
        width: 1280
        height: 800
        AppShell { id: shell; anchors.fill: parent }
    }

    function newest() { return sends.records.filter(r => r.mode === "now").slice(-1)[0] ?? null }
    function cardOf(r) { return r ? stack.outgoingCard(r.outbox) : null }
    // Every SendShell made in the window, shown or not.
    function shells(item) {
        let n = item instanceof SendShell ? 1 : 0
        for (const c of item.children) n += shells(c)
        return n
    }

    property var log: []
    property var at: ({})
    Connections {
        target: test.cards
        function onLanded(key, step) {
            test.log = test.log.concat([step + "@" + key])
            test.at = Object.assign({}, test.at, { [step + "@" + key]: Date.now() })
        }
    }
    property real lastFrame: 0
    property real longest: 0
    Connections {
        target: test.Window.window
        function onFrameSwapped() {
            const now = Date.now()
            if (test.lastFrame > 0) test.longest = Math.max(test.longest, now - test.lastFrame)
            test.lastFrame = now
        }
    }
    // A crossfade lasts 200 ms: a step that starts at `from` lands by then.
    function crossfaded(entry, from, what) {
        const took = at[entry] - from
        check(took >= 180 && took <= 220 + 3 * longest, what + " crossfades in 200 ms: " + took + " ms")
    }

    property var sent: null
    property real wentAt: 0

    StepDriver {
        id: driver
        timeout: 8000
        steps: [
            { what: "the demo thread opens", until: () => shell.thread?.subject === "Flight change for Friday" && compose.message >= 0,
              then: () => {
                  composeFile.setValue("undoSend", 5)
                  test.key(Qt.Key_R)
              } },
            { what: "a reply", until: () => compose.replying && reply.editor.activeFocus, then: () => {
                  reply.editor.insert(0, "Thursday works for me.")
                  test.key(Qt.Key_Return, Qt.ControlModifier)
              } },
            { what: "its pill; Send now", until: () => test.newest()?.shown === "pending" && toast.opened, then: () => {
                  test.sent = test.newest()
                  test.check(test.shells(test.Window.window.contentItem) === 0, "no shell was made for the fold")
                  Composer.retry(test.sent.outbox)
              } },
            { what: "the pill gives way to the card, which fades in", timeout: 6000,
              until: () => test.log.some(e => e === "rise@" + test.sent.key || e === "arrive@" + test.sent.key), then: () => {
                  const r = test.sent
                  const step = test.log.includes("rise@" + r.key) ? "rise" : "arrive"
                  test.check(test.at["launch@" + r.key] !== undefined, "the launch came first")
                  test.crossfaded(step + "@" + r.key, test.at["launch@" + r.key], "the card")
                  test.check(test.shells(test.Window.window.contentItem) === 0, "no shell was made")
                  test.check(!toast.visible, "the pill went")
                  const card = test.cardOf(r)
                  test.check(card.opacity === 1 && card.card.y === 0, "the card shows, with no slide")
              } },
            { what: "it leaves", until: () => test.log.includes("sentCard@" + test.sent.key), timeout: 8000, then: () => {
                  test.check(test.shells(test.Window.window.contentItem) === 0, "no shell for the Sent moment")
                  composeFile.setValue("undoSend", 0)
                  Composer.setUndoWindow(0)
                  test.key(Qt.Key_R)
              } },
            { what: "Undo send off: a reply", until: () => compose.replying && reply.editor.activeFocus, then: () => {
                  reply.editor.insert(0, "And the projector.")
                  test.key(Qt.Key_Return, Qt.ControlModifier)
              } },
            { what: "the box goes", until: () => !compose.replying, layout: false, then: () => {
                  test.sent = test.newest()
                  test.wentAt = Date.now()
              } },
            { what: "the box crossfades into the card", timeout: 6000,
              until: () => test.log.some(e => e === "directRise@" + test.sent.key || e === "arrive@" + test.sent.key), then: () => {
                  const r = test.sent
                  test.check(test.log.includes("directRise@" + r.key), "the box went into its card: " + test.log.join(", "))
                  test.crossfaded("directRise@" + r.key, test.wentAt, "the box")
                  test.check(test.shells(test.Window.window.contentItem) === 0, "no shell was made")
                  composeFile.setValue("undoSend", 10)
                  Composer.setUndoWindow(10)
              } },
        ]
    }
}
