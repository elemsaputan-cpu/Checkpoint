extends Node
## Keeps the phone cool (frame-rate pacing) and records how each session ended,
## so a crash on a real device can be diagnosed from the Settings screen.

const LOG := "user://session.json"
const IDLE_AFTER := 4.0      # seconds without a touch before dropping to 30 fps

var main: Node
var previous := {}           # the session before this one
var _idle := 0.0
var _seconds := 0.0
var _peak := 0.0
var _tick := 0.0
var _clean := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(LOG):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(LOG))
		if parsed is Dictionary:
			previous = parsed
	_write()

## Resident memory of this app in MB (0 where the system does not expose it).
static func memory_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var line := f.get_line()
		if line.begins_with("VmRSS"):
			return line.to_int() / 1024.0
	return 0.0

func target_fps() -> int:
	if Save.data.settings.graphics == "saver":
		return 30
	if _idle < IDLE_AFTER:
		return 60
	var s: Node = main.screen if main else null
	if s and "phase" in s and s.phase in ["arriving", "leaving", "feedback"] and not get_tree().paused:
		return 60
	return 30

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton:
		_idle = 0.0
		Engine.max_fps = target_fps()

func _process(dt: float) -> void:
	# real time, so a slowed or paused game still counts
	var real := dt / maxf(Engine.time_scale, 0.001)
	_idle += real
	_seconds += real
	_tick += real
	var fps := target_fps()
	if Engine.max_fps != fps:
		Engine.max_fps = fps
	if _tick >= 10.0:
		_tick = 0.0
		_write()

func _where() -> String:
	var s: Node = main.screen if main else null
	if s and "id" in s and main.REGISTRY.has(s.id):
		return main.REGISTRY[s.id].title
	return "Menu"

func _write() -> void:
	var mb := memory_mb()
	_peak = maxf(_peak, mb)
	var f := FileAccess.open(LOG, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"seconds": int(_seconds), "memory": int(mb), "peak": int(_peak), "where": _where(), "clean": _clean}))

func _notification(what: int) -> void:
	# leaving the app on purpose (or sending it to the background) is not a crash
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE:
			_clean = true
			_write()
		NOTIFICATION_APPLICATION_RESUMED:
			_clean = false
			_idle = 0.0

func report() -> String:
	var now := memory_mb()
	var text := "App memory now: %d MB   •   Running: %d min %d s" % [now, int(_seconds) / 60, int(_seconds) % 60]
	if not previous.is_empty():
		text += "\nLast session: %d min %d s, peak %d MB, %s" % [int(previous.get("seconds", 0)) / 60, int(previous.get("seconds", 0)) % 60, int(previous.get("peak", 0)),
			"closed normally" if previous.get("clean", false) else "CLOSED UNEXPECTEDLY (%s)" % previous.get("where", "?")]
	return text
