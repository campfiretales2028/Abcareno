extends SceneTree

const CANVAS_SIZE := 256
const TARGET_STAND_H := 196.0
const FOOT_ANCHOR_Y := 244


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

	# Seed 1: border pixels matching soft magenta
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

	# Seed 2: enclosed pure magenta holes (e.g. between arms/legs)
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

	# Flood fill connected soft magenta pixels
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

	# Clear background and feather/despill 1px fringe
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
	var pad := 2
	var fx := maxi(x0, x0 + min_x - pad)
	var fy := maxi(y0, y0 + min_y - pad)
	var fx2 := mini(x1, x0 + max_x + 1 + pad)
	var fy2 := mini(y1, y0 + max_y + 1 + pad)
	return Rect2i(fx, fy, fx2 - fx, fy2 - fy)


func _find_adaptive_splits(img: Image, rows: int, cols: int) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()

	var x_splits := [0]
	var search_x := int(w * 0.055)
	for c in range(1, cols):
		var nom_x := int(round(float(c) * float(w) / float(cols)))
		var best_x := nom_x
		var best_score := 1_000_000_000
		for x in range(maxi(1, nom_x - search_x), mini(w - 1, nom_x + search_x + 1)):
			var cnt := 0
			for y in h:
				if data[(y * w + x) * 4 + 3] > 60:
					cnt += 1
			var score := cnt * 100 + absi(x - nom_x)
			if score < best_score:
				best_score = score
				best_x = x
		x_splits.append(best_x)
	x_splits.append(w)

	var y_splits := [0]
	var search_y := int(h * 0.07)
	for r in range(1, rows):
		var nom_y := int(round(float(r) * float(h) / float(rows)))
		var best_y := nom_y
		var best_score := 1_000_000_000
		for y in range(maxi(1, nom_y - search_y), mini(h - 1, nom_y + search_y + 1)):
			var cnt := 0
			for x in w:
				if data[(y * w + x) * 4 + 3] > 60:
					cnt += 1
			var score := cnt * 100 + absi(y - nom_y)
			if score < best_score:
				best_score = score
				best_y = y
		y_splits.append(best_y)
	y_splits.append(h)

	return {"x": x_splits, "y": y_splits}


func _normalize_to_canvas(cropped: Image, scale_factor: float, anchor: String) -> Image:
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
	var dest_y := FOOT_ANCHOR_Y - dst_h
	if anchor == "top":
		dest_y = 18
	elif anchor == "center":
		dest_y = int(floor(float(CANVAS_SIZE - dst_h) * 0.5))
	canvas.blit_rect(scaled, Rect2i(0, 0, dst_w, dst_h), Vector2i(dest_x, dest_y))
	return canvas


func _run() -> void:
	var cfg_path := OS.get_environment("TEMP").path_join("kid_sheets_cfg.json")
	if not FileAccess.file_exists(cfg_path):
		printerr("FAIL: Missing config ", cfg_path)
		quit(1)
		return

	var json_txt := FileAccess.get_file_as_string(cfg_path)
	var cfg: Variant = JSON.parse_string(json_txt)
	if typeof(cfg) != TYPE_DICTIONARY:
		printerr("FAIL: Invalid JSON config")
		quit(1)
		return

	var out_dir: String = cfg["out_dir"]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var preview_frames: Array[Image] = []

	# 1. Idle frame from existing clean kid_idle.png
	var idle_img := Image.load_from_file(cfg["idle_path"])
	if idle_img == null:
		printerr("FAIL: Could not load idle_path")
		quit(1)
		return
	idle_img.convert(Image.FORMAT_RGBA8)
	var idle_bbox := _find_tight_bbox(idle_img, Rect2i(0, 0, idle_img.get_width(), idle_img.get_height()))
	var idle_crop := idle_img.get_region(idle_bbox)
	var idle_canvas := _normalize_to_canvas(idle_crop, TARGET_STAND_H / maxf(1.0, float(idle_crop.get_height())), "foot")
	idle_canvas.save_png(out_dir.path_join("idle_1.png"))
	preview_frames.append(idle_canvas)
	print("SLICE_OK idle_1 raw=", idle_crop.get_size())

	# 2. Process each sprite sheet
	for sheet in cfg["sheets"]:
		var s_path: String = sheet["path"]
		var rows: int = int(sheet["rows"])
		var cols: int = int(sheet["cols"])
		var names: Array = sheet["names"]
		var anchors: Array = sheet.get("anchors", [])

		var img := Image.load_from_file(s_path)
		if img == null:
			printerr("FAIL: Could not load sheet ", s_path)
			quit(1)
			return
		_chroma_key_and_despill(img)

		var splits := _find_adaptive_splits(img, rows, cols)
		var xs: Array = splits["x"]
		var ys: Array = splits["y"]

		var crops: Array[Image] = []
		var heights: Array[float] = []
		for r in rows:
			for c in cols:
				var cell_rect := Rect2i(xs[c], ys[r], xs[c + 1] - xs[c], ys[r + 1] - ys[r])
				var bbox := _find_tight_bbox(img, cell_rect)
				var crop := img.get_region(bbox)
				crops.append(crop)
				heights.append(float(crop.get_height()))

		# Reference standing height = 75th percentile height in the sheet so crouch/recoil frames stay lower
		var sorted_h := heights.duplicate()
		sorted_h.sort()
		var ref_idx := clampi(int(floor(float(sorted_h.size()) * 0.72)), 0, sorted_h.size() - 1)
		var ref_h := maxf(24.0, float(sorted_h[ref_idx]))
		var scale_factor := TARGET_STAND_H / ref_h

		for i in mini(crops.size(), names.size()):
			var fname: String = str(names[i])
			if fname == "":
				continue
			var anchor := str(anchors[i]) if i < anchors.size() else "foot"
			var canvas := _normalize_to_canvas(crops[i], scale_factor, anchor)
			canvas.save_png(out_dir.path_join(fname + ".png"))
			preview_frames.append(canvas)
			print("SLICE_OK ", fname, " raw=", crops[i].get_size(), " scale=", snapped(scale_factor, 0.001))

	# 3. Export preview contact sheet on mid-teal/sage checkerboard so we can visually inspect alpha & halos
	var p_cols := 8
	var p_rows := int(ceili(float(preview_frames.size()) / float(p_cols)))
	var preview := Image.create(p_cols * CANVAS_SIZE, p_rows * CANVAS_SIZE, false, Image.FORMAT_RGBA8)
	preview.fill(Color("#7c9c78"))
	for y in preview.get_height():
		for x in preview.get_width():
			if ((x / 32) + (y / 32)) % 2 == 1:
				preview.set_pixel(x, y, Color("#6b8b68"))
	for idx in preview_frames.size():
		var px := (idx % p_cols) * CANVAS_SIZE
		var py := (idx / p_cols) * CANVAS_SIZE
		# Draw subtle foot baseline marker across bottom of cell
		for bx in range(px, px + CANVAS_SIZE):
			preview.set_pixel(bx, py + FOOT_ANCHOR_Y, Color("#fde047"))
		preview.blend_rect(preview_frames[idx], Rect2i(0, 0, CANVAS_SIZE, CANVAS_SIZE), Vector2i(px, py))

	var preview_path: String = cfg["preview_path"]
	preview.save_png(preview_path)
	print("PREVIEW_SAVED ", preview_path, " count=", preview_frames.size())
	quit(0)
