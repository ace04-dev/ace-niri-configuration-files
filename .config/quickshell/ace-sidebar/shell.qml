import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import QtQuick

Scope {
    id: root

    property bool notesLoaded: false
    property string notesContent: ""
    property string notesStatus: "Not saved"

    FileView {
        id: notesFile
        path: "/home/ace-dev/.local/share/ace-sidebar/notes.txt"
        printErrors: true
        blockWrites: true

        onLoaded: {
            root.notesContent = text()
            root.notesLoaded = true
        }

        onLoadFailed: {
            root.notesLoaded = true
        }

        onSaved: {
            root.notesStatus = "SAVED"
        }

        onSaveFailed: error => {
            root.notesStatus = "SAVE FAILED: " + error
        }
    }


    property bool isOpen: false
    property string targetOutput: ""
    property var now: new Date()
    property string memoryText: "Reading memory..."
    property string loadText: "Reading load..."
    property bool nightLightEnabled: false
    property bool dndEnabled: false
    property bool notificationsOpen: false
    readonly property int notificationCount: notificationServer.trackedNotifications.values.length
    property var popupNotifications: []
    property bool powerOpen: false
    property string powerTargetOutput: ""
    property int powerSelectedIndex: 0
    property int powerConfirmMode: 0
    property bool osdOpen: false
    property string osdOutput: ""
    property string osdKind: "volume"
    property int osdValue: 0
    property bool osdMuted: false

    function toggle(output: string): void {
        if (isOpen && targetOutput === output) {
            isOpen = false
        } else {
            targetOutput = output
            isOpen = true
        }
    }

    function calendarDay(index: int): int {
        const first = new Date(now.getFullYear(), now.getMonth(), 1).getDay()
        const offset = (first + 6) % 7
        const day = index - offset + 1
        const total = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
        return day >= 1 && day <= total ? day : 0
    }

    function launchAction(action: string, output: string): void {
        switch (action) {
        case "wifi": wifiProcess.running = true; break
        case "display":
            displayLauncher.command = [
                "/home/ace-dev/.local/bin/ace-display", output
            ]
            displayLauncher.running = true
            isOpen = false
            break
        case "colorpicker":
            isOpen = false
            colorPickerProcess.running = true
            break
        case "night": nightLightToggle.running = true; break
        case "dnd":
            dndEnabled = !dndEnabled
            if (dndEnabled) {
                popupNotifications = []
            }
            break
        case "power":
            powerTargetOutput = output
            powerConfirmMode = 0
            powerSelectedIndex = 0
            powerOpen = true
            isOpen = false
            break
        }
    }


    function applyPower(mode: int): void {
        powerConfirmMode = 0
        powerOpen = false

        switch (mode) {
        case 1: shutdownProcess.running = true; break
        case 2: rebootProcess.running = true; break
        case 3: logoutProcess.running = true; break
        }
    }

    function requestPower(mode: int): void {
        if (mode === 0) {
            powerConfirmMode = 0
            powerOpen = false
            return
        }
        if (powerConfirmMode === mode) {
            applyPower(mode)
        } else {
            powerConfirmMode = mode
        }
    }

    function showPopup(notification): void {
        const list = popupNotifications.slice()
        list.unshift(notification)
        if (list.length > 4) {
            list.length = 4
        }
        popupNotifications = list
        if (notification.urgency !== NotificationUrgency.Critical) {
            popupExpireTimer.restart()
        }
    }

    function removePopup(notification): void {
        popupNotifications = popupNotifications.filter(n => n !== notification)
    }

    function clearAllNotifications(): void {
        const list = notificationServer.trackedNotifications.values.slice()
        for (let i = 0; i < list.length; i++) {
            list[i].dismiss()
        }
        popupNotifications = []
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        persistenceSupported: true

        onNotification: notification => {
            notification.tracked = true
            notification.closed.connect(() => root.removePopup(notification))
            if (!root.dndEnabled) {
                root.showPopup(notification)
            }
        }
    }

    Timer {
        id: popupExpireTimer
        interval: 5000
        repeat: false
        onTriggered: {
            root.popupNotifications = root.popupNotifications.filter(
                n => n.urgency === NotificationUrgency.Critical
            )
        }
    }

    Timer {
        id: osdTimer
        interval: 1600
        repeat: false
        onTriggered: {
            root.osdOpen = false
        }
    }

    Connections {
        target: root

        function onIsOpenChanged() {
            if (root.isOpen) {
                root.now = new Date()
                memoryProcess.running = true
                loadProcess.running = true
                nightLightStatus.running = true
            } else {
                root.notificationsOpen = false
            }
        }
    }

    Timer {
        interval: 1000
        running: root.isOpen
        repeat: true
        onTriggered: root.now = new Date()
    }

    Process {
        id: memoryProcess
        command: ["sh", "-c", "free -h | awk 'NR==2 {print $3 \" / \" $2}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.memoryText = this.text.trim()
        }
    }

    Process {
        id: loadProcess
        command: ["sh", "-c", "awk '{print $1}' /proc/loadavg"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.loadText = this.text.trim()
        }
    }

    Timer {
        interval: 5000
        running: root.isOpen
        repeat: true
        onTriggered: {
            memoryProcess.running = true
            loadProcess.running = true
        }
    }

    Process {
        id: wifiProcess
        command: ["python3", "/home/ace-dev/.local/bin/wifi-menu.py"]
    }

    Process {
        id: displayProcess
        command: [
            "sh", "-lc",
            "if command -v wdisplays >/dev/null 2>&1; then exec wdisplays; elif command -v nwg-displays >/dev/null 2>&1; then exec nwg-displays; else exec /home/ace-dev/.local/kitty.app/bin/kitty -e sh -lc 'niri msg outputs; echo; read -r'; fi"
        ]
    }

    Process {
        id: colorPickerProcess
        command: ["/home/ace-dev/.local/bin/ace-color-picker"]
    }

    Process {
        id: nightLightToggle
        command: ["/home/ace-dev/.local/bin/ace-night-light-toggle"]
        stdout: StdioCollector {
            onStreamFinished: root.nightLightEnabled = this.text.trim() === "on"
        }
    }

    Process {
        id: nightLightStatus
        command: ["/home/ace-dev/.local/bin/ace-night-light-toggle", "--status"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.nightLightEnabled = this.text.trim() === "on"
        }
    }

    Process {
        id: project1Process
        command: ["/home/ace-dev/.local/bin/project_1"]
    }

    Process {
        id: project2Process
        command: ["/home/ace-dev/.local/bin/project_2"]
    }

    Process {
        id: project3Process
        command: ["/home/ace-dev/.local/bin/project_3"]
    }

    Process {
        id: project4Process
        command: ["/home/ace-dev/.local/bin/project_4"]
    }

    Process {
        id: shutdownProcess
        command: ["loginctl", "poweroff"]
    }

    Process {
        id: rebootProcess
        command: ["loginctl", "reboot"]
    }

    Process {
        id: logoutProcess
        command: ["niri", "msg", "action", "quit"]
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: powerWin

                required property var modelData
                screen: modelData

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                color: "transparent"
                visible: root.powerOpen &&
                         root.powerTargetOutput === powerWin.screen.name
                focusable: visible
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                mask: Region {
                    item: powerPopup
                }

                Rectangle {
                    id: powerPopup

                    width: 480
                    height: 256
                    anchors.centerIn: parent

                    radius: 8
                    color: "#141615"
                    border.color: "#76946a"
                    border.width: 1
                    focus: powerWin.visible

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            if (root.powerConfirmMode !== 0) {
                                root.powerConfirmMode = 0
                            } else {
                                root.powerOpen = false
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                            root.powerConfirmMode = 0
                            root.powerSelectedIndex = (root.powerSelectedIndex + 3) % 4
                            event.accepted = true
                        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab) {
                            root.powerConfirmMode = 0
                            root.powerSelectedIndex = (root.powerSelectedIndex + 1) % 4
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            var modes = [1, 2, 3, 0]
                            root.requestPower(modes[root.powerSelectedIndex])
                            event.accepted = true
                        }
                    }

                    Column {
                        anchors.fill: parent
                        anchors.margins: 24
                        spacing: 16

                        Row {
                            width: parent.width

                            Text {
                                text: "POWER"
                                color: "#dcd7ba"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 14
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            Item {
                                width: parent.width - 80
                                height: 1
                            }

                            Text {
                                text: "×"
                                color: "#8e9588"
                                font.pixelSize: 22

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -8
                                    onClicked: {
                                        root.powerConfirmMode = 0
                                        root.powerOpen = false
                                    }
                                }
                            }
                        }

                        Text {
                            text: root.powerConfirmMode === 1 ? "Confirm Shutdown? Press Enter or click again"
                                : root.powerConfirmMode === 2 ? "Confirm Reboot? Press Enter or click again"
                                : root.powerConfirmMode === 3 ? "Confirm Logout (Exit Niri)? Press Enter or click again"
                                : "Arrow keys / Tab to select · Enter to confirm · Esc to cancel"
                            color: root.powerConfirmMode !== 0 ? "#98bb6c" : "#8e9588"
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                        }

                        Row {
                            spacing: 10

                            Repeater {
                                model: [
                                    { label: "Shutdown", detail: "Power off", symbol: "⏻", mode: 1 },
                                    { label: "Reboot", detail: "Restart", symbol: "↻", mode: 2 },
                                    { label: "Logout", detail: "Exit Niri", symbol: "⇥", mode: 3 },
                                    { label: "Cancel", detail: "Esc", symbol: "✕", mode: 0 }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index

                                    readonly property bool isSelected: root.powerSelectedIndex === index
                                    readonly property bool isConfirming: modelData.mode !== 0 && root.powerConfirmMode === modelData.mode

                                    width: 100
                                    height: 104
                                    radius: 6
                                    color: isConfirming ? "#222b23" : (isSelected ? "#222b23" : "#1b1e1c")
                                    border.color: isConfirming ? "#98bb6c" : (isSelected ? "#76946a" : "#2a2f2c")
                                    border.width: isSelected || isConfirming ? 1.5 : 1

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 7

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.symbol
                                            color: isConfirming ? "#98bb6c" : (isSelected ? "#98bb6c" : "#dcd7ba")
                                            font.pixelSize: 22
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: isConfirming ? "Confirm?" : modelData.label
                                            color: "#dcd7ba"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 11
                                            font.bold: isSelected || isConfirming
                                        }

                                        Text {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            text: modelData.detail
                                            color: "#8e9588"
                                            font.family: "JetBrainsMono Nerd Font"
                                            font.pixelSize: 9
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true

                                        onEntered: root.powerSelectedIndex = index
                                        onClicked: {
                                            root.powerSelectedIndex = index
                                            root.requestPower(modelData.mode)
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

    Process {
        id: displayLauncher
        command: []
    }

    IpcHandler {
        target: "aceSidebar"

        function toggle(output: string): void {
            root.toggle(output)
        }

        function close(): void {
            root.isOpen = false
        }

        function power(output: string): void {
            root.isOpen = false
            root.powerTargetOutput = output
            root.powerConfirmMode = 0
            root.powerSelectedIndex = 0
            root.powerOpen = true
        }

        function showOsd(output: string, kind: string, value: int, muted: bool): void {
            root.osdOutput = output
            root.osdKind = kind
            root.osdValue = Math.max(0, Math.min(100, value))
            root.osdMuted = muted
            root.osdOpen = true
            osdTimer.restart()
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: osdWin

                required property var modelData
                screen: modelData

                anchors {
                    bottom: true
                }

                margins {
                    bottom: 34
                }

                implicitWidth: 264
                implicitHeight: 48

                color: "transparent"
                visible: root.osdOpen && root.osdOutput === osdWin.screen.name
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                focusable: false
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                mask: Region {}

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: "#f2141615"
                    border.color: root.osdMuted ? "#2a2f2c" : "#76946a"
                    border.width: 1

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 15
                            color: root.osdMuted ? "#8e9588" : "#98bb6c"
                            text: {
                                if (root.osdKind === "brightness") {
                                    if (root.osdValue >= 66) return "󰃠"
                                    if (root.osdValue >= 33) return "󰃟"
                                    return "󰃞"
                                }
                                if (root.osdMuted || root.osdValue === 0) return ""
                                if (root.osdValue >= 60) return ""
                                if (root.osdValue >= 25) return ""
                                return ""
                            }
                        }

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 148
                            height: 6
                            radius: 3
                            color: "#1b1e1c"

                            Rectangle {
                                height: parent.height
                                radius: 3
                                width: root.osdMuted ? 0 : Math.round(parent.width * (root.osdValue / 100.0))
                                color: "#98bb6c"

                                Behavior on width {
                                    NumberAnimation {
                                        duration: 90
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38
                            horizontalAlignment: Text.AlignRight
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.osdMuted ? "#8e9588" : "#dcd7ba"
                            text: root.osdMuted ? "MUTE" : (root.osdValue + "%")
                        }
                    }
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

                anchors {
                    top: true
                    bottom: true
                    right: true
                }

                margins {
                    right: 10
                }

                implicitWidth: 830
                color: "transparent"
                focusable: root.isOpen && root.targetOutput === win.screen.name
                exclusionMode: ExclusionMode.Ignore
                exclusiveZone: 0

                mask: Region {
                    item: panel
                }

                Rectangle {
                    id: panel

                    property real slideOffset: root.isOpen && root.targetOutput === win.screen.name ? 0 : 1

                    Behavior on slideOffset {
                        NumberAnimation {
                            duration: 360
                            easing.type: Easing.OutCubic
                        }
                    }

                    width: root.notificationsOpen ? 800 : 400
                    height: win.height * 0.90
                    y: (win.height - height) / 2
                    x: (830 - width) + slideOffset * (width + 10)

                    radius: 7
                    color: "#141615"
                    border.color: "#76946a"
                    border.width: 1
                    clip: true

                    Behavior on width {
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    Rectangle {
                        id: sidebarBackdrop
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.topMargin: 1
                        anchors.bottomMargin: 1
                        anchors.rightMargin: 1
                        width: root.notificationsOpen ? 399 : 398
                        radius: 6
                        color: "#141615"
                        z: 1
                    }

                    Flickable {
                        id: sidebarScroll

                        z: 2
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: 20
                        width: 360
                        clip: true
                        contentWidth: width
                        contentHeight: contentColumn.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Connections {
                            target: root

                            function onIsOpenChanged() {
                                if (root.isOpen && root.targetOutput === win.screen.name) {
                                    sidebarScroll.contentY = 0
                                }
                            }
                        }

                        Column {
                            id: contentColumn
                            width: parent.width
                            spacing: 17

                            // DATE AND CLOCK

                            Column {
                                width: parent.width
                                spacing: 5

                                Text {
                                    text: Qt.formatDate(root.now, "dddd, MMMM d")
                                    color: "#98bb6c"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 12
                                }

                                Text {
                                    text: Qt.formatTime(root.now, "hh:mm AP")
                                    color: "#dcd7ba"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 36
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: Qt.formatDate(root.now, "yyyy")
                                    color: "#8e9588"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#2a2f2c"
                            }

                            // CALENDAR

                            Column {
                                width: parent.width
                                spacing: 10

                                Text {
                                    text: Qt.formatDate(root.now, "MMMM yyyy")
                                    color: "#dcd7ba"
                                    font.family: "JetBrainsMono Nerd Font"
                                    font.pixelSize: 15
                                    font.bold: true
                                }

                                Row {
                                    spacing: 0

                                    Repeater {
                                        model: ["M", "T", "W", "T", "F", "S", "S"]

                                        Text {
                                            required property var modelData
                                            width: 51
                                            height: 24
                                            text: modelData
                                            color: "#8e9588"
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            font.pixelSize: 10
                                        }
                                    }
                                }

                                Grid {
                                    columns: 7
                                    spacing: 0

                                    Repeater {
                                        model: 42

                                        delegate: Item {
                                            required property int index

                                            width: 51
                                            height: 26

                                            property int dayNumber: root.calendarDay(index)

                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: 27
                                                height: 24
                                                radius: 4
                                                color: "#76946a"
                                                visible: parent.dayNumber === root.now.getDate()
                                            }

                                            Text {
                                                anchors.centerIn: parent
                                                text: parent.dayNumber === 0 ? "" : String(parent.dayNumber)
                                                color: parent.dayNumber === root.now.getDate()
                                                       ? "#141615" : "#dcd7ba"
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#2a2f2c"
                            }

                            // SYSTEM INFORMATION

                            Column {
                                width: parent.width
                                spacing: 12

                                Text {
                                    text: "SYSTEM"
                                    color: "#98bb6c"
                                    font.pixelSize: 10
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                Row {
                                    width: parent.width
                                    spacing: 10

                                    Text {
                                        text: "MEMORY"
                                        color: "#8e9588"
                                        font.pixelSize: 11
                                    }

                                    Item { width: 1; height: 1 }

                                    Text {
                                        text: root.memoryText
                                        color: "#dcd7ba"
                                        font.pixelSize: 11
                                    }
                                }

                                Row {
                                    width: parent.width
                                    spacing: 10

                                    Text {
                                        text: "LOAD AVG."
                                        color: "#8e9588"
                                        font.pixelSize: 11
                                    }

                                    Text {
                                        text: root.loadText
                                        color: "#dcd7ba"
                                        font.pixelSize: 11
                                    }
                                }
                            }

                            // PERSISTENT NOTES

                            Column {
                                width: parent.width
                                spacing: 8

                                Row {
                                    width: parent.width

                                    Text {
                                        text: "NOTES"
                                        color: "#98bb6c"
                                        font.pixelSize: 10
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    Item {
                                        width: Math.max(0, parent.width - 100)
                                        height: 1
                                    }

                                    Text {
                                        text: "MANUAL SAVE"
                                        color: "#8e9588"
                                        font.pixelSize: 9
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }

                                Rectangle {
                                    width: parent.width
                                    height: 120
                                    radius: 7
                                    color: "#101211"
                                    border.color: "#222b23"
                                    border.width: 1
                                    clip: true

                                    TextEdit {
                                        id: notesEditor
                                        text: root.notesContent
                                        onTextChanged: root.notesContent = text
                                        anchors.fill: parent
                                        anchors.margins: 10

                                        color: "#dcd7ba"
                                        selectionColor: "#76946a"
                                        selectedTextColor: "#FFFFFF"
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"

                                        wrapMode: TextEdit.Wrap
                                        selectByMouse: true
                                        textFormat: TextEdit.PlainText

                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.margins: 10

                                        visible: notesEditor.text.length === 0
                                        text: "Write something important..."
                                        color: "#8e9588"
                                        font.pixelSize: 11
                                        font.family: "JetBrainsMono Nerd Font"
                                    }
                                }
                                Rectangle {
                                    width: parent.width
                                    height: 32
                                    radius: 6
                                    color: saveMouseArea.pressed
                                           ? "#101211"
                                           : saveMouseArea.containsMouse
                                             ? "#76946a" : "#222b23"
                                    border.color: "#76946a"
                                    border.width: saveMouseArea.pressed ? 2 : 1

                                    Behavior on color {
                                        ColorAnimation { duration: 120 }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "SAVE NOTES"
                                        color: "#dcd7ba"
                                        font.pixelSize: 10
                                        font.family: "JetBrainsMono Nerd Font"
                                    }

                                    MouseArea {
                                        id: saveMouseArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor

                                        onClicked: {
                                            root.notesStatus = "SAVING..."
                                            notesFile.setText(root.notesContent)
                                        }
                                    }
                                }

                                Text {
                                    text: root.notesStatus
                                    color: root.notesStatus === "SAVED"
                                           ? "#98bb6c"
                                           : root.notesStatus.startsWith("SAVE FAILED")
                                             ? "#c34043" : "#8e9588"
                                    font.pixelSize: 9
                                    font.family: "JetBrainsMono Nerd Font"
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#2a2f2c"
                            }

                            // QUICK ACTIONS

                            Column {
                                width: parent.width
                                spacing: 10

                                Text {
                                    text: "QUICK ACTIONS"
                                    color: "#98bb6c"
                                    font.pixelSize: 10
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                Grid {
                                    columns: 3
                                    spacing: 8

                                    Repeater {
                                        model: [
                                            { label: "Wi-Fi", symbol: "⌁", action: "wifi" },
                                            { label: "Display", symbol: "▣", action: "display" },
                                            { label: "Color Picker", symbol: "󰈊", action: "colorpicker" },
                                            { label: "Night Light", symbol: "☾", action: "night" },
                                            { label: "Do Not Disturb", symbol: "󰂛", action: "dnd" },
                                            { label: "Power", symbol: "⏻", action: "power" }
                                        ]

                                        delegate: Rectangle {
                                            required property var modelData

                                            width: 114
                                            height: 65
                                            radius: 4
                                            color: ((modelData.action === "night" && root.nightLightEnabled) ||
                                                    (modelData.action === "dnd" && root.dndEnabled))
                                                   ? "#222b23" : "#1b1e1c"
                                            border.color: ((modelData.action === "night" && root.nightLightEnabled) ||
                                                           (modelData.action === "dnd" && root.dndEnabled))
                                                          ? "#98bb6c" : "#2a2f2c"
                                            border.width: 1

                                            Column {
                                                anchors.centerIn: parent
                                                width: parent.width - 8
                                                spacing: 5

                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: modelData.action === "dnd"
                                                          ? (root.dndEnabled ? "󰂛" : "󰂚")
                                                          : modelData.symbol
                                                    color: modelData.action === "dnd" && root.dndEnabled
                                                           ? "#98bb6c"
                                                           : "#dcd7ba"
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    font.pixelSize: 18
                                                }

                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: parent.width
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    text: modelData.action === "night"
                                                          ? (root.nightLightEnabled ? "Night Light ON" : "Night Light")
                                                          : modelData.action === "dnd"
                                                            ? ("Do Not Disturb (" + root.notificationCount + ")")
                                                            : modelData.label
                                                    color: "#dcd7ba"
                                                    font.pixelSize: 10
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                hoverEnabled: true
                                                onEntered: parent.color = "#222b23"
                                                onExited: parent.color =
                                                    ((modelData.action === "night" && root.nightLightEnabled) ||
                                                     (modelData.action === "dnd" && root.dndEnabled))
                                                    ? "#222b23" : "#1b1e1c"
                                                onClicked: mouse => {
                                                    if (mouse.button === Qt.RightButton && modelData.action === "dnd") {
                                                        root.notificationsOpen = !root.notificationsOpen
                                                    } else if (mouse.button === Qt.LeftButton) {
                                                        root.launchAction(modelData.action, win.screen.name)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#2a2f2c"
                            }

                            Text {
                                text: "NIRI SESSION  /  ACE SIDEBAR"
                                color: "#8e9588"
                                font.pixelSize: 9
                                font.family: "JetBrainsMono Nerd Font"
                            }
                        }
                    }

                    Rectangle {
                        id: notificationsDivider
                        z: 0
                        anchors.right: parent.right
                        anchors.rightMargin: 400
                        y: 20
                        width: 1
                        height: parent.height - 40
                        color: "#2a2f2c"
                        opacity: root.notificationsOpen ? 1 : 0

                        Behavior on opacity {
                            NumberAnimation { duration: root.notificationsOpen ? 180 : 60 }
                        }
                    }

                    Item {
                        id: notificationsPane
                        z: 0
                        x: 0
                        y: 0
                        width: 399
                        height: parent.height
                        opacity: root.notificationsOpen ? 1 : 0
                        enabled: root.notificationsOpen

                        Behavior on opacity {
                            NumberAnimation { duration: root.notificationsOpen ? 180 : 60 }
                        }

                        Column {
                            anchors.fill: parent
                            anchors.margins: 20
                            spacing: 12

                            Row {
                                width: parent.width
                                height: 24

                                Text {
                                    width: parent.width - clearAllBtn.width - closeNotifsBtn.width - 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "NOTIFICATIONS (" + root.notificationCount + ")"
                                    color: "#98bb6c"
                                    font.pixelSize: 10
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                Rectangle {
                                    id: clearAllBtn
                                    width: 74
                                    height: 22
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: clearAllMouse.containsMouse && root.notificationCount > 0 ? "#222b23" : "#1b1e1c"
                                    border.color: clearAllMouse.containsMouse && root.notificationCount > 0 ? "#98bb6c" : "#2a2f2c"
                                    border.width: 1
                                    opacity: root.notificationCount > 0 ? 1.0 : 0.45

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Clear All"
                                        color: "#dcd7ba"
                                        font.pixelSize: 10
                                    }

                                    MouseArea {
                                        id: clearAllMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: root.notificationCount > 0
                                        onClicked: root.clearAllNotifications()
                                    }
                                }

                                Item { width: 6; height: 1 }

                                Rectangle {
                                    id: closeNotifsBtn
                                    width: 22
                                    height: 22
                                    radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: closeNotifsMouse.containsMouse ? "#222b23" : "#1b1e1c"
                                    border.color: closeNotifsMouse.containsMouse ? "#98bb6c" : "#2a2f2c"
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        color: "#dcd7ba"
                                        font.pixelSize: 12
                                    }

                                    MouseArea {
                                        id: closeNotifsMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: root.notificationsOpen = false
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: "#2a2f2c"
                            }

                            Item {
                                width: parent.width
                                height: parent.height - 49

                                Text {
                                    anchors.centerIn: parent
                                    visible: root.notificationCount === 0
                                    text: "No notifications"
                                    color: "#8e9588"
                                    font.pixelSize: 11
                                    font.family: "JetBrainsMono Nerd Font"
                                }

                                ListView {
                                    id: notificationsList
                                    anchors.fill: parent
                                    visible: root.notificationCount > 0
                                    clip: true
                                    spacing: 8
                                    boundsBehavior: Flickable.StopAtBounds
                                    model: notificationServer.trackedNotifications

                                    delegate: Rectangle {
                                        required property var modelData

                                        width: notificationsList.width
                                        height: cardColumn.implicitHeight + 20
                                        radius: 4
                                        color: "#1b1e1c"
                                        border.color: modelData.urgency === NotificationUrgency.Critical
                                                      ? "#e46876" : "#2a2f2c"
                                        border.width: 1

                                        Column {
                                            id: cardColumn
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            anchors.margins: 10
                                            spacing: 4

                                            Row {
                                                width: parent.width
                                                height: 16

                                                Text {
                                                    width: parent.width - 20
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: (modelData.appName || "Notification").toUpperCase()
                                                    color: modelData.urgency === NotificationUrgency.Critical
                                                           ? "#e46876" : "#98bb6c"
                                                    font.pixelSize: 9
                                                    font.family: "JetBrainsMono Nerd Font"
                                                    elide: Text.ElideRight
                                                }

                                                Text {
                                                    width: 20
                                                    horizontalAlignment: Text.AlignRight
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "×"
                                                    color: dismissMouse.containsMouse ? "#dcd7ba" : "#8e9588"
                                                    font.pixelSize: 12

                                                    MouseArea {
                                                        id: dismissMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        onClicked: modelData.dismiss()
                                                    }
                                                }
                                            }

                                            Text {
                                                width: parent.width
                                                visible: text.length > 0
                                                text: modelData.summary || ""
                                                color: "#dcd7ba"
                                                font.pixelSize: 11
                                                font.bold: true
                                                wrapMode: Text.WordWrap
                                            }

                                            Text {
                                                width: parent.width
                                                visible: text.length > 0
                                                text: modelData.body || ""
                                                color: "#c8c093"
                                                font.pixelSize: 10
                                                wrapMode: Text.WordWrap
                                                maximumLineCount: 4
                                                elide: Text.ElideRight
                                            }

                                            Flow {
                                                width: parent.width
                                                spacing: 6
                                                visible: modelData.actions && modelData.actions.length > 0

                                                Repeater {
                                                    model: modelData.actions

                                                    delegate: Rectangle {
                                                        required property var modelData
                                                        height: 20
                                                        width: actionLabel.implicitWidth + 14
                                                        radius: 3
                                                        color: actionMouse.containsMouse ? "#222b23" : "#141615"
                                                        border.color: actionMouse.containsMouse ? "#98bb6c" : "#2a2f2c"
                                                        border.width: 1

                                                        Text {
                                                            id: actionLabel
                                                            anchors.centerIn: parent
                                                            text: modelData.text
                                                            color: "#dcd7ba"
                                                            font.pixelSize: 9
                                                        }

                                                        MouseArea {
                                                            id: actionMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            onClicked: modelData.invoke()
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
        }
    }

    PanelWindow {
        id: toastWin

        visible: !root.dndEnabled && root.popupNotifications.length > 0 && !root.isOpen

        anchors {
            top: true
            right: true
        }

        margins {
            top: 12
            right: 12
        }

        implicitWidth: 340
        implicitHeight: toastColumn.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        Column {
            id: toastColumn
            width: 340
            spacing: 8

            Repeater {
                model: root.popupNotifications

                delegate: Rectangle {
                    required property var modelData

                    width: 340
                    height: toastCardCol.implicitHeight + 20
                    radius: 6
                    color: "#141615"
                    border.color: modelData.urgency === NotificationUrgency.Critical
                                  ? "#e46876" : "#76946a"
                    border.width: 1

                    Column {
                        id: toastCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 4

                        Text {
                            width: parent.width
                            text: (modelData.appName || "Notification").toUpperCase()
                            color: modelData.urgency === NotificationUrgency.Critical
                                   ? "#e46876" : "#98bb6c"
                            font.pixelSize: 9
                            font.family: "JetBrainsMono Nerd Font"
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            visible: text.length > 0
                            text: modelData.summary || ""
                            color: "#dcd7ba"
                            font.pixelSize: 11
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            width: parent.width
                            visible: text.length > 0
                            text: modelData.body || ""
                            color: "#c8c093"
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.removePopup(modelData)
                    }
                }
            }
        }
    }
}
