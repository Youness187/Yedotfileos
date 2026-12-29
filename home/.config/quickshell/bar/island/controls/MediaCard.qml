// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   M E D I A   C A R D                                                    │
// │   the player, with room for artwork and transport                        │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Widgets

import "../../../theme"
import "../../../services"
import "../../../components"

Card {
    id: root

    // The cover opens the media card; the buttons stay the player's.
    signal panelRequested(string panel)

    readonly property bool liveSpectrum: MediaService.available
        && MediaService.playing
        && Theme.lively
        && SettingsService.islandSpectrum

    Component.onCompleted: MediaService.subscribe()
    Component.onDestruction: MediaService.release()

    // Immersive album-art atmosphere clipped strictly to the card's curve.
    ClippingRectangle {
        anchors.fill: parent
        anchors.margins: -root.padding + Math.max(1, root.border.width)
        radius: Math.max(0, root.radius - root.border.width)
        color: "transparent"

        // Hidden source decoded small for efficient blurred wash.
        Image {
            id: artAtmosphere
            anchors.fill: parent
            source: MediaService.available ? MediaService.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 160
            sourceSize.height: 160
            visible: false
            layer.enabled: Theme.lively && MediaService.available && status === Image.Ready
        }

        MultiEffect {
            anchors.fill: parent
            source: artAtmosphere
            visible: Theme.lively && MediaService.available && artAtmosphere.status === Image.Ready
            autoPaddingEnabled: false
            blurEnabled: true
            blurMax: 36
            blur: 1.0
            saturation: 0.25
            opacity: 0.36
            scale: 1.15
        }

        // Graceful fallback accent glow when no artwork is available.
        Rectangle {
            visible: !MediaService.available || artAtmosphere.status !== Image.Ready
            width: parent.width * 0.72
            height: width
            x: -width * 0.25
            y: -height * 0.35
            radius: width / 2
            color: Theme.accentGlow
            opacity: Theme.lively ? (MediaService.available ? 0.22 : 0.12) : 0
        }

        // Scrim preserves crisp text contrast over bright album covers.
        Rectangle {
            anchors.fill: parent
            visible: MediaService.available && artAtmosphere.status === Image.Ready

            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0.03, 0.04, 0.07, 0.42) }
                GradientStop { position: 1.0; color: Qt.rgba(0.03, 0.04, 0.07, 0.84) }
            }
        }
    }

    // Empty state
    Column {
        anchors.centerIn: parent
        visible: !MediaService.available
        spacing: 8

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 36
            height: 36
            radius: 18
            color: Theme.accentWash
            border.color: Qt.alpha(Theme.accent, 0.24)
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "󰎇"
                font.family: Theme.fontMono
                font.pixelSize: 16
                color: Theme.accentHover
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Tr.t("Nothing playing")
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }
    }

    ColumnLayout {
        anchors.fill: parent
        visible: MediaService.available
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            CoverArt {
                Layout.preferredWidth: 56
                Layout.preferredHeight: 56
                HoverHandler { cursorShape: Qt.PointingHandCursor }

                TapHandler {
                    gesturePolicy: TapHandler.ReleaseWithinBounds
                    onTapped: root.panelRequested("media")
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: MediaService.title
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeMedium
                        font.weight: Font.Bold
                        color: Theme.text
                    }

                    // Live spectrum subscribed only while actively playing and lively.
                    Loader {
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 2
                        active: root.liveSpectrum
                        visible: active
                        sourceComponent: spectrumComp
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: MediaService.artist
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: Theme.textMuted
                }
            }
        }

        Item { Layout.fillHeight: true }

        // Progress, only when the track has a length.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 4
            visible: MediaService.seekable
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.14)

            Rectangle {
                width: MediaService.progress > 0
                    ? Math.max(parent.height, parent.width * MediaService.progress) : 0
                height: parent.height
                radius: parent.radius

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Theme.accent }
                    GradientStop { position: 1.0; color: Theme.accentHover }
                }

                Behavior on width {
                    NumberAnimation { duration: 900; easing.type: Easing.Linear }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: root.clock(MediaService.position)
                visible: MediaService.seekable
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeLabel
                font.features: { "tnum": 1 }
                color: Theme.textMuted
            }

            Item { Layout.fillWidth: true }

            IconButton {
                icon: "󰒮"
                iconSize: 15
                enabled: MediaService.canPrevious
                opacity: MediaService.canPrevious ? 1 : 0.35
                onClicked: MediaService.previous()
            }

            // Crisp circular accent Play/Pause button with subtle hover glow.
            Item {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    anchors.centerIn: parent
                    width: 42
                    height: 42
                    radius: 21
                    color: Theme.accentGlow
                    opacity: Theme.lively ? (playMouse.containsMouse ? 0.62 : (MediaService.playing ? 0.32 : 0)) : 0

                    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    scale: playMouse.pressed ? 0.93 : (playMouse.containsMouse ? 1.06 : 1.0)
                    border.color: Qt.alpha(Theme.accentHover, 0.85)
                    border.width: 1

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.accentHover }
                        GradientStop { position: 1.0; color: Theme.accent }
                    }

                    Behavior on scale { NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing } }

                    Text {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: MediaService.playing ? 0 : 1
                        text: MediaService.playing ? "󰏤" : "󰐊"
                        font.family: Theme.fontMono
                        font.pixelSize: 17
                        color: Theme.accentText
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: MediaService.canToggle
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaService.toggle()
                    }
                }
            }

            IconButton {
                icon: "󰒭"
                iconSize: 15
                enabled: MediaService.canNext
                opacity: MediaService.canNext ? 1 : 0.35
                onClicked: MediaService.next()
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.clock(MediaService.length)
                visible: MediaService.seekable
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeLabel
                font.features: { "tnum": 1 }
                color: Theme.textMuted
            }
        }
    }

    Component {
        id: spectrumComp

        Spectrum {
            height: 14
            barWidth: 2
            barSpacing: 2
            minimum: 2
            active: MediaService.playing
            barColor: Theme.accentHover

            Component.onCompleted: CavaService.subscribe()
            Component.onDestruction: CavaService.release()
        }
    }

    function clock(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds))
        const minutes = Math.floor(total / 60)
        const remainder = total % 60
        return `${minutes}:${remainder < 10 ? "0" : ""}${remainder}`
    }
}
