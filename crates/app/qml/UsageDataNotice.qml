import QtQuick
import QtQuick.Templates as T
import Hyperbox
import Hyperbox.Ui

// Tells the person of an install from before the notice that Hyperbox collects usage data
// (docs/adr/0026; artboard QuitDialog, usage: bar): a bar 16 px above the bottom of its parent,
// until they press OK, close the dialog or turn the data off. Nothing goes out before OK or the
// next start.
//     UsageDataNotice { parent: readerPane; allowed: mailShows; onLinkClicked: url => … }
T.Popup {
    id: control

    // The mail is on show and nothing else has the bar's place.
    property bool allowed: true
    // The bar showed in this run: it stays until the person answers.
    property bool waiting: false
    readonly property alias bar: banner
    readonly property alias dialog: usageDialog
    signal linkClicked(url link)
    // The person answered, and the keyboard has no place.
    signal answered()

    function answer() {
        waiting = false
        Analytics.setTold(true)
        answered()
    }

    visible: allowed && Analytics.sends && Analytics.enabled && (waiting || !Analytics.told)
    onOpened: {
        if (waiting) return
        waiting = true
        Analytics.setTold(false)
    }

    x: Math.round(((parent ? parent.width : 0) - width) / 2)
    y: (parent ? parent.height : 0) - height - Theme.space4
    width: Math.min(implicitWidth, (parent ? parent.width : 0) - 2 * Theme.space4)
    implicitWidth: implicitContentWidth
    implicitHeight: implicitContentHeight
    padding: 0
    closePolicy: T.Popup.NoAutoClose
    // The mail keeps the keyboard focus.
    focus: false

    contentItem: Banner {
        id: banner
        raised: true
        icon: "info"
        text: qsTr("Hyperbox collects anonymous usage data.")
        secondaryAction: qsTr("See more")
        action: qsTr("OK")
        onSecondaryActionClicked: usageDialog.open()
        onActionClicked: control.answer()
    }

    UsageDataDialog {
        id: usageDialog
        place: "notice"
        onLinkClicked: link => control.linkClicked(link)
        onDecided: sharing => {
            if (sharing) control.answer()
            else control.waiting = false
        }
    }

    enter: Transition { PopIn { target: banner } }
    exit: Transition { PopOut { target: banner } }
}
