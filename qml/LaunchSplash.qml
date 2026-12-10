import QtQuick
import QtQuick.Layouts

Item {
    id: splash

    signal cancelRequested()

    readonly property var tile: Launcher.launchingTile || ({})
    readonly property string appName: tile.name || ""
    readonly property string heroUrl: tile.heroArt || tile.headerArt || ""
    readonly property string headerUrl: tile.headerArt || ""
    readonly property string accentHex: tile.accentColor || "#52B043"
    readonly property string iconGlyph: tile.iconGlyph || "gamepad"
    readonly property string sourceType: tile.source || ""
    readonly property string appId: tile.appId || ""
    readonly property bool completing: Launcher.launchCompleting
    readonly property real uiScale: Math.max(0.85, Math.min(1.45, height / 1080.0))

    opacity: visible ? (completing ? 0.0 : 1.0) : 0.0
    Behavior on opacity {
        NumberAnimation {
            duration: splash.completing ? 260 : 220
            easing.type: Easing.OutCubic
        }
    }

    onVisibleChanged: {
        if (visible) {
            heroZoom.restart()
            cardEntry.restart()
        } else {
            heroZoom.stop()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#090C12"
    }

    Item {
        anchors.fill: parent
        clip: true

        Image {
            id: bgHero
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
            source: splash.heroUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            smooth: true
            opacity: status === Image.Ready ? 0.42 : 0.0
            scale: 1.04

            Behavior on opacity {
                NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
            }

            NumberAnimation {
                id: heroZoom
                target: bgHero
                property: "scale"
                from: 1.04
                to: 1.12
                duration: 18000
                easing.type: Easing.InOutSine
                running: splash.visible
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#C8090C12" }
                GradientStop { position: 0.45; color: "#9E090C12" }
                GradientStop { position: 1.0; color: "#F2070A0F" }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.round(920 * splash.uiScale)
            height: Math.round(520 * splash.uiScale)
            radius: width / 2
            color: splash.accentHex
            opacity: 0.14
        }
    }

    ColumnLayout {
        id: centerStack
        anchors.centerIn: parent
        width: Math.min(parent.width - 120, Math.round(680 * splash.uiScale))
        spacing: Math.round(22 * splash.uiScale)
        scale: 1.0

        NumberAnimation {
            id: cardEntry
            target: centerStack
            property: "scale"
            from: 0.94
            to: 1.0
            duration: 320
            easing.type: Easing.OutCubic
        }

        Rectangle {
            id: artFrame
            Layout.alignment: Qt.AlignHCenter
            visible: splash.headerUrl.length > 0
            width: Math.round(460 * splash.uiScale)
            height: Math.round(215 * splash.uiScale)
            radius: Math.round(16 * splash.uiScale)
            color: "#141923"
            border.color: splash.completing ? "#52B043" : "#40FFFFFF"
            border.width: 1.5
            clip: true

            Image {
                anchors.fill: parent
                anchors.margins: 1.5
                source: splash.headerUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.color: splash.accentHex
                border.width: 1.5
                opacity: 0.55
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            visible: splash.headerUrl.length === 0
            width: Math.round(132 * splash.uiScale)
            height: Math.round(132 * splash.uiScale)
            radius: Math.round(28 * splash.uiScale)
            color: Qt.rgba(Qt.color(splash.accentHex).r, Qt.color(splash.accentHex).g, Qt.color(splash.accentHex).b, 0.24)
            border.color: splash.accentHex
            border.width: 2

            MonoIcon {
                anchors.centerIn: parent
                name: splash.iconGlyph
                size: Math.round(56 * splash.uiScale)
                color: "#F8FAFC"
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            spacing: Math.round(8 * splash.uiScale)

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                visible: splash.sourceType.length > 0
                height: Math.round(24 * splash.uiScale)
                width: srcLabel.implicitWidth + Math.round(20 * splash.uiScale)
                radius: height / 2
                color: "#22FFFFFF"
                border.color: "#33FFFFFF"
                border.width: 1

                Text {
                    id: srcLabel
                    anchors.centerIn: parent
                    text: splash.sourceType === "steam" ? qsTr("STEAM") : qsTr("APPLICATION")
                    color: "#CBD5E1"
                    font.pixelSize: Math.round(11 * splash.uiScale)
                    font.weight: Font.Bold
                    font.letterSpacing: 1.2
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: splash.appName
                color: "#F8FAFC"
                font.pixelSize: Math.round(34 * splash.uiScale)
                font.weight: Font.Bold
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(6 * splash.uiScale)
            spacing: Math.round(12 * splash.uiScale)

            Rectangle {
                id: progressTrack
                Layout.alignment: Qt.AlignHCenter
                width: Math.round(340 * splash.uiScale)
                height: Math.round(5 * splash.uiScale)
                radius: height / 2
                color: "#26FFFFFF"
                clip: true

                Rectangle {
                    id: progressBar
                    height: parent.height
                    radius: parent.radius
                    color: splash.completing ? "#52B043" : "#67D256"
                    width: splash.completing ? parent.width : Math.round(parent.width * 0.34)
                    x: splash.completing ? 0 : -width

                    Behavior on width {
                        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                    }

                    SequentialAnimation {
                        running: splash.visible && !splash.completing
                        loops: Animation.Infinite

                        NumberAnimation {
                            target: progressBar
                            property: "x"
                            from: -progressBar.width
                            to: progressTrack.width
                            duration: 1250
                            easing.type: Easing.InOutQuad
                        }
                    }
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Launcher.launchStatus.length > 0 ? Launcher.launchStatus : qsTr("Launching...")
                color: splash.completing ? "#86EFAC" : "#CBD5E1"
                font.pixelSize: Math.round(15 * splash.uiScale)
                font.weight: Font.Medium
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(4 * splash.uiScale)
                visible: splash.sourceType === "steam"
                         && splash.appId.length > 0
                         && SteamAch.hasActiveGame
                         && SteamAch.appId === splash.appId
                         && SteamAch.totalCount > 0
                height: Math.round(32 * splash.uiScale)
                width: achRow.implicitWidth + Math.round(24 * splash.uiScale)
                radius: height / 2
                color: "#1CFFFFFF"
                border.color: "#2EFFFFFF"
                border.width: 1

                RowLayout {
                    id: achRow
                    anchors.centerIn: parent
                    spacing: 8

                    MonoIcon {
                        name: "trophy"
                        size: Math.round(14 * splash.uiScale)
                        color: "#FACC15"
                    }

                    Text {
                        text: qsTr("%1 / %2 achievements").arg(SteamAch.unlockedCount).arg(SteamAch.totalCount)
                        color: "#E2E8F0"
                        font.pixelSize: Math.round(13 * splash.uiScale)
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(36 * splash.uiScale)
        height: Math.round(42 * splash.uiScale)
        width: hintRow.implicitWidth + Math.round(32 * splash.uiScale)
        radius: height / 2
        color: "#A010141C"
        border.color: "#26FFFFFF"
        border.width: 1

        RowLayout {
            id: hintRow
            anchors.centerIn: parent
            spacing: Math.round(22 * splash.uiScale)

            DeckButtonBadge {
                keyText: "B"
                label: qsTr("Cancel and go back")
            }

            DeckButtonBadge {
                keyText: "Guide"
                label: qsTr("Dashboard")
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: splash.cancelRequested()
        }
    }
}
