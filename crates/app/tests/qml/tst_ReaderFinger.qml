import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Run by crates/app/tests/qml.rs. A finger on the text of a message, on the demo engine with its real
// mail pages: it scrolls the reader and selects nothing, and two taps still select a word. A drag with the
// mouse still selects. On a link, a tap that shakes a little opens it, and a finger that moves along it
// does not.
Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property var pane: shell.readerPane
    readonly property var flickable: pane.flickable
    property int moves: 0
    property point at
    property real startY: 0

    function check(ok, what) { if (!ok) console.error("FAIL: " + what) }
    function find(item, match) {
        for (const c of item.children) {
            if (match(c)) return c
            const found = find(c, match)
            if (found) return found
        }
        return null
    }
    // The page of the newest message, once it shows.
    function page() {
        const card = find(shell, i => i.messageStackCard === true && i.messageId === shell.compose.message)
        const b = card?.bodyItem ?? null
        return b && b.ready ? b.page : null
    }
    // The start of the first line of the page, in the window.
    function text() {
        const run = page().ops().find(o => o.op === "text" && o.text.trim().split(/\s+/).length >= 4)
        const box = page().probe(run.text.trim())
        return page().mapToItem(null, box.x + 60, box.y + box.height / 2)
    }
    TestEvent { id: events }
    function press() { events.touchEvent(shell).press(1, shell, at.x, at.y).commit() }
    function lift() { events.touchEvent(shell).release(1, shell, at.x, at.y).commit() }
    // Slow at first: the text is under the finger before the reader takes it.
    Timer {
        id: finger
        interval: 16
        repeat: true
        onTriggered: {
            test.at.x += 1
            test.at.y -= test.moves < 5 ? 2 : 6
            events.touchEvent(shell).move(1, shell, test.at.x, test.at.y).commit()
            if (++test.moves < 15) return
            stop()
            test.lift()
        }
    }

    // A finger that goes down in the page of the link, moves to the right and goes up.
    function along(from, distance) {
        const box = link.page.probe("The whole plan"), x = box.x + from, y = box.y + box.height / 2
        events.touchEvent(link.page).press(1, link.page, x, y).commit()
        for (let moved = 2; moved <= distance; moved += 2) events.touchEvent(link.page).move(1, link.page, x + moved, y).commit()
        events.touchEvent(link.page).release(1, link.page, x + distance, y).commit()
    }
    property int opened: 0

    HtmlBody {
        id: link
        y: 440
        width: 600
        html: '<p><a href="https://example.com/plan">The whole plan for the spring, with the dates</a></p>'
        onLinkActivated: test.opened++
    }
    // Low, so that the thread is higher than its reader.
    Item {
        width: 1280
        height: 420
        AppShell { id: shell; anchors.fill: parent }
    }

    StepDriver {
        id: driver
        timeout: 8000
        steps: [
            { what: "a thread that is higher than the reader", until: () => shell.thread?.subject === "Flight change for Friday" && page() !== null
                  && flickable.contentHeight > flickable.height + 100 },
            { what: "the text is on the screen", until: () => {
                  if (flickable.moving) return false
                  flickable.contentY = Math.max(0, flickable.contentY + text().y - flickable.mapToItem(null, 0, 0).y - flickable.height / 2)
                  return true
              }, then: () => {
                  test.startY = flickable.contentY
                  test.at = text()
                  press()
                  finger.start()
              } },
            { what: "a finger scrolls the reader", until: () => !finger.running && !flickable.moving && moves === 15,
              then: () => {
                  check(Math.abs(flickable.contentY - startY) > 20, "the reader scrolls, from " + startY + " to " + flickable.contentY)
                  check(page().selection() === "", "and no text is selected, got " + JSON.stringify(page().selection()))
                  page().clearSelection()
                  test.at = text()
                  for (let i = 0; i < 2; i++) { press(); lift() }
                  check(/^\S+$/.test(page().selection()), "two taps select a word, got " + JSON.stringify(page().selection()))
                  page().clearSelection()
                  const from = text()
                  events.mousePress(shell, from.x, from.y, Qt.LeftButton, Qt.NoModifier, -1)
                  for (let x = 10; x <= 80; x += 10) events.mouseMove(shell, from.x + x, from.y, -1, Qt.LeftButton, Qt.NoModifier)
                  events.mouseRelease(shell, from.x + 80, from.y, Qt.LeftButton, Qt.NoModifier, -1)
                  check(page().selection().length > 3, "a drag with the mouse selects, got " + JSON.stringify(page().selection()))
              } },
            { what: "the link shows", until: () => link.ready && link.page, then: () => {
                  along(10, 6)
                  check(opened === 1 && link.page.selection() === "", "a tap opens a link, got " + opened + " and " + JSON.stringify(link.page.selection()))
                  // Not where the tap was: that would be a double tap.
                  along(60, 60)
                  check(opened === 1 && link.page.selection() === "", "a finger that moves along a link does nothing, got " + opened + " and " + JSON.stringify(link.page.selection()))
              } },
        ]
    }
}
