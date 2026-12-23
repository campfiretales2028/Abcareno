extends SceneTree

const CANVAS_SIZE := 256
const TARGET_H := 228.0
const BOTTOM_ANCHOR_Y := 248


func _initialize() -> void:
	call_deferred("_run")


func _is_magenta_strict(r: float, g: float, b: float) -> bool:
	return minf(r, b) - g > 0.24 and r > 0.58 and b > 0.58


func _is_magenta_soft(r: float, g: float, b: float) -> bool:
	return minf(r, b) - g > 0.13 and r > 0.36 and b > 0.36


func _chroma_key_and_despill(img: Image) -> void:
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var n := w * h
	var data := img.get_data()

	var is_bg := PackedByteArray()
	is_bg.resize(n)
	is_bg.fill(0)

	var queue := PackedInt32Array()
	queue.resize(n)
	var q_head := 0
	var q_tail := 0

	for x in w:
		for y_val in [0, h - 1]:
			var y: int = int(y_val)
			var idx: int = y * w + x
			var off: int = idx * 4
			var r := float(data[off]) / 255.0
			var g := float(data[off + 1]) / 255.0
			var b := float(data[off + 2]) / 255.0
			if _is_magenta_soft(r, g, b) and is_bg[idx] == 0:
				is_bg[idx] = 1
				queue[q_tail] = idx
				q_tail += 1
	for y in range(1, h - 1):
		for x_val in [0, w - 1]:
			var x: int = int(x_val)
			var idx: int = y * w + x
			var off: int = idx * 4
			var r := float(data[off]) / 255.0
			var g := float(data[off + 1]) / 255.0
			var b := float(data[off + 2]) / 255.0
			if _is_magenta_soft(r, g, b) and is_bg[idx] == 0:
				is_bg[idx] = 1
				queue[q_tail] = idx
				q_tail += 1

	for idx in n:
		if is_bg[idx] == 0:
			var off := idx * 4
			var r := float(data[off]) / 255.0
			var g := float(data[off + 1]) / 255.0
			var b := float(data[off + 2]) / 255.0
			if _is_magenta_strict(r, g, b):
				is_bg[idx] = 1
				queue[q_tail] = idx
				q_tail += 1

	while q_head < q_tail:
		var cur := queue[q_head]
		q_head += 1
		var cx := cur % w
		var cy := cur / w
		if cx > 0:
			var ni := cur - 1
			if is_bg[ni] == 0:
				var o := ni * 4
				if _is_magenta_soft(float(data[o]) / 255.0, float(data[o + 1]) / 255.0, float(data[o + 2]) / 255.0):
					is_bg[ni] = 1
					queue[q_tail] = ni
					q_tail += 1
		if cx + 1 < w:
			var ni := cur + 1
			if is_bg[ni] == 0:
				var o := ni * 4
				if _is_magenta_soft(float(data[o]) / 255.0, float(data[o + 1]) / 255.0, float(data[o + 2]) / 255.0):
					is_bg[ni] = 1
					queue[q_tail] = ni
					q_tail += 1
		if cy > 0:
			var ni := cur - w
			if is_bg[ni] == 0:
				var o := ni * 4
				if _is_magenta_soft(float(data[o]) / 255.0, float(data[o + 1]) / 255.0, float(data[o + 2]) / 255.0):
					is_bg[ni] = 1
					queue[q_tail] = ni
					q_tail += 1
		if cy + 1 < h:
			var ni := cur + w
			if is_bg[ni] == 0:
				var o := ni * 4
				if _is_magenta_soft(float(data[o]) / 255.0, float(data[o + 1]) / 255.0, float(data[o + 2]) / 255.0):
					is_bg[ni] = 1
					queue[q_tail] = ni
					q_tail += 1

	for y in h:
		for x in w:
			var idx := y * w + x
			var o := idx * 4
			if is_bg[idx] == 1:
				data[o] = 0
				data[o + 1] = 0
				data[o + 2] = 0
				data[o + 3] = 0
				continue

			var touches_bg := false
			for dy_v in [-1, 0, 1]:
				var dy: int = int(dy_v)
				for dx_v in [-1, 0, 1]:
					var dx: int = int(dx_v)
					if dx == 0 and dy == 0:
						continue
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						if is_bg[ny * w + nx] == 1:
							touches_bg = true
							break
				if touches_bg:
					break

			var r := float(data[o]) / 255.0
			var g := float(data[o + 1]) / 255.0
			var b := float(data[o + 2]) / 255.0
			var cast := minf(r, b) - g
			if touches_bg or cast > 0.04:
				if cast > 0.03:
					var despill_r := minf(r, g + 0.09)
					var despill_b := minf(b, g + 0.09)
					var strength := 1.0 if touches_bg else clampf((cast - 0.03) / 0.14, 0.0, 1.0)
					r = lerpf(r, despill_r, strength)
					b = lerpf(b, despill_b, strength)
					data[o] = int(clampf(r * 255.0, 0.0, 255.0))
					data[o + 2] = int(clampf(b * 255.0, 0.0, 255.0))
				if touches_bg and cast > 0.06:
					var alpha_mult := clampf(1.0 - (cast - 0.06) / 0.12, 0.15, 0.92)
					data[o + 3] = int(float(data[o + 3]) * alpha_mult)

	img.set_data(w, h, false, Image.FORMAT_RGBA8, data)


func _find_tight_bbox(img: Image, rect: Rect2i) -> Rect2i:
	var w := img.get_width()
	var data := img.get_data()
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := x0 + rect.size.x
	var y1 := y0 + rect.size.y

	var row_counts := PackedInt32Array()
	row_counts.resize(rect.size.y)
	var col_counts := PackedInt32Array()
	col_counts.resize(rect.size.x)

	for y in range(y0, y1):
		var rc := 0
		for x in range(x0, x1):
			var a := data[(y * w + x) * 4 + 3]
			if a > 100:
				rc += 1
				col_counts[x - x0] += 1
		row_counts[y - y0] = rc

	var min_x := rect.size.x
	var max_x := -1
	for cx in rect.size.x:
		if col_counts[cx] >= 2:
			min_x = mini(min_x, cx)
			max_x = maxi(max_x, cx)

	var min_y := rect.size.y
	var max_y := -1
	for cy in rect.size.y:
		if row_counts[cy] >= 2:
			min_y = mini(min_y, cy)
			max_y = maxi(max_y, cy)

	if max_x < min_x or max_y < min_y:
		return rect
	var pad := 3
	var fx := maxi(x0, x0 + min_x - pad)
	var fy := maxi(y0, y0 + min_y - pad)
	var fx2 := mini(x1, x0 + max_x + 1 + pad)
	var fy2 := mini(y1, y0 + max_y + 1 + pad)
	return Rect2i(fx, fy, fx2 - fx, fy2 - fy)


func _normalize_to_canvas(cropped: Image, scale_factor: float) -> Image:
	var cw := cropped.get_width()
	var ch := cropped.get_height()
	var s := scale_factor
	if float(ch) * s > 236.0:
		s = 236.0 / float(ch)
	if float(cw) * s > 240.0:
		s = minf(s, 240.0 / float(cw))

	var dst_w := maxi(4, int(round(float(cw) * s)))
	var dst_h := maxi(4, int(round(float(ch) * s)))
	var scaled := cropped.duplicate() as Image
	scaled.resize(dst_w, dst_h, Image.INTERPOLATE_LANCZOS)

	var canvas := Image.create(CANVAS_SIZE, CANVAS_SIZE, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var dest_x := int(floor(float(CANVAS_SIZE - dst_w) * 0.5))
	var dest_y := maxi(8, BOTTOM_ANCHOR_Y - dst_h)
	canvas.blit_rect(scaled, Rect2i(0, 0, dst_w, dst_h), Vector2i(dest_x, dest_y))
	return canvas


func _run() -> void:
	var sheet_abs := ProjectSettings.globalize_path("res://assets/sprites/mentor/mentor_sheet_raw.jpg")
	if not FileAccess.file_exists(sheet_abs):
		printerr("FAIL: Missing raw sheet ", sheet_abs)
		quit(1)
		return

	var img := Image.load_from_file(sheet_abs)
	if img == null:
		printerr("FAIL: Could not load raw sheet ", sheet_abs)
		quit(1)
		return

	_chroma_key_and_despill(img)

	var w := img.get_width()
	var h := img.get_height()
	var mid_x := w / 2
	var mid_y := h / 2

	var cells := [
		{"name": "idle", "rect": Rect2i(0, 0, mid_x, mid_y)},
		{"name": "talk_mid", "rect": Rect2i(mid_x, 0, w - mid_x, mid_y)},
		{"name": "talk_open", "rect": Rect2i(0, mid_y, mid_x, h - mid_y)},
		{"name": "smile_nod", "rect": Rect2i(mid_x, mid_y, w - mid_x, h - mid_y)},
	]

	var crops: Array[Image] = []
	var max_h := 24.0
	for cell in cells:
		var bbox := _find_tight_bbox(img, cell["rect"] as Rect2i)
		var crop := img.get_region(bbox)
		crops.append(crop)
		max_h = maxf(max_h, float(crop.get_height()))

	var scale_factor := TARGET_H / max_h
	var out_dir := ProjectSettings.globalize_path("res://assets/sprites/mentor")
	DirAccess.make_dir_recursive_absolute(out_dir)

	for i in cells.size():
		var fname: String = str(cells[i]["name"])
		var canvas := _normalize_to_canvas(crops[i], scale_factor)
		var out_path := out_dir.path_join(fname + ".png")
		canvas.save_png(out_path)
		print("MENTOR_SLICE_OK ", fname, " raw=", crops[i].get_size(), " scale=", snapped(scale_factor, 0.001))

	quit(0)
