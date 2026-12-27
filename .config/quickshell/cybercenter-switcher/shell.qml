import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    property bool cyberOpen: false
    property bool cyberFocused: false
    property int normalCount: 0
    property string focusedOutput: ""

    function refreshStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
        if (!outputProc.running) {
            outputProc.running = true;
        }
    }

    function runModeCmd(args) {
        actionProc.command = ["/home/ace-dev/.local/bin/cybercenter-mode"].concat(args);
        actionProc.running = true;
    }

    Component.onCompleted: {
        refreshStatus();
    }

    Process {
        id: outputProc
        command: ["niri", "msg", "--json", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(text);
                    if (obj && obj.name) {
                        root.focusedOutput = obj.name;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: statusProc
        command: ["/home/ace-dev/.local/bin/cybercenter-mode", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const st = JSON.parse(text);
                    root.cyberOpen = !!st.cyber_open;
                    root.cyberFocused = !!st.cyber_focused;
                    root.normalCount = st.normal_count || 0;
                } catch (e) {}
            }
        }
    }

    Process {
        id: actionProc
        command: []
        onExited: {
            root.refreshStatus();
        }
    }

    // Event-driven updates via Niri IPC (zero polling)
    Process {
        id: eventStreamProc
        running: true
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("Window") !== -1 || line.indexOf("Workspace") !== -1 || line.indexOf("Output") !== -1) {
                    root.refreshStatus();
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: win
                required property var modelData
                screen: modelData

                readonly property bool showOnScreen: root.focusedOutput === "" || win.screen.name === root.focusedOutput

                visible: showOnScreen
                anchors {
                    bottom: true
                    right: true
                }
                margins {
                    bottom: 14
                    right: 14
                }

                implicitWidth: pillRow.implicitWidth + 20
                implicitHeight: 34
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Rectangle {
                    id: pill
                    anchors.fill: parent
                    radius: 8
                    color: root.cyberOpen ? "#e6050a09" : "#e6141615"
                    border.width: 1
                    border.color: root.cyberOpen ? "#00e5a0" : "#76946a"

                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: 8

                        // Main mode toggle button
                        Rectangle {
                            id: mainBtn
                            height: 24
                            width: mainRow.implicitWidth + 10
                            radius: 5
                            color: mainMouse.containsMouse
                                ? (root.cyberOpen ? "#1a00e5a0" : "#222b23")
                                : "transparent"

                            Row {
                                id: mainRow
                                anchors.centerIn: parent
                                spacing: 7

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.cyberOpen ? "#00e5a0" : "#98bb6c"
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.cyberOpen ? "CYBERCENTER ACTIVE" : "NORMAL TERMINAL"
                                    color: root.cyberOpen ? "#9fffe0" : "#dcd7ba"
                                    font.family: "FantasqueSansM Nerd Font Mono"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.letterSpacing: 0.4
                                }
                            }

                            MouseArea {
                                id: mainMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runModeCmd(["toggle"])
                            }
                        }

                        // Subtle divider
                        Rectangle {
                            width: 1
                            height: 14
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.cyberOpen ? "#3300e5a0" : "#3376946a"
                        }

                        // Secondary action: DEMO (when normal) or NORM (when cyber open)
                        Rectangle {
                            height: 22
                            width: secText.implicitWidth + 12
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: secMouse.containsMouse
                                ? (root.cyberOpen ? "#222b23" : "#1a00e5a0")
                                : "transparent"
                            border.width: 1
                            border.color: root.cyberOpen ? "#4476946a" : "#4400e5a0"

                            Text {
                                id: secText
                                anchors.centerIn: parent
                                text: root.cyberOpen ? "NORM" : "DEMO"
                                color: root.cyberOpen ? "#98bb6c" : "#00e5a0"
                                font.family: "FantasqueSansM Nerd Font Mono"
                                font.pixelSize: 10
                                font.bold: true
                            }

                            MouseArea {
                                id: secMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.cyberOpen) {
                                        root.runModeCmd(["normal"]);
                                    } else {
                                        root.runModeCmd(["open", "--demo"]);
                                    }
                                }
                            }
                        }

                        // Close button (only when CyberCenter is open)
                        Rectangle {
                            visible: root.cyberOpen
                            height: 22
                            width: 22
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: closeMouse.containsMouse ? "#33ff5c57" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: closeMouse.containsMouse ? "#ff5c57" : "#9fffe0"
                                font.family: "FantasqueSansM Nerd Font Mono"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runModeCmd(["close"])
                            }
                        }
                    }
                }
            }
        }
    }
}
