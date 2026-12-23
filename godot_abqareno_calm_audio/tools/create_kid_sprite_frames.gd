extends SceneTree

const BASE_DIR := "res://assets/sprites/kid/"
const OUT_RES := "res://assets/sprites/kid_sprite_frames.tres"


func _initialize() -> void:
	call_deferred("_run")


func _add_anim(sf: SpriteFrames, anim_name: StringName, files: Array, fps: float, loop: bool) -> bool:
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	for f in files:
		var path := BASE_DIR + str(f)
		var tex := load(path) as Texture2D
		if tex == null:
			printerr("FAIL: Missing texture ", path)
			return false
		sf.add_frame(anim_name, tex)
	return true


func _run() -> void:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")

	var ok := true
	ok = ok and _add_anim(sf, &"idle", ["idle_1.png"], 5.0, true)
	ok = ok and _add_anim(sf, &"walk", [
		"walk_1.png", "walk_2.png", "walk_3.png", "walk_4.png",
		"walk_5.png", "walk_6.png", "walk_7.png", "walk_8.png"
	], 10.0, true)
	ok = ok and _add_anim(sf, &"run", [
		"run_1.png", "run_2.png", "run_3.png",
		"run_4.png", "run_5.png", "run_6.png"
	], 12.0, true)
	ok = ok and _add_anim(sf, &"push", [
		"push_1.png", "push_2.png", "push_3.png", "push_4.png"
	], 8.0, true)
	ok = ok and _add_anim(sf, &"jump_takeoff", ["jump_takeoff.png"], 10.0, false)
	ok = ok and _add_anim(sf, &"jump_air", ["jump_air.png"], 8.0, false)
	ok = ok and _add_anim(sf, &"fall", ["jump_fall.png"], 8.0, false)
	ok = ok and _add_anim(sf, &"land", ["jump_land.png"], 10.0, false)
	ok = ok and _add_anim(sf, &"climb", [
		"climb_1.png", "climb_2.png", "climb_3.png", "climb_4.png"
	], 8.0, true)
	ok = ok and _add_anim(sf, &"ledge_grab", ["mantle_1.png"], 8.0, false)
	ok = ok and _add_anim(sf, &"ledge_mantle", [
		"mantle_1.png", "mantle_2.png", "mantle_3.png", "mantle_4.png"
	], 11.0, false)
	ok = ok and _add_anim(sf, &"crouch_idle", ["crouch_idle.png"], 5.0, true)
	ok = ok and _add_anim(sf, &"crouch_walk", [
		"crouch_walk_1.png", "crouch_walk_2.png", "crouch_walk_3.png", "crouch_walk_4.png"
	], 8.0, true)
	ok = ok and _add_anim(sf, &"crouch_slide", [
		"crouch_slide_1.png", "crouch_slide_2.png"
	], 8.0, false)

	if not ok:
		quit(1)
		return

	var err := ResourceSaver.save(sf, OUT_RES)
	if err != OK:
		printerr("FAIL: Could not save SpriteFrames error=", err)
		quit(2)
		return

	print("SAVED_SPRITE_FRAMES ", OUT_RES, " anims=", sf.get_animation_names().size())
	quit(0)
