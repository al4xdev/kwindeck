import QtQuick
import QtQuick.Controls

Switch {
    id: sw
    implicitWidth: 48
    implicitHeight: 26

    indicator: Rectangle {
        implicitWidth: 48
        implicitHeight: 26
        x: sw.leftPadding
        y: parent.height / 2 - height / 2
        radius: 13
        color: sw.checked ? "#107C10" : "#26FFFFFF"
        border.color: sw.checked ? "#52B043" : "#40FFFFFF"
        border.width: 1.5

        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            x: sw.checked ? parent.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            radius: 10
            color: "#FFFFFF"
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }
}
