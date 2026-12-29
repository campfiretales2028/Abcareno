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
	if has_checkpoint:
		_notify_analytics("on_checkpoint", scene_path.get_file().get_basename(), get_completed_levels().size())
	web_publish()


static func mark_level_completed(scene_path: String) -> void:
	if scene_path == "":
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	var completed: Array = _read_completed_array(cfg)
	var was_new := not completed.has(scene_path)
	if was_new:
		completed.append(scene_path)
	cfg.set_value(SECTION, "completed_levels", completed)
	cfg.save(SAVE_PATH)
	if was_new:
		_notify_analytics("on_level_complete", scene_path.get_file().get_basename(), completed.size())
	web_publish()


static func _notify_analytics(method: String, level_id: String, done_count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var node := tree.root.get_node_or_null("MobileAnalytics")
	if node != null and node.has_method(method):
		node.call(method, level_id, done_count)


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
	if idx < 0:
		return false
	var completed := get_completed_levels()
	for i in idx:
		if order[i] not in completed:
			return false
	return true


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
	web_publish()

# Only the Studio Web preset exchanges progress with the surrounding website.
const WEB_LEVELS := ["level_1","level_2","level_3","conductors_1","series_switches","electromagnet"]

static func web_restore() -> void:
	if not OS.has_feature("studio") or not OS.has_feature("web") or not JavaScriptBridge.eval("!!window.studioSave", true):
		return
	var data = JSON.parse_string(str(JavaScriptBridge.eval("window.studioSave.read()",true)))
	var cfg := ConfigFile.new()
	if data is Dictionary and data.get("v") == 1:
		var done := []
		for id in data.get("done",[]):
			if id in WEB_LEVELS:
				done.append("res://scenes/" + str(id) + ".tscn")
		cfg.set_value(SECTION,"completed_levels",done)
		var cp = data.get("cp")
		if cp is Dictionary and cp.get("id") in WEB_LEVELS.slice(0,3):
			cfg.set_value(SECTION,"scene_path","res://scenes/" + str(cp.id) + ".tscn")
			cfg.set_value(SECTION,"has_checkpoint",cp.active)
			cfg.set_value(SECTION,"checkpoint_x",cp.x)
			cfg.set_value(SECTION,"checkpoint_y",cp.y)
	cfg.save(SAVE_PATH)

static func web_publish() -> void:
	if not OS.has_feature("studio") or not OS.has_feature("web"):
		return
	var data := load_progress()
	var payload := {"v":1,"done":[],"cp":null}
	for scene in get_completed_levels():
		var id := scene.get_file().get_basename()
		if id in WEB_LEVELS:
			payload.done.append(id)
	if not data.is_empty() and str(data.scene_path).get_file().get_basename() in WEB_LEVELS.slice(0,3):
		var p: Vector2 = data.checkpoint_pos
		payload.cp = {"id":str(data.scene_path).get_file().get_basename(),"x":p.x,"y":p.y,"active":data.has_checkpoint}
	JavaScriptBridge.eval("window.studioSave && window.studioSave.write(" + JSON.stringify(payload) + ")",true)
