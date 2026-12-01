# Txcmatheo Vision: el estado de Discord con nuestra app en vez de la de PushFPS.
#
#   python tools/patch-discord-txcmatheo.py "<carpeta>/Txcmatheo Vision.exe" <Application ID>
#
# El programa de PushFPS (desde 4.5.8) muestra en Discord "Jugando a PushFPS" con su logo y un botón
# "Get PushFPS" a su web. Esos datos van como texto en el exe (include/veyra/Brand.h y
# ui/PushDiscordPresence.h de PushFPS), así que se cambian sin recompilar, cada uno por uno igual de largo
# o más corto acabado en cero:
#   - kDiscordApplicationId -> la app "Txcmatheo Vision" del portal de desarrolladores de Discord del
#     usuario (el Application ID es público: Discord se lo enseña a quien mire el estado);
#   - kButtonLabel "Get PushFPS" (11 bytes, string_view: mismo largo exacto) -> "Descárgalo";
#   - kWebsiteUrl (adonde lleva el botón) -> https://github.com/txcmatheo.
# El logo es el recurso "pushfps" de la app: en nuestra app de Discord se sube el logo Txcmatheo con ese
# mismo nombre. El texto al pasar el ratón por el logo (kProductName, "PushFPS") no se toca: el programa
# usa ese nombre también para sus carpetas de datos.
import re, sys

exe, app_id = sys.argv[1], sys.argv[2].strip()
assert re.fullmatch(r"\d{17,20}", app_id), "el Application ID son 17-20 cifras"
b = bytearray(open(exe, "rb").read())

def swap(old, new, label):
    i = b.find(old)
    assert i >= 0 and b.find(old, i + 1) < 0, f"{label}: no está una sola vez (¿otra versión de PushFPS?)"
    assert len(new) <= len(old), f"{label}: el texto nuevo es más largo"
    b[i:i + len(old)] = new + b"\x00" * (len(old) - len(new))
    print("cambiado:", label)

old_id = b"1575866445412433962\x00"
if b.find(old_id) < 0 and b.find(app_id.encode() + b"\x00") >= 0:
    print("ya tenía nuestro Application ID")
else:
    swap(old_id, app_id.encode() + b"\x00", "Application ID")
label = "Descárgalo".encode("utf-8")
assert len(label) == len(b"Get PushFPS")      # string_view: el largo va guardado aparte
if b.find(b"Get PushFPS\x00") >= 0:
    swap(b"Get PushFPS\x00", label + b"\x00", "botón")
if b.find(b"https://dosukasol.github.io/PushFPS/\x00") >= 0:
    swap(b"https://dosukasol.github.io/PushFPS/\x00", b"https://github.com/txcmatheo\x00", "enlace del botón")
open(exe, "wb").write(b)
print("listo:", exe)
