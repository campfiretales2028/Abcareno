extends CanvasLayer

# Lives under the viewport so the cover stays up through the scene swap.
signal failed
var cover: ColorRect
var bar: ProgressBar
var caption: Label

func start(path: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var tree := get_tree()
	tree.paused = true
	cover = ColorRect.new()
	cover.color = Color("#102e35")
	cover.modulate.a = 0
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	cover.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",18)
	center.add_child(box)
	caption = Label.new()
	caption.text = "جارٍ تحميل المرحلة…"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size",28)
	caption.add_theme_color_override("font_color",Color("#fff1cd"))
	box.add_child(caption)
	bar = ProgressBar.new()
	bar.max_value = 1
	bar.step = 0.001
	bar.custom_minimum_size = Vector2(390,16)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background",_style(Color("#315159")))
	bar.add_theme_stylebox_override("fill",_style(Color("#ffbe60")))
	box.add_child(bar)
	await _fade(1.0)
	if ResourceLoader.load_threaded_request(path,"PackedScene") != OK:
		await _error()
		return
	var progress := []
	while true:
		var status := ResourceLoader.load_threaded_get_status(path,progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			break
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await _error()
			return
		if not progress.is_empty():
			bar.value = maxf(bar.value,0.9*float(progress[0]))
		await tree.process_frame
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	if packed == null:
		await _error()
		return
	# Reserve the last part for instantiation and the first frame.
	await create_tween().tween_property(bar,"value",0.9,0.22).finished
	if tree.change_scene_to_packed(packed) != OK:
		await _error()
		return
	await tree.scene_changed
	await create_tween().tween_property(bar,"value",1.0,0.11).finished
	await _fade(0.0)
	tree.paused = false
	queue_free()

func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	return style

func _fade(alpha: float) -> void:
	await create_tween().tween_property(cover,"modulate:a",alpha,0.23).finished

func _error() -> void:
	caption.text = "تعذّر تحميل المرحلة. حاول مرة أخرى."
	bar.hide()
	await get_tree().create_timer(1.6).timeout
	await _fade(0.0)
	failed.emit()
	queue_free()
