extends SceneTree
## Cada frase del reparto, cada diálogo y cada línea del narrador tiene su
## audio pronunciado (tools/transcribed_voices.py) y está importado.
## Uso: godot --headless --path . -s res://tests/_check_transcribed_voices.gd

func _initialize() -> void:
	var missing := []
	var total := 0
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/voices/voice_lines.json"))
	for cid in lines.keys():
		var prof: Dictionary = lines[cid]
		if bool(prof.get("prefer_clips", false)):
			continue
		for lid in (prof.get("lines", {}) as Dictionary).keys():
			if not (prof["lines"][lid] as Dictionary).has("romaji"):
				continue
			total += 1
			var path: String = "res://assets/audio/voices/%s/%s.wav" % [cid, lid]
			if not ResourceLoader.exists(path):
				missing.append(path)
	var story: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/story/trost_story.json"))
	for key in (story["dialogue"] as Dictionary).keys():
		var v := String((story["dialogue"][key] as Dictionary).get("voice", ""))
		if v != "":
			total += 1
			if not ResourceLoader.exists(v):
				missing.append(v)
	for nid in (story["narration"] as Dictionary).keys():
		total += 1
		var p: String = "res://assets/audio/story/ja/%s.wav" % nid
		if not ResourceLoader.exists(p):
			missing.append(p)
	for m in missing.slice(0, 10):
		print("  FALTA ", m)
	print("voces: %d / %d" % [total - missing.size(), total])
	print("RESULTADO: ", "OK" if missing.is_empty() else "%d faltan" % missing.size())
	quit(0 if missing.is_empty() else 1)
