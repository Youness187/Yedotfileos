// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E T T I N G   S L I D E R                                            │
// │   a number you drag, with the number on it                               │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import Quickshell
import QtQuick.Layouts
import QtQuick.Controls

import "../theme"

// A setting row with a continuous value (a height, a radius, a blur): the
// name on the left, the track and its figure on the same line at the right.
//
// Clicking the figure turns it into a field for an exact number: Enter
// commits, Escape cancels, arrows step. The mouse wheel steps too, over the
// track only, so scrolling the page never changes a value.
//
// The track is drawn here; the Controls slider on top is invisible and only
// supplies the drag behaviour.
Item {
    id: root

    property string label: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property int decimals: 0
    property string unit: ""

    // Overridable, e.g. a blur of zero reads "Off".
    property string reading:
        `${root.value.toFixed(root.decimals)}${root.unit}`

    // Same meaning as in `SettingRow`.
    property bool locked: false
    property string reason: ""

    signal moved(real value)

    Layout.fillWidth: true
    implicitHeight: Math.max(48, body.implicitHeight + 16)
    opacity: root.locked ? 0.55 : 1

    Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }

    SettingDivider {}

    RowLayout {
        id: body

        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 12

        SettingLabel {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            label: root.label
            locked: root.locked
            reason: root.reason
        }

        Item {
            id: sliderBox

            Layout.preferredWidth: 240
            Layout.preferredHeight: Theme.isMaterial3 ? 28 : 24
            Layout.alignment: Qt.AlignVCenter
            enabled: !root.locked

            readonly property bool glassy: Theme.styleIn(QsWindow.window) !== "classic"
            readonly property bool m3: Theme.isMaterial3
            readonly property bool t3: Theme.isT3Code
            readonly property bool oled: Theme.isOled
            readonly property bool win11: Theme.isWindows11
            readonly property bool mac: Theme.isMacOS
            readonly property real handleX: width * slider.position
            readonly property real m3HandleW: slider.pressed ? 6 : 4
            readonly property real m3Gap: 4

            // Material 3 Expressive segmented track (active + gap + vertical handle + gap + inactive + end-stop dot).
            Item {
                anchors.fill: parent
                visible: sliderBox.m3

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: 12
                    width: Math.max(0, sliderBox.handleX - sliderBox.m3HandleW / 2 - sliderBox.m3Gap)
                    radius: 6
                    color: Theme.accent
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: Math.min(parent.width, sliderBox.handleX + sliderBox.m3HandleW / 2 + sliderBox.m3Gap)
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 12
                    radius: 6
                    color: Theme.m3SecondaryContainer

                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 4
                        radius: 2
                        visible: parent.width > 10
                        color: Theme.accent
                    }
                }

                Rectangle {
                    x: sliderBox.handleX - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: sliderBox.m3HandleW
                    height: 24
                    radius: 3
                    color: Theme.accent

                    Behavior on width {
                        NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                    }
                }
            }

            // Standard / macOS / Windows 11 / Spatial / Minimal track.
            Rectangle {
                id: track

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: !sliderBox.m3
                height: (sliderBox.win11 || sliderBox.mac || sliderBox.t3 || sliderBox.oled) ? 4 : 6
                radius: height / 2
                color: sliderBox.oled ? "#000000"
                    : (sliderBox.t3 ? Theme.islandBorder
                        : (sliderBox.win11 ? Theme.m3OutlineVariant
                            : (sliderBox.mac ? (Theme.lightPalette ? Qt.rgba(0, 0, 0, 0.14) : Qt.rgba(1, 1, 1, 0.18))
                                : (sliderBox.glassy ? Qt.rgba(0, 0, 0, 0.34) : Theme.island))))
                border.color: sliderBox.oled ? "#26262e"
                    : ((sliderBox.win11 || sliderBox.mac || sliderBox.t3) ? "transparent" : Theme.borderIn(QsWindow.window))
                border.width: (sliderBox.win11 || sliderBox.mac || sliderBox.t3) ? 0 : 1

                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(0, Math.min(parent.width, parent.width * slider.position))
                    radius: parent.radius
                    color: Theme.accent

                    gradient: Theme.useSpecularChrome && !sliderBox.win11 && !sliderBox.mac
                        ? spatialFillGrad : null

                    Gradient {
                        id: spatialFillGrad
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.accent }
                        GradientStop { position: 1.0; color: Theme.accentHover }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1
                        anchors.leftMargin: parent.radius
                        anchors.rightMargin: parent.radius
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.28)
                        visible: Theme.useSpecularChrome && !sliderBox.win11 && !sliderBox.mac && parent.width > 8
                    }
                }
            }

            // Soft accent halo behind thumb on hover or drag (Spatial / Aurora).
            Rectangle {
                x: track.width * slider.position - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: slider.pressed ? 28 : (slider.hovered ? 24 : 18)
                height: width
                radius: width / 2
                visible: Theme.useAmbientGlow && !sliderBox.m3
                color: Theme.accentGlow
                opacity: slider.pressed ? 0.9 : (slider.hovered ? 0.65 : 0)

                Behavior on width {
                    NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                }
                Behavior on opacity { NumberAnimation { duration: Theme.durationFast } }
            }

            // Crisp shadow under thumb (non-Fluent, non-M3, non-T3, non-OLED).
            Rectangle {
                x: track.width * slider.position - width / 2
                y: thumb.y + 1
                width: thumb.width
                height: width
                radius: width / 2
                visible: !sliderBox.m3 && !sliderBox.win11 && !sliderBox.t3 && !sliderBox.oled
                color: Qt.rgba(0, 0, 0, sliderBox.mac ? 0.28 : 0.35)
            }

            // Windows 11 concentric thumb / T3 Code & OLED ring thumb / macOS white knob / Spatial thumb.
            Rectangle {
                id: thumb

                x: track.width * slider.position - width / 2
                anchors.verticalCenter: parent.verticalCenter
                visible: !sliderBox.m3
                width: (sliderBox.t3 || sliderBox.oled) ? 14
                    : (sliderBox.win11 ? 18
                        : (sliderBox.mac ? 18
                            : (slider.pressed || slider.hovered ? 18 : 14)))
                height: width
                radius: width / 2
                color: sliderBox.oled ? "#000000"
                    : (sliderBox.t3 ? Theme.island
                        : (sliderBox.mac ? "#ffffff"
                            : (sliderBox.win11 ? Theme.surfaceElevated : Theme.accentText)))
                border.color: sliderBox.mac ? Qt.rgba(0, 0, 0, 0.14)
                    : (sliderBox.win11 ? Theme.m3OutlineVariant
                        : (slider.pressed ? Theme.accentHover : Theme.accent))
                border.width: (sliderBox.mac || sliderBox.win11) ? 1
                    : ((sliderBox.t3 || sliderBox.oled) ? 2 : 3)

                Behavior on width {
                    NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                Rectangle {
                    anchors.centerIn: parent
                    visible: sliderBox.win11
                    width: slider.pressed ? 8 : (slider.hovered ? 12 : 10)
                    height: width
                    radius: width / 2
                    color: Theme.accent

                    Behavior on width {
                        NumberAnimation { duration: Theme.durationFast; easing.type: Theme.easing }
                    }
                }
            }

            Slider {
                id: slider

                anchors.fill: parent
                from: root.from
                to: root.to
                stepSize: root.stepSize
                opacity: 0
                onMoved: root.moved(slider.value)
            }

            // One step per notch, mouse only: a touchpad fling would jump
            // many steps.
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse
                onWheel: event => {
                    const direction = event.angleDelta.y > 0 ? 1 : -1
                    root.moved(Math.min(root.to, Math.max(root.from,
                        root.value + direction * root.stepSize)))
                }
            }

            // Dragging breaks a plain binding on `slider.value`; this keeps
            // the track following external changes such as a reset.
            Binding {
                target: slider
                property: "value"
                value: root.value
                when: !slider.pressed
                restoreMode: Binding.RestoreBindingOrValue
            }
        }

        Item {
            id: readingSlot

            property bool editing: false

            Layout.preferredWidth: readingSlot.editing
                ? 72 : Math.max(56, readout.implicitWidth + 18)
            Layout.preferredHeight: 24
            Layout.alignment: Qt.AlignVCenter
            enabled: !root.locked

            // Clamped and snapped to the slider's steps.
            function commit(entered: string): void {
                const parsed = parseFloat(entered.replace(",", "."))
                if (isNaN(parsed))
                    return
                let wanted = Math.min(root.to, Math.max(root.from, parsed))
                if (root.stepSize > 0)
                    wanted = root.from + Math.round(
                        (wanted - root.from) / root.stepSize) * root.stepSize
                wanted = Math.min(root.to, Math.max(root.from, wanted))
                root.moved(wanted)
            }

            function nudge(direction: int): void {
                const wanted = Math.min(root.to, Math.max(root.from,
                    root.value + direction * root.stepSize))
                root.moved(wanted)
                editor.text = wanted.toFixed(root.decimals)
            }

            Rectangle {
                anchors.fill: parent
                visible: !readingSlot.editing
                radius: Theme.radiusPill
                color: readingMouse.containsMouse
                    ? Theme.accentWash : Theme.surfaceHoverIn(QsWindow.window)
                border.color: readingMouse.containsMouse
                    ? Qt.alpha(Theme.accent, 0.55) : Theme.borderIn(QsWindow.window)
                border.width: 1

                Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                Behavior on border.color { ColorAnimation { duration: Theme.durationFast } }

                Text {
                    id: readout

                    anchors.centerIn: parent
                    text: root.reading
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Medium
                    color: readingMouse.containsMouse ? Theme.text : Theme.textMuted

                    Behavior on color { ColorAnimation { duration: Theme.durationFast } }
                }
            }

            MouseArea {
                id: readingMouse

                anchors.fill: parent
                visible: !readingSlot.editing
                hoverEnabled: true
                cursorShape: Qt.IBeamCursor
                onClicked: {
                    readingSlot.editing = true
                    editor.text = root.value.toFixed(root.decimals)
                    editor.forceActiveFocus()
                    editor.selectAll()
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: readingSlot.editing
                radius: Theme.radiusPill
                color: Theme.island
                border.color: Theme.accent
                border.width: 1

                TextInput {
                    id: editor

                    anchors.fill: parent
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.text
                    selectByMouse: true
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    clip: true
                    validator: RegularExpressionValidator {
                        regularExpression: /-?[0-9]*[.,]?[0-9]*/
                    }

                    Keys.onEscapePressed: readingSlot.editing = false
                    Keys.onUpPressed: readingSlot.nudge(1)
                    Keys.onDownPressed: readingSlot.nudge(-1)

                    // Enter or focus loss. Escape has already cleared
                    // `editing`, so it does not commit.
                    onEditingFinished: {
                        if (!readingSlot.editing)
                            return
                        readingSlot.editing = false
                        readingSlot.commit(editor.text)
                    }
                }
            }
        }
    }
}
