import QtQuick

Rectangle {
    id: button

    property string text

    radius: 12

    color: mouse.containsMouse
        ? "#414559"
        : "#383c4f"

    Text {
        anchors.centerIn: parent

        text: button.text

        color: "#c6d0f5"

        font.pixelSize: 11
    }

    MouseArea {
        id: mouse

        anchors.fill: parent

        hoverEnabled: true
    }
}
