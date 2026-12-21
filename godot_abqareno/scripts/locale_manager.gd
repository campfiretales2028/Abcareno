class_name LocaleManager
extends RefCounted

const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "settings"
const KEY_LANGUAGE := "language"
const LANG_AR := "ar"
const LANG_EN := "en"
const EN_VOICE_DIR := "res://assets/sfx/voice/en/"
const EN_TIMINGS_PATH := "res://assets/sfx/voice/en/voice_timings_en.json"

static var _loaded: bool = false
static var _lang: String = LANG_AR
static var _en_timings_loaded: bool = false
static var _en_timings: Dictionary = {}

const AR_TO_EN := {
	# Level titles & hints (level_1, level_2, level_3)
	"الفصل 1 • 🌿 رحلة الوادي الأخضر": "Chapter 1 • 🌿 Green Valley Journey",
	"ادفع الصندوق على جذع الشجرة المرتكز فوق الصخرة لترفع الطرف الآخر وتبدأ رحلتك في الوادي!": "Push the crate onto the log resting on the boulder to lift the other end and begin your journey!",
	"المرحلة 2 / 3 • ⚡ الطاقة والزخم (الزخم = الكتلة × السرعة)": "Level 2 / 3 • ⚡ Energy & Momentum (Momentum = Mass × Velocity)",
	"اقفز فوق الصخرة وادفع الصندوق حتى يقترب من الحاجز. ارجع وادفع الصخرة لتكتسب زخمًا كافيًا لكسره!": "Jump onto the boulder and push the crate closer to the barrier. Go back and push the boulder to build enough momentum to smash it!",
	"المرحلة 3 / 3 • 💧 الطفو والغوص (قوة الطفو = الكثافة × الحجم × الجاذبية)": "Level 3 / 3 • 💧 Buoyancy & Sinking (Buoyant Force = Density × Volume × Gravity)",
	"ادفع الطوف والثقل إلى الماء. اقفز على الطوف واسحب لأسفل باستمرار لتشدّ الحبل حتى الضفة الأخرى.": "Push the raft and weight into the water. Hop onto the raft and pull down continuously to draw the rope to the far bank.",
	"المرحلة 1 • قانون الرافعة (العزم = القوة × المسافة)": "Level 1 • Law of Levers (Torque = Force × Distance)",
	"ادفع الصندوق على الطرف الأيسر للرافعة لترفع الطرف الأيمن وتقفز نحو المخرج.": "Push the crate onto the left end of the lever to lift the right end and jump to the exit.",

	# Flashback Mentor titles & formulas
	"ذكرى الجد حكيم": "Grandpa Hakim's Memory",
	"قانون الرافعة والعزم": "Law of Levers & Torque",
	"العزم = القوة × المسافة": "Torque = Force × Distance",
	"الارتفاع وطاقة الوضع": "Height & Potential Energy",
	"طاقة الوضع = الكتلة × الجاذبية × الارتفاع": "Potential Energy = Mass × Gravity × Height",
	"الطاقة والزخم": "Energy & Momentum",
	"طاقة الوضع ← طاقة الحركة والزخم": "Potential Energy → Kinetic Energy & Momentum",
	"حفظ الطاقة والزخم": "Conservation of Energy & Momentum",
	"الزخم = الكتلة × السرعة": "Momentum = Mass × Velocity",
	"قاعدة أرخميدس والطفو": "Archimedes' Principle & Buoyancy",
	"قوة الطفو = الكثافة × الحجم × الجاذبية": "Buoyant Force = Density × Volume × Gravity",

	# Quarry area (level_2)
	"عربة المنجم • حمّل الصندوقين، أزح المصدّ الخشبي ثم ادفع العربة.": "Mine Cart • Load both crates, push aside the wooden chock, then push the cart.",
	"الشجرة المائلة • مهّد الطريق للصخرة الصغيرة كي تُسقط الشجرة.": "Leaning Tree • Clear the path for the small boulder to topple the tree.",
	"الجسر الهش • أبطئ العربة قبل الجسر من دون أن تفقد زخمها كله.": "Fragile Bridge • Slow the cart before the bridge without losing all its momentum.",
	"بوابة المحجر • انقل زخم الصخرة إلى العربة المحمّلة.": "Quarry Gate • Transfer the boulder's momentum into the loaded cart.",
	"اقفز أمام العربة وادفع المصدّ إلى اليمين، ثم ارجع خلف العربة.": "Jump in front of the cart and push the chock right, then return behind the cart.",
	"سدّ الحفرة بالصندوق، ثم ارجع وادفع الصخرة الكبيرة نحو الصغيرة.": "Plug the gap with the crate, then go back and push the large boulder into the small one.",
	"اقفز فوق العربة وادفع صندوقًا واحدًا من المنصة إلى السكة، ثم ارجع للعربة.": "Jump over the cart and push one crate from the deck onto the track, then return to the cart.",
	"حمّل العربة واسدد الحفرة. قرّب العربة من الصخرة ثم ادفع الصخرة من أعلى.": "Load the cart and plug the gap. Bring the cart near the boulder, then push the boulder from above.",
	"٢   •   عربة المنجم": "2   •   Mine Cart",
	"٣   •   الشجرة المائلة": "3   •   Leaning Tree",
	"٤   •   الجسر الهش": "4   •   Fragile Bridge",
	"٥   •   بوابة المحجر": "5   •   Quarry Gate",
	"العربة أبطأ من اللازم": "Cart too slow",
	"انهار الجسر": "Bridge collapsed",
	"انفتح الطريق": "Path cleared!",
	"الزخم غير كافٍ": "Not enough momentum",
	"توقّفت الحركة": "Movement stopped",
	"اضغط «إعادة ↻» للمحاولة": "Press \"Retry ↻\" to try again",
	"اضغط «إعادة ↻» للمحاولة من جديد": "Press \"Retry ↻\" to try again",

	# River reach (level_3)
	"جسر الجذوع": "Log Bridge",
	"هويس الطاحونة": "Mill Lock",
	"عبّارة الحبال": "Rope Ferry",
	"القنطرة المنخفضة": "Low Arch",
	"ادفع الطوفين، ثم انحنِ فوق كل طوف لتشدّ حبل الضفة.": "Push both rafts, then crouch on each raft to pull the bank rope.",
	"انحنِ عند مقبض لاختيار كتلة. لديك مكان لكتلتين لرفع الماء ٢٤ سم.": "Crouch at a handle to choose a block. Room for two blocks to raise water 24 cm.",
	"اختر ثقلًا بسحب المقبض، ثم ادفعه من مقدمة العبّارة ليشدّ الحبل.": "Choose a weight by pulling the handle, then push it off the ferry bow to tension the cable.",
	"اختر حمولةً وادفعها على الطوف. انحنِ لتشدّ الحبل تحت القنطرة.": "Choose a load and push it onto the raft. Crouch to pull the rope under the arch.",
	"القفز يحتاج مسافة للركض. اسحب الحبل حتى يشدّ حبل الربط الخلفي.": "Jumping needs a running start. Pull the rope until the rear tether draws tight.",
	"الجسم الغارق يزيح حجمه. قارن أحجام الكتل، لا أوزانها وحدها.": "A submerged body displaces its own volume. Compare sizes, not weight alone.",
	"كل حمولة حجمها لتران. اطرح وزن لترين من الماء من وزن الحمولة.": "Each load is 2 liters. Subtract the weight of 2 L of water from the load's weight.",
	"الحمولة الخفيفة لا تخفض السطح كفاية. والثقيلة تغمره بالماء.": "A light load will not lower the deck enough. A heavy one will sink it.",
	"الحمولة مكتملة • أعد المحاولة لتغييرها": "Load full • Retry to change it",
	"ادفع الكتلة الأولى إلى الحوض": "Push the first block into the basin",
	"أحسنت! تابع السير على الضفة.": "Well done! Continue along the bank.",
	"الحجم المزاح قليل • أعد المحاولة بكتلة أكبر": "Displaced volume too small • Retry with a larger block",
	"الخشب يطفو • أعد المحاولة": "Wood floats • Retry",
	"قوة الشدّ لا تتغلّب على الاحتكاك • أعد المحاولة": "Pull force cannot overcome friction • Retry",
	"السطح مرتفع عن الممر • بدّل الحمولة": "Deck too high for the arch • Swap the load",
	"لا يبقى ارتفاع آمن فوق الماء • خفّف الحمولة": "Not enough freeboard above water • Lighten the load",
	"استمر بالانحناء لشدّ الحبل": "Keep crouching to pull the rope",
	"انحنِ": "Crouch",
	"انحنِ على الطوف لشدّ الحبل": "Crouch on the raft to pull the rope",
	"كل ثقل حجمه لتران": "Each weight is 2 liters",
	"ادفع الثقل إلى الماء": "Push the weight into the water",
	"الحمولة تخفض الطوف": "Load lowers the raft",

	# Movement tip (level_1)
	"جرّب المشي الآن\nاسحب يمينًا وثبّت إصبعك لتواصل المشي.\nاسحب يسارًا للرجوع، وارفع إصبعك لتتوقف.": "Try walking now\nSwipe right and hold to keep walking.\nSwipe left to go back, lift to stop.",
	"أحسنت! جرّب القفز الآن\nاسحب لأعلى وثبّت إصبعك لتقفز عاليًا.\nأفلت مبكرًا لقفزة قصيرة، واسحب لأسفل لتنحني.": "Great! Now try jumping\nSwipe up and hold to jump high.\nRelease early for a short hop, swipe down to crouch.",
	"اقفز إلى اليمين\nاسحب لأعلى نحو اليمين بشكل مائل.\nثبّت إصبعك لتقفز لمسافة أطول.": "Jump to the right\nSwipe diagonally up-right.\nHold your finger to jump farther.",
	"اقفز إلى اليسار\nاسحب لأعلى نحو اليسار بشكل مائل.\nثبّت إصبعك لتقفز أبعد، وأفلت مبكرًا لتقفز أقرب.": "Jump to the left\nSwipe diagonally up-left.\nHold to jump farther, release early for a shorter jump.",
}


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var saved := String(cfg.get_value(SECTION, KEY_LANGUAGE, LANG_AR))
		_lang = LANG_EN if saved == LANG_EN else LANG_AR
	else:
		_lang = LANG_AR


static func get_lang() -> String:
	_ensure_loaded()
	return _lang


static func is_en() -> bool:
	return get_lang() == LANG_EN


static func set_lang(lang: String) -> void:
	_ensure_loaded()
	_lang = LANG_EN if lang == LANG_EN else LANG_AR
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value(SECTION, KEY_LANGUAGE, _lang)
	cfg.save(SETTINGS_PATH)


static func tr_pair(ar_text: String, en_text: String) -> String:
	return en_text if is_en() else ar_text


static func text_dir() -> int:
	return Control.TEXT_DIRECTION_LTR if is_en() else Control.TEXT_DIRECTION_RTL


static func text_align_natural() -> HorizontalAlignment:
	return HORIZONTAL_ALIGNMENT_LEFT if is_en() else HORIZONTAL_ALIGNMENT_RIGHT


static func draw_dir() -> TextServer.Direction:
	return TextServer.DIRECTION_LTR if is_en() else TextServer.DIRECTION_RTL


static func tr_text(ar_text: String) -> String:
	if not is_en() or ar_text == "":
		return ar_text
	if AR_TO_EN.has(ar_text):
		return String(AR_TO_EN[ar_text])
	# Dynamic patterns
	if ar_text.begins_with("الزخم ≥ "):
		return "Momentum ≥ " + ar_text.substr("الزخم ≥ ".length())
	if ar_text.begins_with("الزخم "):
		return "Mom. " + ar_text.substr("الزخم ".length())
	if ar_text.contains("سم") and ar_text.contains("الهدف 24"):
		var num_part := ar_text.split(" ")[0]
		return "%s cm   •   Goal 24 cm" % num_part
	for k in ["انفتح الطريق", "الزخم غير كافٍ", "العربة أبطأ من اللازم", "انهار الجسر", "توقّفت الحركة"]:
		if ar_text.begins_with(k + "  •  "):
			return String(AR_TO_EN[k]) + ar_text.substr(k.length())
	return ar_text


static func _ensure_en_timings() -> void:
	if _en_timings_loaded:
		return
	_en_timings_loaded = true
	if not FileAccess.file_exists(EN_TIMINGS_PATH):
		return
	var txt := FileAccess.get_file_as_string(EN_TIMINGS_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		_en_timings = parsed


static func get_voice_key(stream: AudioStream) -> String:
	if stream == null:
		return ""
	return stream.resource_path.get_file().get_basename()


static func get_voice_stream(ar_stream: AudioStream, voice_key: String = "") -> AudioStream:
	if not is_en():
		return ar_stream
	var key := voice_key if voice_key != "" else get_voice_key(ar_stream)
	if key == "":
		return ar_stream
	var en_path := EN_VOICE_DIR + key + ".wav"
	if ResourceLoader.exists(en_path):
		var en_stream := ResourceLoader.load(en_path) as AudioStream
		if en_stream != null:
			return en_stream
	return ar_stream


static func get_en_captions(voice_key: String) -> PackedStringArray:
	var out := PackedStringArray()
	_ensure_en_timings()
	if not _en_timings.has(voice_key):
		return out
	var entry: Dictionary = _en_timings[voice_key]
	var arr: Variant = entry.get("captions", [])
	if typeof(arr) == TYPE_ARRAY:
		for item in arr:
			out.append(String(item))
	return out


static func get_en_caption_times(voice_key: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	_ensure_en_timings()
	if not _en_timings.has(voice_key):
		return out
	var entry: Dictionary = _en_timings[voice_key]
	var arr: Variant = entry.get("caption_times", [])
	if typeof(arr) == TYPE_ARRAY:
		for item in arr:
			out.append(float(item))
	return out
