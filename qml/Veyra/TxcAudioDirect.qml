// Txcmatheo Vision: audio de la capturadora por el camino directo (DirectShow) en vez de por Windows (WASAPI).
//
// La lista de entradas de audio (veyra.captureAudioInputs) trae cada dispositivo dos veces:
// "[DirectShow] Interfaz de sonido digital (USB3 Digital Audio)" (id >= 0) y
// "[WASAPI] Interfaz de sonido digital (USB3 Digital Audio)" (id <= -3). Con una capturadora USB3 el camino de
// Windows metía un zumbido de 30 Hz; el directo no (probado el 02/12/2026 con Veyra 2.2.3 y luego en Vision).
// Este componente, una sola vez por PC, pasa la entrada elegida de [WASAPI] a su gemela [DirectShow] y lo anota en
// pushProfiles.txc.audioDirect. Si después alguien vuelve a elegir WASAPI a mano, se respeta.
import QtQuick

QtObject {
    id: direct
    property var quick: null
    signal switched(string text)

    readonly property bool es: Qt.uiLanguage.indexOf("es") === 0
    readonly property var txc: quick && quick.profiles && typeof quick.profiles.txc === "object" && quick.profiles.txc ? quick.profiles.txc : ({})
    readonly property bool done: txc.audioDirect === true

    // La gemela [DirectShow] de una entrada [WASAPI] (su id), o null si no es WASAPI o no hay gemela.
    function twin(list, id) {
        if (!list || id === undefined || id === null) return null
        const cur = list.find(x => String(x.id) === String(id))
        if (!cur || String(cur.label).indexOf("[WASAPI] ") !== 0) return null
        const name = String(cur.label).substring("[WASAPI] ".length)
        const ds = list.find(x => String(x.label) === "[DirectShow] " + name)
        return ds ? Number(ds.id) : null
    }
    function isDirectShow(list, id) {
        const cur = list ? list.find(x => String(x.id) === String(id)) : undefined
        return !!cur && String(cur.label).indexOf("[DirectShow] ") === 0
    }
    function markDone() {
        if (!quick || done) return
        const p = quick.copyProfiles()
        p.txc = Object.assign({}, typeof p.txc === "object" && p.txc ? p.txc : {}, { audioDirect: true })
        quick.writeProfiles(p)
    }
    function check() {
        if (!quick || done) return
        const list = veyra.captureAudioInputs
        if (!list || list.length === 0) return
        const choice = veyra.captureAudioChoice
        const t = twin(list, choice)
        if (t !== null) {
            veyra.captureAudioChoice = t
            markDone()
            reconnect.restart()   // el motor solo cambia el audio al conectar: reconectar una vez
            direct.switched(es ? "Audio de la capturadora: ahora directo (sin zumbido)"
                               : "Capture card audio: now direct (no hum)")
        } else if (isDirectShow(list, choice)) {
            markDone()   // ya va por el camino directo: no tocar nunca más
        }
    }

    // Mira cada 2 s mientras no esté hecho (la lista de entradas llega cuando el motor enumera la capturadora).
    property Timer poll: Timer {
        interval: 2000; repeat: true; running: !direct.done
        onTriggered: direct.check()
    }
    // Si la capturadora ya estaba conectada, volver a conectarla con la entrada nueva (un corte de un segundo).
    property Timer reconnect: Timer {
        interval: 1500
        onTriggered: if (veyra.captureSignalLevel !== "idle") veyra.startCaptureSession()
    }
}
