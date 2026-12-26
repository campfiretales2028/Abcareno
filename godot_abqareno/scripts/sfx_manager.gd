class_name SfxManager
extends Node

signal sound_played(sound_name: String, volume_db: float)

const POOL_SIZE := 12
const MAX_SAME_CATEGORY_VOICES := 2

const MIN_INTERVAL_MS := {
	"wood_hit": 180,
	"trunk_thud": 260,
	"stone_hit": 190,
	"iron_hit": 190,
	"dull_thud": 300,
	"land": 200,
	"step": 160,
	"step_wood": 160,
	"splash": 250,
	"switch_lock": 350,
	"checkpoint_ignite": 500,
	"jump": 180,
	"ali_jump": 3500,
	"bird_chirp": 250,
	"climb_grab": 220,
	"climb_step": 200,
	"climb_effort": 420,
	"crouch_cloth": 280,
	"crouch_slide": 380,
	"shatter": 300,
	"win": 500,
	"flashback_in": 350,
	"flashback_out": 350,
}


const LOOP_BASE_DB := {
	"scrape_wood": -10.5,
	"scrape_iron": -9.5,
	"roll": -8.5,
	"creak": -11.5,
	"gate_grind": -10.0,
	"series_coil": -14.0,
}

const _CATEGORY_BUS := {
	"step": "Foley",
	"step_wood": "Foley",
	"jump": "Foley",
	"jump_wood": "Foley",
	"ali_jump": "Voice",
	"land": "Foley",
	"climb_grab": "Foley",
	"climb_step": "Foley",
	"crouch_cloth": "Foley",
	"crouch_slide": "Foley",
	"splash": "Foley",
	"wood_hit": "Physics",
	"trunk_thud": "Physics",
	"stone_hit": "Physics",
	"iron_hit": "Physics",
	"dull_thud": "Physics",
	"shatter": "Physics",
	"lever_clunk": "Physics",
	"switch_lock": "WorldSFX",
	"checkpoint_ignite": "WorldSFX",
	"bird_chirp": "WorldSFX",
	"win": "WorldSFX",
	"flashback_in": "WorldSFX",
	"flashback_out": "WorldSFX",
	"climb_effort": "Foley",
}

const _HUMANIZED_CATEGORIES := {
	"step": true,
	"step_wood": true,
	"climb_step": true,
	"wood_hit": true,
	"stone_hit": true,
	"iron_hit": true,
}

@export_group("Mix Levels")
@export var sfx_volume_db: float = 0.0
@export var ambience_volume_db: float = -26.0
@export var music_volume_db: float = -14.0
@export var voice_volume_db: float = -1.5

@export_group("One-Shot Foley")
@export var step_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/grass_1.wav"),
	preload("res://assets/sfx/grass_2.wav"),
	preload("res://assets/sfx/grass_3.wav"),
	preload("res://assets/sfx/grass_4.wav"),
]
@export var step_wood_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/step_wood_1.wav"),
	preload("res://assets/sfx/step_wood_2.wav"),
	preload("res://assets/sfx/step_wood_3.wav"),
]
@export var jump_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/ali_jump_1.wav"),
	preload("res://assets/sfx/ali_jump_2.wav"),
	preload("res://assets/sfx/ali_jump_3.wav"),
]
@export var climb_grab_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/climb_grab_1.wav"),
	preload("res://assets/sfx/climb_grab_2.wav"),
]
@export var climb_step_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/climb_step_1.wav"),
	preload("res://assets/sfx/climb_step_2.wav"),
	preload("res://assets/sfx/climb_step_3.wav"),
]
@export var climb_effort_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/climb_effort_1.wav"),
	preload("res://assets/sfx/climb_effort_2.wav"),
]
@export var crouch_cloth_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/crouch_cloth_1.wav"),
	preload("res://assets/sfx/crouch_cloth_2.wav"),
]
@export var crouch_slide_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/crouch_slide_1.wav"),
	preload("res://assets/sfx/crouch_slide_2.wav"),
]
@export var land_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/land_1.wav"),
	preload("res://assets/sfx/land_2.wav"),
]
@export var wood_hit_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/wood_hit_1.wav"),
	preload("res://assets/sfx/wood_hit_2.wav"),
	preload("res://assets/sfx/wood_hit_3.wav"),
	preload("res://assets/sfx/wood_hit_4.wav"),
]
@export var trunk_thud_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/trunk_thud_1.wav"),
	preload("res://assets/sfx/trunk_thud_2.wav"),
	preload("res://assets/sfx/trunk_thud_3.wav"),
]
@export var stone_hit_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/stone_hit_1.wav"),
	preload("res://assets/sfx/stone_hit_2.wav"),
	preload("res://assets/sfx/stone_hit_3.wav"),
]
@export var iron_hit_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/iron_hit_1.wav"),
	preload("res://assets/sfx/iron_hit_2.wav"),
	preload("res://assets/sfx/iron_hit_3.wav"),
]
@export var dull_thud_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/dull_thud_1.wav"),
	preload("res://assets/sfx/dull_thud_2.wav"),
]
@export var shatter_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/shatter.wav"),
]
@export var splash_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/splash_1.wav"),
	preload("res://assets/sfx/splash_2.wav"),
]
@export var switch_lock_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/switch_lock.wav"),
]
@export var checkpoint_ignite_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/checkpoint_ignite.wav"),
]
@export var bird_chirp_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/bird_chirp_1.wav"),
	preload("res://assets/sfx/bird_chirp_2.wav"),
]
@export var win_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/win_chime.wav"),
]
@export var flashback_in_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/flashback_in.wav"),
]
@export var flashback_out_sounds: Array[AudioStream] = [
	preload("res://assets/sfx/flashback_out.wav"),
]

@export_group("Continuous Physics Loops")
@export var scrape_wood_loop: AudioStream = preload("res://assets/sfx/scrape_wood_loop.wav")
@export var scrape_iron_loop: AudioStream = preload("res://assets/sfx/scrape_iron_loop.wav")
@export var roll_loop: AudioStream = preload("res://assets/sfx/roll_loop.wav")
@export var creak_loop: AudioStream = preload("res://assets/sfx/creak_loop.wav")
@export var gate_grind_loop: AudioStream = preload("res://assets/sfx/gate_grind_loop.wav")
@export var series_coil_loop: AudioStream

@export_group("Ambience & Music")
@export var ambient_meadow_loop: AudioStream = preload("res://assets/sfx/ambient_meadow.wav")
@export var ambient_music_loop: AudioStream = preload("res://assets/sfx/ambient_music.wav")

var muted: bool = false
var play_counts: Dictionary = {}

var _players: Array[AudioStreamPlayer] = []
var _player_categories: Array[String] = []
var _next_player: int = 0
var _banks: Dictionary = {}
var _last_variant: Dictionary = {}
var _last_play_msec: Dictionary = {}

var _loop_players: Dictionary = {}
var _loop_gains: Dictionary = {}
var _loop_targets: Dictionary = {}
var _loop_pitch_targets: Dictionary = {}

var _ambient_wind_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _voice_bus_idx: int = -1
var _cam: Camera2D = null
var _music_duck_db: float = 0.0
var _music_duck_target_db: float = 0.0
var _music_duck_timer: float = 0.0
var _ambience_duck_db: float = 0.0
var _ambience_duck_target_db: float = 0.0
var _ambience_duck_timer: float = 0.0
var _underwater_active: bool = false
var _sfx_lowpass_hz: float = 20000.0


func _resolve_bus(bus_name: String) -> StringName:
	if AudioServer.get_bus_index(bus_name) != -1:
		return StringName(bus_name)
	return &"Master"


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = _resolve_bus("SFX")
		add_child(p)
		_players.append(p)
		_player_categories.append("")

	_build_banks()
	_setup_physics_loops()
	_setup_ambience_and_music()
	_setup_voice_player()


func _build_banks() -> void:
	_banks = {
		"step": step_sounds,
		"step_wood": step_wood_sounds,
		"jump": step_sounds,
		"jump_wood": step_wood_sounds,
		"ali_jump": jump_sounds,
		"climb_grab": climb_grab_sounds,
		"climb_step": climb_step_sounds,
		"climb_effort": climb_effort_sounds,
		"crouch_cloth": crouch_cloth_sounds,
		"crouch_slide": crouch_slide_sounds,
		"land": land_sounds,
		"wood_hit": wood_hit_sounds,
		"trunk_thud": trunk_thud_sounds,
		"stone_hit": stone_hit_sounds,
		"iron_hit": iron_hit_sounds,
		"dull_thud": dull_thud_sounds,
		"shatter": shatter_sounds,
		"splash": splash_sounds,
		"switch_lock": switch_lock_sounds,
		"checkpoint_ignite": checkpoint_ignite_sounds,
		"bird_chirp": bird_chirp_sounds,
		"win": win_sounds,
		"flashback_in": flashback_in_sounds,
		"flashback_out": flashback_out_sounds,
		# Backward-compatible aliases
		"lever_clunk": trunk_thud_sounds,
	}


func _ensure_loop(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bytes_per_sample := 4 if wav.stereo else 2
			if wav.format == AudioStreamWAV.FORMAT_8_BITS:
				bytes_per_sample = 2 if wav.stereo else 1
			if wav.loop_end <= 0 and bytes_per_sample > 0:
				wav.loop_end = int(wav.data.size() / bytes_per_sample)
	return stream


func _setup_physics_loops() -> void:
	var loop_streams := {
		"scrape_wood": scrape_wood_loop,
		"scrape_iron": scrape_iron_loop,
		"roll": roll_loop,
		"creak": creak_loop,
		"gate_grind": gate_grind_loop,
	}
	if series_coil_loop:
		loop_streams["series_coil"] = series_coil_loop
	for channel in loop_streams.keys():
		var p := AudioStreamPlayer.new()
		p.stream = _ensure_loop(loop_streams[channel] as AudioStream)
		p.bus = _resolve_bus("Physics")
		p.volume_db = -60.0
		p.pitch_scale = 1.0
		add_child(p)
		_loop_players[channel] = p
		_loop_gains[channel] = 0.0
		_loop_targets[channel] = 0.0
		_loop_pitch_targets[channel] = 1.0


func _setup_ambience_and_music() -> void:
	if ambient_meadow_loop != null:
		_ambient_wind_player = AudioStreamPlayer.new()
		_ambient_wind_player.stream = _ensure_loop(ambient_meadow_loop)
		_ambient_wind_player.bus = _resolve_bus("Ambience")
		_ambient_wind_player.volume_db = ambience_volume_db
		add_child(_ambient_wind_player)
		_ambient_wind_player.play()

	# Background music removed at Ahmed's request (2026-12-23); ambience only.


func _setup_voice_player() -> void:
	_voice_player = AudioStreamPlayer.new()
	var bus_name := _resolve_bus("Voice")
	_voice_player.bus = bus_name
	_voice_bus_idx = AudioServer.get_bus_index(String(bus_name))
	_voice_player.volume_db = voice_volume_db
	add_child(_voice_player)


func set_muted(value: bool) -> void:
	muted = value
	if _ambient_wind_player != null:
		_ambient_wind_player.stream_paused = muted
	if _music_player != null:
		_music_player.stream_paused = muted
	if _voice_player != null and _voice_player.playing:
		_voice_player.stream_paused = muted
	for channel in _loop_players.keys():
		var lp: AudioStreamPlayer = _loop_players[channel]
		if lp != null:
			lp.stream_paused = muted


func play_voice(stream: AudioStream, volume_db: float = 0.0) -> void:
	if _voice_player == null:
		return
	_voice_player.stop()
	stream = LocaleManager.get_voice_stream(stream)
	if stream == null or muted:
		return
	_voice_player.stream = stream
	_voice_player.volume_db = voice_volume_db + volume_db
	_voice_player.pitch_scale = 1.0
	_voice_player.stream_paused = false
	_voice_player.play()
	duck_music(-7.5, 0.5)
	duck_ambience(-4.0, 0.5)


func stop_voice() -> void:
	if _voice_player != null:
		_voice_player.stop()


func is_voice_playing() -> bool:
	return _voice_player != null and _voice_player.playing and not _voice_player.stream_paused


func speaking_as(character: String) -> bool:
	return is_voice_playing() and LocaleManager.get_voice_key(_voice_player.stream).begins_with(character + "_")


func get_voice_playback_position() -> float:
	if _voice_player != null and _voice_player.playing:
		return _voice_player.get_playback_position()
	return -1.0


func get_voice_peak_linear() -> float:
	if _voice_bus_idx == -1 or not is_voice_playing():
		return 0.0
	var l_db := AudioServer.get_bus_peak_volume_left_db(_voice_bus_idx, 0)
	var r_db := AudioServer.get_bus_peak_volume_right_db(_voice_bus_idx, 0)
	var peak_db := maxf(l_db, r_db)
	if peak_db <= -72.0:
		return 0.0
	return clampf(db_to_linear(peak_db), 0.0, 1.0)


func _pick_non_repeating_stream(sound_name: String, bank: Array) -> AudioStream:
	var valid: Array[AudioStream] = []
	for item in bank:
		if item is AudioStream:
			valid.append(item as AudioStream)
	if valid.is_empty():
		return null
	if valid.size() == 1:
		_last_variant[sound_name] = 0
		return valid[0]

	var prev_idx := int(_last_variant.get(sound_name, -1))
	var idx := randi() % valid.size()
	if idx == prev_idx:
		idx = (idx + 1 + randi() % (valid.size() - 1)) % valid.size()
	_last_variant[sound_name] = idx
	return valid[idx]


func play_jump(on_wood: bool) -> void:
	play("jump_wood" if on_wood else "jump", -21.0, 1.08)
	if not is_voice_playing():
		play("ali_jump", -7.0)


func play(sound_name: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> void:
	if muted:
		return
	if not _banks.has(sound_name):
		return

	var now_ms := Time.get_ticks_msec()
	var min_interval: int = int(MIN_INTERVAL_MS.get(sound_name, 80))
	var last_ms: int = int(_last_play_msec.get(sound_name, -100000))
	if now_ms - last_ms < min_interval:
		return

	# Prevent simultaneous voice stacking within the same category
	var active_count := 0
	for i in POOL_SIZE:
		if _players[i].playing and _player_categories[i] == sound_name:
			active_count += 1
	if active_count >= MAX_SAME_CATEGORY_VOICES:
		return

	var stream := _pick_non_repeating_stream(sound_name, _banks[sound_name] as Array)
	if stream == null:
		return

	_last_play_msec[sound_name] = now_ms
	play_counts[sound_name] = int(play_counts.get(sound_name, 0)) + 1

	var p: AudioStreamPlayer = _players[_next_player]
	_player_categories[_next_player] = sound_name
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = stream
	p.bus = _resolve_bus(String(_CATEGORY_BUS.get(sound_name, "SFX")))
	var humanize_db := randf_range(-0.5, 0.5) if _HUMANIZED_CATEGORIES.has(sound_name) else 0.0
	p.volume_db = volume_db + sfx_volume_db + humanize_db
	p.pitch_scale = clampf(pitch_scale, 0.45, 2.0)
	p.play()

	if sound_name == "shatter":
		duck_music(-5.0, 0.65)
	elif sound_name == "win":
		duck_music(-6.5, 1.4)

	sound_played.emit(sound_name, volume_db)


func _distance_attenuation(world_pos: Vector2, max_dist: float) -> Dictionary:
	if _cam == null or not is_instance_valid(_cam):
		_cam = get_viewport().get_camera_2d()
	if _cam == null:
		return {"audible": true, "db": 0.0, "gain": 1.0}
	var dist := world_pos.distance_to(_cam.get_screen_center_position())
	if dist > max_dist:
		return {"audible": false, "db": -60.0, "gain": 0.0}
	if dist <= 360.0:
		return {"audible": true, "db": 0.0, "gain": 1.0}
	var t := clampf((dist - 360.0) / maxf(1.0, max_dist - 360.0), 0.0, 1.0)
	return {"audible": true, "db": lerpf(0.0, -24.0, t), "gain": lerpf(1.0, 0.08, t)}


func play_at(sound_name: String, world_pos: Vector2, volume_db: float = -4.0, pitch_scale: float = 1.0, max_dist: float = 1200.0) -> void:
	var att := _distance_attenuation(world_pos, max_dist)
	if not bool(att["audible"]):
		return
	play(sound_name, volume_db + float(att["db"]), pitch_scale)


func set_loop_target_at(channel: String, world_pos: Vector2, intensity: float, pitch_scale: float = 1.0, max_dist: float = 1100.0) -> void:
	var att := _distance_attenuation(world_pos, max_dist)
	if not bool(att["audible"]):
		return
	set_loop_target(channel, intensity * float(att["gain"]), pitch_scale)


func duck_music(amount_db: float, hold_sec: float = 0.6) -> void:
	var abs_duck := -absf(amount_db)
	_music_duck_target_db = minf(_music_duck_target_db, abs_duck)
	_music_duck_timer = maxf(_music_duck_timer, hold_sec)


func duck_ambience(amount_db: float, hold_sec: float = 0.6) -> void:
	var abs_duck := -absf(amount_db)
	_ambience_duck_target_db = minf(_ambience_duck_target_db, abs_duck)
	_ambience_duck_timer = maxf(_ambience_duck_timer, hold_sec)


func set_underwater(active: bool) -> void:
	_underwater_active = active


func get_sfx_lowpass_cutoff() -> float:
	return _sfx_lowpass_hz


func set_bus_volume_linear(bus_name: String, linear_val: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped := clampf(linear_val, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	if clamped > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


func set_loop_target(channel: String, intensity: float, pitch_scale: float = 1.0) -> void:
	if not _loop_players.has(channel):
		return
	var clamped := clampf(intensity, 0.0, 1.0)
	var prev_target := float(_loop_targets.get(channel, 0.0))
	if clamped >= prev_target:
		_loop_targets[channel] = clamped
		_loop_pitch_targets[channel] = clampf(pitch_scale, 0.5, 1.8)


func get_loop_gain(channel: String) -> float:
	return float(_loop_gains.get(channel, 0.0))


func _physics_process(delta: float) -> void:
	if is_voice_playing():
		duck_music(-7.5, 0.45)
		duck_ambience(-4.0, 0.45)

	if _music_duck_timer > 0.0:
		_music_duck_timer = maxf(0.0, _music_duck_timer - delta)
		if _music_duck_timer <= 0.0:
			_music_duck_target_db = 0.0
	var duck_rate := 16.0 if _music_duck_target_db < _music_duck_db else 4.0
	_music_duck_db = lerpf(_music_duck_db, _music_duck_target_db, minf(1.0, delta * duck_rate))
	if _music_player != null:
		_music_player.volume_db = music_volume_db + _music_duck_db

	if _ambience_duck_timer > 0.0:
		_ambience_duck_timer = maxf(0.0, _ambience_duck_timer - delta)
		if _ambience_duck_timer <= 0.0:
			_ambience_duck_target_db = 0.0
	var amb_duck_rate := 14.0 if _ambience_duck_target_db < _ambience_duck_db else 4.0
	_ambience_duck_db = lerpf(_ambience_duck_db, _ambience_duck_target_db, minf(1.0, delta * amb_duck_rate))
	if _ambient_wind_player != null:
		_ambient_wind_player.volume_db = ambience_volume_db + _ambience_duck_db

	var lp_target := 900.0 if _underwater_active else 20000.0
	var lp_rate := 12.0 if _underwater_active else 8.0
	_sfx_lowpass_hz = lerpf(_sfx_lowpass_hz, lp_target, minf(1.0, delta * lp_rate))
	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus != -1 and AudioServer.get_bus_effect_count(sfx_bus) > 0:
		var fx := AudioServer.get_bus_effect(sfx_bus, 0)
		if fx is AudioEffectLowPassFilter:
			(fx as AudioEffectLowPassFilter).cutoff_hz = _sfx_lowpass_hz

	for channel in _loop_players.keys():
		var lp: AudioStreamPlayer = _loop_players[channel]
		var target: float = 0.0 if muted else float(_loop_targets.get(channel, 0.0))
		var gain: float = float(_loop_gains.get(channel, 0.0))
		if target <= 0.0 and gain <= 0.002 and not lp.playing:
			continue
		var rate := 14.0 if target > gain else 9.0
		gain = lerpf(gain, target, minf(1.0, delta * rate))
		_loop_gains[channel] = gain

		var target_pitch := float(_loop_pitch_targets.get(channel, 1.0))
		lp.pitch_scale = lerpf(lp.pitch_scale, target_pitch, minf(1.0, delta * 10.0))

		if gain > 0.004 and not muted:
			var base_db := float(LOOP_BASE_DB.get(channel, -10.0))
			lp.volume_db = linear_to_db(gain) + base_db + sfx_volume_db
			if not lp.playing:
				lp.play()
			lp.stream_paused = false
		elif gain <= 0.002 and lp.playing:
			lp.stop()

		# Clear per-tick targets so loops never remain stuck if emitters stop calling
		_loop_targets[channel] = 0.0
		_loop_pitch_targets[channel] = 1.0
