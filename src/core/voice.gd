extends RefCounted
## Spoken dialogue through the phone's own text-to-speech. Only Filipino voices are used,
## so Tagalog lines are never read out with an English accent. Each character gets a
## stable voice, pitch and speed. Without a Filipino voice the lines stay as text.

const ROLES := ["auto", "men", "women", "off"]
const ROLE_NAMES := {"auto": "Anyone", "men": "Men only", "women": "Women only", "off": "Do not use"}

static var _cache: Array = []
static var _looked := false

static func supported() -> bool:
	return DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)

## Installed Filipino / Tagalog voices, offline ones first. "refresh" re-reads the phone.
static func voices(refresh := false) -> Array:
	if not supported():
		return []
	if refresh or not _looked or _cache.is_empty():
		var found: Array = []
		for v in DisplayServer.tts_get_voices():
			if is_filipino(str(v.get("language", ""))):
				found.append(str(v.get("id", "")))
		var offline := found.filter(func(id): return not "network" in id.to_lower())
		_cache = offline if not offline.is_empty() else found
		_cache.sort()
		_looked = true
	return _cache

static func is_filipino(language: String) -> bool:
	var l := language.to_lower().replace("-", "_").split("_")[0]
	return l in ["fil", "tl", "tgl"]

## Picks voice, pitch and rate for a person: {male, age 0..1, seed}.
static func profile(who: Dictionary, available: Array, roles: Dictionary) -> Dictionary:
	var male: bool = who.get("male", true)
	var wanted := "men" if male else "women"
	var pool := available.filter(func(id): return roles.get(id, "auto") == wanted)
	if pool.is_empty():
		pool = available.filter(func(id): return roles.get(id, "auto") == "auto")
	if pool.is_empty():
		pool = available.filter(func(id): return roles.get(id, "auto") != "off")
	if pool.is_empty():
		return {}
	var h: int = absi(int(who.get("seed", 0)))
	var age: float = who.get("age", 0.3)
	var voice: String = pool[h % pool.size()]
	var chosen: bool = roles.get(voice, "auto") == wanted
	# A voice marked for this gender needs little shifting; an unmarked one needs more.
	var base := (0.95 if chosen else 0.8) if male else (1.04 if chosen else 1.14)
	var pitch := base + ((h / 7) % 9 - 4) * 0.022 - maxf(0.0, age - 0.6) * 0.18
	var rate := 0.95 + ((h / 63) % 7) * 0.03 - maxf(0.0, age - 0.6) * 0.3
	return {"voice": voice, "pitch": clampf(pitch, 0.6, 1.5), "rate": clampf(rate, 0.75, 1.2)}

## What should be read aloud: no quotes, score notes or markup.
static func clean(text: String) -> String:
	var t := text
	var cut := t.find("  (")
	if cut >= 0:
		t = t.substr(0, cut)
	return t.replace("“", "").replace("”", "").replace("...", ", ").replace("—", ", ").strip_edges()

static func enabled() -> bool:
	return bool(Save.data.settings.get("voices", true)) and not bool(Save.data.settings.mute)

## Returns true if the line is being spoken.
static func speak(text: String, who: Dictionary) -> bool:
	if not enabled():
		return false
	var p := profile(who, voices(), Save.data.settings.get("voice_roles", {}))
	if p.is_empty():
		return false
	var volume := int(clampf(float(Save.data.settings.get("sfx", 0.8)), 0.0, 1.0) * 100.0)
	DisplayServer.tts_speak(clean(text), p.voice, volume, p.pitch, p.rate, 0, true)
	return true

static func stop() -> void:
	if supported():
		DisplayServer.tts_stop()
