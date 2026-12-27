import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: drawer

    property bool opened: true

    implicitWidth: 430
    implicitHeight: 900

    color: "transparent"

    /*
     * Do NOT reserve space in Niri.
     */
    exclusionMode: ExclusionMode.Ignore

    /*
     * Stay above normal application windows.
     */
    WlrLayershell.layer: WlrLayer.Top

    /*
     * Do not steal keyboard focus.
     */
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    anchors {
        right: true
        top: true
        bottom: true
    }

    margins {
        right: 12
        top: 12
        bottom: 12
    }

    /*
     * Only the visible drawer receives mouse input.
     * The rest passes through to applications.
     */
    mask: Region {
        item: panel
    }

    Rectangle {
        id: panel

        width: 410
        height: parent.height

        /*
         * Slide from the RIGHT.
         */
        x: drawer.opened ? 0 : width + 30

        radius: 22

        color: "#303446"

        border.width: 1
        border.color: "#51576d"

        Behavior on x {
            NumberAnimation {
                duration: 360
                easing.type: Easing.OutCubic
            }
        }

        Column {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }

            anchors.margins: 24
            spacing: 16

            Text {
                text: "Control Center"

                color: "#c6d0f5"

                font.pixelSize: 27
                font.bold: true
            }

            Text {
                text: "Quick settings"

                color: "#a5adce"

                font.pixelSize: 14
            }

            /*
             * QUICK TOGGLES
             */
            Row {
                width: parent.width
                height: 76

                spacing: 10

                QuickButton {
                    width: (parent.width - 20) / 3
                    title: "Wi-Fi"
                    icon: "󰖩"
                }

                QuickButton {
                    width: (parent.width - 20) / 3
                    title: "Audio"
                    icon: "󰕾"
                }

                QuickButton {
                    width: (parent.width - 20) / 3
                    title: "Night"
                    icon: "󰖔"
                }
            }

            /*
             * WIFI CARD
             */
            Card {
                width: parent.width
                height: 88

                title: "Wi-Fi"
                value: "Connected"
            }

            /*
             * BRIGHTNESS
             */
            Card {
                width: parent.width
                height: 100

                title: "Brightness"
                value: "70%"

                Slider {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 18

                    value: 0.70
                }
            }

            /*
             * VOLUME
             */
            Card {
                width: parent.width
                height: 100

                title: "Volume"
                value: "50%"

                Slider {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }

                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 18

                    value: 0.50
                }
            }

            Text {
                text: "Notifications"

                color: "#a5adce"

                font.pixelSize: 14
                font.bold: true
            }

            Rectangle {
                width: parent.width
                height: 150

                radius: 16

                color: "#292c3c"

                Text {
                    anchors.centerIn: parent

                    text: "No new notifications"

                    color: "#737994"

                    font.pixelSize: 14
                }
            }

            Text {
                text: "System"

                color: "#a5adce"

                font.pixelSize: 14
                font.bold: true
            }

            Row {
                width: parent.width
                height: 56

                spacing: 10

                SystemButton {
                    width: (parent.width - 20) / 3
                    text: "Suspend"
                }

                SystemButton {
                    width: (parent.width - 20) / 3
                    text: "Reboot"
                }

                SystemButton {
                    width: (parent.width - 20) / 3
                    text: "Power"
                }
            }
        }
    }
}
