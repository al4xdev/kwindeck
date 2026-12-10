import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts

Item {
    id: dash

    signal requestCloseApp(string windowId, string appName)
    signal requestAddGame()

    property string activeSection: "home"
    property int focusedRow: 0
    property int focusedTileIndex: 0
    property string focusedTileId: ""
    property bool userMovedTileFocus: false
    property int focusedCardIndex: 0
    property bool libraryGridOpen: false
    property bool libraryGridExpanded: false
    property int libraryFocusIndex: 0
    property real libStartX: 400
    property real libStartY: 800
    property real libStartW: 400
    property real libStartH: 180
    readonly property int libraryColumns: 4

    function openLibraryGrid() {
        Sfx.play("modal")
        var cardItem = wideCardsRepeater.itemAt(1)
        if (cardItem) {
            var pos = cardItem.mapToItem(dash, 0, 0)
            libStartX = pos.x
            libStartY = pos.y
            libStartW = cardItem.width
            libStartH = cardItem.height
        }
        libraryFocusIndex = 0
        libraryGridExpanded = false
        libraryGridOpen = true
        libExpandTimer.restart()
    }

    function closeLibraryGrid() {
        if (!libraryGridOpen) return
        Sfx.play("back")
        var cardItem = wideCardsRepeater.itemAt(1)
        if (cardItem) {
            var pos = cardItem.mapToItem(dash, 0, 0)
            libStartX = pos.x
            libStartY = pos.y
            libStartW = cardItem.width
            libStartH = cardItem.height
        }
        libraryGridExpanded = false
        libCollapseTimer.restart()
    }

    Timer {
        id: libExpandTimer
        interval: 16
        onTriggered: dash.libraryGridExpanded = true
    }

    Timer {
        id: libCollapseTimer
        interval: 300
        onTriggered: {
            if (!dash.libraryGridExpanded) {
                dash.libraryGridOpen = false
            }
        }
    }

    property bool isLaunching: false
    property string launchTileId: ""
    property var launchTile: null
    property real launchStartX: 0
    property real launchStartY: 0
    property real launchStartW: 250
    property real launchStartH: 236
    property bool launchExpanded: false
    property bool launchDissolving: false

    property bool isMinimizing: false
    property bool minimizeShrunk: false
    property real minTargetX: 52
    property real minTargetY: 500
    property real minTargetW: 250
    property real minTargetH: 236

    property bool enteredAnim: false

    readonly property bool elementsDispersed: isLaunching || (isMinimizing && !minimizeShrunk)
    readonly property bool previewOverlayActive: (isLaunching && launchTile !== null) || (isMinimizing && Launcher.lastCapturedScreenUrl.length > 0)
    readonly property bool previewAtFullScreen: (isLaunching && launchExpanded) || (isMinimizing && !minimizeShrunk)

    scale: (isMinimizing || enteredAnim) ? 1.0 : 1.03
    opacity: (isMinimizing || enteredAnim) ? 1.0 : 0.0
    Behavior on scale { enabled: !dash.isMinimizing; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Behavior on opacity { enabled: !dash.isMinimizing; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    function stopAllTransitionTimers() {
        enterAnimTimer.stop()
        minimizeShrinkTimer.stop()
        minimizeFinishTimer.stop()
        launchExpandTimer.stop()
        launchFocusTimer.stop()
        launchDissolveTimer.stop()
        launchFinishTimer.stop()
        libExpandTimer.stop()
        libCollapseTimer.stop()
    }

    function beginDashboardEnter() {
        stopAllTransitionTimers()
        isLaunching = false
        launchExpanded = false
        launchDissolving = false
        launchTileId = ""
        libraryGridOpen = false
        libraryGridExpanded = false
        libraryFocusIndex = 0
        focusedRow = 0
        focusedTileIndex = 0
        focusedTileId = ""
        userMovedTileFocus = false
        activeSection = "home"

        if (Launcher.lastCapturedScreenUrl.length > 0) {
            minTargetW = Math.round(250 * uiScale)
            minTargetH = Math.round(236 * uiScale)
            minTargetX = Math.round(52 * uiScale)
            minTargetY = dash.height
                         - Math.round(16 * uiScale)
                         - Math.round(32 * uiScale)
                         - Math.round(14 * uiScale)
                         - Math.round(166 * uiScale)
                         - Math.round(22 * uiScale)
                         - minTargetH
            enteredAnim = true
            minimizeShrunk = false
            isMinimizing = true
            minimizeShrinkTimer.restart()
            minimizeFinishTimer.restart()
        } else {
            isMinimizing = false
            minimizeShrunk = false
            enteredAnim = false
            enterAnimTimer.restart()
        }
    }

    Connections {
        target: App
        function onOverlayShown(mode) {
            if (mode === "dashboard") {
                dash.beginDashboardEnter()
            }
        }
    }

    Connections {
        target: Launcher
        function onTilesChanged() {
            if (Launcher.tiles.length === 0) {
                dash.focusedTileIndex = 0
                dash.focusedTileId = ""
                return
            }
            if (!dash.userMovedTileFocus || dash.focusedTileId.length === 0) {
                dash.focusedTileIndex = 0
                dash.focusedTileId = Launcher.tiles[0].id || ""
                return
            }
            for (var i = 0; i < Launcher.tiles.length; i++) {
                if (Launcher.tiles[i].id === dash.focusedTileId) {
                    dash.focusedTileIndex = i
                    return
                }
            }
            dash.focusedTileIndex = Math.max(0, Math.min(dash.focusedTileIndex, Launcher.tiles.length - 1))
            dash.focusedTileId = Launcher.tiles[dash.focusedTileIndex].id || ""
        }
    }

    onVisibleChanged: {
        if (!visible) {
            stopAllTransitionTimers()
            enteredAnim = false
            isLaunching = false
            launchExpanded = false
            launchDissolving = false
            launchTileId = ""
            isMinimizing = false
            minimizeShrunk = false
        } else if (!isMinimizing && !enteredAnim) {
            enterAnimTimer.restart()
        }
    }

    Timer {
        id: enterAnimTimer
        interval: 16
        onTriggered: dash.enteredAnim = true
    }

    Timer {
        id: minimizeShrinkTimer
        interval: 45
        onTriggered: {
            var item0 = dockList.itemAtIndex(0)
            if (item0) {
                var pos = item0.mapToItem(dash, 0, 0)
                dash.minTargetX = pos.x
                dash.minTargetY = pos.y
                dash.minTargetW = item0.width
                dash.minTargetH = item0.height
            }
            dash.minimizeShrunk = true
        }
    }

    Timer {
        id: minimizeFinishTimer
        interval: 540
        onTriggered: {
            dash.isMinimizing = false
            dash.minimizeShrunk = false
            Launcher.clearLastCapturedScreen()
        }
    }

    function startLaunchAnimation(idx) {
        if (isLaunching || idx < 0 || idx >= Launcher.tiles.length) return
        Sfx.play("launch")
        var tile = Launcher.tiles[idx]
        if (!tile.running) {
            Launcher.launchTileWithSplash(tile.id)
            return
        }
        var delegateItem = dockList.itemAtIndex(idx)
        if (delegateItem) {
            var pos = delegateItem.mapToItem(dash, 0, 0)
            launchStartX = pos.x
            launchStartY = pos.y
            launchStartW = delegateItem.width
            launchStartH = delegateItem.height
        } else {
            launchStartW = Math.round(250 * uiScale)
            launchStartH = Math.round(236 * uiScale)
            launchStartX = (dash.width - launchStartW) / 2
            launchStartY = (dash.height - launchStartH) / 2
        }

        launchTile = tile
        launchTileId = tile.id || ""
        launchExpanded = false
        launchDissolving = false
        isLaunching = true

        if (!tile.running) {
            Launcher.activateTileByIdDeferredHide(launchTileId)
        }

        launchExpandTimer.restart()
        launchFocusTimer.restart()
        launchDissolveTimer.restart()
        launchFinishTimer.restart()
    }

    Timer {
        id: launchExpandTimer
        interval: 16
        onTriggered: {
            if (dash.isLaunching) dash.launchExpanded = true
        }
    }

    Timer {
        id: launchFocusTimer
        interval: 200
        onTriggered: {
            if (dash.isLaunching && dash.launchTile && dash.launchTile.running && dash.launchTileId.length > 0) {
                Launcher.activateTileByIdDeferredHide(dash.launchTileId)
            }
        }
    }

    Timer {
        id: launchDissolveTimer
        interval: 260
        onTriggered: {
            if (dash.isLaunching) {
                dash.launchDissolving = true
            }
        }
    }

    Timer {
        id: launchFinishTimer
        interval: 410
        onTriggered: {
            if (dash.isLaunching) {
                dash.isLaunching = false
                dash.launchExpanded = false
                dash.launchDissolving = false
                dash.launchTileId = ""
                App.hideOverlay()
            }
        }
    }

    readonly property real uiScale: Math.max(0.85, Math.min(1.45, height / 1080.0))
    readonly property var sectionList: ["home", "display", "system"]

    readonly property var focusedTile: {
        if (libraryGridOpen && Launcher.libraryGames.length > 0) {
            var lIdx = Math.max(0, Math.min(libraryFocusIndex, Launcher.libraryGames.length - 1))
            return Launcher.libraryGames[lIdx]
        }
        if (Launcher.tiles.length === 0) return null
        var idx = Math.max(0, Math.min(focusedTileIndex, Launcher.tiles.length - 1))
        return Launcher.tiles[idx]
    }

    readonly property string fallbackHeroArt: {
        for (var i = 0; i < Launcher.tiles.length; ++i) {
            var t = Launcher.tiles[i]
            if (t.heroArt && t.heroArt.length > 0) return t.heroArt
            if (t.headerArt && t.headerArt.length > 0) return t.headerArt
        }
        return ""
    }

    readonly property bool usingFallbackHero: {
        if (!focusedTile) return true
        return !(focusedTile.heroArt && focusedTile.heroArt.length > 0)
    }

    readonly property string currentHeroArt: {
        if (focusedTile && focusedTile.heroArt && focusedTile.heroArt.length > 0) return focusedTile.heroArt
        return fallbackHeroArt
    }

    function cycleSection(delta) {
        Sfx.play("tab")
        var idx = sectionList.indexOf(activeSection)
        var next = (idx + delta + sectionList.length) % sectionList.length
        activeSection = sectionList[next]
    }

    function moveFocus(dx, dy) {
        Sfx.play("nav")
        if (libraryGridOpen) {
            var count = Launcher.libraryGames.length
            if (count === 0) return
            var next = libraryFocusIndex + dx + (dy * libraryColumns)
            libraryFocusIndex = Math.max(0, Math.min(count - 1, next))
            libraryGridView.positionViewAtIndex(libraryFocusIndex, GridView.Contain)
            return
        }
        if (activeSection === "display") {
            if (dy !== 0) dashDisplayView.moveRow(dy)
            if (dx !== 0) dashDisplayView.adjustRow(dx)
            return
        }
        if (activeSection === "system") {
            if (dy !== 0) dashSystemView.moveRow(dy)
            if (dx !== 0) dashSystemView.adjustRow(dx)
            return
        }
        if (dy !== 0) {
            focusedRow = Math.max(0, Math.min(1, focusedRow + dy))
            return
        }
        if (focusedRow === 0 && Launcher.tiles.length > 0) {
            focusedTileIndex = Math.max(0, Math.min(Launcher.tiles.length - 1, focusedTileIndex + dx))
            focusedTileId = Launcher.tiles[focusedTileIndex] ? (Launcher.tiles[focusedTileIndex].id || "") : ""
            userMovedTileFocus = true
            dockList.positionViewAtIndex(focusedTileIndex, ListView.Contain)
        } else if (focusedRow === 1) {
            focusedCardIndex = Math.max(0, Math.min(3, focusedCardIndex + dx))
        }
    }

    function handleGamepadA() {
        if (isLaunching) return
        if (libraryGridOpen) {
            if (Launcher.libraryGames.length > 0) {
                var game = Launcher.libraryGames[libraryFocusIndex]
                libraryGridExpanded = false
                libraryGridOpen = false
                for (var i = 0; i < Launcher.tiles.length; ++i) {
                    if (Launcher.tiles[i].id === game.id) {
                        focusedRow = 0
                        focusedTileIndex = i
                        startLaunchAnimation(i)
                        return
                    }
                }
                Sfx.play("launch")
                if (!game.running) {
                    Launcher.launchTileWithSplash(game.id)
                } else {
                    Launcher.activateTileByIdDeferredHide(game.id)
                    App.hideOverlay()
                }
            }
            return
        }
        if (activeSection === "display") {
            dashDisplayView.activateRow()
            return
        }
        if (activeSection === "system") {
            dashSystemView.activateRow()
            return
        }
        if (focusedRow === 0 && Launcher.tiles.length > 0) {
            startLaunchAnimation(focusedTileIndex)
        } else if (focusedRow === 1) {
            triggerWideCard(focusedCardIndex)
        }
    }

    function handleGamepadX() {
        if (activeSection !== "home" || focusedRow !== 0 || !focusedTile) return
        if (focusedTile.running && focusedTile.windowId) {
            requestCloseApp(focusedTile.windowId, focusedTile.name)
        }
    }

    function triggerWideCard(index) {
        if (index === 0) App.openSteamBigPicture()
        else if (index === 1) openLibraryGrid()
        else if (index === 2) VoiceDj.toggleRecording(App.geminiApiKey)
        else if (index === 3) requestAddGame()
    }

    function handleKey(event) {
        if (event.key === Qt.Key_Tab) { cycleSection(1); event.accepted = true }
        else if (event.key === Qt.Key_Backtab) { cycleSection(-1); event.accepted = true }
        else if (event.key === Qt.Key_Left) { moveFocus(-1, 0); event.accepted = true }
        else if (event.key === Qt.Key_Right) { moveFocus(1, 0); event.accepted = true }
        else if (event.key === Qt.Key_Up) { moveFocus(0, -1); event.accepted = true }
        else if (event.key === Qt.Key_Down) { moveFocus(0, 1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { handleGamepadA(); event.accepted = true }
        else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) { handleGamepadX(); event.accepted = true }
    }

    Item {
        id: backdropLayer
        anchors.fill: parent
        opacity: dash.launchDissolving ? 0.0 : 1.0
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            color: "#090B0E"
        }

        Image {
            id: heroBackdrop
            anchors.fill: parent
            source: dash.currentHeroArt
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            scale: dash.isLaunching ? 1.08 : 1.0
            opacity: status === Image.Ready ? (dash.usingFallbackHero ? 0.52 : 0.92) : 0.0
            Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        }

        MultiEffect {
            anchors.fill: heroBackdrop
            source: heroBackdrop
            visible: dash.usingFallbackHero && heroBackdrop.status === Image.Ready
            blurEnabled: true
            blur: 0.72
            blurMax: 48
            saturation: -0.25
        }

        Rectangle {
            anchors.fill: parent
            opacity: dash.usingFallbackHero ? 0.55 : 0.20
            gradient: Gradient {
                GradientStop { position: 0.0; color: dash.focusedTile ? dash.focusedTile.accentColor : "#107C10" }
                GradientStop { position: 0.65; color: "transparent" }
            }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.00; color: "#CC07090C" }
                GradientStop { position: 0.18; color: "#2807090C" }
                GradientStop { position: 0.48; color: "#3007090C" }
                GradientStop { position: 0.72; color: "#D9080A0E" }
                GradientStop { position: 1.00; color: "#FA06080B" }
            }
        }
    }

    RowLayout {
        id: topBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Math.round(30 * dash.uiScale)
        anchors.leftMargin: Math.round(52 * dash.uiScale)
        anchors.rightMargin: Math.round(52 * dash.uiScale)
        height: Math.round(54 * dash.uiScale)
        spacing: 16
        opacity: dash.elementsDispersed ? 0.0 : 1.0
        transform: Translate {
            y: dash.elementsDispersed ? -56 : 0
            Behavior on y { NumberAnimation { duration: dash.isMinimizing ? 400 : 220; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: dash.isMinimizing ? 360 : 200; easing.type: Easing.OutCubic } }

        RowLayout {
            spacing: Math.round(14 * dash.uiScale)

            Rectangle {
                width: Math.round(44 * dash.uiScale)
                height: Math.round(44 * dash.uiScale)
                radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#52B043" }
                    GradientStop { position: 1.0; color: "#107C10" }
                }
                border.color: "#99FFFFFF"
                border.width: 1.5
                Text {
                    anchors.centerIn: parent
                    text: App.userName.length > 0 ? App.userName.charAt(0).toUpperCase() : "G"
                    color: "#FFFFFF"
                    font.pixelSize: Math.round(19 * dash.uiScale)
                    font.bold: true
                }
            }

            ColumnLayout {
                spacing: 3
                RowLayout {
                    spacing: 9
                    Text {
                        text: App.userName
                        color: "#F8FAFC"
                        font.pixelSize: Math.round(17 * dash.uiScale)
                        font.weight: Font.DemiBold
                    }
                    Rectangle {
                        Layout.preferredHeight: Math.round(20 * dash.uiScale)
                        Layout.preferredWidth: badgeText.implicitWidth + 16
                        radius: 4
                        color: App.gamerModeActive ? "#107C10" : "#33FFFFFF"
                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: App.gamerModeActive ? qsTr("CONSOLE MODE") : "KDE"
                            color: "#FFFFFF"
                            font.pixelSize: Math.round(10 * dash.uiScale)
                            font.bold: true
                            font.letterSpacing: 0.9
                        }
                    }
                }
                Text {
                    text: SysMon.gpuName + " · " + SysMon.gpuTemp + "°C"
                    color: "#CBD5E1"
                    font.pixelSize: Math.round(12.5 * dash.uiScale)
                }
            }
        }

        Item { Layout.fillWidth: true }

        RowLayout {
            spacing: Math.round(14 * dash.uiScale)

            DeckButtonBadge { keyText: "LB" }

            Repeater {
                model: [
                    { id: "home", icon: "library", tip: qsTr("Home") },
                    { id: "display", icon: "display", tip: qsTr("Display") },
                    { id: "system", icon: "system", tip: qsTr("System") }
                ]

                delegate: Item {
                    required property var modelData
                    readonly property bool isSelected: dash.activeSection === modelData.id
                    width: Math.round(44 * dash.uiScale)
                    height: Math.round(44 * dash.uiScale)

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: isSelected ? "#38FFFFFF" : (navMouse.containsMouse ? "#22FFFFFF" : "transparent")
                        border.color: isSelected ? "#52B043" : "transparent"
                        border.width: isSelected ? 2 : 0
                        Behavior on color { ColorAnimation { duration: 130 } }
                    }

                    MonoIcon {
                        anchors.centerIn: parent
                        name: modelData.icon
                        size: Math.round(22 * dash.uiScale)
                        color: isSelected ? "#FFFFFF" : (navMouse.containsMouse ? "#F1F5F9" : "#CBD5E1")
                    }

                    MouseArea {
                        id: navMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dash.activeSection = modelData.id
                    }
                }
            }

            DeckButtonBadge { keyText: "RB" }
        }

        Item { Layout.fillWidth: true }

        RowLayout {
            spacing: Math.round(18 * dash.uiScale)

            RowLayout {
                visible: Gamepad.headsetBattery >= 0
                spacing: 6
                MonoIcon {
                    name: "headphones"
                    size: Math.round(19 * dash.uiScale)
                    color: Gamepad.headsetBattery <= 20 ? "#F87171" : "#E2E8F0"
                }
                Text {
                    text: Gamepad.headsetBattery + "%"
                    color: Gamepad.headsetBattery <= 20 ? "#F87171" : "#E2E8F0"
                    font.pixelSize: Math.round(14 * dash.uiScale)
                    font.weight: Font.Medium
                }
            }

            RowLayout {
                visible: Gamepad.connected
                spacing: 8
                MonoIcon {
                    name: "gamepad"
                    size: Math.round(20 * dash.uiScale)
                    color: "#E2E8F0"
                }
                Item {
                    visible: Gamepad.batteryLevel >= 0
                    Layout.preferredWidth: Math.round(26 * dash.uiScale)
                    Layout.preferredHeight: Math.round(14 * dash.uiScale)
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width - 3
                        radius: 3
                        color: "transparent"
                        border.color: Gamepad.batteryLevel <= 20 ? "#F87171" : "#E2E8F0"
                        border.width: 1.5
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 2.5
                            radius: 1.5
                            color: Gamepad.batteryLevel <= 20 ? "#F87171" : "#E2E8F0"
                            width: Math.max(2, Math.round((parent.width - 5) * Math.max(0, Math.min(100, Gamepad.batteryLevel)) / 100.0))
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2.5
                        height: parent.height * 0.48
                        radius: 1
                        color: Gamepad.batteryLevel <= 20 ? "#F87171" : "#E2E8F0"
                    }
                }
                Text {
                    visible: Gamepad.batteryLevel >= 0
                    text: Gamepad.batteryLevel + "%"
                    color: "#E2E8F0"
                    font.pixelSize: Math.round(14 * dash.uiScale)
                    font.weight: Font.Medium
                }
            }

            Text {
                text: App.clockText
                color: "#F8FAFC"
                font.pixelSize: Math.round(18 * dash.uiScale)
                font.weight: Font.Medium
            }
        }
    }

    Item {
        id: slideViewport
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topBar.bottom
        anchors.bottom: promptFooter.top
        clip: true

        readonly property int sectionIndex: Math.max(0, dash.sectionList.indexOf(dash.activeSection))

        Item {
            id: slideTrack
            y: 0
            height: slideViewport.height
            width: slideViewport.width * 3
            x: -slideViewport.sectionIndex * slideViewport.width

            Behavior on x {
                NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
            }

            Item {
                id: homeContent
                x: 0
                y: 0
                width: slideViewport.width
                height: slideViewport.height

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Math.round(52 * dash.uiScale)
                    anchors.rightMargin: Math.round(52 * dash.uiScale)
                    anchors.bottomMargin: Math.round(14 * dash.uiScale)
                    spacing: Math.round(22 * dash.uiScale)

            ListView {
                id: dockList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(248 * dash.uiScale)
                orientation: ListView.Horizontal
                spacing: Math.round(18 * dash.uiScale)
                clip: false
                model: Launcher.tiles

                delegate: Item {
                    id: tileWrapper
                    required property var modelData
                    required property int index
                    readonly property bool isFocused: dash.focusedRow === 0 && dash.focusedTileIndex === index

                    width: Math.round((isFocused ? 250 : 188) * dash.uiScale)
                    height: Math.round((isFocused ? 236 : 178) * dash.uiScale)
                    anchors.bottom: parent ? parent.bottom : undefined

                    readonly property bool isTargetTile: (dash.isLaunching && modelData.id === dash.launchTileId) || (dash.isMinimizing && index === 0)
                    opacity: (dash.elementsDispersed || isTargetTile) ? 0.0 : 1.0
                    scale: (dash.elementsDispersed && !isTargetTile) ? 0.88 : 1.0
                    transform: Translate {
                        x: !dash.elementsDispersed ? 0 : (dash.isMinimizing ? (index > 0 ? 70 : 0) : (index < dash.focusedTileIndex ? -70 : (index > dash.focusedTileIndex ? 70 : 0)))
                        Behavior on x { NumberAnimation { duration: dash.isMinimizing ? 400 : 220; easing.type: Easing.OutCubic } }
                    }

                    Behavior on opacity { NumberAnimation { duration: isTargetTile ? 0 : (dash.isMinimizing ? 360 : 200); easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: dash.isMinimizing ? 400 : 220; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }

                    Rectangle {
                        visible: isFocused
                        anchors.fill: tileCard
                        anchors.margins: -6
                        radius: 14
                        color: "transparent"
                        border.color: "#4D52B043"
                        border.width: 6
                    }

                    Rectangle {
                        id: tileCard
                        anchors.fill: parent
                        radius: 9
                        clip: true
                        color: "#151921"
                        border.color: isFocused ? "#6EE738" : "#24FFFFFF"
                        border.width: isFocused ? 2.5 : 1

                        Rectangle {
                            anchors.fill: parent
                            visible: !modelData.headerArt || modelData.headerArt.length === 0
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.tint("#1A202B", Qt.rgba(Qt.color(modelData.accentColor || "#107C10").r, Qt.color(modelData.accentColor || "#107C10").g, Qt.color(modelData.accentColor || "#107C10").b, 0.28)) }
                                GradientStop { position: 1.0; color: "#11151C" }
                            }
                        }

                        Image {
                            anchors.fill: parent
                            source: modelData.headerArt || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        MonoIcon {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -12
                            visible: !modelData.headerArt || modelData.headerArt.length === 0
                            name: modelData.iconGlyph || "window"
                            size: Math.round((isFocused ? 58 : 44) * dash.uiScale)
                            color: isFocused ? "#FFFFFF" : "#CBD5E1"
                        }

                        Rectangle {
                            visible: modelData.running && !isFocused
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 10
                            width: 22
                            height: 22
                            radius: 11
                            color: "#CC0B0D11"
                            border.color: "#33FFFFFF"
                            border.width: 1

                            Rectangle {
                                anchors.centerIn: parent
                                width: 8
                                height: 8
                                radius: 4
                                color: "#4ADE80"
                            }
                        }

                        Rectangle {
                            visible: modelData.running && isFocused
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 10
                            height: 24
                            width: openBadgeRow.implicitWidth + 16
                            radius: 12
                            color: "#D90B0E12"
                            border.color: "#52B043"
                            border.width: 1

                            RowLayout {
                                id: openBadgeRow
                                anchors.centerIn: parent
                                spacing: 6
                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 4
                                    color: "#4ADE80"
                                }
                                Text {
                                    text: qsTr("OPEN")
                                    color: "#F0FDF4"
                                    font.pixelSize: Math.round(10.5 * dash.uiScale)
                                    font.weight: Font.DemiBold
                                }
                            }
                        }

                        Rectangle {
                            visible: modelData.running && isFocused
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 10
                            width: 28
                            height: 28
                            radius: 14
                            color: closeHover.containsMouse ? "#DC2626" : "#CC12151C"
                            border.color: "#44FFFFFF"
                            border.width: 1

                            MonoIcon {
                                anchors.centerIn: parent
                                name: "close"
                                size: 14
                                color: "#FFFFFF"
                            }

                            MouseArea {
                                id: closeHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dash.requestCloseApp(modelData.windowId, modelData.name)
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.round((isFocused ? 54 : 40) * dash.uiScale)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#00000000" }
                                GradientStop { position: 0.35; color: "#BF0B0D11" }
                                GradientStop { position: 1.0; color: "#F20B0D11" }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                anchors.bottomMargin: 10
                                text: modelData.name
                                color: "#F8FAFC"
                                font.pixelSize: Math.round((isFocused ? 15.5 : 13) * dash.uiScale)
                                font.weight: isFocused ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onEntered: {
                            dash.focusedRow = 0
                            dash.focusedTileIndex = index
                            dash.focusedTileId = modelData.id || ""
                            dash.userMovedTileFocus = true
                        }
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton && modelData.running && modelData.windowId) {
                                dash.requestCloseApp(modelData.windowId, modelData.name)
                            } else {
                                dash.startLaunchAnimation(index)
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(166 * dash.uiScale)
                spacing: Math.round(18 * dash.uiScale)
                opacity: dash.elementsDispersed ? 0.0 : 1.0
                scale: dash.elementsDispersed ? 0.94 : 1.0
                transform: Translate {
                    y: dash.elementsDispersed ? 64 : 0
                    Behavior on y { NumberAnimation { duration: dash.isMinimizing ? 400 : 220; easing.type: Easing.OutCubic } }
                }
                Behavior on opacity { NumberAnimation { duration: dash.isMinimizing ? 360 : 200; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: dash.isMinimizing ? 400 : 220; easing.type: Easing.OutCubic } }

                Repeater {
                    id: wideCardsRepeater
                    model: 4

                    delegate: Item {
                        required property int index
                        readonly property bool isFocused: dash.focusedRow === 1 && dash.focusedCardIndex === index
                        readonly property string cardTag: index === 0 ? qsTr("CONSOLE MODE")
                                                        : index === 1 ? qsTr("GAME LIBRARY")
                                                        : index === 2 ? "GEMINI + KIOSKTUNES"
                                                        : "STEAMGRIDDB"
                        readonly property string cardTitle: index === 0 ? "Steam Big Picture"
                                                          : index === 1 ? qsTr("My Games")
                                                          : index === 2 ? (VoiceDj.state === "recording" ? qsTr("Listening... Click to send") : qsTr("Request Music (AI DJ)"))
                                                          : qsTr("Add External Game")
                        readonly property string cardSubtitle: index === 0 ? qsTr("Open full library")
                                                             : index === 1 ? qsTr("%1 games · Steam + External").arg(Launcher.libraryGames.length)
                                                             : index === 2 ? (VoiceDj.state === "processing" ? qsTr("Creating playlist automatically...") : qsTr("Voice command with native audio"))
                                                             : qsTr("Register executable and wide art")
                        readonly property string cardIcon: index === 0 ? "gamepad"
                                                         : index === 1 ? "library"
                                                         : index === 2 ? "mic"
                                                         : "plus"
                        readonly property color cardC1: index === 0 ? "#1C2E45"
                                                      : index === 1 ? "#182A3A"
                                                      : index === 2 ? (VoiceDj.state === "recording" ? "#5C1B1B" : "#143020")
                                                      : "#252A34"
                        readonly property color cardC2: index === 0 ? "#0E1622"
                                                      : index === 1 ? "#0C141D"
                                                      : index === 2 ? (VoiceDj.state === "recording" ? "#260B0B" : "#0A1710")
                                                      : "#11141A"

                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            visible: isFocused
                            anchors.fill: wideCard
                            anchors.margins: -5
                            radius: 13
                            color: "transparent"
                            border.color: "#4D52B043"
                            border.width: 5
                        }

                        Rectangle {
                            id: wideCard
                            anchors.fill: parent
                            radius: 9
                            clip: true
                            border.color: isFocused ? "#6EE738" : "#24FFFFFF"
                            border.width: isFocused ? 2.5 : 1

                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: cardC1 }
                                GradientStop { position: 1.0; color: cardC2 }
                            }

                            MonoIcon {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.rightMargin: Math.round(24 * dash.uiScale)
                                name: cardIcon
                                size: Math.round(92 * dash.uiScale)
                                color: "#FFFFFF"
                                opacity: isFocused ? 0.24 : 0.14
                            }

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: Math.round(16 * dash.uiScale)
                                height: Math.round(20 * dash.uiScale)
                                width: tagLbl.implicitWidth + 14
                                radius: 4
                                color: "#26FFFFFF"
                                Text {
                                    id: tagLbl
                                    anchors.centerIn: parent
                                    text: cardTag
                                    color: "#E2E8F0"
                                    font.pixelSize: Math.round(9.5 * dash.uiScale)
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                }
                            }

                            ColumnLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: Math.round(18 * dash.uiScale)
                                spacing: 4
                                Text {
                                    Layout.fillWidth: true
                                    text: cardTitle
                                    color: "#FFFFFF"
                                    font.pixelSize: Math.round(17 * dash.uiScale)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: cardSubtitle
                                    color: "#CBD5E1"
                                    font.pixelSize: Math.round(12.5 * dash.uiScale)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: {
                                dash.focusedRow = 1
                                dash.focusedCardIndex = index
                            }
                            onClicked: dash.triggerWideCard(index)
                        }
                    }
                }
            }
            }
            }

            Item {
                x: slideViewport.width
                y: 0
                width: slideViewport.width
                height: slideViewport.height

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - Math.round(104 * dash.uiScale), Math.round(860 * dash.uiScale))
                    height: Math.min(parent.height - Math.round(36 * dash.uiScale), Math.round(620 * dash.uiScale))
                    radius: 12
                    color: "#EB11151B"
                    border.color: "#2CFFFFFF"
                    border.width: 1

                    DisplaySettingsView {
                        id: dashDisplayView
                        anchors.fill: parent
                        anchors.margins: 28
                    }
                }
            }

            Item {
                x: slideViewport.width * 2
                y: 0
                width: slideViewport.width
                height: slideViewport.height

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - Math.round(104 * dash.uiScale), Math.round(860 * dash.uiScale))
                    height: Math.min(parent.height - Math.round(32 * dash.uiScale), Math.round(740 * dash.uiScale))
                    radius: 12
                    clip: true
                    color: "#EB11151B"
                    border.color: "#2CFFFFFF"
                    border.width: 1

                    Flickable {
                        anchors.fill: parent
                        anchors.margins: 28
                        clip: true
                        contentWidth: width
                        contentHeight: dashSystemView.implicitHeight

                        SystemSettingsView {
                            id: dashSystemView
                            width: parent.width
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        id: promptFooter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.round(52 * dash.uiScale)
        anchors.rightMargin: Math.round(52 * dash.uiScale)
        anchors.bottomMargin: Math.round(16 * dash.uiScale)
        height: Math.round(32 * dash.uiScale)
        spacing: 22
        opacity: dash.elementsDispersed ? 0.0 : 1.0
        transform: Translate {
            y: dash.elementsDispersed ? 40 : 0
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        DeckButtonBadge { keyText: "A"; label: qsTr("Open / Focus") }
        DeckButtonBadge { keyText: "X"; label: qsTr("Close App") }
        DeckButtonBadge { keyText: "Y"; label: qsTr("Voice DJ") }
        Item { Layout.fillWidth: true }
        DeckButtonBadge { keyText: "Guide+A"; label: qsTr("Quick Panel (Super+G)") }
        DeckButtonBadge { keyText: "B"; label: qsTr("Close") }
    }

    Rectangle {
        id: libraryGridOverlay
        visible: dash.libraryGridOpen
        clip: true
        z: 120

        readonly property real targetX: Math.round(52 * dash.uiScale)
        readonly property real targetY: topBar.y + topBar.height + Math.round(14 * dash.uiScale)
        readonly property real targetW: dash.width - Math.round(104 * dash.uiScale)
        readonly property real targetH: promptFooter.y - targetY - Math.round(14 * dash.uiScale)

        x: dash.libraryGridExpanded ? targetX : dash.libStartX
        y: dash.libraryGridExpanded ? targetY : dash.libStartY
        width: dash.libraryGridExpanded ? targetW : dash.libStartW
        height: dash.libraryGridExpanded ? targetH : dash.libStartH
        radius: dash.libraryGridExpanded ? 14 : 9
        color: dash.libraryGridExpanded ? "#F00D1117" : "#F5142230"
        border.color: dash.libraryGridExpanded ? "#3852B043" : "#6EE738"
        border.width: dash.libraryGridExpanded ? 1.5 : 2.5

        Behavior on x { enabled: dash.libraryGridOpen; NumberAnimation { duration: dash.libraryGridExpanded ? 360 : 280; easing.type: dash.libraryGridExpanded ? Easing.OutExpo : Easing.InOutCubic } }
        Behavior on y { enabled: dash.libraryGridOpen; NumberAnimation { duration: dash.libraryGridExpanded ? 360 : 280; easing.type: dash.libraryGridExpanded ? Easing.OutExpo : Easing.InOutCubic } }
        Behavior on width { enabled: dash.libraryGridOpen; NumberAnimation { duration: dash.libraryGridExpanded ? 360 : 280; easing.type: dash.libraryGridExpanded ? Easing.OutExpo : Easing.InOutCubic } }
        Behavior on height { enabled: dash.libraryGridOpen; NumberAnimation { duration: dash.libraryGridExpanded ? 360 : 280; easing.type: dash.libraryGridExpanded ? Easing.OutExpo : Easing.InOutCubic } }
        Behavior on radius { enabled: dash.libraryGridOpen; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 240 } }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Math.round(24 * dash.uiScale)
            spacing: Math.round(18 * dash.uiScale)
            opacity: dash.libraryGridExpanded ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: dash.libraryGridExpanded ? 240 : 140; easing.type: Easing.OutCubic } }

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                MonoIcon { name: "library"; size: Math.round(24 * dash.uiScale); color: "#52B043" }
                Text {
                    text: qsTr("My Games")
                    color: "#FFFFFF"
                    font.pixelSize: Math.round(24 * dash.uiScale)
                    font.bold: true
                }
                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: cntLbl.implicitWidth + 16
                    radius: 12
                    color: "#24FFFFFF"
                    Text {
                        id: cntLbl
                        anchors.centerIn: parent
                        text: qsTr("%1 installed").arg(Launcher.libraryGames.length)
                        color: "#CBD5E1"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    height: 36; width: 170; radius: 8; color: "#1F52B043"; border.color: "#52B043"; border.width: 1
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        MonoIcon { name: "plus"; size: 15; color: "#FFFFFF" }
                        Text { text: qsTr("Add External"); color: "#FFFFFF"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { dash.libraryGridOpen = false; dash.requestAddGame() }
                    }
                }
            }

            GridView {
                id: libraryGridView
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: Math.floor(width / dash.libraryColumns)
                cellHeight: Math.round(cellWidth * 0.56)
                model: Launcher.libraryGames

                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property bool isSel: dash.libraryFocusIndex === index

                    width: libraryGridView.cellWidth
                    height: libraryGridView.cellHeight

                    Rectangle {
                        visible: isSel
                        anchors.fill: gridTile
                        anchors.margins: -4
                        radius: 12
                        color: "transparent"
                        border.color: "#4D52B043"
                        border.width: 5
                    }

                    Rectangle {
                        id: gridTile
                        anchors.fill: parent
                        anchors.margins: 8
                        radius: 8
                        clip: true
                        color: "#151921"
                        border.color: isSel ? "#6EE738" : "#24FFFFFF"
                        border.width: isSel ? 2.5 : 1

                        Image {
                            anchors.fill: parent
                            source: modelData.headerArt || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        MonoIcon {
                            anchors.centerIn: parent
                            visible: !modelData.headerArt || modelData.headerArt.length === 0
                            name: modelData.iconGlyph || "gamepad"
                            size: Math.round(42 * dash.uiScale)
                            color: "#CBD5E1"
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: 8
                            height: 20
                            width: srcTag.implicitWidth + 12
                            radius: 4
                            color: modelData.running ? "#D9107C10" : "#B30B0D11"
                            Text {
                                id: srcTag
                                anchors.centerIn: parent
                                text: modelData.running ? qsTr("OPEN") : (modelData.source === "steam" ? qsTr("STEAM") : qsTr("EXTERNAL"))
                                color: "#FFFFFF"
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 40
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "#00000000" }
                                GradientStop { position: 0.4; color: "#BF0B0D11" }
                                GradientStop { position: 1.0; color: "#F20B0D11" }
                            }
                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                anchors.bottomMargin: 8
                                text: modelData.name
                                color: "#F8FAFC"
                                font.pixelSize: Math.round(13 * dash.uiScale)
                                font.weight: isSel ? Font.DemiBold : Font.Medium
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: dash.libraryFocusIndex = index
                        onClicked: {
                            dash.libraryFocusIndex = index
                            dash.handleGamepadA()
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: launchPreviewLayer
        visible: dash.previewOverlayActive
        z: 500
        clip: true
        x: dash.previewAtFullScreen ? 0 : (dash.isMinimizing ? dash.minTargetX : dash.launchStartX)
        y: dash.previewAtFullScreen ? 0 : (dash.isMinimizing ? dash.minTargetY : dash.launchStartY)
        width: dash.previewAtFullScreen ? dash.width : (dash.isMinimizing ? dash.minTargetW : dash.launchStartW)
        height: dash.previewAtFullScreen ? dash.height : (dash.isMinimizing ? dash.minTargetH : dash.launchStartH)
        radius: dash.previewAtFullScreen ? 0 : 9
        opacity: dash.launchDissolving ? 0.0 : 1.0
        color: "#11151C"
        border.color: dash.previewAtFullScreen ? "transparent" : "#6EE738"
        border.width: dash.previewAtFullScreen ? 0 : 2.5

        Behavior on x { enabled: dash.isLaunching || dash.minimizeShrunk; NumberAnimation { duration: dash.isMinimizing ? 460 : 290; easing.type: dash.isMinimizing ? Easing.OutQuint : Easing.OutExpo } }
        Behavior on y { enabled: dash.isLaunching || dash.minimizeShrunk; NumberAnimation { duration: dash.isMinimizing ? 460 : 290; easing.type: dash.isMinimizing ? Easing.OutQuint : Easing.OutExpo } }
        Behavior on width { enabled: dash.isLaunching || dash.minimizeShrunk; NumberAnimation { duration: dash.isMinimizing ? 460 : 290; easing.type: dash.isMinimizing ? Easing.OutQuint : Easing.OutExpo } }
        Behavior on height { enabled: dash.isLaunching || dash.minimizeShrunk; NumberAnimation { duration: dash.isMinimizing ? 460 : 290; easing.type: dash.isMinimizing ? Easing.OutQuint : Easing.OutExpo } }
        Behavior on radius { enabled: dash.isLaunching || dash.minimizeShrunk; NumberAnimation { duration: dash.isMinimizing ? 420 : 260; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        readonly property string activePreviewSource: {
            if (dash.isMinimizing) return Launcher.lastCapturedScreenUrl
            return dash.launchTile ? (dash.launchTile.headerArt || dash.launchTile.heroArt || "") : ""
        }

        Rectangle {
            anchors.fill: parent
            visible: launchPreviewLayer.activePreviewSource.length === 0
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: dash.launchTile
                           ? Qt.tint("#1A202B", Qt.rgba(Qt.color(dash.launchTile.accentColor || "#107C10").r,
                                                        Qt.color(dash.launchTile.accentColor || "#107C10").g,
                                                        Qt.color(dash.launchTile.accentColor || "#107C10").b, 0.32))
                           : "#1A202B"
                }
                GradientStop { position: 1.0; color: "#0B0E14" }
            }
        }

        Image {
            anchors.fill: parent
            source: launchPreviewLayer.activePreviewSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: false
            visible: status === Image.Ready
        }

        MonoIcon {
            anchors.centerIn: parent
            visible: launchPreviewLayer.activePreviewSource.length === 0
            name: dash.launchTile ? (dash.launchTile.iconGlyph || "window") : "window"
            size: Math.round((dash.previewAtFullScreen ? 96 : 58) * dash.uiScale)
            color: "#FFFFFF"
            Behavior on size { NumberAnimation { duration: 260; easing.type: Easing.OutExpo } }
        }
    }
}
