import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import QtQuick

ShellRoot {
    id: root

    // =========================================================================
    // Kanagawa Sage & Charcoal Black Theme (matches Waybar & Niri)
    // =========================================================================
    readonly property color colBg:          "#eb141615"
    readonly property color colSurface:     "#1b1e1c"
    readonly property color colBorder:      "#6176946a"
    readonly property color colBorderSub:   "#e62a2f2c"
    readonly property color colFg:          "#dcd7ba"
    readonly property color colFgDim:       "#8e9588"
    readonly property color colGreen:       "#76946a"
    readonly property color colSage:        "#98bb6c"
    readonly property color colSelBg:       "#222b23"
    readonly property color colShadow:      "#99000000"

    readonly property string primaryOutputName:   "LVDS-1"
    readonly property string secondaryOutputName: "HDMI-A-1"

    // =========================================================================
    // Shared Clock State (updates once per second, lightweight)
    // =========================================================================
    property string dayUpper: ""
    property string dateUpper: ""
    property string shortDateUpper: ""
    property string timeHM: ""

    function updateClock() {
        const now = new Date();
        dayUpper = Qt.formatDate(now, "dddd").toUpperCase();
        dateUpper = Qt.formatDate(now, "MMMM d, yyyy").toUpperCase();
        shortDateUpper = Qt.formatDate(now, "ddd · MMM d").toUpperCase();
        timeHM = Qt.formatTime(now, "HH:mm");
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClock()
    }

    // =========================================================================
    // Screen Detection (dynamic hotplug & display mode detection)
    // =========================================================================
    readonly property bool isExtendMode: Quickshell.screens.length >= 2

    readonly property bool hasSecondaryScreen: {
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === secondaryOutputName)
                return true;
        }
        return false;
    }

    // =========================================================================
    // MPRIS Media State (auto-hides when nothing is active)
    // =========================================================================
    readonly property var activePlayer: {
        const players = Mpris.players.values;
        if (!players || players.length === 0)
            return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        for (let i = 0; i < players.length; i++) {
            if (players[i].playbackState === MprisPlaybackState.Paused)
                return players[i];
        }
        return null;
    }

    property bool hasAudioStream: false
    property string audioStreamTitle: ""
    property string audioStreamApp: ""

    readonly property bool hasActiveMedia: activePlayer !== null || hasAudioStream
    readonly property bool isMediaPlaying: (activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing) || hasAudioStream

    function displayTrackTitle(trackTitle, metadata) {
        if (trackTitle && trackTitle.trim().length > 0)
            return trackTitle;
        const url = metadata ? metadata["xesam:url"] : "";
        if (typeof url === "string" && url.length > 0) {
            const cleanUrl = url.split(/[?#]/)[0];
            const rawName = cleanUrl.split("/").pop();
            if (rawName && rawName.length > 0) {
                try {
                    return decodeURIComponent(rawName);
                } catch (e) {
                    return rawName;
                }
            }
        }
        return "Unknown Track";
    }

    // =========================================================================
    // On-Demand Cava Visualizer (runs ONLY when HDMI-A-1 is connected & playing)
    // =========================================================================
    property var cavaBars: [
        0,0,0,0,0,0,0,0,0,0,0,0,0,0,
        0,0,0,0,0,0,0,0,0,0,0,0,0,0
    ]

    readonly property bool shouldRunCava: hasSecondaryScreen && isMediaPlaying

    onShouldRunCavaChanged: {
        if (!shouldRunCava) {
            cavaBars = [
                0,0,0,0,0,0,0,0,0,0,0,0,0,0,
                0,0,0,0,0,0,0,0,0,0,0,0,0,0
            ];
        }
    }

    Process {
        id: cavaProc
        running: root.shouldRunCava
        command: ["cava", "-p", "/home/ace-dev/.config/quickshell/desktop-widgets/cava-widget.conf"]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                if (parts.length >= 28) {
                    const next = [];
                    for (let i = 0; i < 28; i++) {
                        const v = parseInt(parts[i], 10);
                        next.push(isNaN(v) ? 0 : Math.min(100, Math.max(0, v)));
                    }
                    root.cavaBars = next;
                }
            }
        }
    }

    // =========================================================================
    // Event-Driven Niri Workspaces for HDMI-A-1 (zero polling)
    // =========================================================================
    property var secondaryWorkspaces: []

    function refreshWorkspaces() {
        if (isExtendMode && hasSecondaryScreen && !wsProc.running) {
            wsProc.running = true;
        }
    }

    function refreshAudioStreams() {
        if (hasSecondaryScreen && !audioStreamProc.running) {
            audioStreamProc.running = true;
        } else if (!hasSecondaryScreen) {
            hasAudioStream = false;
            audioStreamTitle = "";
            audioStreamApp = "";
        }
    }

    onHasSecondaryScreenChanged: {
        refreshWorkspaces();
        refreshAudioStreams();
    }
    onIsExtendModeChanged: refreshWorkspaces()

    Component.onCompleted: {
        updateClock();
        refreshWorkspaces();
        refreshAudioStreams();
    }

    Process {
        id: audioStreamProc
        command: ["pactl", "-f", "json", "list", "sink-inputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const inputs = JSON.parse(text);
                    let found = false;
                    let title = "";
                    let app = "";
                    for (let i = 0; i < inputs.length; i++) {
                        const item = inputs[i];
                        if (item.corked)
                            continue;
                        const props = item.properties || {};
                        const appName = props["application.name"] || "";
                        if (appName.toLowerCase() === "cava")
                            continue;
                        const mediaName = props["media.name"] || "";
                        found = true;
                        app = appName;
                        title = (mediaName && mediaName !== appName) ? mediaName : (appName || "Audio Playing");
                        break;
                    }
                    root.hasAudioStream = found;
                    root.audioStreamTitle = title;
                    root.audioStreamApp = app;
                } catch (e) {}
            }
        }
    }

    Process {
        id: audioEventProc
        running: root.hasSecondaryScreen
        command: ["pactl", "subscribe"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("sink-input") !== -1) {
                    root.refreshAudioStreams();
                }
            }
        }
    }

    Process {
        id: wsProc
        command: ["niri", "msg", "--json", "workspaces"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const all = JSON.parse(text);
                    const filtered = [];
                    for (let i = 0; i < all.length; i++) {
                        if (all[i].output === root.secondaryOutputName) {
                            filtered.push(all[i]);
                        }
                    }
                    filtered.sort((a, b) => a.idx - b.idx);
                    root.secondaryWorkspaces = filtered;
                } catch (e) {}
            }
        }
    }

    Process {
        id: wsEventProc
        running: root.isExtendMode && root.hasSecondaryScreen
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("Workspace") !== -1 || line.indexOf("Output") !== -1) {
                    root.refreshWorkspaces();
                }
            }
        }
    }

    Process {
        id: wsFocusProc
        command: []
    }

    function focusWorkspace(idx) {
        wsFocusProc.command = ["niri", "msg", "action", "focus-workspace", String(idx)];
        wsFocusProc.running = true;
    }

    // =========================================================================
    // PER-SCREEN WIDGETS
    // =========================================================================
    Variants {
        model: Quickshell.screens

        delegate: Component {
            Scope {
                id: screenScope
                required property var modelData
                readonly property bool isPrimary: modelData.name === root.primaryOutputName
                readonly property bool isSecondary: modelData.name === root.secondaryOutputName
                readonly property bool showMondClock: isPrimary || !root.isExtendMode
                readonly property bool showExtendSecondary: isSecondary && root.isExtendMode

                // -------------------------------------------------------------
                // MOND CLOCK: Primary (LVDS-1) in Extend, or Sole Active Screen
                // -------------------------------------------------------------
                Loader {
                    active: screenScope.showMondClock
                    sourceComponent: PanelWindow {
                        screen: screenScope.modelData
                        color: "transparent"
                        exclusionMode: ExclusionMode.Ignore
                        exclusiveZone: 0
                        WlrLayershell.layer: WlrLayer.Background
                        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    implicitWidth: 760
                    implicitHeight: 190

                    Column {
                        anchors.centerIn: parent
                        spacing: 12

                        // Big tracked uppercase weekday
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: dayText.implicitWidth
                            height: dayText.implicitHeight

                            Text {
                                x: 0
                                y: 2
                                text: root.dayUpper
                                font.family: "DejaVu Sans"
                                font.weight: Font.Medium
                                font.pixelSize: 48
                                font.letterSpacing: 14
                                color: root.colShadow
                            }

                            Text {
                                id: dayText
                                text: root.dayUpper
                                font.family: "DejaVu Sans"
                                font.weight: Font.Medium
                                font.pixelSize: 48
                                font.letterSpacing: 14
                                color: root.colFg
                            }
                        }

                        // Uppercase Date
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: dateText.implicitWidth
                            height: dateText.implicitHeight

                            Text {
                                x: 0
                                y: 1
                                text: root.dateUpper
                                font.family: "DejaVu Sans"
                                font.weight: Font.Normal
                                font.pixelSize: 13
                                font.letterSpacing: 5
                                color: root.colShadow
                            }

                            Text {
                                id: dateText
                                text: root.dateUpper
                                font.family: "DejaVu Sans"
                                font.weight: Font.Normal
                                font.pixelSize: 13
                                font.letterSpacing: 5
                                color: root.colFg
                                opacity: 0.92
                            }
                        }

                        // Time flanked by subtle sage hairlines
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 16

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 42
                                height: 1
                                color: root.colSage
                                opacity: 0.75
                            }

                            Text {
                                text: root.timeHM
                                font.family: "JetBrainsMono Nerd Font"
                                font.weight: Font.Light
                                font.pixelSize: 15
                                font.letterSpacing: 3
                                color: root.colFg
                            }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 42
                                height: 1
                                color: root.colSage
                                opacity: 0.75
                            }
                        }
                    }
                    }
                }

                // -------------------------------------------------------------
                // SECONDARY SCREEN (HDMI-A-1, Extend only): 1. Top-Left Workspace Dots
                // -------------------------------------------------------------
                Loader {
                    active: screenScope.showExtendSecondary && root.secondaryWorkspaces.length > 0
                    sourceComponent: PanelWindow {
                        screen: screenScope.modelData
                        color: "transparent"
                        exclusionMode: ExclusionMode.Ignore
                        exclusiveZone: 0
                        WlrLayershell.layer: WlrLayer.Background
                        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    anchors {
                        top: true
                        left: true
                    }
                    margins {
                        top: 24
                        left: 28
                    }

                    implicitWidth: wsRow.implicitWidth + 16
                    implicitHeight: 30

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: root.colBg
                        border.width: 1
                        border.color: root.colBorderSub

                        Row {
                            id: wsRow
                            anchors.centerIn: parent
                            spacing: 6

                            Repeater {
                                model: root.secondaryWorkspaces

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool isActive: !!modelData.is_active
                                    readonly property bool hasWindows: modelData.active_window_id !== null

                                    width: isActive ? 22 : 18
                                    height: 18
                                    radius: 4
                                    color: isActive ? root.colGreen : (wsMouse.containsMouse ? root.colSelBg : "transparent")

                                    Behavior on width { NumberAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.idx
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        font.bold: isActive
                                        color: isActive ? "#141615" : (hasWindows ? root.colFg : root.colFgDim)
                                    }

                                    MouseArea {
                                        id: wsMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.focusWorkspace(modelData.idx)
                                    }
                                }
                            }
                        }
                    }
                    }
                }

                // -------------------------------------------------------------
                // SECONDARY SCREEN (HDMI-A-1, Extend only): 2. Top-Right Minimal Digital Clock
                // -------------------------------------------------------------
                Loader {
                    active: screenScope.showExtendSecondary
                    sourceComponent: PanelWindow {
                        screen: screenScope.modelData
                        color: "transparent"
                        exclusionMode: ExclusionMode.Ignore
                        exclusiveZone: 0
                        WlrLayershell.layer: WlrLayer.Background
                        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    anchors {
                        top: true
                        right: true
                    }
                    margins {
                        top: 24
                        right: 32
                    }

                    implicitWidth: clockCol.implicitWidth + 16
                    implicitHeight: clockCol.implicitHeight + 12

                    Column {
                        id: clockCol
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Text {
                            anchors.right: parent.right
                            text: root.timeHM
                            font.family: "JetBrainsMono Nerd Font"
                            font.weight: Font.ExtraLight
                            font.pixelSize: 52
                            font.letterSpacing: 2
                            color: root.colFg
                        }

                        Row {
                            anchors.right: parent.right
                            spacing: 8

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 1
                                color: root.colSage
                                opacity: 0.8
                            }

                            Text {
                                text: root.shortDateUpper
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.letterSpacing: 2
                                color: root.colSage
                            }
                        }
                    }
                    }
                }

                // -------------------------------------------------------------
                // SECONDARY SCREEN (HDMI-A-1): 3. Auto-hiding MPRIS + Cava Box
                // -------------------------------------------------------------
                PanelWindow {
                    visible: screenScope.isSecondary && root.hasActiveMedia
                    screen: screenScope.modelData
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    exclusiveZone: 0
                    WlrLayershell.layer: WlrLayer.Background
                    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                    anchors {
                        bottom: true
                        left: true
                    }
                    margins {
                        bottom: 28
                        left: 28
                    }

                    implicitWidth: 330
                    implicitHeight: 112

                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: root.colBg
                        border.width: 1
                        border.color: root.colBorder

                        Column {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10

                            // Track Info + Controls Row
                            Row {
                                width: parent.width
                                height: 48
                                spacing: 10

                                // Album Art or Music Glyph
                                Rectangle {
                                    width: 48
                                    height: 48
                                    radius: 6
                                    color: root.colSurface
                                    border.width: 1
                                    border.color: root.colBorderSub
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
                                        fillMode: Image.PreserveAspectCrop
                                        visible: status === Image.Ready
                                        asynchronous: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !root.activePlayer || !root.activePlayer.trackArtUrl
                                        text: "󰎈"
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 20
                                        color: root.colSage
                                    }
                                }

                                // Title & Artist
                                Column {
                                    width: parent.width - 48 - 64 - 20
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    clip: true

                                    Text {
                                        width: parent.width
                                        text: root.activePlayer
                                            ? root.displayTrackTitle(root.activePlayer.trackTitle, root.activePlayer.metadata)
                                            : (root.hasAudioStream ? root.audioStreamTitle : "")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: root.colFg
                                        wrapMode: Text.NoWrap
                                        maximumLineCount: 1
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: root.activePlayer
                                            ? (root.activePlayer.trackArtist || root.activePlayer.identity || "")
                                            : (root.hasAudioStream ? (root.audioStreamApp || "System Audio") : "")
                                        font.family: "JetBrainsMono Nerd Font"
                                        font.pixelSize: 10
                                        color: root.colFgDim
                                        wrapMode: Text.NoWrap
                                        maximumLineCount: 1
                                        elide: Text.ElideRight
                                    }
                                }

                                // Compact Play/Pause & Next Controls
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    opacity: root.activePlayer ? 1.0 : 0.35
                                    enabled: root.activePlayer !== null

                                    Rectangle {
                                        width: 28
                                        height: 28
                                        radius: 6
                                        color: playMouse.containsMouse ? root.colSelBg : "transparent"
                                        border.width: 1
                                        border.color: playMouse.containsMouse ? root.colGreen : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.isMediaPlaying ? "󰏤" : "󰐊"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                            color: root.colSage
                                        }

                                        MouseArea {
                                            id: playMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.activePlayer && root.activePlayer.canTogglePlaying)
                                                    root.activePlayer.togglePlaying();
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 28
                                        height: 28
                                        radius: 6
                                        color: nextMouse.containsMouse ? root.colSelBg : "transparent"
                                        border.width: 1
                                        border.color: nextMouse.containsMouse ? root.colGreen : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰒭"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 14
                                            color: root.colFgDim
                                        }

                                        MouseArea {
                                            id: nextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (root.activePlayer && root.activePlayer.canGoNext)
                                                    root.activePlayer.next();
                                            }
                                        }
                                    }
                                }
                            }

                            // Built-in Cava Visualizer Row
                            Row {
                                width: parent.width
                                height: 30
                                spacing: 4

                                Repeater {
                                    model: 28

                                    delegate: Item {
                                        required property int index
                                        width: (parent.width - (27 * 4)) / 28
                                        height: parent.height

                                        readonly property int val: root.cavaBars[index] || 0

                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: Math.max(2, (parent.height * val) / 100)
                                            radius: 2
                                            color: val > 55 ? root.colSage : root.colGreen
                                            opacity: val > 0 ? 0.92 : 0.35

                                            Behavior on height {
                                                NumberAnimation { duration: 45 }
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
    }
}
