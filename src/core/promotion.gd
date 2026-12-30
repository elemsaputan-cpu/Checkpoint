extends CanvasLayer
## Full-screen promotion announcement, shown over the shift report (never during play).
## Tier 0: badge reveal. Tier 1: a new division, or Marshal. Tier 2: Supreme Commander.

const Config := preload("res://src/core/rank_config.gd")

var queue: Array = []
var current := -1
var holder: Control


static func tier_of(id: int) -> int:
	if id == Config.count() - 1:
		return 2
	if id > 0 and (Config.rank(id).division_id != Config.rank(id - 1).division_id or id == 28):
		return 1
	return 0


## Shows every promotion that is waiting, one after another.
static func show_pending(parent: Node) -> Node:
	if Save.promotions.is_empty():
		return null
	var p: CanvasLayer = load("res://src/core/promotion.gd").new()
	p.queue = Save.promotions.duplicate()
	Save.promotions.clear()
	parent.add_child(p)
	return p


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	next()


func next() -> void:
	if holder:
		holder.queue_free()
		holder = null
	if queue.is_empty():
		queue_free()
		return
	current = queue.pop_front()
	var r: Dictionary = Config.rank(current)
	var tier := tier_of(current)

	holder = Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(holder)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.94)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(dim)
	var fx := Effects.new()
	fx.tier = tier
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(fx)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(center)
	var col := UI.vbox(10)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(col)
	var headline: String = ["PROMOTION", "NEW DIVISION  —  " + r.division.to_upper(), "SUPREME COMMAND"][tier]
	if current == 28:
		headline = "MARSHAL OF THE SERVICE"
	col.add_child(_line(headline, 34 if tier == 0 else 42, UI.ACCENT))
	var size: float = [330.0, 390.0, 440.0][tier]
	var badge: Control = Ranks.badge(current, size)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.pivot_offset = Vector2(size, size) / 2.0
	col.add_child(badge)
	var name_label := _line(r.title.to_upper(), [52, 58, 66][tier], Color.WHITE)
	col.add_child(name_label)
	col.add_child(_line("Rank %d of %d  •  %s" % [current, Config.count() - 1, r.division], 24, UI.DIM))
	var buttons := UI.hbox(20)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_child(UI.button("Continue", next, UI.GOOD, Vector2(300, 72), 28))
	if not queue.is_empty():
		buttons.add_child(UI.button("Skip to newest", skip, UI.NEUTRAL, Vector2(280, 72), 24))
	col.add_child(buttons)

	# the reveal
	var time: float = [0.45, 0.7, 1.1][tier]
	badge.scale = Vector2(0.15, 0.15)
	badge.modulate.a = 0.0
	name_label.modulate.a = 0.0
	buttons.modulate.a = 0.0
	var t := holder.create_tween()
	t.tween_property(badge, "scale", Vector2.ONE, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(badge, "modulate:a", 1.0, time * 0.6)
	t.tween_property(name_label, "modulate:a", 1.0, 0.25)
	t.tween_property(buttons, "modulate:a", 1.0, 0.2)
	Audio.play("levelup", [1.0, 0.85, 0.7][tier])


func skip() -> void:
	queue = [queue.back()]
	next()


func _line(text: String, size: int, color: Color) -> Label:
	var l := UI.label(text, size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Rings, light rays and falling gold, drawn cheaply in 2D.
class Effects extends Control:
	var tier := 0
	var age := 0.0

	func _process(delta: float) -> void:
		age += delta
		queue_redraw()

	func _draw() -> void:
		var mid := size / 2.0 - Vector2(0, 40)
		var gold := Color(1.0, 0.8, 0.35)
		if tier >= 1:
			var rays := 14 if tier == 1 else 22
			for i in rays:
				var a := age * 0.18 + i * TAU / rays
				draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a - 0.055) * size.x, mid + Vector2.from_angle(a + 0.055) * size.x]), Color(gold, 0.06 if tier == 1 else 0.09))
		for k in 1 + tier:
			var grow := clampf((age - k * 0.22) / 1.1, 0.0, 1.0)
			if grow > 0.0 and grow < 1.0:
				draw_arc(mid, 90.0 + grow * 520.0, 0.0, TAU, 72, Color(gold, 0.7 * (1.0 - grow)), 7.0, true)
		var pieces: int = [0, 36, 80][tier]
		for i in pieces:
			var x := fposmod(i * 197.3, size.x)
			var y := fposmod(i * 89.7 + age * (60.0 + (i % 7) * 22.0), size.y + 40.0) - 20.0
			var turn := age * (1.0 + i % 3) + i
			var half := Vector2.from_angle(turn) * (4.0 + i % 4 * 2.0)
			draw_line(Vector2(x, y) - half, Vector2(x, y) + half, Color(gold, 0.75), 4.0)
