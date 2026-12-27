import Quickshell
import Quickshell.Io
import QtQuick

Scope {
    id: root

    property string targetOutput: ""
    property bool busy: false

    Process {
        id: outputReader
        command: ["cat", "/home/ace-dev/.cache/ace-display-output"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                root.targetOutput = this.text.trim()
            }
        }
    }

    Process {
        id: modeProcess
        command: []

        onExited: {
            Qt.quit()
        }
    }

    function applyMode(mode: int): void {
        if (busy)
            return

        busy = true

        switch (mode) {
        case 1:
            modeProcess.command = ["/home/ace-dev/.local/bin/project_1"]
            break
        case 2:
            modeProcess.command = ["/home/ace-dev/.local/bin/project_2"]
            break
        case 3:
            modeProcess.command = ["/home/ace-dev/.local/bin/project_3"]
            break
        case 4:
            modeProcess.command = ["/home/ace-dev/.local/bin/project_4"]
            break
        }

        modeProcess.running = true
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: displayWin

                required property var modelData
                screen: modelData

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                color: "transparent"
                visible: true
                focusable: root.targetOutput === displayWin.screen.name
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                mask: Region {
                    item: popup
                }

                Rectangle {
                    id: popup

                    width: 430
                    height: 310
                    anchors.centerIn: parent
                    visible: root.targetOutput === displayWin.screen.name

                    radius: 8
                    color: "#eb141615"
                    border.color: "#76946a"
                    border.width: 1

                    Column {
                        anchors.fill: parent
                        anchors.margins: 24
                        spacing: 20

                        Row {
                            width: parent.width

                            Text {
                                text: root.busy ? "APPLYING DISPLAY MODE" : "DISPLAY MODE"
                                color: "#dcd7ba"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 15
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: parent.width - 150
                                height: 1
                            }

                            Text {
                                text: "×"
                                color: "#8e9588"
                                font.pixelSize: 24

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    enabled: !root.busy
                                    onClicked: Qt.quit()
                                }
                            }
                        }

                        Text {
                            text: root.busy
                                ? "Please wait while the display configuration is applied"
                                : "Choose your screen configuration"
                            color: "#8e9588"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                        }

                        Grid {
                            columns: 2
                            spacing: 12

                            Repeater {
                                model: [
                                    { label: "Primary Screen", detail: "Laptop only", symbol: "▱", mode: 1 },
                                    { label: "Secondary Screen", detail: "Monitor only", symbol: "▣", mode: 2 },
                                    { label: "Extend", detail: "Separate displays", symbol: "▥", mode: 3 },
                                    { label: "Duplicate", detail: "Mirror displays", symbol: "▤", mode: 4 }
                                ]

                                delegate: Rectangle {
                                    required property var modelData

                                    width: 180
                                    height: 82
                                    radius: 6
                                    color: "#1b1e1c"
                                    border.color: "#2a2f2c"
                                    border.width: 1
                                    opacity: root.busy ? 0.55 : 1

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 5

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.symbol
                                            color: "#98bb6c"
                                            font.pixelSize: 20
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.label
                                            color: "#dcd7ba"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.detail
                                            color: "#8e9588"
                                            font.pixelSize: 9
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !root.busy

                                        onEntered: {
                                            parent.color = "#222b23"
                                            parent.border.color = "#76946a"
                                        }
                                        onExited: {
                                            parent.color = "#1b1e1c"
                                            parent.border.color = "#2a2f2c"
                                        }

                                        onClicked: root.applyMode(modelData.mode)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
