extends Node
# Loads every script so parse errors are printed, then quits. Run via: godot --headless --path . res://tools/compile.tscn
func _ready() -> void:
	for d in ["res://scripts", "res://tools"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"): load(d + "/" + f)
	get_tree().quit()
