class_name UpdateChecker
extends Node

signal finished(result: Dictionary)

@export var version_url: String = ""
@export var timeout_sec: float = 3.5

var _http: HTTPRequest
var _done := false


func start_check(url_override: String = "") -> void:
	var target := url_override.strip_edges() if url_override != "" else version_url.strip_edges()
	if target == "" or "YOUR_USERNAME" in target:
		_emit_once({"status": "ok"})
		return
	_http = HTTPRequest.new()
	_http.timeout = timeout_sec
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)
	if _http.request(target) != OK:
		_emit_once({"status": "ok"})


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_emit_once({"status": "ok"})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_emit_once({"status": "ok"})
		return
	var current := String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	_emit_once(evaluate_manifest(current, parsed as Dictionary))


static func evaluate_manifest(current_version: String, manifest: Dictionary) -> Dictionary:
	var min_v := String(manifest.get("min_version", "0.0.0"))
	var latest_v := String(manifest.get("latest_version", min_v))
	var update_url := String(manifest.get("update_url", ""))
	var message_en := String(manifest.get("message_en", manifest.get("message_ar", "A new game update is available. Please update to continue.")))
	if update_url == "":
		return {"status": "ok"}
	if compare_versions(current_version, min_v) < 0:
		return {"status": "forced", "latest_version": latest_v, "update_url": update_url, "message_en": message_en}
	if compare_versions(current_version, latest_v) < 0:
		return {"status": "optional", "latest_version": latest_v, "update_url": update_url, "message_en": message_en}
	return {"status": "ok"}


static func compare_versions(a: String, b: String) -> int:
	var pa := a.split(".")
	var pb := b.split(".")
	var n := maxi(pa.size(), pb.size())
	for i in n:
		var va := int(pa[i]) if i < pa.size() else 0
		var vb := int(pb[i]) if i < pb.size() else 0
		if va < vb:
			return -1
		if va > vb:
			return 1
	return 0


func _emit_once(payload: Dictionary) -> void:
	if _done:
		return
	_done = true
	if _http != null and is_instance_valid(_http):
		_http.queue_free()
		_http = null
	finished.emit(payload)
