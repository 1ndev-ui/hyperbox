import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// Files on this computer with a space or Arabic letters in their names: each one previews at
// once, with no "Downloading". A url property reads "a b.pdf" and the same url from a signal
// "a%20b.pdf"; the preview once waited for a result under the other spelling forever. A dropped
// folder goes as one .zip with a toast.
Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property var flow: shell.compose
    readonly property var sheet: flow.sheet
    readonly property var preview: flow.attachmentPreview
    readonly property url pdf: Qt.resolvedUrl("../fixtures/spaced names/Lease 2027 v2.pdf")
    readonly property url notes: Qt.resolvedUrl("../fixtures/spaced names/ملاحظات الاجتماع.txt")
    readonly property url folder: Qt.resolvedUrl("../fixtures/spaced names/Trip photos")
    AppShell { id: shell; anchors.fill: parent }
    TestCase { id: input; when: false }

    function check(ok, detail) { if (!ok) console.error("FAIL: " + detail) }
    function chip(i) { return sheet.attachmentChipAt(i) }
    function files() { return flow.sheetState?.attachments ?? [] }
    StepDriver {
        id: driver
        interval: 30
        timeout: 15000
        steps: [
            { what: "a thread is open", until: () => !!shell.thread, then: () => flow.newMessage() },
            { what: "the sheet opens", until: () => sheet.opened, then: () => sheet.filesDropped([pdf, notes, folder]) },
            { what: "the three files are in the draft", until: () => files().length === 3 && files().every(f => f.state === "ready")
                  && chip(0)?.previewable && chip(0).opacity === 1, then: () => {
                check(files()[2].name === "Trip photos.zip" && files()[2].size > 0, "the folder is a zip: " + JSON.stringify(files()[2]))
                check(flow.toast.message === "Hyperbox attached Trip photos as Trip photos.zip",
                      "the zip toast: " + flow.toast.message)
                input.mouseClick(chip(0), 18, chip(0).height / 2)
            } },
            { what: "the pdf shows", until: () => preview.opened && preview.phase === "ready" && preview.contentReady,
              then: () => input.keyClick(Qt.Key_Right) },
            { what: "the Arabic text file shows", until: () => preview.contentReady && preview.viewer?.text?.startsWith("Agenda for Monday"),
              then: () => input.keyClick(Qt.Key_Right) },
            { what: "the zip has its card", until: () => preview.phase === "unsupported", then: () => input.keyClick(Qt.Key_Escape) },
            { what: "the preview closes", until: () => !preview.visible, then: () => sheet.close() },
            { what: "the sheet closes", until: () => !sheet.visible },
        ]
    }
}
