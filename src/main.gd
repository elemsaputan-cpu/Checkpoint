extends Node
## Screen manager. Part 2 adds a mini-game by appending one entry to REGISTRY.

const REGISTRY := {
	"checkpoint": {"title": "Checkpoint Officer", "script": "res://src/games/checkpoint.gd", "blurb": "Verify papers, spot forgeries and decide who enters the city."},
	"zombie": {"title": "Gate Officer: Outbreak", "script": "res://src/games/zombie.gd", "blurb": "Screen survivors at the settlement gate. One bite can end everything."},
	"border": {"title": "Border Patrol", "script": "res://src/games/border.gd", "blurb": "Inspect vehicles, passengers and cargo at an international crossing."},
	"quarantine": {"title": "Quarantine Officer", "script": "res://src/games/quarantine.gd", "blurb": "Diagnose arrivals and contain three fictional diseases."},
}

var screen: Node
var toast_layer: CanvasLayer

func _ready() -> void:
	toast_layer = CanvasLayer.new()
	toast_layer.layer = 20
	add_child(toast_layer)
	Save.achievement_unlocked.connect(_toast)
	apply_graphics()
	goto_menu()

func apply_graphics() -> void:
	get_viewport().scaling_3d_scale = Save.data.settings.scale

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
func goto_game(id: String, resume := false) -> void:
	var card := ColorRect.new()
	card.color = Color(0.03, 0.05, 0.08)
	card.theme = UI.theme()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_swap(g)
	card.queue_free()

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
