extends Node
## Persistent checkpoint and accessibility/options storage.

const SAVE_PATH := "user://ridge_archive_09.cfg"
const DEFAULT_OPTIONS := {"master_volume": 0.8, "sensitivity": 0.12, "fov": 78.0, "fog_quality": 1}
var checkpoint: Dictionary = {}
var options: Dictionary = DEFAULT_OPTIONS.duplicate(true)
var has_checkpoint := false

func _ready() -> void:
	load_from_disk()

func save_checkpoint(chapter: int, player_state: Dictionary = {}) -> void:
	checkpoint = {"chapter": chapter, "state": player_state.duplicate(true), "saved_at": Time.get_unix_time_from_system()}
	has_checkpoint = true
	_write()

func clear_checkpoint() -> void:
	checkpoint.clear()
	has_checkpoint = false
	_write()

func set_option(key: String, value: Variant) -> void:
	if not DEFAULT_OPTIONS.has(key):
		return
	options[key] = value
	_apply_volume()
	_write()

func _apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(options.get("master_volume", 0.8)), 0.001)))

func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		_apply_volume()
		return
	checkpoint = cfg.get_value("save", "checkpoint", {})
	has_checkpoint = not checkpoint.is_empty()
	var loaded: Dictionary = cfg.get_value("options", "values", {})
	for key in DEFAULT_OPTIONS:
		options[key] = loaded.get(key, DEFAULT_OPTIONS[key])
	_apply_volume()

func _write() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("save", "checkpoint", checkpoint)
	cfg.set_value("options", "values", options)
	cfg.save(SAVE_PATH)

# Wire-up: Add this script as an Autoload named SaveManager in project.godot. No scene nodes required.
