import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: qp

    property int activeTab: 0
    property int prevTab: 0
    property int tabDir: 1
    property int selectedAudioRow: 0
    property int selectedMediaRow: 0
    property int selectedDjPreset: 0
    property int selectedSysRow: 0
    readonly property int tabCount: SteamAch.hasActiveGame ? 5 : 4
    readonly property var djPresets: [qsTr("Synthwave Gaming"), qsTr("Heavy Rock"), qsTr("Focus Lo-Fi"), qsTr("Upbeat Electronic")]
    readonly property real uiScale: Math.max(0.9, Math.min(1.25, height / 1080.0))

    Timer {
        id: screenshotTimer
        interval: 260
        repeat: false
        onTriggered: SysMon.takeScreenshot()
    }

    onActiveTabChanged: {
        tabDir = activeTab >= prevTab ? 1 : -1
        prevTab = activeTab
        qpFlick.contentY = 0
        tabSwitchAnim.restart()
    }

    onTabCountChanged: {
        if (activeTab >= tabCount) activeTab = 0
    }

    function cycleTab(delta) {
        Sfx.play("tab")
        activeTab = (activeTab + delta + tabCount) % tabCount
    }

    function moveItem(delta) {
        Sfx.play("nav")
        if (activeTab === 0) {
            var maxRow = 3 + Audio.appStreams.length
            selectedAudioRow = Math.max(0, Math.min(maxRow, selectedAudioRow + delta))
        } else if (activeTab === 1) {
            selectedMediaRow = Math.max(0, Math.min(3, selectedMediaRow + delta))
        } else if (activeTab === 2) {
            qpDisplayView.moveRow(delta)
        } else if (activeTab === 3) {
            selectedSysRow = Math.max(0, Math.min(2, selectedSysRow + delta))
        } else if (activeTab === 4) {
            qpFlick.contentY = Math.max(0, Math.min(Math.max(0, qpFlick.contentHeight - qpFlick.height), qpFlick.contentY + delta * 110))
        }
    }

    function adjustCurrent(delta) {
        if (activeTab === 0) {
            if (selectedAudioRow === 0) Audio.cycleSink(delta > 0 ? 1 : -1)
            else if (selectedAudioRow === 1) Audio.setMasterVolume(Audio.masterVolume + delta)
            else if (selectedAudioRow === 2) Audio.cycleSource(delta > 0 ? 1 : -1)
            else if (selectedAudioRow === 3) Audio.setMicVolume(Audio.micVolume + delta)
            else {
                var idx = selectedAudioRow - 4
                if (idx >= 0 && idx < Audio.appStreams.length) {
                    var stream = Audio.appStreams[idx]
                    Audio.setAppVolume(stream.index, stream.volume + delta)
                }
            }
        } else if (activeTab === 1) {
            if (selectedMediaRow === 0) {
                if (delta > 0) Media.next()
                else Media.previous()
            } else if (selectedMediaRow === 1) {
                Media.cyclePlayer(delta > 0 ? 1 : -1)
            } else if (selectedMediaRow === 3) {
                selectedDjPreset = (selectedDjPreset + (delta > 0 ? 1 : -1) + djPresets.length) % djPresets.length
            }
        } else if (activeTab === 2) {
            qpDisplayView.adjustRow(delta)
        } else if (activeTab === 3) {
            if (selectedSysRow === 0) App.toggleGamerMode()
            else if (selectedSysRow === 1) SysMon.cyclePowerProfile()
        }
    }

    function handleGamepadA() {
        Sfx.play("confirm")
        if (activeTab === 0) {
            if (selectedAudioRow === 0) Audio.cycleSink(1)
            else if (selectedAudioRow === 1) Audio.toggleMasterMute()
            else if (selectedAudioRow === 2) Audio.cycleSource(1)
            else if (selectedAudioRow === 3) Audio.toggleMicMute()
            else {
                var idx = selectedAudioRow - 4
                if (idx >= 0 && idx < Audio.appStreams.length) {
                    Audio.toggleAppMute(Audio.appStreams[idx].index)
                }
            }
        } else if (activeTab === 1) {
            if (selectedMediaRow === 0) Media.playPause()
            else if (selectedMediaRow === 1) Media.cyclePlayer(1)
            else if (selectedMediaRow === 2) VoiceDj.toggleRecording(App.geminiApiKey)
            else if (selectedMediaRow === 3) VoiceDj.quickPlayText(djPresets[selectedDjPreset], App.geminiApiKey)
        } else if (activeTab === 2) {
            qpDisplayView.activateRow()
        } else if (activeTab === 3) {
            if (selectedSysRow === 0) App.toggleGamerMode()
            else if (selectedSysRow === 1) SysMon.cyclePowerProfile()
            else if (selectedSysRow === 2) { App.hideOverlay(); screenshotTimer.restart() }
        } else if (activeTab === 4) {
            SteamAch.refresh()
        }
    }

    function handleGamepadX() {
        if (activeTab === 0) {
            if (selectedAudioRow === 1) Audio.toggleMasterMute()
            else if (selectedAudioRow === 3) Audio.toggleMicMute()
            else if (selectedAudioRow >= 4 && (selectedAudioRow - 4) < Audio.appStreams.length) {
                Audio.toggleAppMute(Audio.appStreams[selectedAudioRow - 4].index)
            }
        }
    }

    function handleKey(event) {
        if (event.key === Qt.Key_Tab) { cycleTab(1); event.accepted = true }
        else if (event.key === Qt.Key_Backtab) { cycleTab(-1); event.accepted = true }
        else if (event.key === Qt.Key_Up) { moveItem(-1); event.accepted = true }
        else if (event.key === Qt.Key_Down) { moveItem(1); event.accepted = true }
        else if (event.key === Qt.Key_Left) { adjustCurrent(-5); event.accepted = true }
        else if (event.key === Qt.Key_Right) { adjustCurrent(5); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { handleGamepadA(); event.accepted = true }
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            onClicked: App.hideOverlay()
        }
    }

    Rectangle {
        id: drawer
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.round(Math.max(490, Math.min(600, parent.width * 0.25)))
        x: App.quickDrawerOpen ? (parent.width - width) : parent.width
        color: "#F2101318"
        border.color: "#26FFFFFF"
        border.width: 1

        Behavior on x {
            NumberAnimation {
                duration: App.quickDrawerOpen ? 220 : 190
                easing.type: App.quickDrawerOpen ? Easing.OutCubic : Easing.InCubic
            }
        }

        MouseArea { anchors.fill: parent }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                Layout.preferredWidth: Math.round(70 * qp.uiScale)
                Layout.fillHeight: true
                color: "#D90A0C10"
                border.color: "#18FFFFFF"
                border.width: 1

                Rectangle {
                    x: 0
                    y: 22 + qp.activeTab * 64 + 13
                    width: 3.5
                    height: 28
                    radius: 2
                    color: "#52B043"
                    z: 10
                    Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.topMargin: 22
                    anchors.bottomMargin: 20
                    spacing: 10

                    Repeater {
                        model: SteamAch.hasActiveGame
                               ? [
                                     { icon: "speaker", tip: qsTr("Audio") },
                                     { icon: "music", tip: qsTr("Media & DJ") },
                                     { icon: "display", tip: qsTr("Display") },
                                     { icon: "bolt", tip: qsTr("System") },
                                     { icon: "trophy", tip: qsTr("Steam Achievements") }
                                 ]
                               : [
                                     { icon: "speaker", tip: qsTr("Audio") },
                                     { icon: "music", tip: qsTr("Media & DJ") },
                                     { icon: "display", tip: qsTr("Display") },
                                     { icon: "bolt", tip: qsTr("System") }
                                 ]

                        delegate: Item {
                            required property var modelData
                            required property int index
                            readonly property bool isSel: qp.activeTab === index

                            Layout.fillWidth: true
                            Layout.preferredHeight: 54

                            Rectangle {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                radius: 10
                                color: isSel ? "#2E52B043" : (railHover.containsMouse ? "#18FFFFFF" : "transparent")
                                border.color: isSel ? "#52B043" : "transparent"
                                border.width: isSel ? 1 : 0
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            MonoIcon {
                                anchors.centerIn: parent
                                name: modelData.icon
                                size: 22
                                color: isSel ? "#FFFFFF" : (railHover.containsMouse ? "#E2E8F0" : "#94A3B8")
                            }

                            MouseArea {
                                id: railHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: qp.activeTab = index
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: 44
                        height: 44
                        radius: 22
                        color: dashBtnHover.containsMouse ? "#30FFFFFF" : "#18FFFFFF"
                        border.color: "#24FFFFFF"
                        border.width: 1
                        MonoIcon {
                            anchors.centerIn: parent
                            name: "home"
                            size: 20
                            color: "#F1F5F9"
                        }
                        MouseArea {
                            id: dashBtnHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: App.showDashboard()
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 22
                    Layout.bottomMargin: 14

                    Text {
                        text: {
                            if (qp.activeTab === 0) return qsTr("Quick Panel · Audio")
                            if (qp.activeTab === 1) return qsTr("Media & Voice DJ")
                            if (qp.activeTab === 2) return qsTr("KDE Display Settings")
                            if (qp.activeTab === 3) return qsTr("System & Performance")
                            return qsTr("Steam · Achievements")
                        }
                        color: "#F8FAFC"
                        font.pixelSize: Math.round(20 * qp.uiScale)
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: App.clockText
                        color: "#94A3B8"
                        font.pixelSize: 15
                        font.weight: Font.Medium
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#1AFFFFFF" }

                Flickable {
                    id: qpFlick
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentWidth: width
                    contentHeight: contentCol.implicitHeight + 32

                    ColumnLayout {
                        id: contentCol
                        width: parent.width - 44
                        x: 22
                        y: 18
                        spacing: 16
                        transform: Translate { id: tabSlideTransform; y: 0 }

                        ParallelAnimation {
                            id: tabSwitchAnim
                            NumberAnimation {
                                target: contentCol
                                property: "opacity"
                                from: 0.0
                                to: 1.0
                                duration: 190
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: tabSlideTransform
                                property: "y"
                                from: qp.tabDir * 18
                                to: 0
                                duration: 210
                                easing.type: Easing.OutCubic
                            }
                        }

                        ColumnLayout {
                            visible: qp.activeTab === 0
                            Layout.fillWidth: true
                            spacing: 12

                            Text {
                                text: qsTr("AUDIO OUTPUT")
                                color: "#94A3B8"
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 46
                                radius: 10
                                color: qp.selectedAudioRow === 0 ? "#2452B043" : "#14FFFFFF"
                                border.color: qp.selectedAudioRow === 0 ? "#52B043" : "#1EFFFFFF"
                                border.width: qp.selectedAudioRow === 0 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Rectangle {
                                        width: 32; height: 32; radius: 8
                                        color: prevSinkM.containsMouse ? "#26FFFFFF" : "transparent"
                                        MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 16; color: "#E2E8F0" }
                                        MouseArea { id: prevSinkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 0; Audio.cycleSink(-1) } }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: Audio.defaultSinkDesc || qsTr("No output")
                                        color: "#F8FAFC"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    Rectangle {
                                        width: 32; height: 32; radius: 8
                                        color: nextSinkM.containsMouse ? "#26FFFFFF" : "transparent"
                                        MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 16; color: "#E2E8F0" }
                                        MouseArea { id: nextSinkM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 0; Audio.cycleSink(1) } }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 50
                                radius: 10
                                color: qp.selectedAudioRow === 1 ? "#2452B043" : "#10FFFFFF"
                                border.color: qp.selectedAudioRow === 1 ? "#52B043" : "#18FFFFFF"
                                border.width: qp.selectedAudioRow === 1 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 12
                                    spacing: 12
                                    Rectangle {
                                        width: 34; height: 34; radius: 8
                                        color: Audio.masterMuted ? "#45DC2626" : "#1AFFFFFF"
                                        MonoIcon { anchors.centerIn: parent; name: Audio.masterMuted ? "mute" : "speaker"; size: 18; color: Audio.masterMuted ? "#FCA5A5" : "#F1F5F9" }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 1; Audio.toggleMasterMute() } }
                                    }
                                    DeckSlider {
                                        Layout.fillWidth: true
                                        highlighted: qp.selectedAudioRow === 1
                                        value: Audio.masterVolume
                                        onMoved: { qp.selectedAudioRow = 1; Audio.setMasterVolume(Math.round(value)) }
                                    }
                                    Text {
                                        Layout.preferredWidth: 42
                                        text: Audio.masterVolume + "%"
                                        color: "#E2E8F0"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#15FFFFFF" }

                            Text {
                                text: qsTr("MICROPHONE")
                                color: "#94A3B8"
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 46
                                radius: 10
                                color: qp.selectedAudioRow === 2 ? "#2452B043" : "#14FFFFFF"
                                border.color: qp.selectedAudioRow === 2 ? "#52B043" : "#1EFFFFFF"
                                border.width: qp.selectedAudioRow === 2 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Rectangle {
                                        width: 32; height: 32; radius: 8
                                        color: prevSrcM.containsMouse ? "#26FFFFFF" : "transparent"
                                        MonoIcon { anchors.centerIn: parent; name: "chevron_left"; size: 16; color: "#E2E8F0" }
                                        MouseArea { id: prevSrcM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 2; Audio.cycleSource(-1) } }
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: Audio.defaultSourceDesc || qsTr("No microphone")
                                        color: "#F8FAFC"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    Rectangle {
                                        width: 32; height: 32; radius: 8
                                        color: nextSrcM.containsMouse ? "#26FFFFFF" : "transparent"
                                        MonoIcon { anchors.centerIn: parent; name: "chevron_right"; size: 16; color: "#E2E8F0" }
                                        MouseArea { id: nextSrcM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 2; Audio.cycleSource(1) } }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 50
                                radius: 10
                                color: qp.selectedAudioRow === 3 ? "#2452B043" : "#10FFFFFF"
                                border.color: qp.selectedAudioRow === 3 ? "#52B043" : "#18FFFFFF"
                                border.width: qp.selectedAudioRow === 3 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 12
                                    spacing: 12
                                    Rectangle {
                                        width: 34; height: 34; radius: 8
                                        color: Audio.micMuted ? "#45DC2626" : "#1AFFFFFF"
                                        MonoIcon { anchors.centerIn: parent; name: Audio.micMuted ? "mic_off" : "mic"; size: 18; color: Audio.micMuted ? "#FCA5A5" : "#F1F5F9" }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { qp.selectedAudioRow = 3; Audio.toggleMicMute() } }
                                    }
                                    DeckSlider {
                                        Layout.fillWidth: true
                                        highlighted: qp.selectedAudioRow === 3
                                        value: Audio.micVolume
                                        onMoved: { qp.selectedAudioRow = 3; Audio.setMicVolume(Math.round(value)) }
                                    }
                                    Text {
                                        Layout.preferredWidth: 42
                                        text: Audio.micVolume + "%"
                                        color: "#E2E8F0"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#15FFFFFF" }

                            Text {
                                text: qsTr("PER-APP VOLUME (PIPEWIRE)")
                                color: "#94A3B8"
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Rectangle {
                                visible: Audio.appStreams.length === 0
                                Layout.fillWidth: true
                                height: 84
                                radius: 10
                                color: "#0DFFFFFF"
                                border.color: "#1AFFFFFF"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 14
                                    MonoIcon { name: "speaker"; size: 24; color: "#64748B" }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3
                                        Text {
                                            text: qsTr("No application playing audio")
                                            color: "#CBD5E1"
                                            font.pixelSize: 13
                                            font.weight: Font.Medium
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: qsTr("Games, Discord, browser and players will appear here")
                                            color: "#94A3B8"
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }

                            Repeater {
                                model: Audio.appStreams
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property bool isRowSel: qp.selectedAudioRow === (4 + index)
                                    Layout.fillWidth: true
                                    height: 68
                                    radius: 10
                                    color: isRowSel ? "#2452B043" : "#12FFFFFF"
                                    border.color: isRowSel ? "#52B043" : "#1AFFFFFF"
                                    border.width: isRowSel ? 1.5 : 1

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 4
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                Layout.fillWidth: true
                                                text: modelData.appName
                                                color: "#F8FAFC"
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                text: modelData.mute ? qsTr("MUTE") : (modelData.volume + "%")
                                                color: modelData.mute ? "#F87171" : "#CBD5E1"
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                            }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 10
                                            Rectangle {
                                                width: 26; height: 26; radius: 6
                                                color: modelData.mute ? "#45DC2626" : "#1AFFFFFF"
                                                MonoIcon { anchors.centerIn: parent; name: modelData.mute ? "mute" : "speaker"; size: 14; color: "#F1F5F9" }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Audio.toggleAppMute(modelData.index) }
                                            }
                                            DeckSlider {
                                                Layout.fillWidth: true
                                                highlighted: isRowSel
                                                value: modelData.volume
                                                onMoved: Audio.setAppVolume(modelData.index, Math.round(value))
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            visible: qp.activeTab === 1
                            Layout.fillWidth: true
                            spacing: 16

                            Rectangle {
                                Layout.fillWidth: true
                                height: 162
                                radius: 10
                                color: qp.selectedMediaRow === 0 ? "#2452B043" : "#14FFFFFF"
                                border.color: qp.selectedMediaRow === 0 ? "#52B043" : "#22FFFFFF"
                                border.width: qp.selectedMediaRow === 0 ? 2 : 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 12

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            text: Media.hasPlayer ? (Media.playerName + (Media.playerCount > 1 ? (" (" + (Media.playerIndex + 1) + "/" + Media.playerCount + ")") : "")) : qsTr("No active media")
                                            color: "#94A3B8"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            visible: qp.selectedMediaRow === 0
                                            text: qsTr("◀ ▶ Track · A Play/Pause")
                                            color: "#86EFAC"
                                            font.pixelSize: 11
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 14
                                        Rectangle {
                                            width: 60; height: 60; radius: 8
                                            color: "#20FFFFFF"
                                            clip: true
                                            Image {
                                                anchors.fill: parent
                                                source: Media.artUrl
                                                fillMode: Image.PreserveAspectCrop
                                                visible: status === Image.Ready
                                            }
                                            MonoIcon {
                                                anchors.centerIn: parent
                                                name: "music"
                                                size: 26
                                                color: "#94A3B8"
                                                visible: Media.artUrl.length === 0
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 3
                                            Text {
                                                Layout.fillWidth: true
                                                text: Media.title.length > 0 ? Media.title : qsTr("Nothing playing")
                                                color: "#F8FAFC"
                                                font.pixelSize: 15
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: Media.artist
                                                color: "#94A3B8"
                                                font.pixelSize: 13
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 22
                                        Rectangle {
                                            width: 40; height: 36; radius: 18; color: "#20FFFFFF"
                                            MonoIcon { anchors.centerIn: parent; name: "prev"; size: 17; color: "#F8FAFC" }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.previous() }
                                        }
                                        Rectangle {
                                            width: 52; height: 40; radius: 20; color: "#107C10"
                                            MonoIcon { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 19; color: "#FFFFFF" }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.playPause() }
                                        }
                                        Rectangle {
                                            width: 40; height: 36; radius: 18; color: "#20FFFFFF"
                                            MonoIcon { anchors.centerIn: parent; name: "next"; size: 17; color: "#F8FAFC" }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Media.next() }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 44
                                radius: 10
                                color: qp.selectedMediaRow === 1 ? "#2452B043" : "#12FFFFFF"
                                border.color: qp.selectedMediaRow === 1 ? "#52B043" : "#1CFFFFFF"
                                border.width: qp.selectedMediaRow === 1 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    Text { text: qsTr("Active player"); color: "#94A3B8"; font.pixelSize: 12 }
                                    Item { Layout.fillWidth: true }
                                    MonoIcon { name: "chevron_left"; size: 15; color: "#CBD5E1" }
                                    Text {
                                        text: Media.hasPlayer ? Media.playerName : qsTr("None")
                                        color: "#F8FAFC"
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                    }
                                    MonoIcon { name: "chevron_right"; size: 15; color: "#CBD5E1" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: qp.selectedMediaRow = 1
                                    onClicked: Media.cyclePlayer(1)
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: "#15FFFFFF" }

                            Text {
                                text: qsTr("VOICE DJ (GEMINI + KIOSKTUNES MCP)")
                                color: "#86EFAC"
                                font.pixelSize: 12
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 64
                                radius: 10
                                color: VoiceDj.state === "recording" ? "#CCDC2626" : (VoiceDj.state === "processing" ? "#CC1D4ED8" : "#CC107C10")
                                border.color: qp.selectedMediaRow === 2 ? "#A3E635" : "#52B043"
                                border.width: qp.selectedMediaRow === 2 ? 2.5 : 1.5

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 12
                                    MonoIcon {
                                        name: VoiceDj.state === "recording" ? "close" : "mic"
                                        size: 22
                                        color: "#FFFFFF"
                                    }
                                    Text {
                                        text: VoiceDj.state === "recording"
                                              ? qsTr("Stop and Send Request")
                                              : (VoiceDj.state === "processing" ? qsTr("Creating Playlist...") : qsTr("Record Music Request"))
                                        color: "#FFFFFF"
                                        font.pixelSize: 14
                                        font.bold: true
                                    }
                                    DeckButtonBadge { keyText: "Y" }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: qp.selectedMediaRow = 2
                                    onClicked: VoiceDj.toggleRecording(App.geminiApiKey)
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 50
                                radius: 10
                                color: qp.selectedMediaRow === 3 ? "#2452B043" : "#12FFFFFF"
                                border.color: qp.selectedMediaRow === 3 ? "#52B043" : "#1CFFFFFF"
                                border.width: qp.selectedMediaRow === 3 ? 1.5 : 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8
                                    Text { text: qsTr("Quick mix"); color: "#94A3B8"; font.pixelSize: 12 }
                                    Item { Layout.fillWidth: true }
                                    MonoIcon { name: "chevron_left"; size: 15; color: "#CBD5E1" }
                                    Text {
                                        text: qp.djPresets[qp.selectedDjPreset]
                                        color: "#F8FAFC"
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                    MonoIcon { name: "chevron_right"; size: 15; color: "#CBD5E1" }
                                    DeckButtonBadge { keyText: "A" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: qp.selectedMediaRow = 3
                                    onClicked: VoiceDj.quickPlayText(qp.djPresets[qp.selectedDjPreset], App.geminiApiKey)
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: VoiceDj.statusText
                                color: "#CBD5E1"
                                font.pixelSize: 13
                                wrapMode: Text.WordWrap
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                TextField {
                                    id: quickDjInput
                                    Layout.fillWidth: true
                                    placeholderText: qsTr("Or type your request (e.g. synthwave gaming)...")
                                    placeholderTextColor: "#64748B"
                                    color: "#F8FAFC"
                                    font.pixelSize: 13
                                    background: Rectangle {
                                        radius: 8
                                        color: "#16FFFFFF"
                                        border.color: quickDjInput.activeFocus ? "#52B043" : "#24FFFFFF"
                                    }
                                    onAccepted: {
                                        VoiceDj.quickPlayText(text, App.geminiApiKey)
                                        text = ""
                                    }
                                }
                                Rectangle {
                                    width: 74; height: 38; radius: 8; color: "#107C10"
                                    Text { anchors.centerIn: parent; text: qsTr("Play"); color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            VoiceDj.quickPlayText(quickDjInput.text, App.geminiApiKey)
                                            quickDjInput.text = ""
                                        }
                                    }
                                }
                            }
                        }

                        DisplaySettingsView {
                            id: qpDisplayView
                            visible: qp.activeTab === 2
                            Layout.fillWidth: true
                            compact: true
                        }

                        ColumnLayout {
                            visible: qp.activeTab === 3
                            Layout.fillWidth: true
                            spacing: 14

                            Rectangle {
                                Layout.fillWidth: true
                                height: 64
                                radius: 10
                                color: qp.selectedSysRow === 0 ? "#2E52B043" : (App.gamerModeActive ? "#22107C10" : "#14FFFFFF")
                                border.color: qp.selectedSysRow === 0 ? "#6EE738" : (App.gamerModeActive ? "#52B043" : "#22FFFFFF")
                                border.width: qp.selectedSysRow === 0 ? 2 : 1.5

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Text { text: qsTr("Gamer Mode (Hide KDE Plasma)"); color: "#F8FAFC"; font.pixelSize: 14; font.weight: Font.DemiBold }
                                        Text { text: App.gamerModeActive ? qsTr("Active · Pure KWin console") : qsTr("Inactive · KDE Desktop"); color: "#94A3B8"; font.pixelSize: 12 }
                                    }
                                    DeckSwitch {
                                        checked: App.gamerModeActive
                                        onToggled: App.toggleGamerMode()
                                    }
                                }
                                MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; onEntered: qp.selectedSysRow = 0 }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 148
                                radius: 10
                                color: "#12FFFFFF"
                                border.color: "#1EFFFFFF"
                                border.width: 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 16
                                    spacing: 10
                                    Text {
                                        text: qsTr("TELEMETRY · %1").arg(SysMon.gpuName)
                                        color: "#94A3B8"
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "GPU: " + SysMon.gpuUtil + "%"; color: "#86EFAC"; font.pixelSize: 14; font.bold: true }
                                        Item { Layout.fillWidth: true }
                                        Text { text: "Temp: " + SysMon.gpuTemp + "°C"; color: SysMon.gpuTemp > 80 ? "#F87171" : "#F8FAFC"; font.pixelSize: 14; font.bold: true }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 8
                                        radius: 4
                                        color: "#24FFFFFF"
                                        Rectangle {
                                            width: parent.width * Math.min(1.0, SysMon.gpuUtil / 100.0)
                                            height: parent.height
                                            radius: 4
                                            color: "#52B043"
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text { text: "VRAM: " + SysMon.vramUsedMb + " / " + SysMon.vramTotalMb + " MB"; color: "#CBD5E1"; font.pixelSize: 12 }
                                        Item { Layout.fillWidth: true }
                                        Text { text: "CPU: " + SysMon.cpuUtil + "%"; color: "#CBD5E1"; font.pixelSize: 12 }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 50
                                radius: 10
                                color: qp.selectedSysRow === 1 ? "#2452B043" : "#14FFFFFF"
                                border.color: qp.selectedSysRow === 1 ? "#52B043" : "#22FFFFFF"
                                border.width: qp.selectedSysRow === 1 ? 1.5 : 1
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 10
                                    MonoIcon { name: "bolt"; size: 18; color: "#86EFAC" }
                                    Text { text: qsTr("Power Profile"); color: "#F8FAFC"; font.pixelSize: 13; font.weight: Font.Medium }
                                    Item { Layout.fillWidth: true }
                                    Text { text: SysMon.powerProfile; color: "#86EFAC"; font.pixelSize: 13; font.bold: true }
                                    DeckButtonBadge { visible: qp.selectedSysRow === 1; keyText: "A" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: qp.selectedSysRow = 1
                                    onClicked: SysMon.cyclePowerProfile()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 50
                                radius: 10
                                color: qp.selectedSysRow === 2 ? "#2452B043" : "#14FFFFFF"
                                border.color: qp.selectedSysRow === 2 ? "#52B043" : "#22FFFFFF"
                                border.width: qp.selectedSysRow === 2 ? 1.5 : 1
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    spacing: 10
                                    MonoIcon { name: "camera"; size: 18; color: "#E2E8F0" }
                                    Text { text: qsTr("Take Screenshot"); color: "#F8FAFC"; font.pixelSize: 13; font.weight: Font.Medium }
                                    Item { Layout.fillWidth: true }
                                    DeckButtonBadge { visible: qp.selectedSysRow === 2; keyText: "A" }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: qp.selectedSysRow = 2
                                    onClicked: { App.hideOverlay(); screenshotTimer.restart() }
                                }
                            }
                        }

                        ColumnLayout {
                            visible: qp.activeTab === 4 && SteamAch.hasActiveGame
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                height: 86
                                radius: 10
                                color: "#1852B043"
                                border.color: "#52B043"
                                border.width: 1

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 14
                                    spacing: 8
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Text {
                                            Layout.fillWidth: true
                                            text: SteamAch.gameName
                                            color: "#FFFFFF"
                                            font.pixelSize: 15
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }
                                        Text {
                                            text: SteamAch.unlockedCount + " / " + SteamAch.totalCount
                                            color: "#86EFAC"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 7
                                        radius: 4
                                        color: "#28FFFFFF"
                                        Rectangle {
                                            width: SteamAch.totalCount > 0 ? parent.width * (SteamAch.unlockedCount / SteamAch.totalCount) : 0
                                            height: parent.height
                                            radius: 4
                                            color: "#52B043"
                                        }
                                    }
                                    Text {
                                        visible: SteamAch.statusNote.length > 0
                                        Layout.fillWidth: true
                                        text: SteamAch.statusNote
                                        color: "#CBD5E1"
                                        font.pixelSize: 11
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            Text {
                                visible: SteamAch.loading
                                text: qsTr("Loading Steam achievements...")
                                color: "#94A3B8"
                                font.pixelSize: 13
                            }

                            Text {
                                visible: !SteamAch.loading && SteamAch.lockedList.length > 0
                                text: qsTr("LOCKED (GLOBAL RARITY)")
                                color: "#94A3B8"
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Repeater {
                                model: SteamAch.lockedList
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.max(62, achCol.implicitHeight + 18)
                                    radius: 8
                                    color: "#12FFFFFF"
                                    border.color: "#1AFFFFFF"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 10

                                        Rectangle {
                                            width: 40; height: 40; radius: 6; color: "#22FFFFFF"; clip: true
                                            Image {
                                                anchors.fill: parent
                                                source: modelData.icon || ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                visible: status === Image.Ready
                                            }
                                            MonoIcon {
                                                anchors.centerIn: parent
                                                name: "trophy"
                                                size: 18
                                                color: "#64748B"
                                                visible: !modelData.icon || modelData.icon.length === 0
                                            }
                                        }

                                        ColumnLayout {
                                            id: achCol
                                            Layout.fillWidth: true
                                            spacing: 2
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.name
                                                    color: "#F1F5F9"
                                                    font.pixelSize: 13
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Rectangle {
                                                    height: 20
                                                    width: pctLbl.implicitWidth + 12
                                                    radius: 10
                                                    color: "#24FFFFFF"
                                                    Text {
                                                        id: pctLbl
                                                        anchors.centerIn: parent
                                                        text: modelData.percent
                                                        color: "#CBD5E1"
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                    }
                                                }
                                            }
                                            Text {
                                                visible: modelData.description.length > 0
                                                Layout.fillWidth: true
                                                text: modelData.description
                                                color: "#94A3B8"
                                                font.pixelSize: 11
                                                wrapMode: Text.WordWrap
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: !SteamAch.loading && SteamAch.unlockedList.length > 0
                                text: qsTr("UNLOCKED (%1)").arg(SteamAch.unlockedList.length)
                                color: "#86EFAC"
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1
                            }

                            Repeater {
                                model: SteamAch.unlockedList
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.max(58, unlCol.implicitHeight + 18)
                                    radius: 8
                                    color: "#1A107C10"
                                    border.color: "#4552B043"
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 10

                                        Rectangle {
                                            width: 40; height: 40; radius: 6; color: "#22FFFFFF"; clip: true
                                            Image {
                                                anchors.fill: parent
                                                source: modelData.icon || ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                visible: status === Image.Ready
                                            }
                                            MonoIcon {
                                                anchors.centerIn: parent
                                                name: "trophy"
                                                size: 18
                                                color: "#86EFAC"
                                                visible: !modelData.icon || modelData.icon.length === 0
                                            }
                                        }

                                        ColumnLayout {
                                            id: unlCol
                                            Layout.fillWidth: true
                                            spacing: 2
                                            RowLayout {
                                                Layout.fillWidth: true
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: modelData.name
                                                    color: "#F0FDF4"
                                                    font.pixelSize: 13
                                                    font.weight: Font.DemiBold
                                                    elide: Text.ElideRight
                                                }
                                                Text {
                                                    text: modelData.percent
                                                    color: "#86EFAC"
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                }
                                            }
                                            Text {
                                                visible: modelData.description.length > 0
                                                Layout.fillWidth: true
                                                text: modelData.description
                                                color: "#CBD5E1"
                                                font.pixelSize: 11
                                                wrapMode: Text.WordWrap
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 44
                    color: "#D90A0C10"
                    border.color: "#15FFFFFF"
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 18
                        anchors.rightMargin: 18
                        spacing: 14
                        DeckButtonBadge { keyText: "LB/RB"; label: qsTr("Tabs") }
                        DeckButtonBadge { keyText: "◀ ▶"; label: qsTr("Adjust") }
                        Item { Layout.fillWidth: true }
                        DeckButtonBadge { keyText: "B"; label: qsTr("Close") }
                    }
                }
            }
        }
    }
}
