"""Reorganiza las carpetas del proyecto sin romper referencias.

    python tools/reorganize_project.py --check     # solo lista rutas rotas
    python tools/reorganize_project.py --apply     # mueve y reescribe rutas

- Mueve carpetas/archivos según MOVES.
- Reescribe todas las rutas res:// en escenas, scripts, recursos, .import,
  project.godot y JSON de las carpetas activas.
- Guarda una copia de cada archivo de texto modificado y un registro para
  deshacer: _sin_usar/_respaldo_reorganizacion/ (+ deshacer.py).
- Lo que el juego no usa va a _sin_usar/ (con .gdignore: Godot no lo importa).
"""

import json
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNUSED = "_sin_usar"
BACKUP = UNUSED + "/_respaldo_reorganizacion"
TEXT_EXT = {".tscn", ".tres", ".gd", ".gdshader", ".gdshaderinc", ".godot", ".cfg",
            ".json", ".import", ".py", ".ps1"}

# (origen, destino) relativos a la raíz. El orden importa.
MOVES = [
    # --- repos y demos descargados en la raíz (no son parte del juego) ---
    ("godot-destruction-plugin-eb7ccb7148245f14211b3d4ccd9ec32bfbc49ca2", UNUSED + "/descargas/godot-destruction-plugin"),
    ("godot-third-person-camera-5c5c7950de20406119e60e6fda452971ff9fccef", UNUSED + "/descargas/godot-third-person-camera"),
    ("scene-builder-7524bd6e3cd80d8fcf412a0e43a3dd1734207cf8", UNUSED + "/descargas/scene-builder"),
    # Estos dos SÍ los usa el juego: su addon pasa a addons/ y el resto se archiva.
    ("GodotShakyCamera3D-3af5eadd6eb794c863b7e8f44ec68e10bb8b496d/addons/shaky_camera_3d", "addons/shaky_camera_3d"),
    ("GodotShakyCamera3D-3af5eadd6eb794c863b7e8f44ec68e10bb8b496d", UNUSED + "/descargas/GodotShakyCamera3D"),
    ("waterways-net-31a81deff4fde7e212dbff4e2f68ee483d36827d/addons/waterways_net", "addons/waterways_net"),
    ("waterways-net-31a81deff4fde7e212dbff4e2f68ee483d36827d", UNUSED + "/descargas/waterways-net"),
    ("cube", UNUSED + "/demo_destruction/cube"),
    ("demo.gd", UNUSED + "/demo_destruction/demo.gd"),
    ("demo.tscn", UNUSED + "/demo_destruction/demo.tscn"),
    ("demo.tscn.license", UNUSED + "/demo_destruction/demo.tscn.license"),
    ("CHANGELOG.md", UNUSED + "/demo_destruction/CHANGELOG.md"),
    ("README.md", UNUSED + "/demo_destruction/README.md"),
    ("LICENSE", UNUSED + "/demo_destruction/LICENSE"),
    ("LICENSE.md", UNUSED + "/demo_destruction/LICENSE.md"),
    ("LICENSES", UNUSED + "/demo_destruction/LICENSES"),
    (".reuse", UNUSED + "/demo_destruction/.reuse"),
    ("project.godot.license", UNUSED + "/demo_destruction/project.godot.license"),
    ("icon.png", UNUSED + "/demo_destruction/icon.png"),
    ("icon.png.import", UNUSED + "/demo_destruction/icon.png.import"),
    ("icon.png.license", UNUSED + "/demo_destruction/icon.png.license"),
    ("icon.png.import.license", UNUSED + "/demo_destruction/icon.png.import.license"),
    ("Executable download(GoogleDrive URL).txt", UNUSED + "/descargas/Executable download(GoogleDrive URL).txt"),
    ("terrain3d", UNUSED + "/terrain3d"),
    ("media", "tests/capturas"),

    # --- assets no usados por el juego ---
    ("assets/enviroment/Procedural Forest Demo", UNUSED + "/assets/environment/Procedural Forest Demo"),
    ("assets/enviroment/Aot City", UNUSED + "/assets/environment/Aot City"),
    ("assets/enviroment/Cobblestone", UNUSED + "/assets/environment/Cobblestone"),
    ("assets/enviroment/Greek Island Village and Harbour", UNUSED + "/assets/environment/Greek Island Village and Harbour"),
    ("assets/enviroment/Medieval Multi-Story Arch Bridge", UNUSED + "/assets/environment/Medieval Multi-Story Arch Bridge"),
    ("assets/enviroment/titan colosal", UNUSED + "/assets/environment/titan colosal"),
    ("assets/enviroment/Volumetric forest", UNUSED + "/assets/environment/Volumetric forest"),
    ("assets/characters/TITAN 1", UNUSED + "/assets/titanes_viejos/TITAN 1"),
    ("assets/characters/TITAN 2", UNUSED + "/assets/titanes_viejos/TITAN 2"),
    ("assets/characters/TITAN 3", UNUSED + "/assets/titanes_viejos/TITAN 3"),
    ("assets/characters/TITAN 4", UNUSED + "/assets/titanes_viejos/TITAN 4"),
    ("assets/characters/TITAN 5", UNUSED + "/assets/titanes_viejos/TITAN 5"),
    ("assets/characters/TITAN 6", UNUSED + "/assets/titanes_viejos/TITAN 6"),
    ("assets/characters/TITAN BOSS", UNUSED + "/assets/titanes_viejos/TITAN BOSS"),
    ("tests/_build_titan_library.gd", UNUSED + "/tests_viejos/_build_titan_library.gd"),
    ("tests/_inspect_old_titan.gd", UNUSED + "/tests_viejos/_inspect_old_titan.gd"),

    # --- assets usados: orden nuevo ---
    ("assets/enviroment", "assets/environment"),
    ("assets/TITAN 1", "assets/titans/TITAN 1"),
    ("assets/TITAN 2", "assets/titans/TITAN 2"),
    ("assets/TITAN BOSS", "assets/titans/TITAN BOSS"),
    ("assets/ODM", "assets/odm"),
    ("assets/TRANSFORMATION", "assets/video"),
    ("assets/UI", "assets/ui/menu"),
    ("assets/UI LOADING", "assets/ui/loading"),
    ("assets/UI PAUSE", "assets/ui/pause"),
    ("assets/UI'S", "assets/ui/retratos"),
    ("assets/dialoges japanse", "assets/audio/voces_originales"),

    # --- escenas ---
    ("scenes/world.tscn", "scenes/mundo/world.tscn"),
    ("scenes/world_environment.tscn", "scenes/mundo/world_environment.tscn"),
    ("scenes/aot_town.tscn", "scenes/mundo/aot_town.tscn"),
    ("scenes/player.tscn", "scenes/personajes/player.tscn"),
    ("scenes/eren.tscn", "scenes/personajes/eren.tscn"),
    ("scenes/levi.tscn", "scenes/personajes/levi.tscn"),
    ("scenes/eren_showcase.tscn", "scenes/personajes/eren_showcase.tscn"),
    ("scenes/TITAN1.tscn", "scenes/titanes/TITAN1.tscn"),
    ("scenes/TITAN2.tscn", "scenes/titanes/TITAN2.tscn"),
    ("scenes/TITAN3.tscn", "scenes/titanes/TITAN3.tscn"),
    ("scenes/hitboxes", "scenes/titanes/hitboxes"),
    ("scenes/ui/gas_bar.gd", "scripts/ui/gas_bar.gd"),
    ("scenes/ui/health_bar.gd", "scripts/ui/health_bar.gd"),
]

SCRIPT_GROUPS = {
    "jugador": ["player.gd", "eren_player.gd", "player_attachments.gd", "sword_hitbox.gd",
                "nape_assist.gd", "levi_moves.gd", "character_quips.gd", "eren_showcase.gd",
                "hooks_primer_script.gd"],
    "titanes": ["TITANS.gd", "TITAN1_ai.gd", "TITAN2_ai.gd", "TITAN3_ai.gd"],
    "mundo": ["world_character_selector.gd", "world_terrain.gd", "forest.gd", "city_generator.gd",
              "collision_generator.gd", "destructible_building.gd", "aot_town.gd", "aot_building.gd",
              "river_breach.gd", "river_water.gd", "waterways_river.gd"],
    "sistema": ["game_settings.gd", "aot_sound.gd"],
    "efectos": ["titan_fx.gd"],
}
for group, files in SCRIPT_GROUPS.items():
    for f in files:
        MOVES.append(("scripts/" + f, "scripts/%s/%s" % (group, f)))

RES_RE = re.compile(r'res://[^"\'\)\]\n]+')


def abs_path(rel):
    return os.path.join(ROOT, rel.replace("/", os.sep))


def active_text_files():
    for dp, dns, fns in os.walk(ROOT):
        rel_dir = os.path.relpath(dp, ROOT).replace("\\", "/")
        top = rel_dir.split("/")[0]
        if top in (".godot", UNUSED, ".git"):
            dns[:] = []
            continue
        if os.path.exists(os.path.join(dp, ".gdignore")):
            dns[:] = []
            continue
        for fn in fns:
            if os.path.splitext(fn)[1] in TEXT_EXT:
                yield os.path.join(dp, fn)


def broken_refs():
    """Rutas res:// literales (sin concatenar) que no existen en disco."""
    out = set()
    for path in active_text_files():
        if path.endswith(".import") or path.endswith(".py") or path.endswith(".ps1"):
            continue
        txt = open(path, encoding="utf-8", errors="ignore").read()
        for m in RES_RE.finditer(txt):
            ref = m.group(0).rstrip(".,;: ")
            target = ref[len("res://"):]
            if not target or target.endswith("/") or "%" in target or "{" in target or "*" in target:
                continue
            if not os.path.exists(abs_path(target)):
                out.add((os.path.relpath(path, ROOT).replace("\\", "/"), ref))
    return out


def build_mapping():
    """res://origen -> res://destino para las rutas que siguen activas."""
    mapping = []
    for src, dst in MOVES:
        mapping.append(("res://" + src, "res://" + dst))
    # Rutas más largas primero (p. ej. "assets/UI LOADING" antes que "assets/UI").
    mapping.sort(key=lambda p: -len(p[0]))
    return mapping


def rewrite_text(txt, mapping):
    changed = False
    for old, new in mapping:
        # Carpeta (old/...) o archivo exacto (old seguido de comilla/cierre).
        pattern = re.compile(re.escape(old) + r'(?=/|["\'\)\]\s,]|$)')
        txt2 = pattern.sub(new.replace("\\", "\\\\"), txt)
        if txt2 != txt:
            changed = True
            txt = txt2
    return txt, changed


def safe_move(src, dst):
    s, d = abs_path(src), abs_path(dst)
    if not os.path.exists(s):
        return False
    os.makedirs(os.path.dirname(d), exist_ok=True)
    # Windows no distingue mayúsculas: "assets/UI" -> "assets/ui/menu" pasa
    # por un nombre temporal para no chocar consigo mismo.
    tmp = s + "__mov_tmp__"
    os.rename(s, tmp)
    os.makedirs(os.path.dirname(d), exist_ok=True)
    shutil.move(tmp, d)
    return True


def main():
    if "--check" in sys.argv:
        for f, ref in sorted(broken_refs()):
            print("ROTA", f, ref)
        return
    if "--apply" not in sys.argv:
        print(__doc__)
        return

    before = broken_refs()
    mapping = build_mapping()
    backup_root = abs_path(BACKUP)
    os.makedirs(backup_root, exist_ok=True)
    log = {"moves": [], "rewritten": []}

    for src, dst in MOVES:
        if safe_move(src, dst):
            log["moves"].append([src, dst])
            print("MOVIDO  %s -> %s" % (src, dst))
        else:
            print("(no existe) %s" % src)

    for path in active_text_files():
        txt = open(path, encoding="utf-8", errors="surrogateescape").read()
        new, changed = rewrite_text(txt, mapping)
        if not changed:
            continue
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        bak = os.path.join(backup_root, "textos", rel.replace("/", os.sep))
        os.makedirs(os.path.dirname(bak), exist_ok=True)
        open(bak, "w", encoding="utf-8", errors="surrogateescape", newline="").write(txt)
        open(path, "w", encoding="utf-8", errors="surrogateescape", newline="").write(new)
        log["rewritten"].append(rel)
    print("REESCRITOS %d archivos" % len(log["rewritten"]))

    open(abs_path(UNUSED + "/.gdignore"), "w").close()
    with open(os.path.join(backup_root, "registro.json"), "w", encoding="utf-8") as f:
        json.dump(log, f, indent=1, ensure_ascii=False)
    shutil.copy(os.path.join(ROOT, "tools", "undo_reorganize.py"), os.path.join(backup_root, "deshacer.py"))

    after = broken_refs()
    new_broken = sorted(after - before)
    # Las rutas viejas del registro de antes ya no cuentan.
    print("Rutas rotas antes: %d  después: %d  nuevas: %d" % (len(before), len(after), len(new_broken)))
    for f, ref in new_broken:
        print("NUEVA ROTA", f, ref)


if __name__ == "__main__":
    main()
