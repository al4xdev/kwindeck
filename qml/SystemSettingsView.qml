import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: sysView
    property int selectedRow: 0
    property int powerCol: 0

    function moveRow(delta) {
        selectedRow = Math.max(0, Math.min(4, selectedRow + delta))
    }

    function adjustRow(delta) {
        if (selectedRow === 0) App.toggleGamerMode()
        else if (selectedRow === 1) App.autoOpenOnGamerMode = !App.autoOpenOnGamerMode
        else if (selectedRow === 2) App.sfxEnabled = !App.sfxEnabled
        else if (selectedRow === 3) SysMon.cyclePowerProfile()
        else if (selectedRow === 4) powerCol = (powerCol + (delta > 0 ? 1 : -1) + 3) % 3
    }

    function activateRow() {
        if (selectedRow === 0) App.toggleGamerMode()
        else if (selectedRow === 1) App.autoOpenOnGamerMode = !App.autoOpenOnGamerMode
        else if (selectedRow === 2) App.sfxEnabled = !App.sfxEnabled
        else if (selectedRow === 3) SysMon.cyclePowerProfile()
        else if (selectedRow === 4) {
            var actions = ["suspend", "reboot", "poweroff"]
            App.powerAction(actions[powerCol])
        }
    }

    spacing: 12

    Text {
        text: qsTr("SYSTEM & INTEGRATIONS")
        color: "#94A3B8"
        font.pixelSize: 12
        font.bold: true
        font.letterSpacing: 1
    }

    Rectangle {
        Layout.fillWidth: true
        height: 58
        radius: 10
        color: sysView.selectedRow === 0 ? "#2452B043" : "#12FFFFFF"
        border.color: sysView.selectedRow === 0 ? "#52B043" : "#1CFFFFFF"
        border.width: sysView.selectedRow === 0 ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: qsTr("Gamer Mode (Hide Plasma Desktop)"); color: "#F8FAFC"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { text: qsTr("Shortcut Super + Alt + G · Launcher runs as console"); color: "#94A3B8"; font.pixelSize: 12 }
            }
            DeckSwitch {
                checked: App.gamerModeActive
                onToggled: App.toggleGamerMode()
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: sysView.selectedRow = 0 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 58
        radius: 10
        color: sysView.selectedRow === 1 ? "#2452B043" : "#12FFFFFF"
        border.color: sysView.selectedRow === 1 ? "#52B043" : "#1CFFFFFF"
        border.width: sysView.selectedRow === 1 ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: qsTr("Open Dashboard when entering Gamer Mode"); color: "#F8FAFC"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { text: qsTr("Starts directly in console mode when Plasma stops"); color: "#94A3B8"; font.pixelSize: 12 }
            }
            DeckSwitch {
                checked: App.autoOpenOnGamerMode
                onToggled: App.autoOpenOnGamerMode = checked
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: sysView.selectedRow = 1 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 58
        radius: 10
        color: sysView.selectedRow === 2 ? "#2452B043" : "#12FFFFFF"
        border.color: sysView.selectedRow === 2 ? "#52B043" : "#1CFFFFFF"
        border.width: sysView.selectedRow === 2 ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: qsTr("Navigation Sounds (UI SFX)"); color: "#F8FAFC"; font.pixelSize: 14; font.weight: Font.DemiBold }
                Text { text: qsTr("Subtle sound effects for D-Pad, tabs and launch"); color: "#94A3B8"; font.pixelSize: 12 }
            }
            DeckSwitch {
                checked: App.sfxEnabled
                onToggled: App.sfxEnabled = checked
            }
        }
        MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: sysView.selectedRow = 2 }
    }

    Rectangle {
        Layout.fillWidth: true
        height: 48
        radius: 10
        color: sysView.selectedRow === 3 ? "#2452B043" : "#12FFFFFF"
        border.color: sysView.selectedRow === 3 ? "#52B043" : "#1CFFFFFF"
        border.width: sysView.selectedRow === 3 ? 1.5 : 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            Text { text: qsTr("Power Profile"); color: "#F8FAFC"; font.pixelSize: 14; font.weight: Font.DemiBold }
            Item { Layout.fillWidth: true }
            Text { text: SysMon.powerProfile; color: "#86EFAC"; font.pixelSize: 13; font.bold: true }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: sysView.selectedRow = 3
            onClicked: SysMon.cyclePowerProfile()
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: [
                { id: "suspend", label: qsTr("Suspend") },
                { id: "reboot", label: qsTr("Reboot") },
                { id: "poweroff", label: qsTr("Shut Down") }
            ]
            delegate: Rectangle {
                required property var modelData
                required property int index
                readonly property bool isSel: sysView.selectedRow === 4 && sysView.powerCol === index
                Layout.fillWidth: true
                height: 42
                radius: 8
                color: isSel ? "#2E52B043" : "#16FFFFFF"
                border.color: isSel ? "#52B043" : "#24FFFFFF"
                border.width: isSel ? 1.5 : 1
                Text { anchors.centerIn: parent; text: modelData.label; color: "#F8FAFC"; font.pixelSize: 13; font.weight: isSel ? Font.DemiBold : Font.Normal }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: { sysView.selectedRow = 4; sysView.powerCol = index }
                    onClicked: App.powerAction(modelData.id)
                }
            }
        }
    }

    Rectangle { Layout.fillWidth: true; height: 1; color: "#1AFFFFFF" }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        Text { text: qsTr("SteamGridDB API Key (automatic wide art lookup)"); color: "#94A3B8"; font.pixelSize: 12; font.weight: Font.Medium }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextField {
                id: sgdbField
                Layout.fillWidth: true
                text: App.steamGridDbApiKey
                placeholderText: qsTr("Optional: paste your SteamGridDB API Key...")
                placeholderTextColor: "#64748B"
                echoMode: TextInput.Password
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#16FFFFFF"; border.color: sgdbField.activeFocus ? "#52B043" : "#25FFFFFF" }
            }
            Rectangle {
                width: 82; height: 36; radius: 6; color: "#107C10"
                Text { anchors.centerIn: parent; text: qsTr("Save"); color: "#FFFFFF"; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        App.steamGridDbApiKey = sgdbField.text
                        App.showToast(qsTr("SteamGridDB API Key saved"))
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        Text { text: qsTr("Steam Web API Key (Quick Panel achievements · SteamID: %1)").arg(SteamAch.steamId64 || qsTr("auto")); color: "#94A3B8"; font.pixelSize: 12; font.weight: Font.Medium }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextField {
                id: steamApiField
                Layout.fillWidth: true
                text: App.steamApiKey
                placeholderText: qsTr("Paste your key from steamcommunity.com/dev/apikey...")
                placeholderTextColor: "#64748B"
                echoMode: TextInput.Password
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#16FFFFFF"; border.color: steamApiField.activeFocus ? "#52B043" : "#25FFFFFF" }
            }
            Rectangle {
                width: 82; height: 36; radius: 6; color: "#107C10"
                Text { anchors.centerIn: parent; text: qsTr("Save"); color: "#FFFFFF"; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        App.steamApiKey = steamApiField.text
                        App.showToast(qsTr("Steam Web API Key saved"))
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        Text { text: qsTr("Gemini API Key (Voice DJ + KioskTunes MCP)"); color: "#94A3B8"; font.pixelSize: 12; font.weight: Font.Medium }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextField {
                id: geminiField
                Layout.fillWidth: true
                text: App.geminiApiKey
                placeholderText: qsTr("Optional if GEMINI_API_KEY is already set in environment...")
                placeholderTextColor: "#64748B"
                echoMode: TextInput.Password
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#16FFFFFF"; border.color: geminiField.activeFocus ? "#52B043" : "#25FFFFFF" }
            }
            Rectangle {
                width: 82; height: 36; radius: 6; color: "#107C10"
                Text { anchors.centerIn: parent; text: qsTr("Save"); color: "#FFFFFF"; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        App.geminiApiKey = geminiField.text
                        App.showToast(qsTr("Gemini API Key saved"))
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        Text { text: qsTr("Steam Directory (empty = auto-detect)"); color: "#94A3B8"; font.pixelSize: 12; font.weight: Font.Medium }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            TextField {
                id: steamPathField
                Layout.fillWidth: true
                text: App.steamPath
                placeholderText: qsTr("Auto (~/.local/share/Steam, ~/.steam/steam, Flatpak...)")
                placeholderTextColor: "#64748B"
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#16FFFFFF"; border.color: steamPathField.activeFocus ? "#52B043" : "#25FFFFFF" }
            }
            Rectangle {
                width: 82; height: 36; radius: 6; color: "#107C10"
                Text { anchors.centerIn: parent; text: qsTr("Save"); color: "#FFFFFF"; font.pixelSize: 12; font.bold: true }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        App.steamPath = steamPathField.text
                        App.showToast(qsTr("Steam directory saved"))
                    }
                }
            }
        }
    }
}
