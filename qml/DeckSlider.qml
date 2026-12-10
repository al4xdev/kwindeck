import QtQuick
import QtQuick.Controls

Slider {
    id: control
    from: 0
    to: 150
    implicitHeight: 28

    property bool showUnityTick: to > 100
    property bool highlighted: false

    background: Item {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - 4
        implicitWidth: 200
        implicitHeight: 8
        width: control.availableWidth
        height: 8

        Rectangle {
            anchors.fill: parent
            radius: 4
            color: "#28FFFFFF"
        }

        Rectangle {
            width: control.visualPosition * parent.width
            height: parent.height
            radius: 4
            color: control.value > 100 ? "#F59E0B" : "#52B043"
        }

        Rectangle {
            visible: control.showUnityTick
            x: (100.0 / control.to) * parent.width - 1
            y: -3
            width: 2
            height: 14
            radius: 1
            color: "#80FFFFFF"
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        implicitWidth: control.pressed || control.highlighted ? 22 : 18
        implicitHeight: control.pressed || control.highlighted ? 22 : 18
        radius: width / 2
        color: "#FFFFFF"
        border.color: control.highlighted || control.pressed ? "#52B043" : "#40000000"
        border.width: control.highlighted || control.pressed ? 2.5 : 1

        Behavior on implicitWidth { NumberAnimation { duration: 100 } }
        Behavior on implicitHeight { NumberAnimation { duration: 100 } }
    }
}
