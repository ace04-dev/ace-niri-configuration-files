import QtQuick

Rectangle {
    id: button

    property string title
    property string icon

    radius: 14

    color: mouse.containsMouse
        ? "#414559"
        : "#383c4f"

    Behavior on color {
        ColorAnimation {
            duration: 100
        }
    }

    Column {
        anchors.centerIn: parent

        spacing: 5

        Text {
            anchors.horizontalCenter: parent.horizontalCenter

            text: button.icon

            color: "#babbf1"

            font.pixelSize: 22
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter

            text: button.title

            color: "#c6d0f5"

            font.pixelSize: 11
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent

        hoverEnabled: true
    }
}
