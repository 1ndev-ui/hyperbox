// env: HYPERBOX_DEMO_USAGE_NOTICE=1
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs, as a build that sends. An install that was never told shows the
// bar over the reader (artboard QuitDialog, usage): OK takes it, a selection and Settings take its
// place, "See more" opens the dialog, and the box there turns the data off.
Item {
    id: test
    readonly property bool busy: driver.busy

    function check(ok, what) {
        if (!ok) console.error("FAIL: " + what)
    }
    function find(item, pred) {
        if (pred(item)) return item
        for (const child of item.children) {
            const found = find(child, pred)
            if (found) return found
        }
        return null
    }
    function button(item, text) {
        return find(item, i => i.visible && i.text === text && i.clicked !== undefined)
    }
    function click(item, x, y) {
        check(item && item.visible && item.enabled, "clickable: " + item?.text)
        if (item) events.mouseClick(item, x ?? item.width / 2, y ?? item.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
    }
    function key(k) { events.keyClick(k, Qt.NoModifier, -1) }
    // The label turns the box, as the box does.
    function clickLabel(dialog) { click(find(dialog.contentItem, i => i.text === "Share usage data" && i.clicked === undefined)) }
    TestEvent { id: events }

    Main { id: main }
    readonly property var shell: main.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    readonly property var notice: shell?.usageNotice ?? null
    readonly property var dialog: notice?.dialog ?? null

    StepDriver {
        id: driver
        windows: [main]
        timeout: 3000
        steps: [
            { what: "the bar shows with the mail", until: () => test.notice !== null && notice.opened,
              then: () => {
                  check(notice.y + notice.height + 16 === notice.parent.height, "16 px above the reader's bottom")
                  check(notice.x >= 16 && notice.x + notice.width <= notice.parent.width - 16, "inside the reader")
                  check(!notice.activeFocus, "the mail keeps the keyboard")
                  check(Analytics.told, "shown once is told: the next start sends")
                  key(Qt.Key_X)
              } },
            { what: "the selection's bar takes its place", until: () => shell.selecting && !notice.visible,
              then: () => shell.checks.clearChecked() },
            { what: "it comes back: the person has not answered", until: () => notice.opened,
              then: () => click(button(notice.bar, "See more")) },
            { what: "See more opens the dialog", until: () => dialog.opened,
              then: () => {
                  check(dialog.share.checked, "the box is on")
                  click(button(dialog.contentItem, "Done"))
              } },
            { what: "Done with the box on is an answer", until: () => !notice.visible && !dialog.visible,
              then: () => {
                  check(Analytics.told && Analytics.enabled, "told, and on")
                  notice.waiting = true
              } },
            { what: "the bar once more", until: () => notice.opened,
              then: () => click(button(notice.bar, "OK")) },
            { what: "OK takes the bar", until: () => !notice.visible,
              then: () => {
                  check(Analytics.told && Analytics.enabled, "told, and on")
                  notice.waiting = true
              } },
            { what: "the bar a last time", until: () => notice.opened,
              then: () => click(button(notice.bar, "See more")) },
            { what: "the dialog a last time", until: () => dialog.opened,
              then: () => {
                  clickLabel(dialog)
                  check(!dialog.share.checked, "off")
                  click(button(dialog.contentItem, "Done"))
              } },
            { what: "the box off turns the data off", until: () => !Analytics.enabled && !notice.visible && !dialog.visible }
        ]
    }
}
