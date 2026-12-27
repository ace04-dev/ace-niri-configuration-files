import QtQuick

Item {
    id: slider

    property real value: 0.5

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter

        width: parent.width
        height: 6

        radius: 3

        color: "#51576d"
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter

        width: parent.width * slider.value
        height: 6

        radius: 3

        color: "#babbf1"
    }

    Rectangle {
        x: parent.width * slider.value - 7
        y: parent.height / 2 - 7

        width: 14
        height: 14

        radius: 7

        color: "#c6d0f5"
    }

    MouseArea {
        anchors.fill: parent

        onPressed: update(mouse.x)

        onPositionChanged: {
            if (pressed)
                update(mouse.x)
        }

        function update(x) {
            slider.value = Math.max(
                0,
                Math.min(1, x / slider.width)
            )
        }
    }
}
