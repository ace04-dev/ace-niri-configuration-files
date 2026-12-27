import QtQuick

Rectangle {
    id: card

    property string title
    property string value

    radius: 16

    color: "#292c3c"

    Text {
        anchors {
            left: parent.left
            top: parent.top
            leftMargin: 16
            topMargin: 14
        }

        text: card.title

        color: "#c6d0f5"

        font.pixelSize: 14
        font.bold: true
    }

    Text {
        anchors {
            right: parent.right
            top: parent.top
            rightMargin: 16
            topMargin: 14
        }

        text: card.value

        color: "#babbf1"

        font.pixelSize: 13
    }
}
