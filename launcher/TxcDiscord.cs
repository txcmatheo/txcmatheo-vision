// Txcmatheo Vision — estado en Discord propio (GPL-3.0).
//
// El estado de Discord del motor (PushFPS 4.5.8+) solo sale mientras hay imagen de consola. Este programa
// invisible lo arranca la app (Main.qml) y, mientras la app esté abierta y el usuario lo tenga encendido
// (configuración rápida → "Estado en Discord", guardado en pushProfiles.txc.discord), muestra con la app
// "Txcmatheo Vision" del portal de desarrolladores de Discord:
//   en el menú:   Txcmatheo Vision · "En el menú" · consola                 (desde que se abrió la app)
//   jugando:      Txcmatheo Vision · perfil de juego · "PS5 · 30 → 120 FPS"
// con el logo (recurso de arte "pushfps") y un botón a la página del proyecto. Los datos salen de las
// preferencias (consola, perfil activo) y del log de la app (si hay imagen y sus fps); no se lee ni se
// manda nada más. Habla con la app de Discord del PC por su tubería local (discord-ipc-N): sin internet
// propio ni cuentas. Se cierra solo poco después de cerrar la app. Una sola copia a la vez.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.IO.Pipes;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;

[assembly: System.Reflection.AssemblyTitle("Txcmatheo Vision - estado en Discord")]
[assembly: System.Reflection.AssemblyProduct("Txcmatheo Vision")]

static class TxcDiscord
{
    const string AppId = "1577425694869164177";
    const string ButtonLabel = "Descargar Txcmatheo Vision";
    const string ButtonUrl = "https://github.com/txcmatheo/txcmatheo-vision";
    static string AppDir = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\', '/');
    static string Prefs = Path.Combine(AppDir, "runtime_local", "user-data-2.0.0", "qml-preferences.v1.json");
    static string AppLog = Path.Combine(AppDir, "logs", "pushfps-qml.log");
    static string Log = Path.Combine(AppDir, "logs", "txcmatheo-discord.log");
    static JavaScriptSerializer Json = new JavaScriptSerializer();
    static NamedPipeClientStream pipe;
    static string sent = "";
    static int nonce;

    static void Note(string s) { try { File.AppendAllText(Log, DateTime.Now.ToString("s") + " " + s + "\r\n"); } catch { } }

    static int Main()
    {
        bool created;
        using (var mutex = new Mutex(true, "Local\\TxcmatheoVisionDiscord", out created))
        {
            if (!created) return 0;
            Note("inicio");
            int sinApp = 0;
            while (true)
            {
                DateTime started;
                if (AppRunning(out started)) sinApp = 0; else if (++sinApp >= 3) break;   // ~9 s sin la app
                try { Tick(started); }
                catch (Exception e) { Note("error: " + e.Message); Disconnect(); }
                Thread.Sleep(3000);
            }
            Clear();
            Disconnect();
            Note("fin");
        }
        return 0;
    }

    static bool AppRunning(out DateTime started)
    {
        started = DateTime.Now;
        string exe = Path.GetFullPath(Path.Combine(AppDir, "Txcmatheo Vision.exe"));
        foreach (var p in Process.GetProcessesByName("Txcmatheo Vision"))
        {
            try
            {
                if (string.Equals(Path.GetFullPath(p.MainModule.FileName), exe, StringComparison.OrdinalIgnoreCase))
                { started = p.StartTime; return true; }
            }
            catch { }
        }
        return false;
    }

    // ---- lo que se muestra ----
    static Dictionary<string, object> ReadPrefs()
    {
        try
        {
            using (var fs = new FileStream(Prefs, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var r = new StreamReader(fs, Encoding.UTF8))
                return Json.Deserialize<Dictionary<string, object>>(r.ReadToEnd());
        }
        catch { return null; }
    }
    static object Get(Dictionary<string, object> d, string k) { object v; return d != null && d.TryGetValue(k, out v) ? v : null; }

    static string ConsoleName(string id)
    {
        switch (id)
        {
            case "ps5": return "PS5";
            case "xbox": return "Xbox";
            case "switch": return "Switch";
            case "switch2": return "Switch 2";
            case "pc": return "PC";
            default: return "";
        }
    }

    // Los fps redondeados a lo que se suele decir (59,9 → 60; 116 → 120).
    static readonly int[] Rates = { 24, 30, 40, 45, 50, 60, 72, 75, 90, 100, 120, 144, 165, 180, 240, 360 };
    static int Nearest(double v)
    {
        int best = 0; double gap = double.MaxValue;
        foreach (int r in Rates) { double g = Math.Abs(v - r); if (g < gap) { gap = g; best = r; } }
        return gap <= Math.Max(3, best * 0.06) ? best : (int)Math.Round(v);
    }

    // Lo último del log de la app: si hay imagen (source-state running=true) y los fps del juego y de salida.
    static bool Playing(out int gameFps, out int outFps)
    {
        gameFps = 0; outFps = 0;
        string tail;
        try
        {
            using (var fs = new FileStream(AppLog, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            {
                long from = Math.Max(0, fs.Length - 400000);
                fs.Seek(from, SeekOrigin.Begin);
                tail = new StreamReader(fs, Encoding.UTF8).ReadToEnd();
            }
        }
        catch { return false; }
        int s = tail.LastIndexOf("[qml-window] source-state");
        if (s < 0 || tail.IndexOf("running=true", s) < 0 || tail.IndexOf("running=true", s) > tail.IndexOf('\n', s)) return false;
        var fr = Regex.Matches(tail, @"(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)[^\n]*\[frame-rate\][^\n]*presentSubmitFps=([0-9.]+)");
        var cd = Regex.Matches(tail, @"\[content-dedup\][^\n]*contentFps=([0-9.]+)");
        if (fr.Count == 0) return true;
        var last = fr[fr.Count - 1];
        DateTime at;
        if (DateTime.TryParse(last.Groups[1].Value + "Z", null, System.Globalization.DateTimeStyles.AdjustToUniversal, out at)
            && (DateTime.UtcNow - at).TotalSeconds > 10) return true;   // sin cifras recientes: solo "jugando"
        double o, c;
        if (double.TryParse(last.Groups[2].Value, System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out o)) outFps = Nearest(o);
        if (cd.Count > 0 && double.TryParse(cd[cd.Count - 1].Groups[1].Value, System.Globalization.NumberStyles.Float, System.Globalization.CultureInfo.InvariantCulture, out c)) gameFps = Nearest(c);
        return true;
    }

    static string Version()
    {
        try
        {
            var m = Regex.Match(File.ReadAllText(Path.Combine(AppDir, "qml", "Veyra", "TxcVersion.js")), "version = \"([0-9.]+)\"");
            return m.Success ? m.Groups[1].Value : "";
        }
        catch { return ""; }
    }

    static void Tick(DateTime started)
    {
        var prefs = ReadPrefs();
        Dictionary<string, object> profiles = null;
        try { profiles = Json.Deserialize<Dictionary<string, object>>(Convert.ToString(Get(prefs, "pushProfiles") ?? "{}")); } catch { }
        var txc = Get(profiles, "txc") as Dictionary<string, object>;
        bool on = txc != null && Get(txc, "discord") is bool && (bool)Get(txc, "discord");
        if (!on) { Clear(); Disconnect(); return; }

        string console = ConsoleName(Convert.ToString(Get(prefs, "pushConsole") ?? "ps5"));
        string game = Convert.ToString(Get(profiles, "game") ?? "").Trim();
        if (game.Length > 64) game = game.Substring(0, 64);
        int gameFps, outFps;
        string details, state;
        if (Playing(out gameFps, out outFps))
        {
            string fps = gameFps > 0 && outFps > gameFps + 2 ? gameFps + " \u2192 " + outFps + " FPS" : (outFps > 0 ? outFps + " FPS" : "");
            details = game.Length > 0 ? game : (console.Length > 0 ? "Jugando en " + console : "Jugando");
            var parts = new List<string>();
            if (game.Length > 0 && console.Length > 0) parts.Add(console);
            if (fps.Length > 0) parts.Add(fps);
            state = string.Join(" \u00B7 ", parts.ToArray());
        }
        else
        {
            details = "En el menú";
            state = console.Length > 0 ? "Listo para jugar en " + console : "";
        }
        string ver = Version();
        var act = new Dictionary<string, object>();
        act["details"] = details;
        if (state.Length >= 2) act["state"] = state;
        act["timestamps"] = new Dictionary<string, object> { { "start", (long)(started.ToUniversalTime() - new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc)).TotalSeconds } };
        act["assets"] = new Dictionary<string, object> { { "large_image", "pushfps" }, { "large_text", "Txcmatheo Vision" + (ver.Length > 0 ? " v" + ver : "") } };
        act["buttons"] = new object[] { new Dictionary<string, object> { { "label", ButtonLabel }, { "url", ButtonUrl } } };
        act["instance"] = false;
        string json = Json.Serialize(act);
        if (json == sent) return;
        if (Send(act)) sent = json;
    }

    // ---- Discord (tubería local discord-ipc-N: 4 bytes op, 4 bytes largo, JSON) ----
    static bool Connect()
    {
        if (pipe != null && pipe.IsConnected) return true;
        Disconnect();
        for (int i = 0; i < 10; ++i)
        {
            var p = new NamedPipeClientStream(".", "discord-ipc-" + i, PipeDirection.InOut);
            try { p.Connect(300); }
            catch { p.Dispose(); continue; }
            pipe = p;
            Write(0, "{\"v\":1,\"client_id\":\"" + AppId + "\"}");
            string ready = Read();
            if (ready == null || ready.IndexOf("\"READY\"") < 0) { Note("Discord no aceptó la app: " + ready); Disconnect(); return false; }
            Note("conectado a Discord");
            sent = "";
            return true;
        }
        return false;
    }
    static void Disconnect()
    {
        if (pipe != null) { try { pipe.Dispose(); } catch { } pipe = null; }
    }
    static void Write(int op, string json)
    {
        byte[] body = Encoding.UTF8.GetBytes(json);
        byte[] head = new byte[8];
        BitConverter.GetBytes(op).CopyTo(head, 0);
        BitConverter.GetBytes(body.Length).CopyTo(head, 4);
        pipe.Write(head, 0, 8); pipe.Write(body, 0, body.Length); pipe.Flush();
    }
    static string Read()
    {
        byte[] head = ReadExactly(8);
        if (head == null) return null;
        int len = BitConverter.ToInt32(head, 4);
        if (len < 0 || len > 1 << 20) return null;
        byte[] body = ReadExactly(len);
        return body == null ? null : Encoding.UTF8.GetString(body);
    }
    static byte[] ReadExactly(int n)
    {
        byte[] buf = new byte[n]; int got = 0;
        while (got < n) { int r = pipe.Read(buf, got, n - got); if (r <= 0) return null; got += r; }
        return buf;
    }
    static bool Send(Dictionary<string, object> activity)
    {
        if (!Connect()) return false;
        var msg = new Dictionary<string, object> {
            { "cmd", "SET_ACTIVITY" },
            { "args", new Dictionary<string, object> { { "pid", Process.GetCurrentProcess().Id }, { "activity", activity } } },
            { "nonce", (++nonce).ToString() } };
        Write(1, Json.Serialize(msg));
        string answer = Read();
        if (answer == null) { Disconnect(); return false; }
        if (answer.IndexOf("\"ERROR\"") >= 0) { Note("Discord rechazó el estado: " + answer); return false; }
        return true;
    }
    static void Clear()
    {
        if (pipe == null || !pipe.IsConnected || sent.Length == 0) return;
        try
        {
            Write(1, "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + Process.GetCurrentProcess().Id + ",\"activity\":null},\"nonce\":\"" + (++nonce) + "\"}");
            Read();
        }
        catch { }
        sent = "";
    }
}
