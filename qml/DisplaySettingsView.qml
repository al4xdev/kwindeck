import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: dispView
    property bool compact: false
    property int selectedOutputIdx: 0
    property int selectedRow: 0
    property bool controllerFocused: true

    readonly property var scaleOptions: [1.0, 1.25, 1.5, 2.0]
    readonly property var vrrOptions: ["never", "automatic", "always"]

    readonly property var currentOutput: {
        if (Display.outputs.length === 0) return null
        var idx = Math.max(0, Math.min(selectedOutputIdx, Display.outputs.length - 1))
        return Display.outputs[idx]
    }

    function currentModeIndex() {
        if (!currentOutput) return 0
        var modes = currentOutput.modes
        for (var i = 0; i < modes.length; ++i) {
            if (modes[i].id === currentOutput.currentModeId) return i
        }
        return 0
    }

    function moveRow(delta) {
        selectedRow = Math.max(0, Math.min(7, selectedRow + delta))
    }

    function adjustRow(delta) {
        if (!currentOutput) return
        var step = delta > 0 ? 1 : -1
        if (selectedRow === 0 || selectedRow === 1) {
            if (Display.outputs.length > 1) {
                selectedOutputIdx = (selectedOutputIdx + step + Display.outputs.length) % Display.outputs.length
            }
        } else if (selectedRow === 2) {
            Display.setEnabled(currentOutput.name, !currentOutput.enabled)
        } else if (selectedRow === 3) {
            var modes = currentOutput.modes
            if (modes.length > 1) {
                var nextM = (currentModeIndex() + step + modes.length) % modes.length
                Display.setMode(currentOutput.name, modes[nextM].id)
            }
        } else if (selectedRow === 4) {
            var curS = 0
            for (var i = 0; i < scaleOptions.length; ++i) {
                if (Math.abs(currentOutput.scale - scaleOptions[i]) < 0.05) { curS = i; break }
            }
            var nextS = Math.max(0, Math.min(scaleOptions.length - 1, curS + step))
            Display.setScale(currentOutput.name, scaleOptions[nextS])
        } else if (selectedRow === 5) {
            var curV = vrrOptions.indexOf(currentOutput.vrrPolicy)
            if (curV < 0) curV = 1
            var nextV = (curV + step + vrrOptions.length) % vrrOptions.length
            Display.setVrrPolicy(currentOutput.name, vrrOptions[nextV])
        } else if (selectedRow === 6) {
            Display.setHdr(currentOutput.name, !currentOutput.hdr)
        } else if (selectedRow === 7) {
            Display.setWcg(currentOutput.name, !currentOutput.wcg)
        }
    }

    function activateRow() {
        if (!currentOutput) return
        if (selectedRow === 0) {
            Display.activateOnlyOutput(currentOutput.name)
        } else if (selectedRow === 1) {
            adjustRow(1)
        } else if (selectedRow === 2) {
            Display.setEnabled(currentOutput.name, !currentOutput.enabled)
        } else if (selectedRow === 3) {
            adjustRow(1)
        } else if (selectedRow === 4) {
            adjustRow(1)
        } else if (selectedRow === 5) {
            adjustRow(1)
        } else if (selectedRow === 6) {
            Display.setHdr(currentOutput.name, !currentOutput.hdr)
        } else if (selectedRow === 7) {
            Display.setWcg(currentOutput.name, !currentOutput.wcg)
        }
    }

    spacing: 10

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: qsTr("KDE DISPLAY SETTINGS (KSCREEN)")
            color: "#94A3B8"
            font.pixelSize: 12
            font.bold: true
            font.letterSpacing: 1
        }
        Item { Layout.fillWidth: true }
        Rectangle {
            height: 28; width: 92; radius: 6; color: "#1EFFFFFF"
            RowLayout {
                anchors.centerIn: parent
                spacing: 6
                MonoIcon { name: "refresh"; size: 13; color: "#CBD5E1" }
                Text { text: qsTr("Refresh"); color: "#CBD5E1"; font.pixelSize: 12 }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Display.refresh() }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 0) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 0) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 0) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10
            Text { text: qsTr("Activate output only"); color: "#E2E8F0"; font.pixelSize: 13; font.weight: Font.Medium }
            Item { Layout.fillWidth: true }
            Text {
                text: dispView.currentOutput ? qsTr("Only %1").arg(dispView.currentOutput.name) : "-"
                color: "#86EFAC"
                font.pixelSize: 13
                font.bold: true
            }
            DeckButtonBadge { visible: !dispView.compact; keyText: "A" }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: dispView.selectedRow = 0
            onClicked: dispView.activateRow()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 1) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 1) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 1) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text { text: qsTr("Monitor / TV"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 1; dispView.adjustRow(-1) } }
            }
            Text {
                text: dispView.currentOutput ? dispView.currentOutput.name : "-"
                color: "#F8FAFC"
                font.pixelSize: 13
                font.bold: true
                Layout.minimumWidth: 74
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 1; dispView.adjustRow(1) } }
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 1 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 2) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 2) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 2) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            Text { text: qsTr("Output Enabled"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            DeckSwitch {
                checked: dispView.currentOutput ? dispView.currentOutput.enabled : false
                onToggled: if (dispView.currentOutput) Display.setEnabled(dispView.currentOutput.name, checked)
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 2 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 3) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 3) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 3) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text { text: qsTr("Resolution / Hz"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 3; dispView.adjustRow(-1) } }
            }
            Text {
                text: dispView.currentOutput ? dispView.currentOutput.currentModeLabel : "-"
                color: "#F8FAFC"
                font.pixelSize: 13
                font.weight: Font.DemiBold
                Layout.minimumWidth: dispView.compact ? 140 : 170
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 3; dispView.adjustRow(1) } }
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 3 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 4) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 4) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 4) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text { text: qsTr("Interface Scale"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 4; dispView.adjustRow(-1) } }
            }
            Text {
                text: dispView.currentOutput ? (Math.round(dispView.currentOutput.scale * 100) + "%") : "100%"
                color: "#F8FAFC"
                font.pixelSize: 13
                font.bold: true
                Layout.minimumWidth: 64
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 4; dispView.adjustRow(1) } }
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 4 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 5) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 5) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 5) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 10
            spacing: 8
            Text { text: qsTr("Adaptive Sync (VRR)"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 5; dispView.adjustRow(-1) } }
            }
            Text {
                text: {
                    if (!dispView.currentOutput) return qsTr("Auto")
                    if (dispView.currentOutput.vrrPolicy === "never") return qsTr("Off")
                    if (dispView.currentOutput.vrrPolicy === "always") return qsTr("Always")
                    return qsTr("Automatic")
                }
                color: "#F8FAFC"
                font.pixelSize: 13
                font.bold: true
                Layout.minimumWidth: 96
                horizontalAlignment: Text.AlignHCenter
            }
            Rectangle {
                width: 28; height: 28; radius: 6; color: "#18FFFFFF"
                MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 15; color: "#E2E8F0" }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { dispView.selectedRow = 5; dispView.adjustRow(1) } }
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 5 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 6) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 6) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 6) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            Text { text: qsTr("HDR (High Dynamic Range)"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            DeckSwitch {
                checked: dispView.currentOutput ? dispView.currentOutput.hdr : false
                onToggled: if (dispView.currentOutput) Display.setHdr(dispView.currentOutput.name, checked)
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 6 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 46
        radius: 10
        color: (dispView.controllerFocused && dispView.selectedRow === 7) ? "#2452B043" : "#12FFFFFF"
        border.color: (dispView.controllerFocused && dispView.selectedRow === 7) ? "#52B043" : "#1CFFFFFF"
        border.width: (dispView.controllerFocused && dispView.selectedRow === 7) ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            Text { text: qsTr("Wide Color Gamut (WCG)"); color: "#E2E8F0"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            DeckSwitch {
                checked: dispView.currentOutput ? dispView.currentOutput.wcg : false
                onToggled: if (dispView.currentOutput) Display.setWcg(dispView.currentOutput.name, checked)
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: dispView.selectedRow = 7 }
    }
}
