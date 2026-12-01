// SPDX-License-Identifier: GPL-3.0-or-later
// Txcmatheo Vision para Mac: portada al estilo de la de Windows (logo grande, versión, tarjetas de fuente,
// "Continuar lo último" y la configuración rápida), en lugar de la de tres columnas de PushFPS para Mac.
// Basada en portable/app/qml/HomePage.qml de PushFPS (DosukaSOL), que a su vez parte de Veyra (Likely7).
// mac/apply-txcmatheo.py la copia sobre la de PushFPS y cambia __TXC_VERSION__ por la versión.
//
// Sin hueco para la imagen (videoViewport null, threePane false): al conectar, Main.qml abre la imagen
// sola (página "min"), como hace la portada de Windows. La app de Mac solo tiene capturadora, vídeo e
// imagen de prueba; "PS5 streaming" abre Asobi (app aparte) o su web: su imagen no pasa por Vision.
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Rectangle {
    id: root
    objectName: "page-home"
    color: Theme.bgMid
    property bool sideCollapsed: false
    signal requestFullscreen()
    signal requestScreenshot()
    signal requestCheckSetup()

    readonly property bool threePane: false
    readonly property Item videoViewport: null
    // El idioma de la app (Ajustes → Idioma, "auto" = el del Mac), no Qt.uiLanguage: con "auto" o --lang
    // el traductor activo manda; si traduce "打开视频" como "Abrir vídeo", la interfaz está en español.
    readonly property bool es: app.language === "es"
                               || (app.language === "auto" && Qt.locale().name.indexOf("es") === 0)
                               || qsTr("打开视频") === "Abrir vídeo"
    readonly property bool wide: width >= 980

    // Secciones plegadas de la configuración rápida (misma preferencia que la portada de PushFPS).
    readonly property var folded: String((veyra.preferences || {}).pushQuickFolded || "").split(",").filter(s => s.length > 0)
    function isOpen(id) { return folded.indexOf(id) < 0 }
    function setOpen(id, open) {
        const next = folded.filter(s => s !== id)
        if (!open) next.push(id)
        veyra.setPreference("pushQuickFolded", next.join(","))
    }

    readonly property string deviceName: app.videoDevices.length > 0 && app.videoDeviceIndex >= 0 && app.videoDeviceIndex < app.videoDevices.length
                                         ? app.videoDevices[app.videoDeviceIndex] : ""
    readonly property string formatName: app.formats.length > 0 && app.formatIndex >= 0 && app.formatIndex < app.formats.length
                                         ? app.formats[app.formatIndex] : ""

    function openAsobi() {
        // Instalada: se abre la app; si no, su web (asobiapp.com).
        if (!Qt.openUrlExternally("file:///Applications/Asobi.app"))
            Qt.openUrlExternally("https://asobiapp.com/")
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: page.height + 64
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: VScrollBar {}

        ColumnLayout {
            id: page
            width: Math.min(1044, flick.width - 48)
            x: (flick.width - width) / 2
            y: 28
            spacing: 18

            // ---- logo grande (el mismo de la portada de Windows) ----
            Item {
                id: mark
                objectName: "home-wordmark"
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: wordmark.width
                implicitHeight: wordmark.height
                property real breath: 0
                SequentialAnimation on breath {
                    running: !Theme.reduced && root.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: Theme.d(2250); easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: Theme.d(2250); easing.type: Easing.InOutSine }
                }
                Image {
                    readonly property real pad: wordmark.width * 186 / 1164
                    x: -pad; y: -pad
                    width: wordmark.width + 2 * pad
                    height: wordmark.height + 2 * pad
                    source: "wordmark-dusk-glow.png"
                    opacity: 0.16 + 0.14 * mark.breath
                }
                Image {
                    id: wordmark
                    height: Math.round(Math.max(130, Math.min(200, root.height * 0.22)))
                    width: Math.round(height * 1164 / 969)
                    source: "wordmark-dusk.png"
                    sourceSize: Qt.size(width, height)
                    smooth: true; mipmap: true
                }
            }
            Text {
                objectName: "txc-version"
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: -8
                text: "v__TXC_VERSION__ · Mac"
                color: Theme.t3
                font.family: Theme.fontUi
                font.pixelSize: Theme.fsSmall
            }

            // ---- tarjetas de fuente ----
            Flow {
                id: srcGrid
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(4 * 164 + 3 * 12, page.width)
                spacing: 12
                Repeater {
                    model: [
                        { glyph: "folder", title: qsTr("打开视频"), sub: qsTr("MP4 · MKV · 图片"), act: "file" },
                        { glyph: "video", title: qsTr("采集卡"), sub: "", act: "capture" },
                        { glyph: "gamepad", title: qsTr("PS5 串流"), sub: "", act: "ps5" },
                        { glyph: "image", title: root.es ? "Imagen de prueba" : "Test picture", sub: root.es ? "Sin capturadora" : "No capture card", act: "test" }
                    ]
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        objectName: "home-src-" + modelData.act
                        width: 164
                        height: 124
                        radius: Theme.rCard
                        color: hover.hovered ? Theme.card2 : Theme.card
                        border.width: 1
                        border.color: hover.hovered ? Theme.stroke2 : Theme.stroke
                        scale: tap.pressed ? 0.97 : 1.0
                        Behavior on scale { NumberAnimation { duration: Theme.d(300) } }
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 0
                            Rectangle {
                                implicitWidth: 34; implicitHeight: 34
                                radius: 10
                                color: Qt.rgba(1, 1, 1, 0.06)
                                VIcon { anchors.centerIn: parent; name: card.modelData.glyph }
                            }
                            Item { Layout.fillHeight: true }
                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.title
                                color: Theme.t1
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fsBody
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.topMargin: 3
                                text: card.modelData.act === "capture" ? (root.deviceName.length > 0 ? root.deviceName : qsTr("HDMI 采集设备"))
                                    : card.modelData.act === "ps5" ? (root.es ? "Abre Asobi (app aparte)" : "Opens Asobi (separate app)")
                                    : card.modelData.sub
                                color: Theme.t3
                                font.family: Theme.fontUi
                                font.pixelSize: Theme.fsSmall
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: tap
                            onTapped: {
                                switch (card.modelData.act) {
                                case "file": sources.openFile(); break
                                case "capture": app.startCamera(); break
                                case "ps5": root.openAsobi(); break
                                case "test": app.startTestPattern(false); break
                                }
                            }
                        }
                    }
                }
            }

            // ---- continuar lo último ----
            Rectangle {
                objectName: "home-continue"
                Layout.fillWidth: true
                implicitHeight: 64
                radius: Theme.rCard
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                border.width: 1
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 12
                    spacing: 12
                    Rectangle {
                        implicitWidth: 36; implicitHeight: 36
                        radius: 10
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                        VIcon { anchors.centerIn: parent; name: "video"; color: Theme.accent }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: root.es ? "Continuar lo último" : "Continue last"
                            color: Theme.t1
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.deviceName.length > 0 ? root.deviceName + (root.formatName.length > 0 ? " · " + root.formatName : "")
                                                              : (root.es ? "Conecta tu capturadora" : "Plug in your capture card")
                            color: Theme.t3
                            font.family: Theme.fontUi
                            font.pixelSize: Theme.fsSmall
                            elide: Text.ElideRight
                        }
                    }
                    VButton {
                        objectName: "home-continue-start"
                        primary: true
                        iconName: "play"
                        enabled: root.deviceName.length > 0 && !app.running
                        text: root.es ? "Iniciar" : "Start"
                        onClicked: app.startCamera()
                    }
                }
            }

            // ---- fuente, imagen y sonido | configuración rápida ----
            GridLayout {
                Layout.fillWidth: true
                columns: root.wide ? 2 : 1
                columnSpacing: 14
                rowSpacing: 14

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: root.wide ? 1 : -1
                    Layout.alignment: Qt.AlignTop
                    spacing: 14
                    // SourcesPanel ya trae sus tarjetas (capturadora con dispositivo y formato, vídeo, prueba).
                    SourcesPanel { id: sources; Layout.fillWidth: true }
                    VCard {
                        Layout.fillWidth: true
                        PanelTitle { text: qsTr("画面") }
                        PictureSettings {}
                    }
                    VCard {
                        Layout.fillWidth: true
                        PanelTitle { text: qsTr("声音") }
                        SoundSettings {}
                    }
                }

                VCard {
                    Layout.fillWidth: true
                    Layout.preferredWidth: root.wide ? 1 : -1
                    Layout.alignment: Qt.AlignTop
                    PanelTitle { text: qsTr("快速设置") }
                    ColumnLayout {
                        id: quick
                        objectName: "home-quick"
                        Layout.fillWidth: true
                        spacing: 0
                        PushSection {
                            sectionId: "setup"
                            title: qsTr("主机与游戏")
                            first: true
                            summary: setupProfiles.consoleLabel
                            open: root.isOpen("setup")
                            onToggled: open => root.setOpen("setup", open)
                            ConsoleProfiles { id: setupProfiles }
                        }
                        PushSection {
                            sectionId: "fg"
                            title: qsTr("补帧")
                            summary: app.targetMode === 0 ? qsTr("关") : app.targetMode === 1 ? "60 FPS" : app.targetMode === 2 ? "120 FPS" : app.targetMode === 4 ? "90 FPS" : qsTr("匹配显示器")
                            open: root.isOpen("fg")
                            onToggled: open => root.setOpen("fg", open)
                            QuickSettings { part: "fg" }
                        }
                        PushSection {
                            sectionId: "picture"
                            title: qsTr("画面")
                            open: root.isOpen("picture")
                            onToggled: open => root.setOpen("picture", open)
                            UpscaleRow {}
                            CropRow {}
                        }
                        PushSection {
                            sectionId: "hud"
                            title: qsTr("HUD")
                            open: root.isOpen("hud")
                            onToggled: open => root.setOpen("hud", open)
                            QuickSettings { part: "hud" }
                        }
                        PushSection {
                            sectionId: "latency"
                            title: qsTr("延迟与声音")
                            open: root.isOpen("latency")
                            onToggled: open => root.setOpen("latency", open)
                            QuickSettings { part: "latency" }
                        }
                        PushSection {
                            sectionId: "start"
                            title: qsTr("连接与启动")
                            open: root.isOpen("start")
                            onToggled: open => root.setOpen("start", open)
                            VRow {
                                label: qsTr("打开时自动连接")
                                hint: qsTr("打开 PushFPS 时直接连接上次使用的采集卡")
                                VSwitch { objectName: "quick-autoconnect"; checked: app.autoConnect; onToggled: on => app.autoConnect = on }
                            }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.es ? "Libre y de código abierto · basado en PushFPS (DosukaSOL) y Veyra (Likely7)"
                              : "Free and open source · built on PushFPS (DosukaSOL) and Veyra (Likely7)"
                color: Theme.t3
                font.family: Theme.fontUi
                font.pixelSize: Theme.fsSmall
                wrapMode: Text.WordWrap
            }
        }
    }
}
