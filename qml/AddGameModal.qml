import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: addModal
    color: "#B3000000"
    signal closed()

    Connections {
        target: Launcher
        function onSteamGridDbArtReady(localPath) {
            artInput.text = localPath
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: addModal.closed()
    }

    Rectangle {
        anchors.centerIn: parent
        width: 460
        height: 330
        radius: 12
        color: "#F514181F"
        border.color: "#52B043"
        border.width: 2

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12

            Text {
                text: qsTr("ADD EXTERNAL GAME / APP")
                color: "#F8FAFC"
                font.pixelSize: 17
                font.bold: true
            }

            TextField {
                id: nameInput
                Layout.fillWidth: true
                placeholderText: qsTr("Name (e.g. RetroArch, Minecraft, Cyberpunk)...")
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#18FFFFFF"; border.color: nameInput.activeFocus ? "#52B043" : "#25FFFFFF" }
            }

            TextField {
                id: cmdInput
                Layout.fillWidth: true
                placeholderText: qsTr("Command (e.g. retroarch, prismlauncher, /path/game.sh)...")
                color: "#F8FAFC"
                background: Rectangle { radius: 6; color: "#18FFFFFF"; border.color: cmdInput.activeFocus ? "#52B043" : "#25FFFFFF" }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                TextField {
                    id: artInput
                    Layout.fillWidth: true
                    placeholderText: qsTr("Wide art path (optional)...")
                    color: "#F8FAFC"
                    background: Rectangle { radius: 6; color: "#18FFFFFF"; border.color: artInput.activeFocus ? "#52B043" : "#25FFFFFF" }
                }
                Rectangle {
                    width: 118; height: 34; radius: 6; color: "#2638BDF8"
                    Text { anchors.centerIn: parent; text: "SteamGridDB"; color: "#E0F2FE"; font.pixelSize: 11; font.bold: true }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Launcher.fetchSteamGridDbArt(nameInput.text, App.steamGridDbApiKey)
                    }
                }
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true; height: 40; radius: 8; color: "#107C10"
                    Text { anchors.centerIn: parent; text: qsTr("Add to Dashboard"); color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Launcher.addExternalGame(nameInput.text, cmdInput.text, artInput.text)
                            nameInput.text = ""
                            cmdInput.text = ""
                            artInput.text = ""
                            addModal.closed()
                        }
                    }
                }

                Rectangle {
                    width: 110; height: 40; radius: 8; color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: qsTr("Cancel"); color: "#F8FAFC"; font.pixelSize: 13 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: addModal.closed() }
                }
            }
        }
    }
}
