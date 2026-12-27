import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

ShellRoot {
    id: root

    property bool isOpen: false
    property var windows: []
    property int selectedIndex: 0
    property int pendingSteps: 0
    property bool loading: false
    property string focusedOutput: ""

    function sortWindowsMru(list) {
        return list.slice().sort(function(a, b) {
            if (a.is_focused !== b.is_focused) return a.is_focused ? -1 : 1;
            const ta = a.focus_timestamp ? (a.focus_timestamp.secs * 1e9 + a.focus_timestamp.nanos) : 0;
            const tb = b.focus_timestamp ? (b.focus_timestamp.secs * 1e9 + b.focus_timestamp.nanos) : 0;
            return tb - ta;
        });
    }

    function stepSelection(delta) {
        if (!isOpen) {
            isOpen = true;
            pendingSteps = delta;
            selectedIndex = 0;
            if (!loading) {
                loading = true;
                outputProc.running = true;
                windowsProc.running = true;
            }
            return;
        }
        if (loading || windows.length === 0) {
            pendingSteps += delta;
            return;
        }
        const n = windows.length;
        selectedIndex = ((selectedIndex + delta) % n + n) % n;
    }

    function commitSelection() {
        if (!isOpen) return;
        const idx = selectedIndex;
        const list = windows;
        isOpen = false;
        pendingSteps = 0;
        if (list.length > 0 && idx >= 0 && idx < list.length) {
            focusProc.command = ["niri", "msg", "action", "focus-window", "--id", String(list[idx].id)];
            focusProc.running = true;
        }
    }

    function cancelSelection() {
        isOpen = false;
        pendingSteps = 0;
        loading = false;
    }

    function applyWindowList(rawList) {
        const valid = rawList.filter(function(w) { return w && w.id !== undefined; });
        windows = sortWindowsMru(valid);
        if (windows.length === 0) {
            selectedIndex = 0;
            isOpen = false;
            return;
        }
        const n = windows.length;
        selectedIndex = ((selectedIndex + pendingSteps) % n + n) % n;
        pendingSteps = 0;
    }

    Process {
        id: outputProc
        command: ["niri", "msg", "--json", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(text);
                    if (obj && obj.name) root.focusedOutput = obj.name;
                } catch (e) {}
            }
        }
    }

    Process {
        id: windowsProc
        command: ["niri", "msg", "--json", "windows"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const parsed = JSON.parse(text);
                    if (Array.isArray(parsed)) {
                        root.applyWindowList(parsed);
                    }
                } catch (e) {
                    root.isOpen = false;
                }
            }
        }
    }

    // Keep window list accurate if a window closes while the switcher is open
    Process {
        id: eventStreamProc
        running: root.isOpen
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (!root.isOpen) return;
                try {
                    const ev = JSON.parse(line);
                    if (ev.WindowClosed) {
                        const closedId = ev.WindowClosed.id;
                        const filtered = root.windows.filter(w => w.id !== closedId);
                        root.windows = filtered;
                        if (filtered.length === 0) {
                            root.cancelSelection();
                        } else if (root.selectedIndex >= filtered.length) {
                            root.selectedIndex = filtered.length - 1;
                        }
                    } else if (ev.WindowsChanged && Array.isArray(ev.WindowsChanged.windows)) {
                        const currentId = (root.windows[root.selectedIndex] || {}).id;
                        const sorted = root.sortWindowsMru(ev.WindowsChanged.windows);
                        root.windows = sorted;
                        if (sorted.length === 0) {
                            root.cancelSelection();
                        } else {
                            const keptIdx = sorted.findIndex(w => w.id === currentId);
                            root.selectedIndex = keptIdx >= 0 ? keptIdx : Math.min(root.selectedIndex, sorted.length - 1);
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: focusProc
        command: []
    }

    IpcHandler {
        target: "switcher"

        function next(): void {
            root.stepSelection(1);
        }

        function prev(): void {
            root.stepSelection(-1);
        }

        function commit(): void {
            root.commitSelection();
        }

        function cancel(): void {
            root.cancelSelection();
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: win
                required property var modelData
                screen: modelData

                readonly property bool activeOnScreen: root.isOpen && (root.focusedOutput === "" || win.screen.name === root.focusedOutput)

                visible: activeOnScreen
                anchors {
                    bottom: true
                }
                margins {
                    bottom: 42
                }

                implicitWidth: Math.min(win.screen.width - 48, Math.max(260, root.windows.length * 196 + 24))
                implicitHeight: 108
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: "#141615"
                    border.color: "#76946a"
                    border.width: 1

                    ListView {
                        id: listView
                        anchors.fill: parent
                        anchors.margins: 10
                        orientation: ListView.Horizontal
                        spacing: 8
                        clip: true
                        model: root.windows
                        currentIndex: root.selectedIndex
                        highlightMoveDuration: 80
                        highlightRangeMode: ListView.ApplyRange
                        preferredHighlightBegin: width * 0.25
                        preferredHighlightEnd: width * 0.75

                        delegate: Rectangle {
                            id: card
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === root.selectedIndex
                            readonly property string iconSource: modelData.app_id ? Quickshell.iconPath(modelData.app_id, true) : ""

                            width: 188
                            height: listView.height
                            radius: 6
                            color: isSelected ? "#222b23" : "#1b1e1c"
                            border.color: isSelected ? "#98bb6c" : "#2a2f2c"
                            border.width: isSelected ? 2 : 1

                            Column {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6

                                Row {
                                    width: parent.width
                                    spacing: 8

                                    Item {
                                        width: 24
                                        height: 24

                                        Image {
                                            anchors.fill: parent
                                            source: card.iconSource
                                            visible: status === Image.Ready
                                            smooth: true
                                            fillMode: Image.PreserveAspectFit
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 4
                                            visible: card.iconSource === ""
                                            color: card.isSelected ? "#2f3d30" : "#252926"
                                            border.color: card.isSelected ? "#76946a" : "#323834"
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: ((modelData.app_id || modelData.title || "?").charAt(0)).toUpperCase()
                                                color: card.isSelected ? "#98bb6c" : "#dcd7ba"
                                                font.pixelSize: 12
                                                font.bold: true
                                            }
                                        }
                                    }

                                    Text {
                                        width: parent.width - 32
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.app_id || "window"
                                        color: card.isSelected ? "#98bb6c" : "#8e9588"
                                        font.pixelSize: 11
                                        font.bold: card.isSelected
                                        elide: Text.ElideRight
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: modelData.title || modelData.app_id || "Untitled"
                                    color: "#dcd7ba"
                                    font.pixelSize: 12
                                    font.bold: card.isSelected
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                }
                            }

                            // Subtle bottom selection bar
                            Rectangle {
                                visible: card.isSelected
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                anchors.bottomMargin: 4
                                height: 2
                                radius: 1
                                color: "#98bb6c"
                            }
                        }
                    }
                }
            }
        }
    }
}
