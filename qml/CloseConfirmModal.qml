import QtQuick
import QtQuick.Layouts

Rectangle {
    id: modal
    color: "#B3000000"

    property string appName: ""
    signal confirmed()
    signal cancelled()

    MouseArea {
        anchors.fill: parent
        onClicked: modal.cancelled()
    }

    Rectangle {
        anchors.centerIn: parent
        width: 420
        height: 204
        radius: 12
        color: "#F514181F"
        border.color: "#52B043"
        border.width: 2

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            Text {
                text: qsTr("CLOSE APPLICATION?")
                color: "#F8FAFC"
                font.pixelSize: 18
                font.bold: true
            }

            Text {
                Layout.fillWidth: true
                text: qsTr("Close \"%1\"?\nUnsaved progress may be lost.").arg(modal.appName)
                color: "#CBD5E1"
                font.pixelSize: 13
                wrapMode: Text.WordWrap
            }

            Item { Layout.fillHeight: true }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 8
                    color: "#DC2626"
                    Text { anchors.centerIn: parent; text: qsTr("(A) Close"); color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modal.confirmed() }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 40
                    radius: 8
                    color: "#26FFFFFF"
                    Text { anchors.centerIn: parent; text: qsTr("(B) Cancel"); color: "#F8FAFC"; font.pixelSize: 13; font.weight: Font.Medium }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: modal.cancelled() }
                }
            }
        }
    }
}
