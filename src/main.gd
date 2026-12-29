extends Node
## Screen manager and mini-game registry.

const REGISTRY := {
	"checkpoint": {"title": "Checkpoint Officer", "script": "res://src/games/checkpoint.gd", "blurb": "Verify papers, spot forgeries and decide who enters the city."},
	"zombie": {"title": "Gate Officer: Outbreak", "script": "res://src/games/zombie.gd", "blurb": "Screen survivors at the settlement gate. One bite can end everything."},
	"border": {"title": "Border Patrol", "script": "res://src/games/border.gd", "blurb": "Inspect vehicles, passengers and cargo at an international crossing."},
	"quarantine": {"title": "Quarantine Officer", "script": "res://src/games/quarantine.gd", "blurb": "Diagnose arrivals and contain three fictional diseases."},
	"prison": {"title": "Prison Gate Officer", "script": "res://src/games/prison.gd", "blurb": "Control who gets inside a correctional facility."},
	"evac": {"title": "Evacuation Officer", "script": "res://src/games/evac.gd", "blurb": "Five disasters. Too few seats. Decide who boards."},
	"night": {"title": "Night Watch", "script": "res://src/games/night.gd", "blurb": "Live surveillance: find intruders across six cameras."},
	"supply": {"title": "Supply Inspector", "script": "res://src/games/supply.gd", "blurb": "Check shipments and keep a struggling settlement supplied."},
}

var screen: Node
var toast_layer: CanvasLayer
var perf: Node

## 3D render height for each graphics setting (menus and text always stay at full sharpness).
const RENDER_LINES := {"saver": 720, "balanced": 900, "sharp": 0}

func _ready() -> void:
	toast_layer = CanvasLayer.new()
	toast_layer.layer = 20
	add_child(toast_layer)
	Save.achievement_unlocked.connect(_toast)
	perf = load("res://src/core/perf.gd").new()
	perf.main = self
	add_child(perf)
	get_window().size_changed.connect(apply_graphics)
	apply_graphics()
	goto_menu()

func apply_graphics() -> void:
	# No 3D MSAA: on phones with Mali graphics it can leak memory every frame until the app is closed.
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = render_scale(Save.data.settings.graphics, get_window().size)

static func render_scale(preset: String, window: Vector2i) -> float:
	var lines: int = RENDER_LINES.get(preset, 900)
	if lines == 0:
		return 1.0
	return clampf(float(lines) / maxf(1.0, mini(window.x, window.y)), 0.5, 1.0)

func _swap(node: Node) -> void:
	get_tree().paused = false
	if screen:
		screen.queue_free()
		remove_child(screen)
	screen = node
	add_child(node)

func goto_menu(page := "home") -> void:
	var m: Node = load("res://src/menu.gd").new()
	m.main = self
	m.start_page = page
	_swap(m)

## Shows a loading card for one frame so building the 3D scene never looks like a freeze.
func goto_game(id: String, resume := false, mode := "career") -> void:
	var card := ColorRect.new()
	card.color = Color(0.03, 0.05, 0.08)
	card.theme = UI.theme()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label("Reporting for duty…\n" + REGISTRY[id].title, 40, UI.ACCENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(l)
	toast_layer.add_child(card)
	await get_tree().process_frame
	await get_tree().process_frame
	var g: Node = load(REGISTRY[id].script).new()
	g.main = self
	g.id = id
	g.resume_requested = resume
	g.mode = mode
	_swap(g)
	var fade := card.create_tween()
	fade.tween_property(card, "modulate:a", 0.0, 0.35)
	fade.tween_callback(card.queue_free)

func _toast(text: String) -> void:
	var p := PanelContainer.new()
	p.theme = UI.theme()
	p.add_child(UI.label("★  " + text, 24, UI.ACCENT))
	p.position = Vector2(30, 96 + 70 * toast_layer.get_child_count())
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_layer.add_child(p)
	Audio.play("levelup")
	var t := p.create_tween()
	t.tween_interval(2.6)
	t.tween_property(p, "modulate:a", 0.0, 0.6)
	t.tween_callback(p.queue_free)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if screen and screen.has_method("go_back"):
				screen.go_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			Save.save()
			if screen and screen.has_method("interrupt"):
				screen.interrupt()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and screen and screen.has_method("go_back"):
		screen.go_back()
