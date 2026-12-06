import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtQuick.Dialogs 1.3

ApplicationWindow {
    id: win
    width: 1100; height: 680; visible: true; title: "Torrix"
    minimumWidth: 760; minimumHeight: 420
    readonly property color bg: "#0d1020"; readonly property color panel: "#151a2e"
    readonly property color panel2: "#1b2140"; readonly property color line: "#262d4d"
    readonly property color fg: "#e8ebf7"; readonly property color mute: "#8a93b5"
    readonly property color acc: "#6f86ff"; readonly property color ok: "#37d39a"
    color: bg
    property int cur: -1

    component Btn: Button {
        id: b
        property bool primary: false
        implicitHeight: 34
        contentItem: Text { text: b.text; color: b.enabled ? "#fff" : win.mute; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 13 }
        background: Rectangle { radius: 9; color: b.primary ? win.acc : win.panel2; border.color: b.hovered ? win.acc : win.line; opacity: b.enabled ? 1 : 0.45 }
    }

    FileDialog { id: fd; nameFilters: ["Torrent files (*.torrent)"]; onAccepted: ses.addFile(fileUrl) }

    Popup {
        id: dlg; modal: true; anchors.centerIn: parent; width: 480; padding: 20
        background: Rectangle { color: win.panel; radius: 14; border.color: win.line }
        ColumnLayout { anchors.fill: parent; spacing: 12
            Text { text: "Add torrent"; color: win.fg; font.pixelSize: 17; font.bold: true }
            ScrollView { Layout.fillWidth: true; Layout.preferredHeight: 90
                TextArea { id: mag; color: win.fg; wrapMode: Text.Wrap; placeholderText: "Paste a magnet link"; placeholderTextColor: win.mute
                    background: Rectangle { color: win.panel2; radius: 8; border.color: win.line } } }
            RowLayout { Layout.fillWidth: true
                Btn { text: "Open .torrent file"; onClicked: { dlg.close(); fd.open() } }
                Item { Layout.fillWidth: true }
                Btn { text: "Cancel"; onClicked: dlg.close() }
                Btn { text: "Add"; primary: true; onClicked: { ses.addMagnet(mag.text); mag.text = ""; dlg.close() } }
            }
        }
    }

    ColumnLayout { anchors.fill: parent; spacing: 0
        Rectangle { Layout.fillWidth: true; height: 56; color: win.panel
            RowLayout { anchors.fill: parent; anchors.margins: 12; spacing: 8
                Text { text: "Torrix"; color: win.fg; font.pixelSize: 18; font.bold: true; Layout.rightMargin: 10 }
                Btn { text: "Add torrent"; primary: true; onClicked: dlg.open() }
                Btn { text: "Resume"; enabled: win.cur >= 0; onClicked: ses.resume(win.cur) }
                Btn { text: "Pause"; enabled: win.cur >= 0; onClicked: ses.pause(win.cur) }
                Btn { text: "Remove"; enabled: win.cur >= 0; onClicked: { ses.remove(win.cur); win.cur = -1 } }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: win.line }
        Rectangle { Layout.fillWidth: true; height: 34; color: win.bg
            RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                Text { text: "Name"; color: win.mute; Layout.fillWidth: true; font.pixelSize: 12 }
                Text { text: "Size"; color: win.mute; Layout.preferredWidth: 90; font.pixelSize: 12 }
                Text { text: "Progress"; color: win.mute; Layout.preferredWidth: 150; font.pixelSize: 12 }
                Text { text: "Status"; color: win.mute; Layout.preferredWidth: 110; font.pixelSize: 12 }
                Text { text: "Down"; color: win.mute; Layout.preferredWidth: 90; font.pixelSize: 12 }
                Text { text: "Up"; color: win.mute; Layout.preferredWidth: 90; font.pixelSize: 12 }
                Text { text: "ETA"; color: win.mute; Layout.preferredWidth: 70; font.pixelSize: 12 }
            }
        }
        ListView { id: list; Layout.fillWidth: true; Layout.fillHeight: true; model: ses; clip: true
            ScrollBar.vertical: ScrollBar {}
            delegate: Rectangle { width: list.width; height: 44; color: index === win.cur ? "#1f2850" : (hov.hovered ? win.panel : "transparent")
                HoverHandler { id: hov }
                TapHandler { onTapped: win.cur = index }
                RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                    Text { text: name; color: win.fg; elide: Text.ElideRight; Layout.fillWidth: true; font.pixelSize: 13; font.weight: Font.Medium }
                    Text { text: size; color: win.fg; Layout.preferredWidth: 90; font.pixelSize: 13 }
                    Rectangle { Layout.preferredWidth: 150; height: 18; radius: 9; color: win.panel2
                        Rectangle { width: parent.width * progress; height: parent.height; radius: 9; color: paused ? win.mute : (progress >= 1 ? win.ok : win.acc) }
                        Text { anchors.centerIn: parent; text: Math.floor(progress * 100) + "%"; color: "#fff"; font.pixelSize: 11; font.bold: true } }
                    Text { text: state; color: state === "Error" ? "#ff6b84" : win.mute; Layout.preferredWidth: 110; font.pixelSize: 13 }
                    Text { text: down; color: win.ok; Layout.preferredWidth: 90; font.pixelSize: 13 }
                    Text { text: up; color: "#ffa65a"; Layout.preferredWidth: 90; font.pixelSize: 13 }
                    Text { text: eta; color: win.mute; Layout.preferredWidth: 70; font.pixelSize: 13 }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.line }
            }
            Text { anchors.centerIn: parent; visible: list.count === 0; color: win.mute; text: "No torrents yet. Add a magnet link or .torrent file." }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: win.line }
        Rectangle { Layout.fillWidth: true; height: 34; color: win.panel
            RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 18
                Item { Layout.fillWidth: true }
                Text { text: "Down  " + ses.downRate; color: win.fg; font.pixelSize: 13 }
                Text { text: "Up  " + ses.upRate; color: win.fg; font.pixelSize: 13 }
            }
        }
    }
}
