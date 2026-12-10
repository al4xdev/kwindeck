import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Window {
    id: root
    title: "KWinDeck"
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint

    property string closeModalWindowId: ""
    property string closeModalName: ""
    property bool addGameOpen: false

    function requestCloseTile(windowId, name) {
        if (!windowId || windowId.length === 0) return
        closeModalWindowId = windowId
        closeModalName = name
    }

    function handleBack() {
        if (App.mode === "launching") {
            Sfx.play("back")
            Launcher.cancelLaunch()
            App.showDashboard()
            return
        }
        if (closeModalWindowId.length > 0) {
            Sfx.play("back")
            closeModalWindowId = ""
        } else if (addGameOpen) {
            Sfx.play("back")
            addGameOpen = false
        } else if (App.mode === "dashboard" && dashboard.libraryGridOpen) {
            dashboard.closeLibraryGrid()
        } else if (App.mode === "dashboard" && dashboard.activeSection !== "home") {
            Sfx.play("back")
            dashboard.activeSection = "home"
        } else if (App.mode === "dashboard" && App.gamerModeActive) {
            dashboard.activeSection = "home"
        } else {
            Sfx.play("fly_out")
            App.hideOverlay()
        }
    }

    Item {
        id: keyHandler
        anchors.fill: parent
        focus: App.visible

        Keys.onPressed: (event) => {
            if (closeModalWindowId.length > 0) {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_B) {
                    handleBack()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    Launcher.closeRunningTileByWindowId(closeModalWindowId, closeModalName)
                    closeModalWindowId = ""
                    event.accepted = true
                }
                return
            }

            if (addGameOpen) {
                if (event.key === Qt.Key_Escape) {
                    handleBack()
                    event.accepted = true
                }
                return
            }

            if (event.key === Qt.Key_Escape) {
                handleBack()
                event.accepted = true
            } else if (App.mode === "launching") {
                if (event.key === Qt.Key_B || event.key === Qt.Key_Backspace) {
                    handleBack()
                    event.accepted = true
                }
            } else if (App.mode === "dashboard") {
                dashboard.handleKey(event)
            } else if (App.mode === "quick") {
                quickPanel.handleKey(event)
            }
        }
    }

    Connections {
        target: App
        function onModeChanged() {
            if (App.visible) {
                keyHandler.forceActiveFocus()
            } else {
                closeModalWindowId = ""
                addGameOpen = false
            }
        }
    }

    Connections {
        target: Gamepad
        function onButtonB() {
            root.handleBack()
        }
        function onButtonA() {
            if (closeModalWindowId.length > 0) {
                Launcher.closeRunningTileByWindowId(closeModalWindowId, closeModalName)
                closeModalWindowId = ""
                return
            }
            if (App.mode === "dashboard") dashboard.handleGamepadA()
            else if (App.mode === "quick") quickPanel.handleGamepadA()
        }
        function onButtonX() {
            if (closeModalWindowId.length > 0 || addGameOpen) return
            if (App.mode === "dashboard") dashboard.handleGamepadX()
            else if (App.mode === "quick") quickPanel.handleGamepadX()
        }
        function onButtonY() {
            if (closeModalWindowId.length > 0 || addGameOpen || App.mode === "launching") return
            VoiceDj.toggleRecording(App.geminiApiKey)
        }
        function onButtonLB() {
            if (App.mode === "dashboard") dashboard.cycleSection(-1)
            else if (App.mode === "quick") quickPanel.cycleTab(-1)
        }
        function onButtonRB() {
            if (App.mode === "dashboard") dashboard.cycleSection(1)
            else if (App.mode === "quick") quickPanel.cycleTab(1)
        }
        function onNavLeft() {
            if (App.mode === "dashboard") dashboard.moveFocus(-1, 0)
            else if (App.mode === "quick") quickPanel.adjustCurrent(-5)
        }
        function onNavRight() {
            if (App.mode === "dashboard") dashboard.moveFocus(1, 0)
            else if (App.mode === "quick") quickPanel.adjustCurrent(5)
        }
        function onNavUp() {
            if (App.mode === "dashboard") dashboard.moveFocus(0, -1)
            else if (App.mode === "quick") quickPanel.moveItem(-1)
        }
        function onNavDown() {
            if (App.mode === "dashboard") dashboard.moveFocus(0, 1)
            else if (App.mode === "quick") quickPanel.moveItem(1)
        }
    }

    DeckDashboard {
        id: dashboard
        anchors.fill: parent
        visible: App.showDashboardSurface
        onRequestCloseApp: (windowId, name) => root.requestCloseTile(windowId, name)
        onRequestAddGame: root.addGameOpen = true
    }

    QuickPanel {
        id: quickPanel
        anchors.fill: parent
        visible: App.mode === "quick"
    }

    LaunchSplash {
        id: launchSplash
        anchors.fill: parent
        visible: App.mode === "launching"
        z: 50
        onCancelRequested: root.handleBack()
    }

    CloseConfirmModal {
        anchors.fill: parent
        visible: root.closeModalWindowId.length > 0
        appName: root.closeModalName
        onConfirmed: {
            Launcher.closeRunningTileByWindowId(root.closeModalWindowId, root.closeModalName)
            root.closeModalWindowId = ""
        }
        onCancelled: root.closeModalWindowId = ""
    }

    AddGameModal {
        anchors.fill: parent
        visible: root.addGameOpen
        onClosed: {
            root.addGameOpen = false
            keyHandler.forceActiveFocus()
        }
    }

    Rectangle {
        id: toastBanner
        visible: App.toastVisible
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 28
        z: 999
        height: 44
        width: Math.min(toastText.implicitWidth + 44, parent.width - 80)
        radius: 22
        color: "#E8161B22"
        border.color: "#52B043"
        border.width: 1.5

        Text {
            id: toastText
            anchors.centerIn: parent
            text: App.toastMessage
            color: "#F5F7FA"
            font.pixelSize: 14
            font.weight: Font.Medium
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width - 28)
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
