import QtQuick
import QtQuick.Layouts
import Hyperbox.Ui

// One thread in a mail list. Compact (one line): unread dot, avatar, sender, subject and snippet, then
// attachment, star, account mark and time. Comfortable: an avatar, then sender over subject and
// snippet. Full width in its list; the 12 px side margin is an inset.
// The account mark follows `accountStyle` (Settings › Appearance › Account in the list; AccountMark
// README): "bar", a 3 px bar in the account's color in the left inset, outside the row's fill;
// "dot", a 6 px dot before the time, in both densities (owner, 2026-12-14); "icon", the
// account's icon (`accountIconPath`) or first letter (`accountLetter`) before the time.
// ThreadRow { from: "Lina Haddad"; subject: "…"; snippet: "…"; time: "09:41" }
// Multi-select: `multiselect` shows a checkbox in the lead column; `checked` is the selection.
// The checkbox also shows on the row under the pointer; a click on it emits `checkClicked`.
// `inCheckArea` tells the list where a drag over the checkboxes starts (ListPane).
// `clickModifiers` holds the keys of the last press, for Ctrl and Shift clicks (ActionBar README).
// Outbox and drafts: `status: "sending" | "failed" | "waiting" | "draft"`; `waiting`: the
// account needs sign-in before it sends. `noReply`: a "Remind me if no reply" reminder brought
// the thread back; "No reply yet" in warning leads the subject.
// Your own reply on its way (ListPane `sendRows`): `countdown` (a clock and the `seconds` left),
// `sending`, `queued` (a clock) and `notSent` (an alert, in danger). Screen readers hear one fixed
// word for each, never the seconds. `statusMotion` crossfades a change from or to one of them, and
// `slideFrom(dy)` draws the row from where it was when the list moved it.
ThreadRowLayout {
    id: row

    property url photoSource
    property string from
    property string subject
    property string snippet
    property string time
    property string exactTime
    // The account's color, 1 … 12 (Theme.accountColor).
    property int account: 1
    // bar | dot | icon
    property string accountStyle: "dot"
    property string accountIconPath
    property string accountLetter
    // The time column's least width: the list's widest short time, so icons stand in one column.
    property int timeColumnWidth: timeWidth
    // Messages in the thread; shown when above 1.
    property int count: 1
    property bool unread: false
    property bool dimReadThreads: true
    // An Automated Message: dimmed so people stand out.
    property bool automated: false
    property bool attachment: false
    // A filled star in the meta column; full strength in a dimmed row, as the account dot.
    property bool starred: false
    // The list is in multi-select: the lead column shows a checkbox, and `checked` selects.
    property bool multiselect: false
    // "" | sending | failed | waiting | draft | noReply | countdown | queued | notSent
    property string status: ""
    // countdown: the seconds left; below 0 once the time is up (the clock alone).
    property int seconds: -1
    // sending: false draws a still send glyph in place of the spinner (the light's loop is capped).
    property bool live: true
    // A change from or to a send status crossfades: out over 120 ms, then in over 200 ms.
    property bool statusMotion: false
    // The keyboard cursor while multi-selecting.
    property bool focused: false
    // Every row is from one account: the mark keeps its space but hides.
    property bool oneAccount: false
    // Moved aside by a swipe (RowSwipe): the row draws its fill, so the actions under it stay hidden.
    property bool lifted: false
    // Draws a state without input, for the gallery and the state matrix: hover | active.
    property string forceState: ""

    signal checkClicked()
    // T.ItemDelegate's `clicked` has no modifiers: the press notes them first.
    property int clickModifiers: Qt.NoModifier
    // The last press was in the checkbox area, outside the box: its click checks, not opens.
    property bool pressInCheck: false

    // The keyboard cursor shows as the hover fill, not a ring (owner, 2026-11-12).
    readonly property bool showHover: hovered || focused || forceState === "hover"
    readonly property bool showActive: down || forceState === "active"
    // Selected (the open thread) or checked (multi-select) share one fill.
    readonly property bool showSelected: highlighted || (multiselect && checked)
    // The checkbox takes the unread dot's place: in multi-select, and under the pointer.
    readonly property bool checkVisible: multiselect || hovered || forceState === "hover"
    readonly property bool dimmed: dimReadThreads && !unread && status === ""
    readonly property bool dimContent: dimmed && !showHover && !showActive && !showSelected
    // Dims the text only: the checkbox, the avatar and the account dot keep 3:1. The foreground
    // and opacity are paired to preserve text contrast on each list surface.
    readonly property real textOpacity: dimContent ? ({
        "dark": 0.625, "system-dark": 0.635, "light": 0.69, "system-light": 0.745
    })[Theme.current] ?? 1 : 1
    readonly property color secondaryTextColor: dimContent ? Theme.fg : Theme.fgSubtle
    readonly property color nameColor: automated || dimmed ? secondaryTextColor : Theme.fg
    readonly property color subjectColor: automated || dimmed ? secondaryTextColor : unread ? Theme.fg : Theme.fgMuted
    readonly property int nameWeight: unread && !automated ? 600 : 400
    // --row-bg: the row's own fill.
    readonly property color rowFill: showActive ? Theme.surfacePressed : showSelected ? Theme.surfaceSelected : showHover ? Theme.surfaceHover : Theme.islands ? Theme.island : Theme.surface

    hoverEnabled: true
    focusPolicy: Qt.NoFocus // the list holds focus; rows are options of its listbox
    Accessible.role: Accessible.ListItem
    Accessible.name: (unread ? qsTr("Unread. ") : "") + row.from + ", " + row.subject
        + (status === "failed" || status === "notSent" ? qsTr(". Not sent") : status === "sending" ? qsTr(". Sending")
            : status === "countdown" ? qsTr(". Sending soon") : status === "queued" ? qsTr(". Queued") : status === "draft" ? qsTr(". Draft")
            : status === "waiting" ? qsTr(". Waiting for sign-in") : status === "noReply" ? qsTr(". No reply yet") : "")
    Accessible.description: row.exactTime
    Accessible.selected: multiselect ? checked : highlighted

    background: Rectangle {
        radius: Theme.radiusMd
        color: row.lifted || row.raised || row.showHover || row.showSelected || row.showActive ? row.rowFill : "transparent"
        StateFade on color { instant: () => row.lifted || row.raised || row.showHover || row.showActive || row.showSelected }
        // A row that the list moves up passes over the others: 0 4px 12px -4px under its fill.
        Loader {
            anchors.fill: parent
            z: -1
            active: row.raised
            sourceComponent: BoxShadow {
                // A ShaderEffect resolves its shader against the file that makes it, not its own.
                fragmentShader: Qt.resolvedUrl("../foundation/shaders/boxshadow.frag.qsb")
                shadow: ({ x: 0, y: 4, blur: 12, spread: -4, color: Oklch.color(0, 0, 0, 0.5) })
                radius: Theme.radiusMd
            }
        }
    }

    // The list moved the row: it slides from `dy` px away (from its old place) to its own place on
    // the smooth spring, on the render thread; the row is where the list put it all along. A row
    // that moves up is raised over the rows it passes. Reduced motion: it is in place at once.
    property bool raised: false
    property real slideStartedAt: 0
    property real slideFromY: 0
    function slideFrom(dy) {
        if (Theme.motionScale === 0 || dy === 0) return
        // A second move while one runs starts from where the row is now.
        const now = slide.running ? Motion.value(slideFromY, 0, slide.curve, slideStartedAt, slide.duration) : 0
        slide.stop()
        slideFromY = dy + now
        slideStartedAt = Date.now()
        raised = slideFromY > 0
        if (raised) {
            restZ = z
            z = 2
        }
        slide.start()
    }
    // The row at rest at once: no slide and no status fade (a list that pools or reuses it).
    function stopSlide() {
        slide.stop()
        settleSlide()
        statusFade.stop()
        shownStatus = status
        statusShade.opacity = 1
    }
    property real restZ: 0
    function settleSlide() {
        background.y = topInset
        contentItem.y = topPadding
        accountBar.y = Qt.binding(() => accountBar.restY)
        if (raised) z = restZ
        raised = false
    }
    ParallelAnimation {
        id: slide
        readonly property int duration: Theme.spring.smooth.duration * Theme.motionScale
        readonly property var curve: Theme.spring.smooth.curve
        YAnimator { target: row.background; from: row.topInset + row.slideFromY; to: row.topInset; duration: slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: slide.curve }
        YAnimator { target: row.contentItem; from: row.topPadding + row.slideFromY; to: row.topPadding; duration: slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: slide.curve }
        YAnimator { target: accountBar; from: accountBar.restY + row.slideFromY; to: accountBar.restY; duration: slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: slide.curve }
        onFinished: row.settleSlide()
    }

    // The Bar style: 3 px in the account's color, 8 px left of the row's fill (in the 12 px inset),
    // 7 px from the top and bottom (10 px in Comfortable). Hover, selection and press never touch it.
    Rectangle {
        id: accountBar
        objectName: "rowAccountBar"
        readonly property int restY: row.comfortable ? 10 : 7
        visible: row.accountStyle === "bar" && !row.oneAccount
        x: row.leftInset - 8
        y: restY
        width: 3
        height: row.height - 2 * restY
        radius: 1.5
        color: Theme.accountColor(row.account)
    }

    // The dot and the checkbox crossfade over duration-fast, with no width change.
    leadItems: [
        Rectangle {
            visible: row.unread && opacity > 0
            opacity: row.checkVisible ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.duration.fast * Theme.motionScale } }
            anchors.centerIn: parent
            width: 8
            height: 8
            radius: 4
            color: Theme.accentSolid
        },
        // Loaded only in multi-select and under the pointer, so a normal list row stays light
        // (docs/adr/0004).
        Loader {
            id: checkSlot
            anchors.centerIn: parent
            active: row.checkVisible
            sourceComponent: checkMark
        }
    ]

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onPressedChanged: if (pressed) {
            row.clickModifiers = point.modifiers
            row.pressInCheck = row.inCheckArea(row, point.position.x, point.position.y)
        }
    }

    // The checkbox area: the lead column, with the row's inset before it and half the gap after
    // it, the row's full height, while the checkbox shows. A drag that starts here checks rows;
    // the rest of the row is free for other drags.
    function inCheckArea(item, x, y) {
        if (!checkSlot.item) return false
        const p = mapFromItem(item, x, y)
        const lead = checkSlot.parent
        const end = lead.mapToItem(row, lead.width + spacing / 2, 0).x
        return p.y >= 0 && p.y < height && p.x >= leftInset && p.x < end
    }

    avatarComponent: avatar

    senderItems: [
        Label {
            // Shrinks with an ellipsis when the column is short; never grows.
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: Math.ceil(implicitWidth)
            style: Theme.text.row
            font.weight: row.nameWeight
            color: row.nameColor
            opacity: row.textOpacity
            elide: Text.ElideRight
            text: row.from
        },
        Label {
            visible: row.count > 1
            Layout.leftMargin: 6
            style: Theme.text.caption
            color: row.secondaryTextColor
            opacity: row.textOpacity
            font.features: { "tnum": 1 }
            text: row.count
        },
        Item { Layout.fillWidth: true }
    ]

    // As CSS: the snippet keeps at least 6ch plus its 6 px margin; when the status, the
    // whole subject and that much snippet do not fit, the snippet wraps to the hidden
    // second line. In whole pixels, as the layout gives them: the subject's width rounds
    // up (Label), the snippet's minimum rounds down.
    readonly property int snippetMinimum: Math.floor(6 * rowMetrics.ch)
    readonly property int statusWidth: statusSlot.active ? Math.ceil(statusSlot.implicitWidth) + 6 : 0
    readonly property bool snippetFits: row.snippet !== "" && statusWidth + Math.ceil(subjectLabel.implicitWidth) + 6 + snippetMinimum <= subjectCellWidth

    // The status the slot shows: during a crossfade, the one before until it has faded out.
    property string shownStatus: ""
    readonly property var sendStatuses: ["countdown", "sending", "queued", "notSent"]
    property bool statusReady: false
    Component.onCompleted: {
        shownStatus = status
        statusReady = true
    }
    onStatusChanged: {
        if (!statusReady) return
        statusFade.stop()
        if (!statusMotion || (!sendStatuses.includes(status) && !sendStatuses.includes(shownStatus))) {
            shownStatus = status
            statusShade.opacity = 1
            return
        }
        statusFade.start()
    }
    SequentialAnimation {
        id: statusFade
        OpacityAnimator {
            target: statusShade
            from: 1
            to: 0
            duration: statusSlot.active ? 120 : 0
        }
        ScriptAction { script: row.shownStatus = row.status }
        OpacityAnimator {
            target: statusShade
            from: 0
            to: 1
            duration: 200
        }
    }

    subjectItems: [
        StyleMetrics {
            id: rowMetrics
            style: Theme.text.row
        },
        // .hb-thread__status: margin-right 6px; never shrinks.
        Item {
            id: statusSlot
            readonly property bool active: ["sending", "draft", "noReply", "countdown", "queued", "notSent"].includes(row.shownStatus)
            opacity: row.textOpacity
            visible: active
            implicitWidth: statusContent.implicitWidth
            implicitHeight: statusContent.implicitHeight
            Layout.rightMargin: 6
            Item {
                id: statusShade
                anchors.fill: parent
                Loader {
                    id: statusContent
                    anchors.verticalCenter: parent.verticalCenter
                    active: statusSlot.active
                    sourceComponent: ({ sending: row.live ? sending : stillSending, noReply: noReply, draft: draft,
                                        countdown: countdown, queued: queued, notSent: notSent })[row.shownStatus] ?? null
                }
            }
        },
        Label {
            id: subjectLabel
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: Math.ceil(implicitWidth)
            style: Theme.text.row
            font.weight: row.nameWeight
            color: row.subjectColor
            opacity: row.textOpacity
            elide: Text.ElideRight
            text: row.subject
        },
        Label {
            visible: row.snippetFits
            Layout.fillWidth: true
            Layout.preferredWidth: 0 // flex-basis 0: the snippet takes what the subject leaves
            Layout.minimumWidth: row.snippetMinimum
            Layout.leftMargin: 6
            style: Theme.text.row
            color: row.secondaryTextColor
            opacity: row.textOpacity
            elide: Text.ElideRight
            text: row.snippet
        },
        Item {
            visible: !row.snippetFits
            Layout.fillWidth: true
        }
    ]

    metaItems: [
        Icon {
            visible: row.attachment
            name: "paperclip"
            size: 13
            color: Theme.fgSubtle
            opacity: row.textOpacity
        },
        Icon {
            objectName: "rowStar"
            visible: row.starred
            name: "star-fill"
            size: 13
        },
        AccountMark {
            objectName: "rowAccountDot"
            visible: row.accountStyle === "dot"
            tone: row.account
            dotSize: 6
            opacity: row.oneAccount ? 0 : 1
        },
        AccountMark {
            objectName: "rowAccountIcon"
            visible: row.accountStyle === "icon"
            tone: row.account
            glyph: true
            iconPath: row.accountIconPath
            letter: row.accountLetter
            opacity: row.oneAccount ? 0 : 1
        },
        // .hb-thread__time--waiting: an alert icon 4 px before "Sign in", in warning.
        Icon {
            visible: row.status === "waiting"
            Layout.rightMargin: -4 // .hb-thread__meta gap 8 px; the icon sits 4 px from its text
            name: "alert"
            size: 12
            color: Theme.warning
        },
        MailTimestamp {
            exactTime: row.status === "failed" || row.status === "waiting" ? "" : row.exactTime
            // .hb-thread__time: min-width 38px, right-aligned; the list's widest in the Icon style.
            Layout.minimumWidth: row.accountStyle === "icon" ? Math.max(row.timeWidth, row.timeColumnWidth) : row.timeWidth
            horizontalAlignment: Text.AlignRight
            opacity: row.textOpacity
            style: Theme.text.caption
            // Failed: "Not sent" in danger at 500 replaces the time; waiting: "Sign in" in warning.
            font.weight: row.status === "failed" || row.status === "waiting" ? 500 : 400
            color: row.status === "failed" ? Theme.danger : row.status === "waiting" ? Theme.warning
                : row.unread ? Theme.fg : row.secondaryTextColor
            font.features: { "tnum": 1 }
            text: row.status === "failed" ? qsTr("Not sent") : row.status === "waiting" ? qsTr("Sign in") : row.time
        }
    ]

    // The multi-select checkbox (.hb-check, 14 px). The row is the option and carries the state
    // for screen readers; the box follows `checked` and only reports the click.
    Component {
        id: checkMark
        Checkbox {
            objectName: "rowCheckbox"
            checkable: false
            checked: row.checked
            focusPolicy: Qt.NoFocus
            text: qsTr("Select thread")
            Accessible.ignored: true
            opacity: 0
            Behavior on opacity { NumberAnimation { duration: Theme.duration.fast * Theme.motionScale } }
            Component.onCompleted: opacity = 1
            onClicked: row.checkClicked()
        }
    }

    Component {
        id: avatar
        Avatar {
            photoSource: row.photoSource
            name: row.from
            size: row.avatarSize
        }
    }

    // .hb-thread__status--sending: a 12 px spinner; "Sending…" under reduced motion.
    Component {
        id: sending
        Spinner {
            size: 12
            color: Theme.fgSubtle
            label: qsTr("Sending…")
        }
    }
    // Sending while the light's loop is capped: the send glyph, still.
    Component {
        id: stillSending
        Icon {
            objectName: "stillSendingStatus"
            name: "send"
            size: 12
            color: Theme.fgSubtle
        }
    }
    // The undo window: a clock and the seconds left (tabular, at least 2.5ch), or the clock alone
    // once the time is up.
    Component {
        id: countdown
        RowLayout {
            objectName: "countdownStatus"
            spacing: 4
            Icon {
                name: "clock"
                size: 12
                stroke: 2
                color: Theme.fgSubtle
            }
            Label {
                objectName: "countdownSeconds"
                visible: row.seconds >= 0
                Layout.minimumWidth: Math.ceil(2.5 * secondsMetrics.ch)
                style: Theme.text.labelSm
                color: Theme.fgSubtle
                font.features: { "tnum": 1 }
                text: qsTr("%1s").arg(row.seconds)
                Accessible.ignored: true
                StyleMetrics {
                    id: secondsMetrics
                    style: Theme.text.labelSm
                }
            }
        }
    }
    // Waiting for the connection: a still clock.
    Component {
        id: queued
        Icon {
            objectName: "queuedStatus"
            name: "clock"
            size: 12
            stroke: 2
            color: Theme.fgSubtle
        }
    }
    // Not sent: an alert, in danger.
    Component {
        id: notSent
        Icon {
            objectName: "notSentStatus"
            name: "alert"
            size: 12
            stroke: 2
            color: Theme.danger
        }
    }

    // "No reply yet": a bell and the words in warning, as the draft status.
    Component {
        id: noReply
        RowLayout {
            objectName: "noReplyStatus"
            spacing: 4
            Icon {
                name: "bell"
                size: 12
                color: Theme.warning
            }
            Label {
                style: Theme.text.labelSm
                color: Theme.warning
                text: qsTr("No reply yet")
            }
        }
    }

    // .hb-thread__status--draft: 500 12px/16px, fg-subtle.
    Component {
        id: draft
        Label {
            style: Theme.text.labelSm
            color: Theme.fgSubtle
            text: qsTr("Draft")
        }
    }
}
