import QtQuick

Image {
    id: icon
    property string name: "gamepad"
    property color color: "#F1F5F9"
    property int size: 22

    width: size
    height: size
    sourceSize.width: size * 2
    sourceSize.height: size * 2
    fillMode: Image.PreserveAspectFit
    smooth: true

    function svgPath(iconName) {
        switch (iconName) {
        case "home":
            return "<path d='M3 10.5L12 3l9 7.5V20a1 1 0 0 1-1 1h-5.5v-6.5h-5V21H4a1 1 0 0 1-1-1z'/>"
        case "library":
            return "<rect x='4' y='4' width='3' height='16' rx='1'/><rect x='10' y='4' width='3' height='16' rx='1'/><path d='M16 5l4 14-2.8.8L13.2 5.8z'/>"
        case "display":
            return "<rect x='2.5' y='4' width='19' height='13' rx='2'/><path d='M8 21h8M12 17v4'/>"
        case "system":
            return "<circle cx='12' cy='12' r='3.2'/><path d='M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09a1.65 1.65 0 0 0-1-1.51 1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09a1.65 1.65 0 0 0 1.51-1 1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33h.08a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82v.08a1.65 1.65 0 0 0 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z'/>"
        case "speaker":
            return "<path d='M11 5L6 9H3v6h3l5 4V5z'/><path d='M15.5 8.5a5 5 0 0 1 0 7M18.5 6a8.5 8.5 0 0 1 0 12'/>"
        case "mute":
            return "<path d='M11 5L6 9H3v6h3l5 4V5z'/><path d='M22 9l-6 6M16 9l6 6'/>"
        case "mic":
            return "<rect x='9' y='2.5' width='6' height='11' rx='3'/><path d='M5 10.5a7 7 0 0 0 14 0M12 17.5V21.5M8.5 21.5h7'/>"
        case "mic_off":
            return "<rect x='9' y='2.5' width='6' height='11' rx='3'/><path d='M5 10.5a7 7 0 0 0 12 4.9M12 17.5V21.5M8.5 21.5h7M3 3l18 18'/>"
        case "music":
            return "<path d='M9 18V5l12-2v13'/><circle cx='6' cy='18' r='3'/><circle cx='18' cy='16' r='3'/>"
        case "bolt":
            return "<path d='M13 2L4 14h7l-1 8 9-12h-7l1-8z'/>"
        case "trophy":
            return "<path d='M6 9H4.5a2.5 2.5 0 0 1 0-5H6M18 9h1.5a2.5 2.5 0 0 0 0-5H18M4 22h16M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22M18 2H6v7a6 6 0 0 0 12 0V2z'/>"
        case "headphones":
            return "<path d='M3 18v-6a9 9 0 0 1 18 0v6'/><path d='M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z'/>"
        case "gamepad":
            return "<rect x='2' y='6.5' width='20' height='11' rx='5'/><path d='M6 12h4M8 10v4'/><circle cx='15.5' cy='10.5' r='0.9'/><circle cx='17.5' cy='13' r='0.9'/>"
        case "plus":
            return "<path d='M12 5v14M5 12h14'/>"
        case "close":
            return "<path d='M6 6l12 12M18 6L6 18'/>"
        case "prev":
            return "<path d='M19 20L9 12l10-8v16zM5 19V5'/>"
        case "play":
            return "<path d='M7 4l13 8-13 8V4z'/>"
        case "pause":
            return "<rect x='6' y='4' width='4' height='16' rx='1'/><rect x='14' y='4' width='4' height='16' rx='1'/>"
        case "next":
            return "<path d='M5 4l10 8-10 8V4zM19 5v14'/>"
        case "camera":
            return "<path d='M23 19a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h4l2-3h6l2 3h4a2 2 0 0 1 2 2z'/><circle cx='12' cy='13' r='4'/>"
        case "browser":
            return "<circle cx='12' cy='12' r='9'/><path d='M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18'/>"
        case "terminal":
            return "<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M7 9l3 3-3 3M13 15h4'/>"
        case "chat":
            return "<path d='M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z'/>"
        case "battery":
            return "<rect x='2' y='7' width='17' height='10' rx='2'/><path d='M21 10.5v3'/><rect x='4.5' y='9.5' width='9' height='5' rx='0.8'/>"
        case "sliders":
            return "<path d='M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3M1 14h6M9 8h6M17 16h6'/>"
        case "chevron_left":
            return "<path d='M15 18l-6-6 6-6'/>"
        case "chevron_right":
            return "<path d='M9 18l6-6-6-6'/>"
        case "refresh":
            return "<path d='M21 12a9 9 0 1 1-2.64-6.36L21 8M21 3v5h-5'/>"
        case "window":
        default:
            return "<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M3 9h18'/>"
        }
    }

    source: {
        var col = encodeURIComponent(color.toString())
        var svg = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='"
                  + color.toString() + "' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'>"
                  + svgPath(name) + "</svg>"
        return "data:image/svg+xml;utf8," + encodeURIComponent(svg)
    }
}
