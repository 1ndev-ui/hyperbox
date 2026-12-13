import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Hyperbox.Ui

// The README banner, as the brand artboard "Hyperbox brand · hand-off" says (docs/brand/README.md):
// the wordmark in Space Grotesk 700 at -4.5 %, the icon 1.6 x the font size, the gap 0.45 x;
// the slogan in Space Grotesk, the rest in Geist. Under it the app window: the README's inbox
// screenshot (Readme.qml), so capture that first. Drawn at 2x for HiDPI:
//   hb capture crates/app/tests/capture/ReadmeBanner.qml $PWD/docs/images/banner-dark.png 2560 1440 dark
Rectangle {
    id: banner
    readonly property real u: width / 1280
    readonly property real word: 76 * u
    readonly property string shot: Qt.resolvedUrl("../../../../docs/images/" + (Theme.current === "light" ? "light" : "dark") + "-inbox.png")
    color: Theme.canvas

    FontLoader { id: grotesk; source: Qt.resolvedUrl("../../../../docs/brand/SpaceGrotesk-Bold.ttf") }

    // A low indigo light behind the lockup and the window, as the brand's share card.
    Shape {
        anchors.fill: parent
        ShapePath {
            strokeWidth: -1
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: banner.width / 2; centerY: banner.height * 0.45
                centerRadius: banner.width * 0.42
                focalX: centerX; focalY: centerY
                GradientStop { position: 0; color: Qt.alpha(Theme.accent, Theme.current === "light" ? 0.14 : 0.26) }
                GradientStop { position: 1; color: Qt.alpha(Theme.accent, 0) }
            }
            PathRectangle { width: banner.width; height: banner.height }
        }
    }

    // The app window under the lockup, cut by the banner's foot.
    Item {
        id: frame
        anchors.horizontalCenter: parent.horizontalCenter
        y: 318 * banner.u
        width: 1040 * banner.u; height: width * 900 / 1440
        RectangularShadow {
            anchors.fill: parent
            radius: 14 * banner.u
            blur: 60 * banner.u
            spread: 0
            color: Qt.alpha("black", Theme.current === "light" ? 0.18 : 0.6)
            offset.y: 20 * banner.u
        }
        Rectangle {
            id: mask
            anchors.fill: parent
            radius: 14 * banner.u
            visible: false
            layer.enabled: true
        }
        Image {
            anchors.fill: parent
            source: banner.shot
            mipmap: true
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: mask }
        }
        Rectangle {
            anchors.fill: parent
            radius: 14 * banner.u
            color: "transparent"
            border.width: Math.max(1, banner.u)
            border.color: Theme.lineStrong
        }
    }
    Rectangle { // the foot fades into the canvas
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 200 * banner.u
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Theme.canvas, 0) }
            GradientStop { position: 1; color: Theme.canvas }
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 70 * banner.u
        spacing: 28 * banner.u
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 0.45 * banner.word
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: Qt.resolvedUrl("../../../desktop/data/icons/hicolor/512x512/apps/email.hyperbox.Hyperbox.png")
                width: 1.6 * banner.word; height: width
                mipmap: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "hyperbox"
                color: Theme.fg
                font { family: grotesk.font.family; weight: 700; pixelSize: banner.word; letterSpacing: -0.045 * banner.word }
                renderType: Text.QtRendering
            }
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 12 * banner.u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Hyper fast email client for the modern human, written in Rust."
                color: Theme.fg
                font { family: grotesk.font.family; weight: 700; pixelSize: 28 * banner.u; letterSpacing: -0.02 * 28 * banner.u }
                renderType: Text.QtRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Free and open source. For Linux and macOS."
                color: Theme.fgMuted
                font { family: Theme.fontSans; weight: 400; pixelSize: 20 * banner.u }
                renderType: Text.QtRendering
            }
        }
    }
}
