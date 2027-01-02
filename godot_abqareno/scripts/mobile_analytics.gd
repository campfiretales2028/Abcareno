extends Node

## Privacy-safe, first-party gameplay analytics + automatic Google Play Games v2 sign-in
## for Android builds.
## Sends gameplay events (no PII, no Advertising ID, no hardware IDs) to the project's
## Firestore `analytics_events` collection using server REQUEST_TIME commits so Android
## installs appear in the same /admin/ dashboard as abcareno.com web players.
## Disabled on Web (handled by analytics.js), in Editor, and in headless runs.

const PROJECT_ID := "abcareno-studios-9b7e"
const API_KEY := "AIzaSyCpbaQQ-noegw_vGrEjHJuvoGAGC2Di6bE"
const DOC_PREFIX := "projects/%s/databases/(default)/documents/analytics_events/" % PROJECT_ID
const ENDPOINT := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents:commit?key=%s" % [PROJECT_ID, API_KEY]
const CFG_PATH := "user://analytics.cfg"
const GAME_ID := "abqareno"
const MAX_QUEUE := 12
const SIGN_IN_TIMEOUT_SEC := 3.0

var _enabled: bool = false
var _vid: String = ""
var _sid: String = ""
var _signed_in: bool = false
var _player_display_name: String = ""
var _start_sent: bool = false
var _started_msec: int = 0
var _completed_new: int = 0
var _last_level: String = ""
var _last_cp_key: String = ""
var _exit_sent: bool = false
var _queue: Array[String] = []
var _busy: bool = false
var _http: HTTPRequest = null
var _pgs: Object = null


func _ready() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if not OS.has_feature("android") or OS.has_feature("web"):
		return
	_enabled = true
	_vid = _load_or_create_vid()
	_sid = _random_id("and-")
	_started_msec = Time.get_ticks_msec()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	_init_play_games_sign_in()


func _init_play_games_sign_in() -> void:
	if Engine.has_singleton("PlayGamesSignIn"):
		_pgs = Engine.get_singleton("PlayGamesSignIn")
	if _pgs != null and _pgs.has_method("is_configured") and bool(_pgs.call("is_configured")):
		if _pgs.has_signal("sign_in_completed"):
			_pgs.connect("sign_in_completed", Callable(self, "_on_play_sign_in_completed"))
		if _pgs.has_method("is_signed_in") and bool(_pgs.call("is_signed_in")):
			var pid := str(_pgs.call("get_player_id"))
			var dname := str(_pgs.call("get_display_name"))
			_on_play_sign_in_completed(pid != "", pid, dname)
			return
		_pgs.call("sign_in_silently")
		var t := get_tree().create_timer(SIGN_IN_TIMEOUT_SEC)
		t.timeout.connect(_send_game_start_once)
	else:
		_send_game_start_once()


func _on_play_sign_in_completed(success: bool, player_id: String, display_name: String) -> void:
	if success and player_id != "":
		_signed_in = true
		_player_display_name = display_name
		_vid = "pgs-" + player_id.sha256_text().left(24)
		_save_vid(_vid)
	else:
		_signed_in = false
	_send_game_start_once()


func _send_game_start_once() -> void:
	if _start_sent or not _enabled:
		return
	_start_sent = true
	var done_count := SaveGame.get_completed_levels().size()
	track("game_start", {"doneCount": done_count, "signedIn": _signed_in})


func is_play_signed_in() -> bool:
	return _signed_in


func get_play_display_name() -> String:
	return _player_display_name


func request_interactive_sign_in() -> void:
	if _pgs != null and _pgs.has_method("sign_in_interactive"):
		_pgs.call("sign_in_interactive")


func _notification(what: int) -> void:
	if not _enabled:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		_send_exit()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_exit_sent = false


func on_checkpoint(level_id: String, done_count: int) -> void:
	if not _enabled or level_id == "":
		return
	_last_level = level_id
	var key := "%s:%d" % [level_id, done_count]
	if key == _last_cp_key:
		return
	_last_cp_key = key
	track("checkpoint", {
		"level": level_id,
		"doneCount": done_count,
		"sessionSec": _session_sec(),
		"signedIn": _signed_in,
	})


func on_level_complete(level_id: String, done_count: int) -> void:
	if not _enabled or level_id == "":
		return
	_last_level = level_id
	_completed_new += 1
	track("level_complete", {
		"level": level_id,
		"doneCount": done_count,
		"sessionSec": _session_sec(),
		"signedIn": _signed_in,
	})


func track(event_type: String, payload: Dictionary = {}) -> void:
	if not _enabled or _http == null:
		return
	var fields: Dictionary = {
		"type": {"stringValue": event_type},
		"vid": {"stringValue": _vid},
		"sid": {"stringValue": _sid},
		"lang": {"stringValue": "en" if LocaleManager.is_en() else "ar"},
		"device": {"stringValue": "mobile"},
		"env": {"stringValue": "prod"},
		"gameId": {"stringValue": GAME_ID},
		"path": {"stringValue": "/android/abcareno"},
		"ref": {"stringValue": "google_play"},
	}
	for k in ["level", "stage", "message"]:
		if payload.has(k) and str(payload[k]) != "":
			var max_len := 300 if k == "message" else 40
			fields[k] = {"stringValue": str(payload[k]).left(max_len)}
	for k in ["loadMs", "sessionSec", "doneCount", "completedNew"]:
		if payload.has(k):
			fields[k] = {"integerValue": str(maxi(0, int(payload[k])))}
	if payload.has("signedIn"):
		fields["signedIn"] = {"booleanValue": bool(payload["signedIn"])}
	else:
		fields["signedIn"] = {"booleanValue": _signed_in}

	var doc_id := _random_id("e")
	var commit_body := {
		"writes": [{
			"update": {
				"name": DOC_PREFIX + doc_id,
				"fields": fields,
			},
			"currentDocument": {"exists": false},
			"updateTransforms": [{
				"fieldPath": "ts",
				"setToServerValue": "REQUEST_TIME",
			}],
		}],
	}
	var body := JSON.stringify(commit_body)
	if _queue.size() >= MAX_QUEUE:
		_queue.pop_front()
	_queue.append(body)
	_flush()


func _send_exit() -> void:
	if _exit_sent or _started_msec <= 0:
		return
	_exit_sent = true
	var p := {
		"sessionSec": _session_sec(),
		"doneCount": SaveGame.get_completed_levels().size(),
		"completedNew": _completed_new,
		"signedIn": _signed_in,
	}
	if _last_level != "":
		p["level"] = _last_level
	track("game_exit", p)


func _flush() -> void:
	if _busy or _queue.is_empty() or _http == null:
		return
	_busy = true
	var body: String = _queue.pop_front()
	var err := _http.request(ENDPOINT, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_busy = false


func _on_request_completed(_result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if code < 200 or code >= 300:
		push_warning("MobileAnalytics commit failed with HTTP %d" % code)
	_busy = false
	_flush()


func _session_sec() -> int:
	if _started_msec <= 0:
		return 0
	return maxi(0, int((Time.get_ticks_msec() - _started_msec) / 1000))


func _load_or_create_vid() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		var existing := str(cfg.get_value("anon", "vid", ""))
		if existing.length() >= 8:
			return existing.left(64)
	var fresh := _random_id("and-")
	_save_vid(fresh)
	return fresh


func _save_vid(vid: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG_PATH)
	cfg.set_value("anon", "vid", vid.left(64))
	cfg.save(CFG_PATH)


func _random_id(prefix: String = "and-") -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(12)
	return prefix + bytes.hex_encode()
