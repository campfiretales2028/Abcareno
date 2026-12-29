extends Node

## Privacy-safe, first-party gameplay analytics for Android builds.
## Sends anonymous gameplay events (no PII, no Advertising ID, no hardware IDs)
## directly to the project's Firestore `analytics_events` collection so Android
## installs appear in the same /admin/ dashboard as abcareno.com web players.
## Disabled on Web (handled by analytics.js), in Editor, and in headless runs.

const PROJECT_ID := "abcareno-studios-9b7e"
const API_KEY := "AIzaSyCpbaQQ-noegw_vGrEjHJuvoGAGC2Di6bE"
const ENDPOINT := "https://firestore.googleapis.com/v1/projects/%s/databases/(default)/documents/analytics_events?key=%s" % [PROJECT_ID, API_KEY]
const CFG_PATH := "user://analytics.cfg"
const GAME_ID := "abqareno"
const MAX_QUEUE := 8

var _enabled: bool = false
var _vid: String = ""
var _sid: String = ""
var _started_msec: int = 0
var _completed_new: int = 0
var _last_level: String = ""
var _last_cp_key: String = ""
var _exit_sent: bool = false
var _queue: Array[String] = []
var _busy: bool = false
var _http: HTTPRequest = null


func _ready() -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if not OS.has_feature("android") or OS.has_feature("web"):
		return
	_enabled = true
	_vid = _load_or_create_vid()
	_sid = _random_id()
	_started_msec = Time.get_ticks_msec()
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	var done_count := SaveGame.get_completed_levels().size()
	track("game_start", {"doneCount": done_count, "signedIn": false})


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
	})


func track(event_type: String, payload: Dictionary = {}) -> void:
	if not _enabled or _http == null:
		return
	var fields: Dictionary = {
		"ts": {"timestampValue": Time.get_datetime_string_from_system(true) + "Z"},
		"type": {"stringValue": event_type},
		"vid": {"stringValue": _vid},
		"sid": {"stringValue": _sid},
		"lang": {"stringValue": "en" if LocaleManager.is_en() else "ar"},
		"device": {"stringValue": "mobile"},
		"env": {"stringValue": "prod"},
		"gameId": {"stringValue": GAME_ID},
		"path": {"stringValue": "/android/abcareno"},
	}
	for k in ["level", "stage", "message"]:
		if payload.has(k) and str(payload[k]) != "":
			fields[k] = {"stringValue": str(payload[k]).left(120)}
	for k in ["loadMs", "sessionSec", "doneCount", "completedNew"]:
		if payload.has(k):
			fields[k] = {"integerValue": str(maxi(0, int(payload[k])))}
	if payload.has("signedIn"):
		fields["signedIn"] = {"booleanValue": bool(payload["signedIn"])}

	var body := JSON.stringify({"fields": fields})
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


func _on_request_completed(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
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
	var fresh := _random_id()
	cfg.set_value("anon", "vid", fresh)
	cfg.save(CFG_PATH)
	return fresh


func _random_id() -> String:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(12)
	return "and-" + bytes.hex_encode()
