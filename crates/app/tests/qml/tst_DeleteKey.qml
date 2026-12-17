import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs. The Delete key deletes the open thread, as # does. In the
// search field it edits the text and leaves the thread alone.
Item {
    id: test
    readonly property bool busy: driver.busy
    width: 1280
    height: 800
    property real opened: -1
    property int threads: 0

    TestEvent { id: input }
    QtObject { id: fakeWindow; signal closing(var event); function close() {} }
    Component.onCompleted: shell.compose.window = fakeWindow
    AppShell { id: shell; anchors.fill: parent }

    function check(ok, what) { if (!ok) console.error("FAIL: " + what) }
    function key(k) { input.keyClick(k, Qt.NoModifier, -1) }
    function field() { return shell.Window.activeFocusItem }
    function unchanged() {
        return shell.currentThread === test.opened && shell.threads.threadCount === test.threads
    }

    StepDriver {
        id: driver
        timeout: 4000
        steps: [
            { what: "the first thread opens", until: () => shell.thread !== null && shell.currentThread >= 0,
              then: () => {
                  test.opened = shell.currentThread
                  test.threads = shell.threads.threadCount
                  key(Qt.Key_Slash)
              } },
            { what: "/ focuses the search field", until: () => field()?.cursorPosition !== undefined,
              then: () => {
                  field().text = "flight"
                  field().cursorPosition = 0
                  key(Qt.Key_Delete)
              } },
            { what: "Delete in the search field edits its text", until: () => driver.waited > 300,
              then: () => {
                  check(field()?.text === "light", "Delete removes the character after the cursor, got " + field()?.text)
                  check(unchanged(), "Delete in the search field does not delete the thread")
                  field().text = ""
                  shell.forceActiveFocus()
              } },
            { what: "the field lets the focus go", until: () => field()?.cursorPosition === undefined,
              then: () => key(Qt.Key_Delete) },
            { what: "Delete deletes the thread, with Undo in a toast",
              until: () => shell.threads.threadCount === test.threads - 1 && shell.toast.visible,
              then: () => shell.toast.close() },
        ]
    }
}
