extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var s := load("res://scripts/jugador/hooks_primer_script.gd")
	print("HOOK_COPY cargado=", s != null)
	var addon := load("res://addons/grappling_hook_3d/src/hook_controller.gd")
	print("HOOK_ADDON cargado=", addon != null)
	quit()
