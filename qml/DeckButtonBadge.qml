import QtQuick
import QtQuick.Layouts

RowLayout {
    id: badge
    property string keyText: "A"
    property string label: ""
    property string variant: "auto"

    spacing: 7

    readonly property bool isRound: keyText.length === 1
    readonly property color pillColor: {
        if (variant !== "auto") return variant
        if (keyText === "A") return "#16A34A"
        if (keyText === "B") return "#DC2626"
        if (keyText === "X") return "#2563EB"
        if (keyText === "Y") return "#CA8A04"
        return "#2EFFFFFF"
    }

    Rectangle {
        height: 22
        width: badge.isRound ? 22 : (keyLbl.implicitWidth + 14)
        radius: badge.isRound ? 11 : 6
        color: badge.pillColor
        border.color: badge.isRound ? "#55FFFFFF" : "#40FFFFFF"
        border.width: 1

        Text {
            id: keyLbl
            anchors.centerIn: parent
            text: badge.keyText
            color: "#FFFFFF"
            font.pixelSize: badge.isRound ? 11 : 10
            font.bold: true
        }
    }

    Text {
        visible: badge.label.length > 0
        text: badge.label
        color: "#CBD5E1"
        font.pixelSize: 12
        font.weight: Font.Medium
    }
}
