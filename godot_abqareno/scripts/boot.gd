extends ColorRect

const FIRST_LEVEL := "res://scenes/level_1.tscn"
const HUB_SCENE := "res://scenes/tree_of_knowledge.tscn"

@export var version_check_url: String = ""
## Enabled on standalone/Android builds; auto-skipped via feature tags on Steam, itch, and Web.
@export var check_external_updates: bool = true

@onready var retry: Button = $Center/Retry

var _menu_panel: PanelContainer
var _update_panel: PanelContainer
var _target_scene: String = FIRST_LEVEL
var _saved_data: Dictionary = {}


func _ready() -> void:
	LocaleManager.prepare_translations()
	SaveGame.web_restore()
	retry.pressed.connect(func(): _launch(_target_scene))
	_show_splash()
	await get_tree().create_timer(0.6 if OS.has_feature("web") else 1.6).timeout
	if not check_external_updates or OS.has_feature("steam") or OS.has_feature("web") or OS.has_feature("itch"):
		_proceed_after_check()
		return
	var checker := UpdateChecker.new()
	add_child(checker)
	checker.finished.connect(_on_update_checked)
	checker.start_check(version_check_url)


func _show_splash() -> void:
	var logo := TextureRect.new()
	logo.texture = preload("res://assets/brand/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_CENTER)
	logo.offset_left = -170
	logo.offset_top = -260
	logo.offset_right = 170
	logo.offset_bottom = 80
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	var title := Label.new()
	title.text = LocaleManager.tr_pair("الشجرة", "TREE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER)
	title.offset_left = -300
	title.offset_top = 90
	title.offset_right = 300
	title.offset_bottom = 170
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#f4c24d"))
	add_child(title)
	var studio := Label.new()
	studio.text = "Abcareno Studios"
	studio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio.set_anchors_preset(Control.PRESET_CENTER)
	studio.offset_left = -300
	studio.offset_top = 175
	studio.offset_right = 300
	studio.offset_bottom = 220
	studio.add_theme_font_size_override("font_size", 28)
	studio.add_theme_color_override("font_color", Color(1, 0.96, 0.85, 0.85))
	add_child(studio)


func _on_update_checked(info: Dictionary) -> void:
	var status := String(info.get("status", "ok"))
	if status == "forced" or status == "optional":
		_show_update_panel(info, status == "forced")
		return
	_proceed_after_check()


func _proceed_after_check() -> void:
	if _update_panel != null:
		_update_panel.queue_free()
		_update_panel = null
	SaveGame.pending_continue = false
	var completed := SaveGame.get_completed_levels()
	var saved := SaveGame.load_progress()
	var has_progress := not completed.is_empty() or bool(saved.get("has_checkpoint", false))
	_target_scene = HUB_SCENE if has_progress else FIRST_LEVEL
	_launch.call_deferred(_target_scene)


func _show_update_panel(info: Dictionary, forced: bool) -> void:
	_update_panel = PanelContainer.new()
	_update_panel.custom_minimum_size = Vector2(460, 260)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.14, 0.20, 0.96)
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 22
	sb.corner_radius_bottom_right = 22
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color("#f87171") if forced else Color("#fef08a")
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	_update_panel.add_theme_stylebox_override("panel", sb)
	$Center.add_child(_update_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_update_panel.add_child(vbox)

	var title := Label.new()
	title.text = LocaleManager.tr_pair("تحديث إجباري", "Update Required") if forced else LocaleManager.tr_pair("يتوفر تحديث جديد", "Update Available")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#fef08a"))
	vbox.add_child(title)

	var msg := Label.new()
	var msg_ar := String(info.get("message_ar", "يتوفر تحديث جديد للعبة، يرجى التحديث للمتابعة."))
	var msg_en := String(info.get("message_en", "A new game update is available. Please update to continue."))
	msg.text = LocaleManager.tr_pair(msg_ar, msg_en)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.add_theme_font_size_override("font_size", 18)
	msg.add_theme_color_override("font_color", Color("#e2e8f0"))
	vbox.add_child(msg)

	var url := String(info.get("update_url", ""))
	var btn_update := _make_button(LocaleManager.tr_pair("تحديث الآن", "Update Now"), Color("#f4a261"))
	btn_update.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_update.pressed.connect(func():
		if url != "":
			OS.shell_open(url)
	)
	vbox.add_child(btn_update)
	btn_update.grab_focus()

	if not forced:
		var btn_later := _make_button(LocaleManager.tr_pair("لاحقًا", "Later"), Color(0.16, 0.22, 0.30, 0.92))
		btn_later.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_later.pressed.connect(_proceed_after_check)
		vbox.add_child(btn_later)


func _make_button(label_text: String, bg_color: Color) -> Button:
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(260, 56)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_size_override("font_size", 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.corner_radius_top_left = 16
	sb.corner_radius_top_right = 16
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1, 1, 1, 0.30)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_hover := sb.duplicate()
	sb_hover.bg_color = bg_color.lightened(0.16)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_hover)
	return btn


func _build_menu() -> void:
	_menu_panel = PanelContainer.new()
	_menu_panel.custom_minimum_size = Vector2(440, 260)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.14, 0.20, 0.92)
	sb.corner_radius_top_left = 22
	sb.corner_radius_top_right = 22
	sb.corner_radius_bottom_left = 22
	sb.corner_radius_bottom_right = 22
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color("#fef08a")
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	_menu_panel.add_theme_stylebox_override("panel", sb)
	$Center.add_child(_menu_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	_menu_panel.add_child(vbox)

	var title := Label.new()
	title.text = LocaleManager.tr_pair("الشجرة", "TREE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("#fef08a"))
	vbox.add_child(title)

	var subtitle_text: String = String(_saved_data.get("section_title", ""))
	if subtitle_text != "":
		var sub := Label.new()
		sub.text = LocaleManager.tr_text(subtitle_text)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 17)
		sub.add_theme_color_override("font_color", Color("#e2e8f0"))
		vbox.add_child(sub)

	var btn_continue := _make_button(LocaleManager.tr_pair("متابعة اللعب", "Continue"), Color("#f4a261"))
	btn_continue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_continue.pressed.connect(_continue_game)
	vbox.add_child(btn_continue)

	var btn_new := _make_button(LocaleManager.tr_pair("ابدأ من البداية", "New Game"), Color(0.16, 0.22, 0.30, 0.92))
	btn_new.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_new.pressed.connect(_new_game)
	vbox.add_child(btn_new)

	btn_continue.grab_focus()


func _continue_game() -> void:
	var saved_scene: String = String(_saved_data.get("scene_path", FIRST_LEVEL))
	if not SaveGame.is_level_unlocked(saved_scene, TreeOfKnowledge.LEVEL_ORDER):
		_launch(HUB_SCENE)
		return
	SaveGame.pending_continue = true
	_target_scene = saved_scene
	if _menu_panel != null:
		_menu_panel.hide()
	_launch(saved_scene)


func _new_game() -> void:
	SaveGame.clear_save()
	_target_scene = FIRST_LEVEL
	if _menu_panel != null:
		_menu_panel.hide()
	_launch(FIRST_LEVEL)


func _launch(path: String) -> void:
	retry.hide()
	var overlay := preload("res://scripts/level_loader.gd").new()
	get_tree().root.add_child(overlay)
	overlay.failed.connect(_on_failed)
	overlay.start(path)


func _on_failed() -> void:
	get_tree().paused = false
	retry.show()
	retry.grab_focus()
