@tool
extends EditorPlugin

const PORT := 6060
const MAX_REQUEST_AGE_MS := 4000

var _server: TCPServer = TCPServer.new()
var _clients: Array[Dictionary] = []
var _is_listening: bool = false

var _dock: VBoxContainer
var _status_label: Label
var _toggle_btn: Button
var _log_box: TextEdit

# In-Editor AGY Chat UI & runner state
var _chat_history: RichTextLabel
var _chat_input: TextEdit
var _send_btn: Button
var _ctx_check: CheckBox
var _cont_check: CheckBox
var _auto_approve_check: CheckBox
var _chat_status_lbl: Label
var _chat_thread: Thread = null
var _chat_busy: bool = false
var _has_chat_session: bool = false
var _agy_cli_path: String = ""

# Interactive 2D Terrain Spline Gizmo state
var _edited_terrain: Node2D = null
var _drag_idx: int = -1
var _hover_idx: int = -1
var _drag_start_pts: PackedVector2Array = PackedVector2Array()


func _enter_tree() -> void:
	_build_dock()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)
	_start_server()


func _exit_tree() -> void:
	if _chat_thread != null and _chat_thread.is_started():
		_chat_thread.wait_to_finish()
	_chat_thread = null
	_stop_server()
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _build_dock() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "AGY Bridge"
	_dock.custom_minimum_size = Vector2(280, 420)
	_dock.add_theme_constant_override("separation", 6)

	var header := Label.new()
	header.text = "Antigravity (AGY)"
	header.add_theme_font_size_override("font_size", 15)
	_dock.add_child(header)

	_status_label = Label.new()
	_status_label.text = "Starting..."
	_dock.add_child(_status_label)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 6)
	_dock.add_child(row1)

	_toggle_btn = Button.new()
	_toggle_btn.text = "Stop Bridge"
	_toggle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_toggle_btn.pressed.connect(_on_toggle_pressed)
	row1.add_child(_toggle_btn)

	var btn_reload := Button.new()
	btn_reload.text = "Reload"
	btn_reload.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reload.pressed.connect(func(): _handle_scene_reload())
	row1.add_child(btn_reload)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	_dock.add_child(row2)

	var btn_shot := Button.new()
	btn_shot.text = "Screenshot"
	btn_shot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_shot.pressed.connect(func(): _handle_screenshot({}))
	row2.add_child(btn_shot)

	var btn_play := Button.new()
	btn_play.text = "Play"
	btn_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_play.pressed.connect(func(): _handle_play({"mode": "current"}))
	row2.add_child(btn_play)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dock.add_child(tabs)

	# --- Tab 1: AGY Chat ---
	var chat_tab := VBoxContainer.new()
	chat_tab.name = "Chat"
	chat_tab.add_theme_constant_override("separation", 6)
	tabs.add_child(chat_tab)

	_chat_status_lbl = Label.new()
	_chat_status_lbl.text = "Checking agy CLI..."
	chat_tab.add_child(_chat_status_lbl)

	_chat_history = RichTextLabel.new()
	_chat_history.bbcode_enabled = true
	_chat_history.scroll_following = true
	_chat_history.selection_enabled = true
	_chat_history.fit_content = false
	_chat_history.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_history.custom_minimum_size = Vector2(0, 220)
	chat_tab.add_child(_chat_history)

	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 4)
	chat_tab.add_child(opt_row)

	_ctx_check = CheckBox.new()
	_ctx_check.text = "Scene Context"
	_ctx_check.button_pressed = true
	opt_row.add_child(_ctx_check)

	_cont_check = CheckBox.new()
	_cont_check.text = "Continue"
	_cont_check.button_pressed = true
	opt_row.add_child(_cont_check)

	var opt_row2 := HBoxContainer.new()
	opt_row2.add_theme_constant_override("separation", 6)
	chat_tab.add_child(opt_row2)

	_auto_approve_check = CheckBox.new()
	_auto_approve_check.text = "Auto-approve"
	_auto_approve_check.button_pressed = false
	_auto_approve_check.tooltip_text = "Opt-in: pass --dangerously-skip-permissions to agy in headless mode so it can run commands/edits without interactive prompts"
	opt_row2.add_child(_auto_approve_check)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_row2.add_child(spacer)

	var btn_new := Button.new()
	btn_new.text = "New Chat"
	btn_new.pressed.connect(_on_new_chat)
	opt_row2.add_child(btn_new)

	_chat_input = TextEdit.new()
	_chat_input.placeholder_text = "Chat with AGY... (Enter to send, Shift+Enter for newline)"
	_chat_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_chat_input.custom_minimum_size = Vector2(0, 68)
	_chat_input.gui_input.connect(_on_chat_input_gui)
	chat_tab.add_child(_chat_input)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	chat_tab.add_child(act_row)

	_send_btn = Button.new()
	_send_btn.text = "Send to AGY"
	_send_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_send_btn.pressed.connect(_on_chat_send)
	act_row.add_child(_send_btn)

	var btn_refresh := Button.new()
	btn_refresh.text = "Refresh CLI"
	btn_refresh.pressed.connect(_refresh_cli_status)
	act_row.add_child(btn_refresh)

	# --- Tab 2: Bridge Log ---
	var log_tab := VBoxContainer.new()
	log_tab.name = "Bridge Log"
	log_tab.add_theme_constant_override("separation", 6)
	tabs.add_child(log_tab)

	var log_lbl := Label.new()
	log_lbl.text = "Recent Commands:"
	log_tab.add_child(log_lbl)

	_log_box = TextEdit.new()
	_log_box.editable = false
	_log_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_box.custom_minimum_size = Vector2(0, 140)
	log_tab.add_child(_log_box)

	_refresh_cli_status()
	_append_chat("AGY", "Ready! Type a message below to chat with Antigravity directly from Godot Editor.", "#86efac")


func _append_log(msg: String) -> void:
	if _log_box == null:
		return
	var stamp := Time.get_time_string_from_system()
	var lines := _log_box.text.split("\n", false)
	lines.append("[%s] %s" % [stamp, msg])
	if lines.size() > 30:
		lines = lines.slice(lines.size() - 30)
	_log_box.text = "\n".join(lines)
	_log_box.scroll_vertical = _log_box.get_line_count()


func _update_status_ui() -> void:
	if _status_label == null or _toggle_btn == null:
		return
	if _is_listening:
		_status_label.text = "Listening on 127.0.0.1:%d" % PORT
		_status_label.modulate = Color("#86efac")
		_toggle_btn.text = "Stop Bridge"
	else:
		_status_label.text = "Stopped"
		_status_label.modulate = Color("#fca5a5")
		_toggle_btn.text = "Start Bridge"


func _on_toggle_pressed() -> void:
	if _is_listening:
		_stop_server()
	else:
		_start_server()


func _escape_bbcode(text: String) -> String:
	return text.replace("[", "[lb]")


func _append_chat(sender: String, body: String, color_hex: String = "#e2e8f0") -> void:
	if _chat_history == null:
		return
	var line := "[b][color=%s]%s:[/color][/b] %s\n\n" % [color_hex, _escape_bbcode(sender), _escape_bbcode(body)]
	_chat_history.append_text(line)


func _find_agy_cli() -> String:
	var candidates := PackedStringArray([
		OS.get_environment("LOCALAPPDATA").path_join("agy").path_join("bin").path_join("agy.exe"),
		OS.get_environment("USERPROFILE").path_join(".local").path_join("bin").path_join("agy.exe"),
		OS.get_environment("APPDATA").path_join("npm").path_join("agy.cmd"),
		OS.get_environment("APPDATA").path_join("npm").path_join("agy.exe")
	])
	for p in candidates:
		if p != "" and FileAccess.file_exists(p):
			return p

	var out: Array = []
	var code := OS.execute("where.exe", ["agy"], out, true)
	if code == 0 and out.size() > 0:
		var lines := String(out[0]).split("\n", false)
		for ln in lines:
			var cand := ln.strip_edges()
			if cand != "" and FileAccess.file_exists(cand):
				return cand
	return ""


func _refresh_cli_status() -> void:
	_agy_cli_path = _find_agy_cli()
	if _chat_status_lbl == null:
		return
	if _agy_cli_path != "":
		_chat_status_lbl.text = "agy CLI ready"
		_chat_status_lbl.modulate = Color("#86efac")
	else:
		_chat_status_lbl.text = "agy CLI not installed"
		_chat_status_lbl.modulate = Color("#fcd34d")


func _on_new_chat() -> void:
	if _chat_busy:
		return
	_has_chat_session = false
	if _chat_history != null:
		_chat_history.clear()
		_append_chat("AGY", "Started a fresh chat session.", "#86efac")


func _on_chat_input_gui(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and (kev.keycode == KEY_ENTER or kev.keycode == KEY_KP_ENTER) and not kev.shift_pressed:
			get_viewport().set_input_as_handled()
			_on_chat_send()


func _get_workspace_dir() -> String:
	var proj_dir := ProjectSettings.globalize_path("res://").rstrip("/\\")
	var parent_dir := proj_dir.get_base_dir()
	if parent_dir != "" and DirAccess.dir_exists_absolute(parent_dir):
		return parent_dir
	return proj_dir


func _build_context_prefix() -> String:
	if _ctx_check == null or not _ctx_check.button_pressed:
		return ""
	var root := EditorInterface.get_edited_scene_root()
	var scene_str := root.scene_file_path if (root != null and root.scene_file_path != "") else "none"
	var sel_names: PackedStringArray = PackedStringArray()
	var sel := EditorInterface.get_selection()
	if sel != null and root != null:
		for n in sel.get_selected_nodes():
			if n is Node and (root.is_ancestor_of(n) or n == root):
				sel_names.append("." if n == root else str(root.get_path_to(n)))
	var sel_str := ", ".join(sel_names) if sel_names.size() > 0 else "none"
	return "[Godot Editor Context | Scene: %s | Selected: %s | AGY Bridge live on http://127.0.0.1:%d]\n\n" % [scene_str, sel_str, PORT]


func _on_chat_send() -> void:
	if _chat_busy or _chat_input == null:
		return
	var msg := _chat_input.text.strip_edges()
	if msg == "":
		return

	if _agy_cli_path == "":
		_refresh_cli_status()
	if _agy_cli_path == "":
		_append_chat("You", msg, "#93c5fd")
		_chat_input.text = ""
		_append_chat(
			"AGY Setup",
			"Antigravity CLI (agy) is not installed yet.\n1. Open PowerShell and run:\nirm https://antigravity.google/cli/install.ps1 | iex\n2. Run `agy` once to sign in.\n3. Click [Refresh CLI] below and resend your message.",
			"#fcd34d"
		)
		return

	var full_prompt := _build_context_prefix() + msg
	var use_continue := _has_chat_session and _cont_check != null and _cont_check.button_pressed

	var tmp_dir := OS.get_environment("TEMP")
	if tmp_dir == "":
		tmp_dir = OS.get_user_data_dir()
	var req_tmp := tmp_dir.path_join("agy_godot_chat_req.json")
	var out_tmp := tmp_dir.path_join("agy_godot_chat_out.txt")
	var runner_tmp := tmp_dir.path_join("agy_godot_run_chat.ps1")

	if FileAccess.file_exists(out_tmp):
		DirAccess.remove_absolute(out_tmp)

	var runner_src := ProjectSettings.globalize_path("res://addons/agy_editor_bridge/run_agy_chat.ps1")
	var runner_bytes := FileAccess.get_file_as_bytes(runner_src)
	if runner_bytes.is_empty():
		_append_chat("Error", "Missing runner script: res://addons/agy_editor_bridge/run_agy_chat.ps1", "#fca5a5")
		return
	var rf := FileAccess.open(runner_tmp, FileAccess.WRITE)
	if rf == null:
		_append_chat("Error", "Could not write runner to TEMP.", "#fca5a5")
		return
	rf.store_buffer(runner_bytes)
	rf.close()

	var use_auto := _auto_approve_check != null and _auto_approve_check.button_pressed
	var payload := {
		"agy_exe": _agy_cli_path,
		"work_dir": _get_workspace_dir(),
		"prompt": full_prompt,
		"continue": use_continue,
		"auto_approve": use_auto,
		"output_file": out_tmp
	}
	var jf := FileAccess.open(req_tmp, FileAccess.WRITE)
	if jf == null:
		_append_chat("Error", "Could not write request JSON to TEMP.", "#fca5a5")
		return
	jf.store_string(JSON.stringify(payload))
	jf.close()

	_append_chat("You", msg, "#93c5fd")
	_chat_input.text = ""
	_chat_busy = true
	if _send_btn != null:
		_send_btn.disabled = true
		_send_btn.text = "Thinking..."
	_append_log("Chat -> AGY (%d chars)" % msg.length())

	_chat_thread = Thread.new()
	_chat_thread.start(_run_chat_worker.bind(runner_tmp, req_tmp, out_tmp))


func _run_chat_worker(runner_tmp: String, req_tmp: String, out_tmp: String) -> void:
	var out: Array = []
	var code := OS.execute(
		"powershell.exe",
		["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", runner_tmp, "-RequestFile", req_tmp],
		out,
		true
	)
	var reply := ""
	if FileAccess.file_exists(out_tmp):
		reply = FileAccess.get_file_as_string(out_tmp).strip_edges()
	if reply == "" and out.size() > 0:
		reply = String(out[0]).strip_edges()
	call_deferred("_on_chat_finished", code, reply)


func _on_chat_finished(exit_code: int, reply: String) -> void:
	if _chat_thread != null and _chat_thread.is_started():
		_chat_thread.wait_to_finish()
	_chat_thread = null
	_chat_busy = false
	if _send_btn != null:
		_send_btn.disabled = false
		_send_btn.text = "Send to AGY"

	if exit_code == 0:
		_has_chat_session = true
		var display_reply := reply if reply != "" else "(No text output returned)"
		var lower_ok := display_reply.to_lower()
		if lower_ok.contains("permissions.allow") or lower_ok.contains("auto-denied"):
			display_reply += "\n\nTip: Either configure allow rules via `agy` -> /permissions (settings.json), or check [Auto-approve] below to pass --dangerously-skip-permissions."
		_append_chat("AGY", display_reply, "#86efac")
		var fs := EditorInterface.get_resource_filesystem()
		if fs != null:
			fs.scan()
	else:
		var msg := reply if reply != "" else "agy exited with code %d" % exit_code
		var lower := msg.to_lower()
		if lower.contains("auth") or lower.contains("login") or lower.contains("sign in"):
			msg += "\n\nTip: Run `agy` once in PowerShell to complete sign-in, then try again."
		elif lower.contains("permissions.allow") or lower.contains("auto-denied"):
			msg += "\n\nTip: Either configure allow rules via `agy` -> /permissions (settings.json), or check [Auto-approve] below to pass --dangerously-skip-permissions."
		_append_chat("AGY Error (%d)" % exit_code, msg, "#fca5a5")


func _start_server() -> void:
	if _is_listening:
		return
	var err := _server.listen(PORT, "127.0.0.1")
	if err == OK:
		_is_listening = true
		_append_log("Listening on 127.0.0.1:%d" % PORT)
	else:
		_is_listening = false
		_append_log("Failed to bind port %d (err=%d)" % [PORT, err])
	_update_status_ui()


func _stop_server() -> void:
	for c in _clients:
		var peer: StreamPeerTCP = c["peer"]
		peer.disconnect_from_host()
	_clients.clear()
	if _is_listening:
		_server.stop()
		_is_listening = false
		_append_log("Bridge stopped")
	_update_status_ui()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint() or not _is_listening:
		return

	while _server.is_connection_available():
		var peer := _server.take_connection()
		if peer != null:
			peer.set_no_delay(true)
			_clients.append({
				"peer": peer,
				"buf": PackedByteArray(),
				"started": Time.get_ticks_msec()
			})

	var now := Time.get_ticks_msec()
	for i in range(_clients.size() - 1, -1, -1):
		var c := _clients[i]
		var peer: StreamPeerTCP = c["peer"]
		peer.poll()
		var status := peer.get_status()
		if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
			_clients.remove_at(i)
			continue

		var avail := peer.get_available_bytes()
		if avail > 0:
			var res := peer.get_partial_data(avail)
			if res[0] == OK:
				var chunk: PackedByteArray = res[1]
				var buf: PackedByteArray = c["buf"]
				buf.append_array(chunk)
				c["buf"] = buf

		var req := _try_parse_http(c["buf"])
		if req.has("complete") and req["complete"]:
			var resp := _route_request(req["method"], req["path"], req["body"])
			_send_http(peer, int(resp.get("code", 200)), resp.get("data", {}))
			peer.disconnect_from_host()
			_clients.remove_at(i)
		elif now - int(c["started"]) > MAX_REQUEST_AGE_MS:
			peer.disconnect_from_host()
			_clients.remove_at(i)


func _try_parse_http(buf: PackedByteArray) -> Dictionary:
	if buf.size() < 4:
		return {"complete": false}
	var text := buf.get_string_from_utf8()
	var header_end := text.find("\r\n\r\n")
	if header_end == -1:
		return {"complete": false}

	var header_block := text.substr(0, header_end)
	var lines := header_block.split("\r\n")
	if lines.is_empty():
		return {"complete": false}

	var req_parts := lines[0].split(" ")
	if req_parts.size() < 2:
		return {"complete": false}
	var method := req_parts[0].to_upper()
	var raw_path := req_parts[1]
	var q_idx := raw_path.find("?")
	var path := raw_path.substr(0, q_idx) if q_idx != -1 else raw_path

	var content_len := 0
	for k in range(1, lines.size()):
		var colon := lines[k].find(":")
		if colon != -1:
			var h_name := lines[k].substr(0, colon).strip_edges().to_lower()
			if h_name == "content-length":
				content_len = int(lines[k].substr(colon + 1).strip_edges())

	var header_bytes := header_block.to_utf8_buffer().size() + 4
	if buf.size() < header_bytes + content_len:
		return {"complete": false}

	var body_bytes := buf.slice(header_bytes, header_bytes + content_len)
	return {
		"complete": true,
		"method": method,
		"path": path,
		"body": body_bytes.get_string_from_utf8()
	}


func _send_http(peer: StreamPeerTCP, code: int, payload: Dictionary) -> void:
	var reason := "OK" if code == 200 else ("Bad Request" if code == 400 else "Not Found")
	var json_str := JSON.stringify(payload)
	var body_bytes := json_str.to_utf8_buffer()
	var headers := "HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\nAccess-Control-Allow-Origin: *\r\nConnection: close\r\n\r\n" % [
		code, reason, body_bytes.size()
	]
	peer.put_data(headers.to_utf8_buffer())
	if body_bytes.size() > 0:
		peer.put_data(body_bytes)


func _route_request(method: String, path: String, body_str: String) -> Dictionary:
	_append_log("%s %s" % [method, path])
	var body := {}
	if body_str.strip_edges() != "":
		var parsed = JSON.parse_string(body_str)
		if parsed is Dictionary:
			body = parsed
		else:
			return {"code": 400, "data": {"ok": false, "error": "Invalid JSON body"}}

	if method == "GET" and path == "/status":
		return {"code": 200, "data": _handle_status()}
	if method == "GET" and path == "/scene/tree":
		return {"code": 200, "data": _handle_scene_tree()}
	if method == "POST" and path == "/scene/open":
		return {"code": 200, "data": _handle_scene_open(body)}
	if method == "POST" and path == "/scene/save":
		return {"code": 200, "data": _handle_scene_save()}
	if method == "POST" and path == "/scene/reload":
		return {"code": 200, "data": _handle_scene_reload()}
	if method == "POST" and path == "/node/create":
		return {"code": 200, "data": _handle_node_create(body)}
	if method == "POST" and path == "/node/update":
		return {"code": 200, "data": _handle_node_update(body)}
	if method == "POST" and path == "/node/delete":
		return {"code": 200, "data": _handle_node_delete(body)}
	if method == "POST" and path == "/editor/screenshot":
		return {"code": 200, "data": _handle_screenshot(body)}
	if method == "POST" and path == "/editor/play":
		return {"code": 200, "data": _handle_play(body)}
	if method == "POST" and path == "/editor/stop":
		return {"code": 200, "data": _handle_stop()}

	return {"code": 404, "data": {"ok": false, "error": "Unknown route: %s %s" % [method, path]}}


func _handle_status() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	var selected_paths: Array = []
	var sel := EditorInterface.get_selection()
	if sel != null and root != null:
		for n in sel.get_selected_nodes():
			if n is Node and root.is_ancestor_of(n) or n == root:
				selected_paths.append(str(root.get_path_to(n)))
	return {
		"ok": true,
		"godot_version": Engine.get_version_info().get("string", "4.x"),
		"port": PORT,
		"scene_path": root.scene_file_path if root != null else "",
		"root_name": root.name if root != null else "",
		"selected": selected_paths,
		"is_playing": EditorInterface.is_playing_scene()
	}


func _handle_scene_tree() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"ok": false, "error": "No scene currently open in editor"}
	return {"ok": true, "scene_path": root.scene_file_path, "tree": _serialize_node(root, root)}


func _serialize_node(node: Node, root: Node) -> Dictionary:
	var script_path := ""
	var scr = node.get_script()
	if scr is Script:
		script_path = (scr as Script).resource_path

	var props := {}
	if node is Node2D:
		var n2d := node as Node2D
		props["position"] = _serialize_value(n2d.position)
		props["rotation"] = n2d.rotation
		props["scale"] = _serialize_value(n2d.scale)

	for p in node.get_property_list():
		var usage := int(p.get("usage", 0))
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_EDITOR) != 0:
			var pname := String(p["name"])
			props[pname] = _serialize_value(node.get(pname))

	var children: Array = []
	for ch in node.get_children():
		if ch.owner == root or ch.owner == null:
			children.append(_serialize_node(ch, root))

	return {
		"name": String(node.name),
		"path": "." if node == root else str(root.get_path_to(node)),
		"class": node.get_class(),
		"script": script_path,
		"properties": props,
		"children": children
	}


func _handle_scene_open(body: Dictionary) -> Dictionary:
	var path := String(body.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return {"ok": false, "error": "Scene not found: %s" % path}
	EditorInterface.open_scene_from_path(path)
	return {"ok": true, "opened": path}


func _handle_scene_save() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"ok": false, "error": "No scene open to save"}
	var err := EditorInterface.save_scene()
	return {"ok": err == OK, "error_code": err, "scene_path": root.scene_file_path}


func _handle_scene_reload() -> Dictionary:
	var fs := EditorInterface.get_resource_filesystem()
	if fs != null:
		fs.scan()
	var root := EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path == "":
		return {"ok": false, "error": "No saved scene open to reload"}
	var spath := root.scene_file_path
	EditorInterface.reload_scene_from_path(spath)
	return {"ok": true, "reloaded": spath}


func _resolve_node(root: Node, rel_path: String) -> Node:
	if rel_path == "" or rel_path == ".":
		return root
	return root.get_node_or_null(NodePath(rel_path))


func _handle_node_create(body: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"ok": false, "error": "No scene currently open"}
	var parent_path := String(body.get("parent", "."))
	var parent := _resolve_node(root, parent_path)
	if parent == null:
		return {"ok": false, "error": "Parent not found: %s" % parent_path}

	var type_name := String(body.get("type", "Node2D"))
	if not ClassDB.class_exists(type_name) or not ClassDB.can_instantiate(type_name):
		return {"ok": false, "error": "Cannot instantiate class: %s" % type_name}

	var inst := ClassDB.instantiate(type_name)
	if not (inst is Node):
		return {"ok": false, "error": "Class is not a Node: %s" % type_name}
	var new_node := inst as Node

	var node_name := String(body.get("name", type_name))
	new_node.name = node_name

	var script_path := String(body.get("script", ""))
	if script_path != "":
		if not ResourceLoader.exists(script_path):
			new_node.free()
			return {"ok": false, "error": "Script not found: %s" % script_path}
		new_node.set_script(load(script_path))

	var props: Dictionary = body.get("properties", {}) if body.get("properties") is Dictionary else {}
	for k in props.keys():
		var cur_val = new_node.get(StringName(k))
		new_node.set(StringName(k), _deserialize_value(props[k], cur_val))

	var ur := get_undo_redo()
	ur.create_action("AGY: Create %s" % node_name, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(parent, "add_child", new_node, true)
	ur.add_do_property(new_node, "owner", root)
	ur.add_do_reference(new_node)
	ur.add_undo_method(parent, "remove_child", new_node)
	ur.commit_action()

	return {"ok": true, "path": str(root.get_path_to(new_node))}


func _handle_node_update(body: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"ok": false, "error": "No scene currently open"}
	var target_path := String(body.get("path", ""))
	var target := _resolve_node(root, target_path)
	if target == null:
		return {"ok": false, "error": "Node not found: %s" % target_path}

	var props: Dictionary = body.get("properties", {}) if body.get("properties") is Dictionary else {}
	if props.is_empty():
		return {"ok": false, "error": "No properties provided"}

	var ur := get_undo_redo()
	ur.create_action("AGY: Update %s" % target.name, UndoRedo.MERGE_DISABLE, root)
	var updated_keys: Array = []
	for k in props.keys():
		var sname := StringName(k)
		var old_val = target.get(sname)
		var new_val = _deserialize_value(props[k], old_val)
		ur.add_do_property(target, sname, new_val)
		ur.add_undo_property(target, sname, old_val)
		updated_keys.append(String(k))
	if target is CanvasItem:
		ur.add_do_method(target, "queue_redraw")
		ur.add_undo_method(target, "queue_redraw")
	ur.commit_action()
	if _edited_terrain != null:
		update_overlays()

	return {"ok": true, "path": target_path, "updated": updated_keys}


func _handle_node_delete(body: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return {"ok": false, "error": "No scene currently open"}
	var target_path := String(body.get("path", ""))
	var target := _resolve_node(root, target_path)
	if target == null or target == root:
		return {"ok": false, "error": "Cannot delete node: %s" % target_path}
	var parent := target.get_parent()
	if parent == null:
		return {"ok": false, "error": "Node has no parent"}

	var ur := get_undo_redo()
	ur.create_action("AGY: Delete %s" % target.name, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(parent, "remove_child", target)
	ur.add_undo_method(parent, "add_child", target, true)
	ur.add_undo_property(target, "owner", root)
	ur.add_undo_reference(target)
	ur.commit_action()

	return {"ok": true, "deleted": target_path}


func _handle_screenshot(body: Dictionary) -> Dictionary:
	var out_res := String(body.get("out_path", "res://.agy_viewport.png"))
	var vp := EditorInterface.get_editor_viewport_2d()
	if vp == null:
		return {"ok": false, "error": "2D Editor viewport unavailable"}
	var tex := vp.get_texture()
	if tex == null:
		return {"ok": false, "error": "Viewport texture unavailable"}
	var img := tex.get_image()
	if img == null:
		return {"ok": false, "error": "Failed to capture viewport image"}
	var err := img.save_png(out_res)
	var abs_path := ProjectSettings.globalize_path(out_res)
	_append_log("Screenshot -> %s" % out_res)
	return {"ok": err == OK, "res_path": out_res, "abs_path": abs_path, "size": [img.get_width(), img.get_height()]}


func _handle_play(body: Dictionary) -> Dictionary:
	var mode := String(body.get("mode", "current"))
	if mode == "main":
		EditorInterface.play_main_scene()
	else:
		EditorInterface.play_current_scene()
	return {"ok": true, "mode": mode}


func _handle_stop() -> Dictionary:
	EditorInterface.stop_playing_scene()
	return {"ok": true}


func _serialize_value(val: Variant) -> Variant:
	if val is Vector2:
		var v: Vector2 = val
		return {"__type": "Vector2", "x": v.x, "y": v.y}
	if val is Vector3:
		var v3: Vector3 = val
		return {"__type": "Vector3", "x": v3.x, "y": v3.y, "z": v3.z}
	if val is Color:
		var c: Color = val
		return {"__type": "Color", "r": c.r, "g": c.g, "b": c.b, "a": c.a, "html": "#" + c.to_html()}
	if val is Rect2:
		var r: Rect2 = val
		return {"__type": "Rect2", "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y}
	if val is NodePath:
		return {"__type": "NodePath", "path": str(val)}
	if val is PackedVector2Array:
		var arr: Array = []
		for pt in (val as PackedVector2Array):
			arr.append({"x": pt.x, "y": pt.y})
		return {"__type": "PackedVector2Array", "points": arr}
	if val is Object:
		return str(val)
	return val


func _deserialize_value(raw: Variant, template: Variant) -> Variant:
	if raw is Dictionary:
		var d: Dictionary = raw
		var t := String(d.get("__type", ""))
		if t == "Vector2" or (t == "" and template is Vector2 and d.has("x") and d.has("y")):
			return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
		if t == "Vector3" or (t == "" and template is Vector3):
			return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
		if t == "Color" or (t == "" and template is Color):
			if d.has("html"):
				return Color(String(d["html"]))
			return Color(float(d.get("r", 1.0)), float(d.get("g", 1.0)), float(d.get("b", 1.0)), float(d.get("a", 1.0)))
		if t == "Rect2":
			return Rect2(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("w", 0.0)), float(d.get("h", 0.0)))
		if t == "NodePath":
			return NodePath(String(d.get("path", "")))
		if t == "PackedVector2Array" and d.has("points"):
			var pva := PackedVector2Array()
			for item in d["points"]:
				if item is Dictionary:
					pva.append(Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0))))
			return pva
	if raw is Array and template is Vector2 and (raw as Array).size() >= 2:
		return Vector2(float(raw[0]), float(raw[1]))
	if raw is String and template is Color:
		return Color(raw)
	if raw is String and template is NodePath:
		return NodePath(raw)
	return raw


# ==============================================================================
# Interactive 2D Viewport Terrain Spline Handles (RollingTerrain)
# ==============================================================================
func _handles(object: Object) -> bool:
	if object is Node2D:
		var scr = (object as Node).get_script()
		if scr is Script and (scr as Script).resource_path.ends_with("rolling_terrain.gd"):
			return true
	return false


func _edit(object: Object) -> void:
	_edited_terrain = object as Node2D if _handles(object) else null
	_drag_idx = -1
	_hover_idx = -1
	update_overlays()


func _get_terrain_points() -> PackedVector2Array:
	if _edited_terrain == null or not is_instance_valid(_edited_terrain):
		return PackedVector2Array()
	var val = _edited_terrain.get("control_points")
	return val if val is PackedVector2Array else PackedVector2Array()


func _forward_canvas_draw_over_viewport(viewport_control: Control) -> void:
	if _edited_terrain == null or not is_instance_valid(_edited_terrain):
		return
	var pts := _get_terrain_points()
	if pts.is_empty():
		return

	var xform := _edited_terrain.get_viewport_transform() * _edited_terrain.get_global_transform()
	var screen_pts := PackedVector2Array()
	for pt in pts:
		screen_pts.append(xform * pt)

	# Connecting guide polyline across control points
	if screen_pts.size() >= 2:
		for i in range(screen_pts.size() - 1):
			viewport_control.draw_dashed_line(screen_pts[i], screen_pts[i + 1], Color(0.99, 0.94, 0.54, 0.65), 2.0, 6.0)

	# Draggable handle circles + index labels
	var font := viewport_control.get_theme_default_font()
	for i in screen_pts.size():
		var sp := screen_pts[i]
		var active := (i == _drag_idx or i == _hover_idx)
		var r := 10.0 if active else 7.5
		var fill := Color("#fde047") if active else Color("#fef9c3")
		viewport_control.draw_circle(sp, r + 2.0, Color(0.08, 0.12, 0.10, 0.75))
		viewport_control.draw_circle(sp, r, fill)
		viewport_control.draw_arc(sp, r, 0.0, TAU, 20, Color("#1e293b"), 2.0, true)
		if font != null:
			viewport_control.draw_string(font, sp + Vector2(10.0, -8.0), str(i), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fef9c3"))

	# Compact usage banner in top-left of 2D viewport
	if font != null:
		var banner_rect := Rect2(12, 12, 540, 28)
		viewport_control.draw_rect(banner_rect, Color(0.07, 0.11, 0.14, 0.80), true)
		viewport_control.draw_rect(banner_rect, Color(0.99, 0.88, 0.38, 0.65), false, 1.5)
		viewport_control.draw_string(font, Vector2(22, 31), "Terrain Spline: Drag handle to sculpt | Double-click to add point | Right-click handle to remove", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#fef9c3"))


func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if _edited_terrain == null or not is_instance_valid(_edited_terrain):
		return false
	var pts := _get_terrain_points()
	if pts.is_empty():
		return false

	var xform := _edited_terrain.get_viewport_transform() * _edited_terrain.get_global_transform()
	var inv := xform.affine_inverse()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mpos := mb.position

		# Find nearest handle within 14 screen pixels
		var hit_idx := -1
		var best_d := 14.0
		for i in pts.size():
			var d := (xform * pts[i]).distance_to(mpos)
			if d <= best_d:
				best_d = d
				hit_idx = i

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if hit_idx != -1:
					_drag_idx = hit_idx
					_drag_start_pts = pts.duplicate()
					update_overlays()
					return true
				elif mb.double_click:
					var local_pt := inv * mpos
					local_pt = Vector2(snappedf(local_pt.x, 0.5), snappedf(local_pt.y, 0.5))
					var new_pts := pts.duplicate()
					var insert_at := new_pts.size()
					for i in new_pts.size():
						if local_pt.x < new_pts[i].x:
							insert_at = i
							break
					new_pts.insert(insert_at, local_pt)
					_commit_terrain_points("AGY: Add Terrain Point", pts, new_pts)
					return true
			else:
				if _drag_idx != -1:
					var final_pts := _get_terrain_points()
					if final_pts != _drag_start_pts:
						_commit_terrain_points("AGY: Move Terrain Point", _drag_start_pts, final_pts)
					_drag_idx = -1
					update_overlays()
					return true

		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and hit_idx != -1 and pts.size() > 2:
			var new_pts := pts.duplicate()
			new_pts.remove_at(hit_idx)
			_hover_idx = -1
			_commit_terrain_points("AGY: Remove Terrain Point", pts, new_pts)
			return true

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag_idx != -1 and _drag_idx < pts.size():
			var local_pt := inv * mm.position
			var min_x := pts[_drag_idx - 1].x + 8.0 if _drag_idx > 0 else -10000.0
			var max_x := pts[_drag_idx + 1].x - 8.0 if _drag_idx < pts.size() - 1 else 10000.0
			local_pt.x = clampf(local_pt.x, min_x, max_x)
			local_pt = Vector2(snappedf(local_pt.x, 0.5), snappedf(local_pt.y, 0.5))
			var updated := pts.duplicate()
			updated[_drag_idx] = local_pt
			_edited_terrain.set("control_points", updated)
			update_overlays()
			return true
		else:
			var new_hover := -1
			var best_d := 14.0
			for i in pts.size():
				var d := (xform * pts[i]).distance_to(mm.position)
				if d <= best_d:
					best_d = d
					new_hover = i
			if new_hover != _hover_idx:
				_hover_idx = new_hover
				update_overlays()

	return false


func _commit_terrain_points(action_name: String, old_pts: PackedVector2Array, new_pts: PackedVector2Array) -> void:
	if _edited_terrain == null or not is_instance_valid(_edited_terrain):
		return
	var root := EditorInterface.get_edited_scene_root()
	var ur := get_undo_redo()
	ur.create_action(action_name, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_property(_edited_terrain, &"control_points", new_pts)
	ur.add_undo_property(_edited_terrain, &"control_points", old_pts)
	ur.add_do_method(self, &"update_overlays")
	ur.add_undo_method(self, &"update_overlays")
	ur.commit_action()

