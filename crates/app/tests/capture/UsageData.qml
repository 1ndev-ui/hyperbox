import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../qml"

// Captures of what tells the person about usage data (artboards Welcome and QuitDialog, usage), as
// a build that sends. The out file's name picks the screen: welcome (the line), or bar (the bar
// over the mail); with "-dialog" the dialog, with "-off" its box off.
//   HYPERBOX_DEMO_USAGE_NOTICE=1 hyperbox-capture file://$PWD/crates/app/tests/capture/UsageData.qml /tmp/bar-dialog-off.png 1280 800 dark
Item {
    id: test
    property bool busy: true
    readonly property string name: Qt.application.arguments.filter(a => !a.startsWith("-qmljsdebugger="))[2].replace(/^.*\//, "")
    readonly property bool mail: name.startsWith("bar")

    Loader {
        id: flow
        anchors.fill: parent
        active: !test.mail
        sourceComponent: AddAccount { firstRun: true }
    }
    Loader {
        id: railed
        anchors.fill: parent
        active: test.mail
        sourceComponent: RailedShell {}
    }
    readonly property var notice: railed.item?.shell?.usageNotice ?? null
    readonly property var dialog: mail ? notice?.dialog ?? null : flow.item?.usageDialog ?? null
    readonly property bool shown: mail ? notice?.opened ?? false : (flow.item?.settled && flow.item.usageLine.visible) ?? false
    onShownChanged: if (shown) wait.start()
    Timer {
        id: wait
        interval: 400
        onTriggered: {
            if (!test.name.includes("-dialog")) { test.busy = false; return }
            test.dialog.open()
            if (test.name.includes("-off")) test.dialog.share.checked = false
            settle.start()
        }
    }
    Timer { id: settle; interval: 600; onTriggered: test.busy = false }
}
