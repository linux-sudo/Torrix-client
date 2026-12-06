import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtQuick.Dialogs 1.3

ApplicationWindow {
    id: win
    width: 1200; height: 740; visible: true; title: "Torrix"; minimumWidth: 880; minimumHeight: 500
    property bool dark: true
    property string filter: "all"
    property string tab: "General"
    property int cur: -1
    property var dlist: []
    readonly property color bg: dark ? "#0b0e1a" : "#f2f4fa"
    readonly property color panel: dark ? "#141932" : "#ffffff"
    readonly property color panel2: dark ? "#1b2142" : "#eceff7"
    readonly property color line: dark ? "#262d4d" : "#dde1ee"
    readonly property color fg: dark ? "#e8ebf7" : "#161a26"
    readonly property color mute: dark ? "#8a93b5" : "#6b7388"
    readonly property color acc: dark ? "#7389ff" : "#3b5bfd"
    readonly property color accSoft: dark ? "#222b5c" : "#e4e9ff"
    readonly property color ok: dark ? "#37d39a" : "#17a36a"
    color: bg
    Component.onCompleted: dark = ses.settings().dark
    onCurChanged: refresh()
    onTabChanged: refresh()
    function refresh() { dlist = cur >= 0 ? ses.details(cur, tab) : [] }
    Timer { interval: 1000; repeat: true; running: win.cur >= 0; onTriggered: win.refresh() }

    component Btn: Button {
        id: b
        property bool primary: false
        implicitHeight: 34; leftPadding: 14; rightPadding: 14
        contentItem: Text { text: b.text; color: b.primary ? "#fff" : win.fg; opacity: b.enabled ? 1 : 0.4; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 13 }
        background: Rectangle { radius: 10; color: b.primary ? win.acc : win.panel2; border.color: b.hovered ? win.acc : win.line; opacity: b.enabled ? 1 : 0.5 }
    }
    component Opt: RowLayout {
        property string label
        default property alias content: slot.data
        Layout.fillWidth: true; spacing: 12
        Text { text: label; color: win.fg; font.pixelSize: 13; Layout.fillWidth: true; wrapMode: Text.Wrap }
        Row { id: slot; spacing: 8 }
    }
    component SideItem: Rectangle {
        property string key; property string label
        Layout.fillWidth: true; height: 34; radius: 9
        color: win.filter === key ? win.accSoft : (ma.containsMouse ? win.panel2 : "transparent")
        RowLayout { anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
            Text { text: label; color: win.filter === key ? win.acc : win.fg; Layout.fillWidth: true; elide: Text.ElideRight; font.pixelSize: 13; font.weight: win.filter === key ? Font.DemiBold : Font.Normal }
            Text { text: ses.counts[key] || 0; color: win.mute; font.pixelSize: 12 }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: win.filter = key }
    }

    FileDialog { id: fdTorrent; nameFilters: ["Torrent files (*.torrent)"]; onAccepted: ses.addFile(fileUrl) }
    FileDialog { id: fdFolder; selectFolder: true; onAccepted: fPath.text = decodeURIComponent(fileUrl.toString().replace(/^file:\/{2,3}/, "")) }

    Popup {   // add torrent
        id: addDlg; modal: true; anchors.centerIn: parent; width: 500; padding: 20
        background: Rectangle { color: win.panel; radius: 16; border.color: win.line }
        ColumnLayout { anchors.fill: parent; spacing: 12
            Text { text: "Add torrent"; color: win.fg; font.pixelSize: 18; font.bold: true }
            TextArea { id: mag; Layout.fillWidth: true; Layout.preferredHeight: 84; color: win.fg; wrapMode: Text.Wrap; placeholderText: "Paste a magnet link"; placeholderTextColor: win.mute
                background: Rectangle { color: win.panel2; radius: 10; border.color: win.line } }
            Opt { label: "Category"; ComboBox { id: addCat; width: 180; model: ["None"].concat(ses.categories) } }
            RowLayout { Layout.fillWidth: true
                Btn { text: "Open .torrent file"; onClicked: { addDlg.close(); fdTorrent.open() } }
                Item { Layout.fillWidth: true }
                Btn { text: "Cancel"; onClicked: addDlg.close() }
                Btn { text: "Add"; primary: true; onClicked: { ses.addMagnet(mag.text, addCat.currentIndex > 0 ? addCat.currentText : ""); mag.text = ""; addDlg.close() } }
            }
        }
    }
    Popup {   // new category
        id: catDlg; modal: true; anchors.centerIn: parent; width: 340; padding: 20
        background: Rectangle { color: win.panel; radius: 16; border.color: win.line }
        ColumnLayout { anchors.fill: parent; spacing: 12
            Text { text: "New category"; color: win.fg; font.pixelSize: 16; font.bold: true }
            TextField { id: catName; Layout.fillWidth: true; placeholderText: "e.g. Linux ISOs"; onAccepted: ok2.clicked() }
            RowLayout { Item { Layout.fillWidth: true }
                Btn { text: "Cancel"; onClicked: catDlg.close() }
                Btn { id: ok2; text: "Create"; primary: true; onClicked: { ses.addCategory(catName.text); catName.text = ""; catDlg.close() } } }
        }
    }
    Popup {   // settings
        id: setDlg; modal: true; anchors.centerIn: parent; width: Math.min(720, win.width - 40); height: Math.min(520, win.height - 40); padding: 0
        background: Rectangle { color: win.panel; radius: 16; border.color: win.line }
        function load() {
            var c = ses.settings()
            fPath.text = c.savePath; sDl.value = c.dlLimit; sUl.value = c.ulLimit; sPort.value = c.port; sConn.value = c.maxConn
            swUpnp.checked = c.upnp; swDht.checked = c.dht; swLsd.checked = c.lsd; sMaxDl.value = c.maxDl; sMaxSeed.value = c.maxSeed
            cEnc.currentIndex = c.enc; cProxy.currentIndex = c.proxyType; fHost.text = c.proxyHost; sPPort.value = c.proxyPort; swDark.checked = c.dark
        }
        onAboutToShow: load()
        RowLayout { anchors.fill: parent; spacing: 0
            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 170; color: win.panel2; radius: 16
                ColumnLayout { anchors.fill: parent; anchors.margins: 12; spacing: 4
                    Text { text: "Settings"; color: win.fg; font.pixelSize: 18; font.bold: true; Layout.bottomMargin: 10 }
                    Repeater { model: ["Downloads", "Speed", "Connection", "BitTorrent", "Privacy", "Appearance"]
                        delegate: Rectangle { Layout.fillWidth: true; height: 34; radius: 9; color: pages.currentIndex === index ? win.accSoft : "transparent"
                            Text { anchors.verticalCenter: parent.verticalCenter; x: 12; text: modelData; color: pages.currentIndex === index ? win.acc : win.fg; font.pixelSize: 13 }
                            MouseArea { anchors.fill: parent; onClicked: pages.currentIndex = index } } }
                    Item { Layout.fillHeight: true }
                }
            }
            ColumnLayout { Layout.fillWidth: true; Layout.fillHeight: true; Layout.margins: 20; spacing: 14
                StackLayout { id: pages; Layout.fillWidth: true; Layout.fillHeight: true
                    ColumnLayout { spacing: 14; Layout.alignment: Qt.AlignTop
                        Opt { label: "Default save folder"; TextField { id: fPath; width: 230 } Btn { text: "Browse"; onClicked: fdFolder.open() } }
                        Text { text: "Torrents are saved to this folder and restored when you reopen Torrix."; color: win.mute; font.pixelSize: 12; Layout.fillWidth: true; wrapMode: Text.Wrap }
                        Item { Layout.fillHeight: true } }
                    ColumnLayout { spacing: 14
                        Opt { label: "Download limit (KiB/s, 0 = unlimited)"; SpinBox { id: sDl; from: 0; to: 10000000; editable: true } }
                        Opt { label: "Upload limit (KiB/s, 0 = unlimited)"; SpinBox { id: sUl; from: 0; to: 10000000; editable: true } }
                        Item { Layout.fillHeight: true } }
                    ColumnLayout { spacing: 14
                        Opt { label: "Listening port"; SpinBox { id: sPort; from: 1024; to: 65535; editable: true } }
                        Opt { label: "Max connections"; SpinBox { id: sConn; from: 10; to: 5000; editable: true } }
                        Opt { label: "UPnP / NAT-PMP port forwarding"; Switch { id: swUpnp } }
                        Item { Layout.fillHeight: true } }
                    ColumnLayout { spacing: 14
                        Opt { label: "DHT (find peers without a tracker)"; Switch { id: swDht } }
                        Opt { label: "Local peer discovery"; Switch { id: swLsd } }
                        Opt { label: "Encryption"; ComboBox { id: cEnc; width: 200; model: ["Prefer encrypted", "Require encrypted", "Disable"] } }
                        Opt { label: "Max active downloads"; SpinBox { id: sMaxDl; from: 1; to: 100; editable: true } }
                        Opt { label: "Max active seeds"; SpinBox { id: sMaxSeed; from: 0; to: 100; editable: true } }
                        Item { Layout.fillHeight: true } }
                    ColumnLayout { spacing: 14
                        Opt { label: "Proxy type"; ComboBox { id: cProxy; width: 160; model: ["None", "SOCKS5", "HTTP"] } }
                        Opt { label: "Proxy host"; TextField { id: fHost; width: 200 } }
                        Opt { label: "Proxy port"; SpinBox { id: sPPort; from: 1; to: 65535; editable: true } }
                        Text { text: "A proxy or VPN hides your IP address from other peers."; color: win.mute; font.pixelSize: 12 }
                        Item { Layout.fillHeight: true } }
                    ColumnLayout { spacing: 14
                        Opt { label: "Dark mode"; Switch { id: swDark } }
                        Item { Layout.fillHeight: true } }
                }
                RowLayout { Layout.fillWidth: true; Item { Layout.fillWidth: true }
                    Btn { text: "Cancel"; onClicked: setDlg.close() }
                    Btn { text: "Save"; primary: true; onClicked: {
                        ses.applySettings({ savePath: fPath.text, dlLimit: sDl.value, ulLimit: sUl.value, port: sPort.value, maxConn: sConn.value,
                            upnp: swUpnp.checked, dht: swDht.checked, lsd: swLsd.checked, enc: cEnc.currentIndex, maxDl: sMaxDl.value, maxSeed: sMaxSeed.value,
                            proxyType: cProxy.currentIndex, proxyHost: fHost.text, proxyPort: sPPort.value, dark: swDark.checked })
                        win.dark = swDark.checked; setDlg.close() } } }
            }
        }
    }

    ColumnLayout { anchors.fill: parent; spacing: 0
        Rectangle { Layout.fillWidth: true; height: 60; color: win.panel
            RowLayout { anchors.fill: parent; anchors.margins: 12; spacing: 8
                Rectangle { width: 26; height: 26; radius: 8; gradient: Gradient { GradientStop { position: 0; color: win.acc } GradientStop { position: 1; color: win.ok } } }
                Text { text: "Torrix"; color: win.fg; font.pixelSize: 19; font.bold: true; Layout.rightMargin: 12 }
                Btn { text: "+  Add torrent"; primary: true; onClicked: addDlg.open() }
                Btn { text: "Resume"; enabled: win.cur >= 0; onClicked: ses.resume(win.cur) }
                Btn { text: "Pause"; enabled: win.cur >= 0; onClicked: ses.pause(win.cur) }
                Btn { text: "Remove"; enabled: win.cur >= 0; onClicked: { ses.remove(win.cur); win.cur = -1 } }
                ComboBox { id: curCat; enabled: win.cur >= 0; implicitWidth: 150; model: ["No category"].concat(ses.categories)
                    onActivated: ses.setCategory(win.cur, index > 0 ? currentText : "") }
                Item { Layout.fillWidth: true }
                TextField { id: search; Layout.preferredWidth: 230; placeholderText: "Search torrents"; color: win.fg; placeholderTextColor: win.mute
                    background: Rectangle { radius: 10; color: win.panel2; border.color: search.activeFocus ? win.acc : win.line } }
                Btn { text: "Settings"; onClicked: setDlg.open() }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: win.line }
        RowLayout { Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 220; color: win.panel
                Flickable { anchors.fill: parent; contentHeight: sideCol.height + 24; clip: true
                    ColumnLayout { id: sideCol; x: 10; y: 12; width: 200; spacing: 2
                        Text { text: "STATUS"; color: win.mute; font.pixelSize: 11; font.bold: true; Layout.leftMargin: 12; Layout.bottomMargin: 4 }
                        Repeater { model: [["all", "All"], ["downloading", "Downloading"], ["seeding", "Seeding"], ["completed", "Completed"], ["paused", "Paused"], ["active", "Active"], ["errored", "Errored"]]
                            delegate: SideItem { key: modelData[0]; label: modelData[1] } }
                        Text { text: "CATEGORIES"; color: win.mute; font.pixelSize: 11; font.bold: true; Layout.leftMargin: 12; Layout.topMargin: 16; Layout.bottomMargin: 4 }
                        SideItem { key: "c:"; label: "Uncategorized" }
                        Repeater { model: ses.categories; delegate: SideItem { key: "c:" + modelData; label: modelData } }
                        Btn { text: "+  New category"; Layout.topMargin: 8; Layout.fillWidth: true; onClicked: catDlg.open() }
                    }
                }
            }
            Rectangle { Layout.fillHeight: true; width: 1; color: win.line }
            ColumnLayout { Layout.fillWidth: true; Layout.fillHeight: true; spacing: 0
                Rectangle { Layout.fillWidth: true; height: 34; color: win.bg
                    RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                        Text { text: "Name"; color: win.mute; Layout.fillWidth: true; font.pixelSize: 12 }
                        Text { text: "Size"; color: win.mute; Layout.preferredWidth: 80; font.pixelSize: 12 }
                        Text { text: "Progress"; color: win.mute; Layout.preferredWidth: 140; font.pixelSize: 12 }
                        Text { text: "Status"; color: win.mute; Layout.preferredWidth: 100; font.pixelSize: 12 }
                        Text { text: "Down"; color: win.mute; Layout.preferredWidth: 80; font.pixelSize: 12 }
                        Text { text: "Up"; color: win.mute; Layout.preferredWidth: 80; font.pixelSize: 12 }
                        Text { text: "ETA"; color: win.mute; Layout.preferredWidth: 60; font.pixelSize: 12 }
                    } }
                ListView { id: list; Layout.fillWidth: true; Layout.fillHeight: true; model: ses; clip: true; ScrollBar.vertical: ScrollBar {}
                    delegate: Rectangle {
                        id: del
                        readonly property bool ok: {
                            var f = win.filter, st = model.status
                            var m = f === "all" || (f === "downloading" && st === "Downloading") || (f === "seeding" && st === "Seeding") || (f === "completed" && model.completed)
                                || (f === "paused" && model.paused) || (f === "active" && model.active) || (f === "errored" && st === "Error")
                                || (f.indexOf("c:") === 0 && model.category === f.slice(2))
                            return m && model.name.toLowerCase().indexOf(search.text.toLowerCase()) >= 0 }
                        visible: ok; width: list.width; height: ok ? 46 : 0
                        color: index === win.cur ? win.accSoft : (hov.hovered ? win.panel : "transparent")
                        HoverHandler { id: hov }
                        TapHandler { onTapped: { win.cur = index; curCat.currentIndex = Math.max(0, ["No category"].concat(ses.categories).indexOf(model.category)) } }
                        RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
                            Text { text: model.name; color: win.fg; elide: Text.ElideRight; Layout.fillWidth: true; font.pixelSize: 13; font.weight: Font.Medium }
                            Text { text: model.size; color: win.fg; Layout.preferredWidth: 80; font.pixelSize: 13 }
                            Rectangle { Layout.preferredWidth: 140; height: 16; radius: 8; color: win.panel2
                                Rectangle { width: parent.width * model.progress; height: parent.height; radius: 8; color: model.paused ? win.mute : (model.completed ? win.ok : win.acc) }
                                Text { anchors.centerIn: parent; text: Math.floor(model.progress * 100) + "%"; color: "#fff"; font.pixelSize: 10; font.bold: true } }
                            Text { text: model.status; color: model.status === "Error" ? "#ff6b84" : (model.status === "Downloading" ? win.ok : win.mute); Layout.preferredWidth: 100; font.pixelSize: 13 }
                            Text { text: model.down; color: win.ok; Layout.preferredWidth: 80; font.pixelSize: 13 }
                            Text { text: model.up; color: "#ffa65a"; Layout.preferredWidth: 80; font.pixelSize: 13 }
                            Text { text: model.eta; color: win.mute; Layout.preferredWidth: 60; font.pixelSize: 13 }
                        }
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: win.line }
                    }
                    Text { anchors.centerIn: parent; visible: list.count === 0; color: win.mute; text: "No torrents yet. Add a magnet link or .torrent file." }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: win.line }
                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 200; color: win.panel
                    ColumnLayout { anchors.fill: parent; spacing: 0
                        RowLayout { Layout.margins: 8; spacing: 4
                            Repeater { model: ["General", "Trackers", "Peers", "Content"]
                                delegate: Rectangle { width: 90; height: 30; radius: 8; color: win.tab === modelData ? win.accSoft : "transparent"
                                    Text { anchors.centerIn: parent; text: modelData; color: win.tab === modelData ? win.acc : win.mute; font.pixelSize: 13 }
                                    MouseArea { anchors.fill: parent; onClicked: win.tab = modelData } } } }
                        ListView { Layout.fillWidth: true; Layout.fillHeight: true; clip: true; model: win.dlist; ScrollBar.vertical: ScrollBar {}
                            delegate: RowLayout { width: ListView.view.width; height: 26; spacing: 12
                                Text { text: modelData.a; color: win.tab === "General" ? win.mute : win.fg; Layout.preferredWidth: win.tab === "General" ? 130 : -1; Layout.fillWidth: win.tab !== "General"; Layout.leftMargin: 16; elide: Text.ElideRight; font.pixelSize: 13 }
                                Text { text: modelData.b; color: win.fg; Layout.fillWidth: win.tab === "General"; Layout.preferredWidth: win.tab === "General" ? -1 : 100; elide: Text.ElideRight; font.pixelSize: 13 }
                                Text { text: modelData.c; color: win.mute; Layout.preferredWidth: 60; font.pixelSize: 13 }
                                Text { text: modelData.d; color: win.ok; Layout.preferredWidth: 80; Layout.rightMargin: 16; font.pixelSize: 13 } }
                            Text { anchors.centerIn: parent; visible: win.cur < 0; color: win.mute; text: "Select a torrent to see its details." } }
                    } }
            }
        }
        Rectangle { Layout.fillWidth: true; height: 1; color: win.line }
        Rectangle { Layout.fillWidth: true; height: 34; color: win.panel
            RowLayout { anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 18
                Text { text: (ses.counts["all"] || 0) + " torrents"; color: win.mute; font.pixelSize: 13 }
                Item { Layout.fillWidth: true }
                Text { text: "Down  " + ses.downRate; color: win.fg; font.pixelSize: 13 }
                Text { text: "Up  " + ses.upRate; color: win.fg; font.pixelSize: 13 }
            } }
    }
}
