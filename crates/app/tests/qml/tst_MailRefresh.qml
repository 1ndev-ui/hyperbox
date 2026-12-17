import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

Item {
    id: test
    width: 1440
    height: 900
    readonly property bool busy: driver.busy
    property var button: null
    AppShell {
        id: shell
        anchors.fill: parent
        frameWidth: test.width
    }
    TestCase { id: input; when: false }
    SignalSpy { id: refresh; target: shell.listPane; signalName: "refreshClicked" }
    function check(ok, text) { if (!ok) console.error("FAIL: " + text) }
    function find(item) {
        if (item.objectName === "refreshMailButton" && item.visible) return item
        for (const child of item.children) {
            const found = find(child)
            if (found) return found
        }
        return null
    }
    StepDriver {
        id: driver
        timeout: 15000
        steps: [
            { what: "demo accounts are synced", until: () => shell.thread !== null
                    && test.find(shell) !== null && test.find(shell).enabled,
              then: () => {
                  test.button = test.find(shell)
                  input.mouseClick(test.button)
                  test.check(refresh.count === 1, "button requests a mail refresh")
                  shell.listPane.refreshing = true
                  test.check(!test.button.enabled, "refresh is disabled while syncing")
                  input.mouseClick(test.button)
                  test.check(refresh.count === 1, "disabled button does not repeat the request")
              } },
            { what: "sync completes", until: () => true,
              then: () => {
                  shell.listPane.refreshing = false
                  test.check(test.button.enabled, "refresh is enabled after syncing")
                  shell.listPane.refreshAvailable = false
                  test.check(!test.button.visible, "refresh is hidden without accounts")
              } }
        ]
    }
}
