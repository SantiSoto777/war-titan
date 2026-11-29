"""Deshace tools/reorganize_project.py (con Godot CERRADO).

    python _sin_usar/_respaldo_reorganizacion/deshacer.py

Devuelve cada carpeta/archivo a su sitio (en orden inverso) y restaura los
archivos de texto tal y como estaban antes de reescribir las rutas.
"""

import json
import os
import shutil

HERE = os.path.dirname(os.path.abspath(__file__))
# deshacer.py vive en <raiz>/_sin_usar/_respaldo_reorganizacion/
ROOT = os.path.dirname(os.path.dirname(HERE))


def p(rel):
    return os.path.join(ROOT, rel.replace("/", os.sep))


def main():
    log = json.load(open(os.path.join(HERE, "registro.json"), encoding="utf-8"))
    # 1) Restaurar textos (con su ruta NUEVA, antes de deshacer los movimientos).
    texts = os.path.join(HERE, "textos")
    restored = 0
    for rel in log["rewritten"]:
        src = os.path.join(texts, rel.replace("/", os.sep))
        if os.path.exists(src) and os.path.exists(p(rel)):
            shutil.copyfile(src, p(rel))
            restored += 1
    # 2) Deshacer movimientos en orden inverso.
    for src, dst in reversed(log["moves"]):
        if not os.path.exists(p(dst)):
            print("(falta) " + dst)
            continue
        os.makedirs(os.path.dirname(p(src)), exist_ok=True)
        tmp = p(dst) + "__undo_tmp__"
        os.rename(p(dst), tmp)
        shutil.move(tmp, p(src))
        print("DEVUELTO %s -> %s" % (dst, src))
    print("Textos restaurados: %d. Abre Godot para que reimporte." % restored)


if __name__ == "__main__":
    main()
