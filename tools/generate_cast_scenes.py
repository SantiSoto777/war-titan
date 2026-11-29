"""Genera las escenas del reparto de AoT (una jugable y una de actor por personaje).

  scenes/personajes/cast/<id>.tscn        -> jugable (hereda player.tscn, script aot_cadet_player.gd)
  scenes/personajes/cast/actores/<id>.tscn -> actor de cinemáticas (aot_character.gd)

Uso: python tools/generate_cast_scenes.py
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROSTER = os.path.join(ROOT, "scripts", "personajes", "aot_roster.gd")

text = open(ROSTER, encoding="utf-8").read()
entries = re.findall(r'"(\w+)": \{\s*"name": "([^"]+)", "glb": "([^"]+)", "faction": "(\w+)"', text)
poses = dict(re.findall(r'"(\w+)": \{[^{]*?"pose": "(\w*)"', text, flags=re.S))

play_dir = os.path.join(ROOT, "scenes", "personajes", "cast")
actor_dir = os.path.join(play_dir, "actores")
os.makedirs(actor_dir, exist_ok=True)

for cid, name, glb, faction in entries:
    playable = f'''[gd_scene load_steps=3 format=3]

[ext_resource type="PackedScene" uid="uid://dumg1chibl0r6" path="res://scenes/personajes/player.tscn" id="1_player"]
[ext_resource type="Script" path="res://scripts/personajes/aot_cadet_player.gd" id="2_cadet"]

[node name="Player" instance=ExtResource("1_player")]
script = ExtResource("2_cadet")
character_id = "{cid}"
'''
    with open(os.path.join(play_dir, cid + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write(playable)

    pose = ""
    # Pose solo de los que no son el propio cid en otras claves.
    m = re.search(r'"%s": \{.*?"pose": "(\w*)"' % cid, text, flags=re.S)
    if m:
        pose = m.group(1)
    actor = f'''[gd_scene load_steps=3 format=3]

[ext_resource type="Script" path="res://scripts/personajes/aot_character.gd" id="1_actor"]
[ext_resource type="PackedScene" path="res://assets/characters/{glb}" id="2_model"]

[node name="{name.title().replace(' ', '')}" type="CharacterBody3D"]
script = ExtResource("1_actor")
model = ExtResource("2_model")
display_name = "{name}"
faction = "{faction}"
signature_pose = "{pose}"
'''
    with open(os.path.join(actor_dir, cid + ".tscn"), "w", encoding="utf-8", newline="\n") as f:
        f.write(actor)
    print("ok", cid, glb, faction, pose)
