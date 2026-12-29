// ╭──────────────────────────────────────────────────────────────────────────╮
// │                                                                          │
// │   S E T T I N G S   H E R O                                              │
// │   settings page heading                                                  │
// │                                                                          │
// │   github.com/andreumassanet/impasto                                      │
// │                                                                          │
// ╰──────────────────────────────────────────────────────────────────────────╯

import QtQuick
import QtQuick.Layouts

import "../theme"

// Settings page header: mark and name, left-aligned, a step larger than the
// group headings.
RowLayout {
    id: root

    property string icon: ""
    property string title: ""
    property string blurb: ""

    spacing: 10

    Text {
        Layout.leftMargin: 4
        Layout.alignment: Qt.AlignVCenter
        text: root.icon
        font.family: Theme.fontMono
        font.pixelSize: 17
        color: Theme.accent
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2

        Text {
            Layout.fillWidth: true
            text: root.title
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeLarge
            font.weight: Font.DemiBold
            color: Theme.text
        }

        Text {
            Layout.fillWidth: true
            visible: root.blurb !== ""
            text: root.blurb
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
        }
    }
}
