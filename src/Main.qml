import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 800
    minimumWidth: 720
    minimumHeight: 520
    visible: true
    title: qsTr("Tactic")
    // The slate is the chalkboard being drawn, so it stays dark on a light
    // theme. Chalk would disappear on the theme's own background. Dialogs
    // keep the theme.
    color: "#14281f"

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property bool asking: help.opened || confirm.opened
    // A turn the user asked for stays, even when the window is later resized.
    property bool orientationChosen: false

    Shortcut { sequence: "?"; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Q"; onActivated: backend.atFormation() ? Qt.quit() : confirm.open() }
    Shortcut { sequence: "Space"; enabled: !win.asking; onActivated: backend.cycleZones() }
    Shortcut { sequence: "V"; enabled: !win.asking; onActivated: { win.orientationChosen = true; backend.toggleVertical() } }
    Shortcut { sequence: "R"; enabled: !win.asking; onActivated: backend.resetFormation() }
    Shortcut { sequences: [StandardKey.Undo]; enabled: !win.asking; onActivated: backend.undo() }
    Shortcut { sequences: [StandardKey.Redo]; enabled: !win.asking; onActivated: backend.redo() }
    Shortcut { sequence: "Left"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(-0.018, 0) }
    Shortcut { sequence: "Right"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0.018, 0) }
    Shortcut { sequence: "Up"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0, -0.018) }
    Shortcut { sequence: "Down"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0, 0.018) }
    Shortcut { sequence: "Shift+Left"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(-0.06, 0) }
    Shortcut { sequence: "Shift+Right"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0.06, 0) }
    Shortcut { sequence: "Shift+Up"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0, -0.06) }
    Shortcut { sequence: "Shift+Down"; enabled: !win.asking; autoRepeat: true; onActivated: board.nudgeSelected(0, 0.06) }
    Shortcut { sequence: "Tab"; enabled: !win.asking; onActivated: backend.selectNext(1) }
    Shortcut { sequence: "Shift+Tab"; enabled: !win.asking; onActivated: backend.selectNext(-1) }

    onWidthChanged: board.adaptOrientation()
    onHeightChanged: board.adaptOrientation()

    Item {
        id: board
        anchors.fill: parent

        readonly property real margin: 46
        readonly property real magnetSize: {
            const field = pitch()
            return Math.max(28, Math.min(46, Math.min(field.width, field.height) * 0.064))
        }
        readonly property real ballSize: magnetSize * 0.58
        readonly property color chalk: "#f4efdc"
        readonly property color yellowMagnet: "#f0c14e"
        readonly property color blueMagnet: "#3b74e0"

        function adaptOrientation() {
            if (win.orientationChosen || width < 80 || height < 80)
                return
            backend.setVertical(height > width)
        }

        function pitch() {
            const availW = Math.max(1, width - margin * 2)
            const availH = Math.max(1, height - margin * 2)
            const ratio = backend.vertical ? (68 / 105) : (105 / 68)
            let w
            let h
            if (availW / availH > ratio) {
                h = availH
                w = h * ratio
            } else {
                w = availW
                h = w / ratio
            }
            return Qt.rect((width - w) / 2, (height - h) / 2, w, h)
        }

        // u is across the width, v is along the length from blue's goal.
        // Horizontal lays the length left to right, with blue's goal on the left.
        function toScreen(u, v) {
            const field = pitch()
            if (backend.vertical)
                return Qt.point(field.x + u * field.width, field.y + v * field.height)
            return Qt.point(field.x + v * field.width, field.y + u * field.height)
        }

        function toPitch(x, y) {
            const field = pitch()
            if (field.width < 1 || field.height < 1)
                return Qt.point(0.5, 0.5)
            if (backend.vertical)
                return Qt.point((x - field.x) / field.width, (y - field.y) / field.height)
            return Qt.point((y - field.y) / field.height, (x - field.x) / field.width)
        }

        function screenOf(metersX, metersY) {
            return toScreen(metersX / 68, metersY / 105)
        }

        function clamp(u, v, radius) {
            const spot = toScreen(u, v)
            const x = Math.max(radius, Math.min(width - radius, spot.x))
            const y = Math.max(radius, Math.min(height - radius, spot.y))
            return toPitch(x, y)
        }

        function nudgeSelected(du, dv) {
            const index = backend.selected
            if (index < 0)
                return
            const radius = (backend.ballAt(index) ? ballSize : magnetSize) / 2
            const next = clamp(backend.uAt(index) + du, backend.vAt(index) + dv, radius)
            backend.place(index, next.x, next.y)
        }

        function chalkStroke(ctx) {
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.strokeStyle = "rgba(236, 230, 206, 0.30)"
            ctx.lineWidth = 5
            ctx.stroke()
            ctx.strokeStyle = "rgba(246, 241, 224, 0.94)"
            ctx.lineWidth = 1.8
            ctx.stroke()
        }

        function chalkLine(ctx, x1, y1, x2, y2) {
            const a = screenOf(x1, y1)
            const b = screenOf(x2, y2)
            ctx.beginPath()
            ctx.moveTo(a.x, a.y)
            ctx.lineTo(b.x, b.y)
            chalkStroke(ctx)
        }

        function chalkPath(ctx, points) {
            if (points.length < 2)
                return
            ctx.beginPath()
            ctx.moveTo(points[0].x, points[0].y)
            for (let i = 1; i < points.length; i++)
                ctx.lineTo(points[i].x, points[i].y)
            chalkStroke(ctx)
        }

        function chalkCircle(ctx, mx, my, radius) {
            const center = screenOf(mx, my)
            const edge = screenOf(mx + radius, my)
            ctx.beginPath()
            ctx.arc(center.x, center.y, Math.hypot(edge.x - center.x, edge.y - center.y), 0, Math.PI * 2)
            chalkStroke(ctx)
        }

        function chalkSpot(ctx, mx, my) {
            const center = screenOf(mx, my)
            const edge = screenOf(mx + 0.55, my)
            ctx.beginPath()
            ctx.arc(center.x, center.y, Math.max(2.2, Math.hypot(edge.x - center.x, edge.y - center.y)), 0, Math.PI * 2)
            ctx.fillStyle = "rgba(246, 241, 224, 0.96)"
            ctx.fill()
        }

        function corner(ctx, cx, cy, startDeg) {
            const points = []
            for (let step = 0; step <= 90; step += 8) {
                const rad = (startDeg + step) * Math.PI / 180
                points.push(screenOf(cx + Math.cos(rad), cy + Math.sin(rad)))
            }
            chalkPath(ctx, points)
        }

        function penaltyArc(ctx, spotY, dir) {
            const points = []
            const radius = 9.15
            for (let deg = 0; deg <= 360; deg += 4) {
                const rad = deg * Math.PI / 180
                const x = 34 + radius * Math.cos(rad)
                const y = spotY + radius * Math.sin(rad)
                const outside = dir > 0 ? y >= 16.5 : y <= 105 - 16.5
                if (!outside) {
                    chalkPath(ctx, points)
                    points.length = 0
                    continue
                }
                points.push(screenOf(x, y))
            }
            chalkPath(ctx, points)
        }

        function drawEnd(ctx, goalLine, dir) {
            const boxLeft = (68 - 40.32) / 2
            const sixLeft = (68 - 18.32) / 2
            const goalLeft = (68 - 7.32) / 2
            chalkLine(ctx, boxLeft, goalLine, boxLeft, goalLine + dir * 16.5)
            chalkLine(ctx, boxLeft, goalLine + dir * 16.5, boxLeft + 40.32, goalLine + dir * 16.5)
            chalkLine(ctx, boxLeft + 40.32, goalLine + dir * 16.5, boxLeft + 40.32, goalLine)
            chalkLine(ctx, sixLeft, goalLine, sixLeft, goalLine + dir * 5.5)
            chalkLine(ctx, sixLeft, goalLine + dir * 5.5, sixLeft + 18.32, goalLine + dir * 5.5)
            chalkLine(ctx, sixLeft + 18.32, goalLine + dir * 5.5, sixLeft + 18.32, goalLine)
            chalkSpot(ctx, 34, goalLine + dir * 11)
            penaltyArc(ctx, goalLine + dir * 11, dir)
            chalkLine(ctx, goalLeft, goalLine, goalLeft, goalLine - dir * 2.4)
            chalkLine(ctx, goalLeft, goalLine - dir * 2.4, goalLeft + 7.32, goalLine - dir * 2.4)
            chalkLine(ctx, goalLeft + 7.32, goalLine - dir * 2.4, goalLeft + 7.32, goalLine)
        }

        function zoneRect(u0, v0, u1, v1) {
            const a = toScreen(u0, v0)
            const b = toScreen(u1, v1)
            return Qt.rect(Math.min(a.x, b.x), Math.min(a.y, b.y), Math.abs(a.x - b.x), Math.abs(a.y - b.y))
        }

        function paint(ctx) {
            const dpr = Screen.devicePixelRatio
            ctx.setTransform(dpr, 0, 0, dpr, 0, 0)

            const glow = ctx.createRadialGradient(width / 2, height / 2, 30, width / 2, height / 2, Math.max(width, height) * 0.72)
            glow.addColorStop(0, "#244838")
            glow.addColorStop(1, "#14281f")
            ctx.fillStyle = glow
            ctx.fillRect(0, 0, width, height)

            ctx.strokeStyle = "rgba(236, 230, 206, 0.20)"
            ctx.lineWidth = 1.5
            ctx.strokeRect(14, 14, width - 28, height - 28)

            let cols = 1
            let rows = 1
            if (backend.zones === 1)
                rows = 2
            else if (backend.zones === 2)
                rows = 3
            else if (backend.zones === 3)
                cols = 3
            else if (backend.zones === 4) {
                cols = 4
                rows = 6
            }
            if (backend.zones !== 0) {
                for (let row = 0; row < rows; row++) {
                    for (let col = 0; col < cols; col++) {
                        const cell = zoneRect(col / cols, row / rows, (col + 1) / cols, (row + 1) / rows)
                        ctx.fillStyle = (row + col) % 2 === 0 ? "rgba(236, 230, 206, 0.05)" : "rgba(236, 230, 206, 0.20)"
                        ctx.fillRect(cell.x, cell.y, cell.width, cell.height)
                        ctx.strokeStyle = "rgba(246, 241, 224, 0.8)"
                        ctx.lineWidth = 1.6
                        ctx.setLineDash([8, 6])
                        ctx.strokeRect(cell.x + 0.5, cell.y + 0.5, cell.width - 1, cell.height - 1)
                        ctx.setLineDash([])
                    }
                }
            }

            chalkLine(ctx, 0, 0, 68, 0)
            chalkLine(ctx, 68, 0, 68, 105)
            chalkLine(ctx, 68, 105, 0, 105)
            chalkLine(ctx, 0, 105, 0, 0)
            chalkLine(ctx, 0, 52.5, 68, 52.5)
            chalkCircle(ctx, 34, 52.5, 9.15)
            chalkSpot(ctx, 34, 52.5)
            drawEnd(ctx, 0, 1)
            drawEnd(ctx, 105, -1)
            corner(ctx, 0, 0, 0)
            corner(ctx, 68, 0, 90)
            corner(ctx, 68, 105, 180)
            corner(ctx, 0, 105, 270)
        }

        Canvas {
            id: chalk
            anchors.fill: parent
            canvasSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            onPaint: board.paint(getContext("2d"))
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        Connections {
            target: backend
            function onVerticalChanged() { chalk.requestPaint() }
            function onZonesChanged() { chalk.requestPaint() }
        }

        Repeater {
            model: backend.pieces
            delegate: Item {
                id: magnet
                required property int index
                required property int team
                required property int number
                required property real u
                required property real v
                required property bool ball

                objectName: ball ? "ball" : "magnet"
                width: ball ? board.ballSize : board.magnetSize
                height: width
                x: board.toScreen(u, v).x - width / 2
                y: board.toScreen(u, v).y - height / 2
                z: grip.pressed ? 30 : (backend.selected === index ? 4 : (ball ? 2 : 1))
                scale: grip.pressed ? 1.07 : 1
                transformOrigin: Item.Center
                antialiasing: true

                property real grabU: 0
                property real grabV: 0
                property real originU: 0
                property real originV: 0

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: grip.pressed ? 5 : 1
                    anchors.topMargin: grip.pressed ? 8 : 3
                    radius: width / 2
                    color: "#06110c"
                    opacity: grip.pressed ? 0.5 : 0.34
                    z: -1
                }

                Rectangle {
                    visible: backend.selected === magnet.index
                    anchors.centerIn: parent
                    width: parent.width + 10
                    height: parent.height + 10
                    radius: width / 2
                    color: "transparent"
                    border.color: board.chalk
                    border.width: 1.6
                }

                Rectangle {
                    visible: !magnet.ball
                    anchors.fill: parent
                    radius: width / 2
                    border.width: 1
                    border.color: magnet.team === 0 ? "#a67c12" : "#163a86"
                    gradient: Gradient {
                        GradientStop { position: 0; color: magnet.team === 0 ? "#ffe08a" : "#7aa2f5" }
                        GradientStop { position: 1; color: magnet.team === 0 ? "#d9a322" : "#1d4eae" }
                    }

                    Rectangle {
                        width: parent.width * 0.4
                        height: parent.height * 0.2
                        x: parent.width * 0.22
                        y: parent.height * 0.14
                        radius: height / 2
                        color: "#ffffff"
                        opacity: 0.38
                    }

                    Text {
                        anchors.centerIn: parent
                        text: magnet.number
                        color: magnet.team === 0 ? "#2a2416" : "#f4f7ff"
                        font.bold: true
                        font.pixelSize: Math.max(11, Math.round(magnet.width * (magnet.number >= 10 ? 0.36 : 0.46)))
                    }
                }

                Canvas {
                    visible: magnet.ball
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        const dpr = Screen.devicePixelRatio
                        ctx.setTransform(dpr, 0, 0, dpr, 0, 0)
                        const c = width / 2
                        const r = c - 1
                        ctx.fillStyle = "#f7f4ec"
                        ctx.beginPath()
                        ctx.arc(c, c, r, 0, Math.PI * 2)
                        ctx.fill()
                        ctx.strokeStyle = "#1c1c1c"
                        ctx.lineWidth = Math.max(1.2, width * 0.07)
                        ctx.stroke()
                        ctx.lineWidth = Math.max(1, width * 0.055)
                        ctx.beginPath()
                        ctx.arc(c, c, r * 0.4, 0, Math.PI * 2)
                        ctx.stroke()
                        for (let i = 0; i < 3; i++) {
                            const angle = -Math.PI / 2 + i * (Math.PI * 2 / 3)
                            ctx.beginPath()
                            ctx.moveTo(c + Math.cos(angle) * r * 0.4, c + Math.sin(angle) * r * 0.4)
                            ctx.lineTo(c + Math.cos(angle) * r * 0.92, c + Math.sin(angle) * r * 0.92)
                            ctx.stroke()
                        }
                    }
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    canvasSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                }

                MouseArea {
                    id: grip
                    anchors.fill: parent
                    anchors.margins: -8
                    preventStealing: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: {
                        const local = mapToItem(board, mouseX, mouseY)
                        const point = board.toPitch(local.x, local.y)
                        magnet.grabU = point.x
                        magnet.grabV = point.y
                        magnet.originU = magnet.u
                        magnet.originV = magnet.v
                        backend.beginDrag(magnet.index)
                    }
                    onPositionChanged: {
                        if (!pressed)
                            return
                        const local = mapToItem(board, mouseX, mouseY)
                        const point = board.toPitch(local.x, local.y)
                        const next = board.clamp(magnet.originU + point.x - magnet.grabU,
                                                  magnet.originV + point.y - magnet.grabV,
                                                  magnet.width / 2)
                        backend.dragTo(magnet.index, next.x, next.y)
                    }
                    onReleased: backend.endDrag(magnet.index)
                    onCanceled: backend.endDrag(magnet.index)
                }
            }
        }

        // Only the margin is covered, and it sits under the magnets, so a
        // piece dragged into the corner can still be picked up. Anchors follow
        // the language direction; the pieces are placed by x and stay put.
        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 40
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Row {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 18
                spacing: 16

                Row {
                    spacing: 6
                    Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: board.yellowMagnet
                    }
                    Label {
                        text: qsTr("Yellow")
                        color: board.chalk
                        font.pixelSize: 14
                    }
                }
                Row {
                    spacing: 6
                    Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: board.blueMagnet
                    }
                    Label {
                        text: qsTr("Blue")
                        color: board.chalk
                        font.pixelSize: 14
                    }
                }
            }
        }

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 36
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                objectName: "status"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                elide: Text.ElideRight
                color: board.chalk
                opacity: 0.8
                font.pixelSize: 14
                text: {
                    const language = translator.language
                    const facing = backend.vertical ? qsTr("Vertical pitch") : qsTr("Horizontal pitch")
                    return facing + "  ·  " + board.zoneName() + (language ? "" : "")
                }
            }
        }

        function zoneName() {
            const language = translator.language
            let name = qsTr("Zones off")
            if (backend.zones === 1)
                name = qsTr("Halves")
            else if (backend.zones === 2)
                name = qsTr("Thirds")
            else if (backend.zones === 3)
                name = qsTr("Channels")
            else if (backend.zones === 4)
                name = qsTr("Squares")
            return name + (language ? "" : "")
        }
    }

    Popup {
        id: help
        objectName: "help"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }

        ColumnLayout {
            spacing: 8
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Repeater {
                model: {
                    const language = translator.language
                    return [
                        { keys: qsTr("Drag"), action: qsTr("Move a magnet") },
                        { keys: "Space", action: qsTr("Cycle the zones") },
                        { keys: "V", action: qsTr("Turn the pitch") },
                        { keys: "R", action: qsTr("Reset to 4-3-3") },
                        { keys: "Ctrl+Z", action: qsTr("Undo") },
                        { keys: "Ctrl+Shift+Z", action: qsTr("Redo") },
                        { keys: qsTr("Arrows"), action: qsTr("Nudge the selected magnet") },
                        { keys: "Shift+" + qsTr("Arrows"), action: qsTr("Nudge it further") },
                        { keys: "Tab", action: qsTr("Select the next magnet") },
                        { keys: "Shift+Tab", action: qsTr("Select the previous magnet") },
                        { keys: "?", action: qsTr("Show or hide the shortcuts") },
                        { keys: "Q", action: qsTr("Quit") }
                    ].concat(language ? [] : [])
                }
                delegate: RowLayout {
                    required property var modelData
                    spacing: 24

                    Label {
                        Layout.preferredWidth: 140
                        text: modelData.keys
                        color: theme.accent
                        font.bold: true
                    }
                    Label {
                        Layout.preferredWidth: 280
                        text: modelData.action
                        wrapMode: Text.Wrap
                    }
                }
            }
        }
    }

    Dialog {
        id: confirm
        objectName: "confirm"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        title: qsTr("Close the board?")
        standardButtons: Dialog.NoButton
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }

        Item {
            implicitWidth: 320
            implicitHeight: message.implicitHeight
            Label {
                id: message
                width: parent.width
                text: qsTr("The lineup has been moved.")
                wrapMode: Text.Wrap
            }
        }

        footer: DialogButtonBox {
            standardButtons: Dialog.Discard | Dialog.Cancel
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true
            onDiscarded: Qt.quit()
        }
    }
}
