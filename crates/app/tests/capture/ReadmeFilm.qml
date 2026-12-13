import QtCore
import QtQuick
import QtTest
import Hyperbox
import Hyperbox.Ui
import "../../../ui/tests/support"

// The README film: the first run of the demo app, from the welcome page to the inbox. Add account
// gets the answers a Fastmail address gets (as in AddAccountMotion.qml), the first sync holds its
// scene, and the inbox takes the window. The out file names the folder; the frames are
// <theme>/f<NNNN>-<ms>.bmp in it, named by the time since the first frame:
//   QSG_USE_SIMPLE_ANIMATION_DRIVER=1 TMPDIR=<dir> hb capture crates/app/tests/capture/ReadmeFilm.qml <dir>/x.png 1280 800 dark
// Animations then run on the wall clock, as the frame names do; tools/readme_film.py makes the film.
Item {
    id: test
    property bool busy: driver.busy || pending > 0
    readonly property int timeout: 40000 // the host's time limit: the film runs about 20 s
    width: 1280
    height: 800

    readonly property var args: Qt.application.arguments.filter(a => !a.startsWith("-qmljsdebugger="))
    readonly property string theme: args[5] ?? "dark"
    readonly property string folder: args[2].replace(/[^/]*$/, "") + theme + "/"
    property int pending: 0

    TestEvent { id: events }
    Settings { id: look; location: AppInfo.settingsFile; category: "appearance" }
    Component.onCompleted: {
        look.setValue("theme", test.theme)
        look.setValue("layout", "islands")
        look.sync()
        mainLoader.active = true
    }
    Loader { id: mainLoader; active: false; sourceComponent: Main {} }
    readonly property var main: mainLoader.item
    readonly property var shell: main?.contentItem.children[0].children.find(c => c.item && c.item.compose)?.item ?? null
    // Found once, in a step: a binding that walks the item tree runs the walk again on every
    // change of a `children` it read, and the app then froze on the address page.
    property var flow: null

    function find(item, test) {
        if (!item) return null
        if (test(item)) return item
        for (const child of item.children) {
            const found = find(child, test)
            if (found) return found
        }
        return null
    }

    // ---- The answers Add account gets ----

    readonly property string address: "lina@north.example"
    function server(host, port) { return { host: host, port: port, security: "tls" } }
    function fastmail() {
        return JSON.stringify({
            address: address, duplicate: false, known: "fastmail", name: "Fastmail", source: "preset",
            from: "mx", verified: true, calendar: true, calendar_host: "caldav.fastmail.com", profile: "fastmail",
            fallback_user: null, help: { app_password: null, settings: null, plans: null },
            settings: { imap: server("imap.fastmail.com", 993), smtp: server("smtp.fastmail.com", 465), user: address, sent_copy: true }
        })
    }

    // ---- Typing ----

    // One letter at a time into the page's own value, as a field the person types in shows it.
    // TestEvent keys run a nested event loop, and this timer then fired inside its own tick.
    property string typing: ""
    property string into: ""
    Timer {
        id: keys
        interval: 55
        repeat: true
        onTriggered: {
            const typed = test.flow[test.into]
            test.flow[test.into] = test.typing.slice(0, typed.length + 1)
            if (test.flow[test.into] === test.typing) stop()
        }
    }
    function type(property, text) {
        into = property
        typing = text
        keys.start()
    }

    // ---- Frames ----

    property double t0: 0
    property int n: 0
    Timer {
        id: shoot
        interval: 33
        repeat: true
        onTriggered: {
            if (test.pending > 4) return // the saves keep up before the next grab
            const name = test.folder + "f" + String(test.n++).padStart(4, "0") + "-" + String(Date.now() - test.t0).padStart(5, "0") + ".bmp"
            test.pending++
            test.main.contentItem.grabToImage(r => {
                r.saveToFile(name)
                test.pending--
            })
        }
    }

    property real since: 0
    function settled(ms) {
        if (!since) since = Date.now()
        if (Date.now() - since < ms) return false
        since = 0
        return true
    }
    // The scene's moving dashes ask for a polish on every frame: no step waits for the layout.
    function wait(what, ms, then) { return { what: what, layout: false, until: () => test.settled(ms), then: then } }

    StepDriver {
        id: driver
        windows: test.main ? [test.main] : []
        timeout: 20000
        steps: [
            { what: "the window is up", until: () => !!test.shell && test.settled(2500), then: () => {
                main.width = test.width
                main.height = test.height
                const rail = test.find(main.contentItem, i => i.moreNote !== undefined && i.profile !== undefined)
                if (rail) rail.profile = "" // the release app: no "DEV" badge
                Theme.motionScale = 0
                main.adding = true
            } },
            { what: "the welcome page", until: () => {
                test.flow = test.find(main.contentItem, i => i.onboarding !== undefined && i.holdFirstSync !== undefined)
                return !!test.flow && test.settled(800)
            }, then: () => {
                flow.firstRun = true
                flow.syncWaitMax = 2600
                Theme.motionScale = 1
            } },
            { what: "the scene settles", layout: false, until: () => test.settled(600), then: () => {
                test.t0 = Date.now()
                shoot.start()
            } },
            test.wait("on the welcome page", 1400, () => flow.pick("other")),
            test.wait("the address page", 700, () => test.type("address", test.address)),
            // Looking, as Continue shows it, without the demo's own lookup (it finds nothing).
            { what: "the address is typed", layout: false, until: () => !keys.running && test.settled(350), then: () => {
                flow.busy = "finding"
                flow.lookingShown = true
                flow.lookingSince = Date.now()
            } },
            test.wait("looking", 900, () => AccountSetup.found(test.fastmail())),
            test.wait("the password page", 900, () => test.type("password", "abcdabcdabcdabcd")),
            { what: "the password is typed", layout: false, until: () => !keys.running && test.settled(350), then: () => {
                flow.primary()
                flow.busy = "imap"
            } },
            test.wait("checking the mail", 700, () => flow.busy = "smtp"),
            test.wait("checking the sending", 600, () => {
                flow.accountStates = [{ name: "Fastmail", state: "syncing" }]
                AccountSetup.checked(JSON.stringify({ ok: true, can_move: true, has_archive: true, settings: flow.settings() }))
            }),
            test.wait("the calendar", 400, () => {
                flow.busy = ""
                flow.calendar = { calendars: [{ name: "Personal" }, { name: "Family" }, { name: "Team" }] }
                AccountSetup.saved(JSON.stringify({ ok: true, name: "Fastmail", tone: 2 }))
            }),
            { what: "the inbox takes the window", layout: false, until: () => !main.setupShown && test.settled(1800), then: () => {
                main.requestActivate()
                events.keyClick(Qt.Key_J, Qt.NoModifier, -1)
            } },
            test.wait("the next thread", 1200, () => events.keyClick(Qt.Key_J, Qt.NoModifier, -1)),
            test.wait("one more thread", 1500, () => shoot.stop()),
            { what: "the frames are saved", layout: false, until: () => test.pending === 0 },
        ]
    }
}
