# WAR TITAN — Auditoría y estado de las mejoras

Rama de trabajo: `mejoras/war-titan-pro` (creada desde `main`).
Copia de seguridad: etiqueta `respaldo-antes-de-mejoras` (estado de `main` antes de empezar).
Equipo de referencia para las medidas: Ryzen 7 7730U, 16 GB, gráfica integrada (Radeon), Godot 4.2.2.

Todo lo marcado como **verificado** se comprobó ejecutando el juego o una prueba automática
(carpeta `tests/`). Lo que no se pudo comprobar está marcado como tal.

---

## 1. Hallazgos de la auditoría

### 1.1 Código y referencias (verificado)

| Comprobación | Resultado |
|---|---|
| Compilación de los 195 scripts propios (`scripts/`, `tests/`, `tools/`) | 0 errores. Solo fallan 2 scripts de editor del addon HTerrain (`plugin.gd`, `export_image_dialog.gd`) al compilarlos fuera del editor: falso positivo, no afectan al juego. |
| Referencias `res://` en escenas y scripts (629) | 6 rotas, todas en herramientas de editor/demos del addon HTerrain. Ninguna del juego. |
| Scripts más largos | `player.gd` 4.177 líneas, `TITANS.gd` 3.050, `story_director.gd` 2.164, `eren_player.gd` 1.198. |

### 1.2 Animaciones (verificado con `tests/_audit_anims.gd`)

* **Clips de una sola pose (GRAVE, corregido).** `death`, `land` y `slide` del jugador duraban
  0,03 s: eran el primer clip del GLB (`Armature|mixamo_com|Layer0`, una pose fija), porque la
  tabla de clips preferidos no tenía entrada para ellos. Al morir, aterrizar o deslizarse el
  personaje se quedaba congelado. Afectaba a Levi y a los 15 cadetes.
* **Eren (corregido).** Si su GLB no traía un clip se usaba el primero (`DEATH`): Eren "moría"
  al aterrizar o deslizarse.
* **Equivalencias (pendiente, documentado).** Unos 60 estados de estilo RAoTFG son copias de
  solo 6 clips Mixamo: `Hooked_*`, `Burst_*`, `Air_*` → `Fall A Loop`; `Land_*`, `Hard_Land`,
  `Fall_Land` → `Fall A Land…`; `Grab_*`, `Injured_*`, `Caught_Eat` → `Falling Back Death`;
  `Attack_*` y las tres recargas → `Sword And Shield Attack`; `Salute_*` → `Idle`;
  `Turn_*`, `Backflip`, `Spin_Right` → `Jumping`. Los nombres existen, pero el movimiento es el
  mismo. El ataque izquierdo y el derecho comparten clip. Para arreglarlo hacen falta
  animaciones nuevas (ver 3.2).

### 1.3 Rendimiento (verificado con `tests/_perf_titans.gd`)

* **12 titanes colgaban el juego** (1,2 FPS; la física subía hasta 1,2 s por fotograma).
  Medido por secciones: el 95 % era `move_and_slide` de los titanes (cápsula de ~16 m):
  1. contra el **mapa de alturas** del terreno HTerrain (lo más caro),
  2. contra las **murallas** (mallas cóncavas de hasta 41.000 triángulos; 135.703 en total),
  3. contra las ~30 cajas de **cada casa** (2.921 cajas en Trost).
  No era la IA (persecución y audio < 3 %) ni el jugador.
* La IA de los titanes lejanos trabajaba igual que la de los cercanos.
* Trost sin titanes: 60 FPS (límite de sincronización vertical) con calidad Baja.

### 1.4 Recursos

* **Sin usar** (nada los referencia, comprobado): texturas de roca 4K (~85 MB, incluye EXR),
  vídeo de referencia del narrador `NARRADOR/1128.mp4` (49 MB), narración concatenada
  `heygen/ja/story_narration.wav` (16 MB), zip del addon de cámara (24 MB).
* **Duplicados**: 3 texturas de agua repetidas entre el addon y `assets/shaders`. Los audios
  `story/narrador/*.wav` repiten los mismos 5 trozos entre líneas distintas, pero solo son el
  **respaldo**: el juego usa primero la narración de HeyGen (`story/heygen/ja/`, 36 archivos
  únicos, uno por línea, comprobado).
* **Ojo para una feria o distribución pública**: hay material con derechos de terceros:
  `assets/video/Eren se transforma… [Blu-Ray].mp4` (clip del anime) y una recopilación de
  openings descargada de YouTube (`assets/audio/ytmp3free…mp3`), además de personajes y nombres
  de la serie. Es habitual en un fan game, pero conviene no venderlo y revisar qué se muestra.

### 1.5 Voces (verificado)

* Al reconstruir `voice_lines.json` en la sesión anterior se habían perdido los diálogos de
  Levi contra el Titán Bestia (`beast_seen/hit/kill`), la respuesta del Bestia y los gritos de
  Eren titán a Zeke. **Restaurados.**

### 1.6 Opciones que faltaban (verificado)

* No existía el nivel gráfico **Ultra** (solo Auto/Baja/Media/Alta).
* `invert_mouse_y` existía en el jugador, pero no aparecía en Ajustes.

---

## 2. Mejoras implementadas (con commit y prueba)

| Commit | Mejora | Cómo se verificó |
|---|---|---|
| `f1233a7` | Muerte, aterrizaje y deslizamiento con su animación real (DEATH, Fall A Land, dash); Eren usa el clip más parecido. | `_audit_anims.gd` (ya no hay clips de 0,03 s) + capturas `_shots_player_states.gd` (Levi cae al morir). |
| `c7e2143` | **Rendimiento con muchos titanes**: el titán ignora el cuerpo del terreno y se apoya en la altura leída del heightmap; murallas → vóxeles de 6 m solo para titanes (capa 13, 679 cajas); casco de una caja por casa (capa 12, se quita al dañarla); LOD de IA a > 110 m. | `_perf_titans.gd`: 6 titanes 12 → 4,6 ms de física; **12 titanes 1,2 → 54-60 FPS; 16 titanes 60 FPS**. `_diag_titan_ground.gd`: titanes apoyados a la altura exacta del terreno. |
| `58cb5a2` | Levi y el Titán Bestia vuelven a hablarse. | `_check_bridge_water_combat.gd`. |
| `5441603` | Nivel gráfico **Ultra** (MSAA 2x, sombras 4096 suaves, más LOD y distancia, SSAO, SSR) y opción **Invertir cámara (eje Y)**. | `_check_quality_presets.gd`: Baja/Media/Alta 60 FPS, Ultra 58,5 FPS en la gráfica integrada; captura de Ajustes. |
| `0b3d74d` | La exportación excluye pruebas, herramientas y ~180 MB de recursos sin uso (no se borra nada). | Comprobado que ningún archivo del juego los referencia. |

Las capas de colisión nuevas son solo para titanes: el jugador, los ganchos y la cámara usan
máscaras explícitas (1, 4, 8, 9, 16) que no las incluyen (revisado en `player.gd`,
`nape_assist.gd`, `beast_rock.gd`).

---

## 3. Pendiente (estado exacto)

### 3.1 HeyGen (única IA externa autorizada)

* **Comprobado**: el conector disponible en esta sesión es HeyGen **HyperFrames** (`list_projects`
  responde, sin proyectos). Sirve para crear vídeos de gráficos animados con narración propia y
  renderizarlos a MP4 (con coste).
* **Limitaciones reales**: no hay herramienta para subir archivos (no puede usar capturas ni
  metraje del juego: solo enlaces https públicos), ignora audios enlazados y no exporta voces
  sueltas para usarlas dentro del juego.
* **Decisión**: no se ha generado nada. Un tráiler sin imágenes del juego no aporta valor y
  gastaría créditos. Si quieres uno igualmente (texto y gráficos estilo militar con narración),
  se puede encargar con `compose`.
* Lo que ya aportó HeyGen al juego (narración japonesa por línea) **se conserva y se usa**.

### 3.2 No realizado en esta etapa

| Área | Estado | Qué haría falta |
|---|---|---|
| Modelos de personajes (rostros, uniformes, materiales) | No iniciado | Blender: revisar UV/normales/materiales de cada GLB. No se puede hacer desde Godot. |
| Animaciones nuevas (recarga, giros, ganchos, golpes distintos) | Solo auditado (1.2) | Clips gratuitos compatibles con Mixamo (p. ej., Mixamo) e incorporarlos a `ORIGINAL_ANIMATION_CLIPS` de `player.gd`. |
| Personalidad visual y de combate de cada titán | No iniciado | Ajustar estadísticas/IA por tipo en `TITAN_3..8.tscn` (`tools/generate_titan_scenes.py`). |
| ODM (cables, péndulo, cámara) y combate | No auditado a fondo | Verificar independencia de FPS (física a 30/120 Hz) y que la ventana de daño coincida con el clip. |
| Escenarios, cámara, interfaz, Arcade e Historia | Sin cambios en esta etapa | Mejoras previas ya en el juego; nada nuevo aquí. |
| Refactor de `player.gd` (4.177 líneas) | No iniciado | Separar por responsabilidades poco a poco (ODM, gas, combate, cámara) con pruebas en cada paso. |
| Rendimiento con 12 titanes y muchas casas rotas | Mejorado, no perfecto | Con varias casas dañadas, la física sube a ~27 ms en algún momento (54 FPS). |

### 3.3 Cambios sin commit que no son de esta etapa

`project.godot` (sin la sección `[display]` de tu último commit) y `scenes/ui/main_menu.tscn`
(solo un identificador renombrado) estaban modificados antes de empezar. No se han tocado ni
incluido en ningún commit: decide tú si los conservas.

---

## 4. Pruebas ejecutadas (resultado final)

| Prueba | Resultado |
|---|---|
| Compilación de 195 scripts propios | OK (2 falsos positivos de editor de HTerrain) |
| `_check_story_mode` (8 misiones, intro, cinemáticas) | OK |
| `_check_all_characters` (18 personajes, 2 mapas) | OK |
| `_check_levi_moves`, `_check_death_screen` | OK |
| `_check_town_hits_pause` (casas y derribos) | OK |
| `_check_bridge_water_combat` (agua, Bestia, combos, ejecución, diálogo) | OK |
| `_check_giant_block_beast`, `_check_waves_killcam` | OK |
| `_check_raotfg_mechanics` (agarres, nuca, rodillas) | OK |
| `_check_titan_lineup`, `_check_titan_sounds_hitboxes` | OK |
| `_check_npc_defenders` | OK |
| `_check_menu_to_story`, `_check_quips_quality` (voces y burbujas) | OK |
| `_check_quality_presets` (4 niveles) | OK |
| `_perf_titans` (6 / 12 / 16 titanes) | 60 / 54-60 / 60 FPS |

Pruebas ajustadas porque su supuesto dejó de ser cierto (no por ocultar fallos): el rayo del
pueblo usa la máscara 1 como el juego; la víctima se congela mientras se coloca a Levi detrás
(ahora los titanes caminan libres en vez de quedarse atascados); RAoTFG usa a Mikasa, porque
por diseño Levi corta la nuca a cualquier velocidad; Levi es invulnerable mientras se prueba su
diálogo con el Bestia; la prueba de voces acepta las voces por frase de `assets/audio/arcade_voice/`
(diseño de tu último commit: el audio coincide con el texto, así que el japonés se muestra).

Todas las pruebas de esta tabla se ejecutaron sobre el código final de la rama.
