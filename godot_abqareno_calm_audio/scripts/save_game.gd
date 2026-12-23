class_name SaveGame
extends RefCounted

const SAVE_PATH := "user://save.cfg"
const SECTION := "progress"
const FIRST_LEVEL := "res://scenes/level_1.tscn"

static var pending_continue: bool = false


static func save_progress(scene_path: String, checkpoint_pos: Vector2 = Vector2.ZERO, has_checkpoint: bool = false, section_title: String = "") -> void:
	if scene_path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value(SECTION, "scene_path", scene_path)
	cfg.set_value(SECTION, "has_checkpoint", has_checkpoint)
	cfg.set_value(SECTION, "checkpoint_x", checkpoint_pos.x)
	cfg.set_value(SECTION, "checkpoint_y", checkpoint_pos.y)
	cfg.set_value(SECTION, "section_title", section_title)
	cfg.save(SAVE_PATH)


static func mark_level_completed(scene_path: String) -> void:
	if scene_path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var completed: Array = _read_completed_array(cfg)
	if not completed.has(scene_path):
		completed.append(scene_path)
	cfg.set_value(SECTION, "completed_levels", completed)
	cfg.save(SAVE_PATH)


static func get_completed_levels() -> Array[String]:
	var out: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return out
	for item in _read_completed_array(cfg):
		var s := String(item)
		if s != "" and not out.has(s):
			out.append(s)
	return out


static func is_level_completed(scene_path: String) -> bool:
	return get_completed_levels().has(scene_path)


static func is_level_unlocked(scene_path: String, order: Array[String]) -> bool:
	var idx := order.find(scene_path)
	if idx <= 0:
		return true
	var completed := get_completed_levels()
	if completed.has(order[idx - 1]) or completed.has(scene_path):
		return true
	var data := load_progress()
	if not data.is_empty():
		var cur_idx := order.find(String(data.get("scene_path", "")))
		if cur_idx >= idx:
			return true
	return false


static func _read_completed_array(cfg: ConfigFile) -> Array:
	var raw: Variant = cfg.get_value(SECTION, "completed_levels", [])
	if typeof(raw) == TYPE_ARRAY:
		return (raw as Array).duplicate()
	return []


static func load_progress() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return {}
	var scene_path: String = String(cfg.get_value(SECTION, "scene_path", ""))
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		return {}
	var has_cp: bool = bool(cfg.get_value(SECTION, "has_checkpoint", false))
	var cx: float = float(cfg.get_value(SECTION, "checkpoint_x", 0.0))
	var cy: float = float(cfg.get_value(SECTION, "checkpoint_y", 0.0))
	var title: String = String(cfg.get_value(SECTION, "section_title", ""))
	return {
		"scene_path": scene_path,
		"has_checkpoint": has_cp,
		"checkpoint_pos": Vector2(cx, cy),
		"section_title": title,
	}


static func has_resumable_save() -> bool:
	var data := load_progress()
	if data.is_empty():
		return not get_completed_levels().is_empty()
	return String(data["scene_path"]) != FIRST_LEVEL or bool(data["has_checkpoint"]) or not get_completed_levels().is_empty()


static func clear_save() -> void:
	pending_continue = false
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
