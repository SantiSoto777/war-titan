"""Genera las escenas de los titanes nuevos (TITAN 3..8) a partir de sus GLB.

Los GLB vienen sin animaciones: se toman prestadas del TITAN 2 (reposo,
andar, ataque, muerte) con la altura de cadera corregida (fallback_fix_hips).
Hitboxes y cápsula se recalculan solas desde el modelo (TITANS.gd).

    python tools/generate_titan_scenes.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scenes", "titanes", "nuevos")
os.makedirs(OUT, exist_ok=True)

# id: (script, vida, daño, andar, correr, giro, rango, cooldown, vel. ataque, nombre)
SPECS = {
    3: ("TITAN1_ai", 200.0, 26.0, 1.7, 4.6, 3.4, 4.6, 2.3, 1.1, "El acechador"),
    4: ("TITAN2_ai", 130.0, 20.0, 3.4, 8.6, 7.2, 3.6, 1.1, 2.0, "El corredor"),
    5: ("TITAN1_ai", 240.0, 30.0, 1.5, 4.0, 3.0, 5.0, 2.6, 1.0, "El pesado"),
    6: ("TITAN2_ai", 150.0, 22.0, 3.0, 7.8, 6.5, 3.8, 1.3, 1.8, "El sonriente"),
    7: ("TITAN1_ai", 180.0, 25.0, 2.0, 5.4, 4.0, 4.4, 2.0, 1.2, "El errante"),
    8: ("TITAN2_ai", 140.0, 21.0, 3.2, 8.2, 7.0, 3.7, 1.2, 1.9, "El anormal"),
}

for i, (script, hp, dmg, walk, run, turn, rng, cd, aspd, title) in SPECS.items():
    scene = f'''[gd_scene load_steps=10 format=3]

[ext_resource type="Script" path="res://scripts/titanes/{script}.gd" id="1_ai"]
[ext_resource type="PackedScene" path="res://assets/titans/TITAN {i}/TITAN {i}.glb" id="2_model"]
[ext_resource type="PackedScene" path="res://scenes/titanes/hitboxes/TITAN2_hitboxes.tscn" id="3_hit"]
[ext_resource type="PackedScene" path="res://assets/titans/TITAN 2/TITAN_2.glb" id="4_fallback"]
[ext_resource type="AudioStream" path="res://assets/audio/titans/titan_walk.wav" id="5_walk"]
[ext_resource type="AudioStream" path="res://assets/audio/titans/titan_step.wav" id="6_run"]
[ext_resource type="AudioStream" path="res://assets/audio/titans/titan_bite.wav" id="7_bite"]
[ext_resource type="AudioStream" path="res://assets/audio/titans/titan_roar.wav" id="8_roar"]

[sub_resource type="CapsuleShape3D" id="CapsuleShape3D_body"]
radius = 0.52
height = 1.7

[node name="Titan{i}" type="CharacterBody3D"]
collision_layer = 8
collision_mask = 9
script = ExtResource("1_ai")
max_health = {hp}
attack_damage = {dmg}
walk_speed = {walk}
run_speed = {run}
run_distance = 10.0
turn_speed = {turn}
walk_step_sound = ExtResource("5_walk")
run_step_sound = ExtResource("6_run")
bite_sound = ExtResource("7_bite")
roar_sound = ExtResource("8_roar")
attack_range = {rng}
attack_cooldown = {cd}
attack_animation_speed = {aspd}
attack_hit_moment = 0.45
idle_animation = &"Idle"
walk_animation = &"Walking"
attack_animation = &"Attack"
death_animation = &"Death"
fallback_animation_scene = ExtResource("4_fallback")
fallback_animation_names = PackedStringArray("Idle", "Walking", "Attack", "Death")
fallback_fix_hips = true
walk_clip_speed = 1.6

[node name="Modelo" parent="." instance=ExtResource("2_model")]

[node name="CollisionShape3D" type="CollisionShape3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.85, 0)
shape = SubResource("CapsuleShape3D_body")

[node name="Hitboxes" parent="." instance=ExtResource("3_hit")]

[node name="TitanSound_Steps" type="AudioStreamPlayer3D" parent="."]
stream = ExtResource("5_walk")
unit_size = 8.0
max_distance = 55.0

[node name="TitanSound_Bite" type="AudioStreamPlayer3D" parent="."]
stream = ExtResource("7_bite")
unit_size = 8.0
max_distance = 55.0

[node name="TitanSound_Roar" type="AudioStreamPlayer3D" parent="."]
stream = ExtResource("8_roar")
unit_size = 8.0
max_distance = 55.0

[node name="TitanSound_Death" type="AudioStreamPlayer3D" parent="."]
volume_db = -2.0
unit_size = 8.0
max_distance = 55.0
'''
    path = os.path.join(OUT, f"TITAN_{i}.tscn")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(scene)
    print("ok", path, "-", title)
