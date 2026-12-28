class_name Documents
## Realistic-looking identity papers, ID photos rendered from the 3D models, and X-ray views.

const INK := Color(0.09, 0.1, 0.14)

class Seal extends Control:
	var genuine := true
	var color := Color(0.15, 0.25, 0.55)
	var uv := false
	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2 - 3
		var col := color
		if uv:
			if not genuine:
				return
			col = Color(0.35, 1.0, 0.75)
			draw_circle(c, r + 3, Color(0.2, 0.9, 0.7, 0.22))
		draw_arc(c, r, 0, TAU, 48, col, 3.0, true)
		draw_arc(c, r * 0.76, 0, TAU, 48, col, 1.5, true)
		for i in 24:
			var a := TAU * i / 24.0
			draw_line(c + Vector2.from_angle(a) * r * 0.8, c + Vector2.from_angle(a) * r * 0.95, col, 1.5, true)
		var points := 8 if genuine else 6
		var star := PackedVector2Array()
		for i in points * 2:
			var rad := r * (0.55 if i % 2 == 0 else 0.25)
			star.append(c + Vector2.from_angle(PI * i / points - PI / 2) * rad)
		star.append(star[0])
		draw_polyline(star, col, 2.5, true)

static func _lab(t: String, size: int, color := INK) -> Label:
	return UI.label(t, size, color)

## d: title, authority, color, fields [[name, value]], photo (Texture2D), mrz, genuine (bool, omit = no seal)
static func card(d: Dictionary, uv := false) -> Control:
	var p := PanelContainer.new()
	var paper := Color(0.2, 0.17, 0.33) if uv else Color(0.93, 0.91, 0.84)
	p.add_theme_stylebox_override("panel", UI.box(paper, 12, d.color, 3, 0))
	var v := UI.vbox(6)
	p.add_child(v)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UI.box(d.color, 8, Color.TRANSPARENT, 0, 8))
	var hv := UI.vbox(0)
	hv.add_child(_lab(d.title, 24, Color.WHITE))
	hv.add_child(_lab(d.authority, 17, Color(1, 1, 1, 0.82)))
	head.add_child(hv)
	v.add_child(head)
	var body := MarginContainer.new()
	for s in ["left", "right", "bottom"]:
		body.add_theme_constant_override("margin_" + s, 12)
	v.add_child(body)
	var bv := UI.vbox(6)
	body.add_child(bv)
	var row := UI.hbox(14)
	bv.add_child(row)
	var ink := Color(0.86, 0.86, 0.95) if uv else INK
	if d.has("photo"):
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UI.box(Color(0.6, 0.62, 0.66), 4, INK, 1, 3))
		var t := TextureRect.new()
		t.texture = d.photo
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.custom_minimum_size = Vector2(150, 188)
		frame.add_child(t)
		frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(frame)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 0)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for f in d.fields:
		grid.add_child(_lab(f[0], 17, Color(ink, 0.62)))
		var val := _lab(str(f[1]), 21, ink)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(val)
	row.add_child(grid)
	var foot := UI.hbox(10)
	var mrz := _lab(d.get("mrz", ""), 15, Color(ink, 0.7))
	mrz.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrz.clip_text = true
	foot.add_child(mrz)
	if d.has("genuine"):
		var s := Seal.new()
		s.genuine = d.genuine
		s.uv = uv
		s.color = Color(d.color, 0.85)
		s.custom_minimum_size = Vector2(76, 76)
		foot.add_child(s)
	bv.add_child(foot)
	return p

## Renders a passport-style head shot of a person spec. Returns the SubViewport (add as child, keep alive).
static func photo(owner: Node, spec: Dictionary) -> SubViewport:
	var clean: Dictionary = spec.duplicate(true)
	clean.condition = "healthy"
	clean.marks = []
	clean.erase("cap"); clean.erase("mask"); clean.erase("mood")
	clean.outfit.backpack = false
	var sv := SubViewport.new()
	sv.size = Vector2i(200, 250)
	sv.own_world_3d = true
	owner.add_child(sv)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.72, 0.76, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.9)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.35, 0.3, 0)
	sun.light_energy = 0.75
	sv.add_child(sun)
	var h := Human.create(clean)
	sv.add_child(h)
	h.set_process(false)
	var cam := Camera3D.new()
	cam.fov = 22
	sv.add_child(cam)
	var f := h.face_point()
	cam.look_at_from_position(f + Vector3(0, -0.02, 0.95), f + Vector3(0, -0.035, 0))
	cam.make_current()
	_freeze_after_render(sv)
	return sv

## Keeps the photo viewport live until it has really been drawn, then stops it to save battery.
static func _freeze_after_render(sv: SubViewport) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(sv):
			return
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE

## Baggage X-ray drawn like a real scanner: organics orange, mixed green, metals blue.
class XRay extends Control:
	var items: Array = []       # [{type, pos: Vector2 (0..1), rot, scale}]
	const SHAPES := {
		"pistol": [["b", [[-0.5, -0.22], [0.5, -0.22], [0.5, -0.02], [-0.08, -0.02], [-0.16, 0.36], [-0.42, 0.34], [-0.32, -0.02], [-0.5, -0.04]]], ["b", [[-0.08, 0.0], [0.06, 0.0], [0.04, 0.1], [-0.1, 0.1]]]],
		"knife": [["b", [[-0.55, -0.02], [0.15, -0.09], [0.15, 0.07], [-0.3, 0.06]]], ["g", [[0.15, -0.07], [0.55, -0.06], [0.55, 0.07], [0.15, 0.06]]]],
		"explosive": [["o", [[-0.36, -0.22], [0.36, -0.22], [0.36, 0.22], [-0.36, 0.22]]], ["b", [[-0.12, -0.34], [0.14, -0.34], [0.14, -0.22], [-0.12, -0.22]]], ["b", [[-0.3, -0.02], [0.3, -0.06], [0.3, -0.02], [-0.3, 0.02]]], ["b", [[-0.02, -0.3], [0.02, -0.3], [0.2, 0.2], [0.16, 0.2]]]],
		"narcotics": [["o", [[-0.34, -0.26], [0.02, -0.28], [0.04, 0.02], [-0.32, 0.04]]], ["o", [[0.06, -0.22], [0.4, -0.2], [0.38, 0.1], [0.08, 0.08]]], ["o", [[-0.2, 0.08], [0.16, 0.1], [0.14, 0.34], [-0.22, 0.32]]]],
		"laptop": [["g", [[-0.5, -0.33], [0.5, -0.33], [0.5, 0.33], [-0.5, 0.33]]], ["b", [[-0.4, -0.24], [0.1, -0.24], [0.1, 0.05], [-0.4, 0.05]]], ["b", [[0.18, 0.08], [0.4, 0.08], [0.4, 0.24], [0.18, 0.24]]]],
		"bottle": [["o", [[-0.12, -0.25], [-0.05, -0.34], [-0.05, -0.46], [0.05, -0.46], [0.05, -0.34], [0.12, -0.25], [0.12, 0.4], [-0.12, 0.4]]]],
		"phone": [["g", [[-0.11, -0.22], [0.11, -0.22], [0.11, 0.22], [-0.11, 0.22]]], ["b", [[-0.07, -0.02], [0.07, -0.02], [0.07, 0.18], [-0.07, 0.18]]]],
		"keys": [["b", [[-0.2, -0.04], [-0.1, -0.14], [0.0, -0.04], [-0.1, 0.06]]], ["b", [[-0.02, -0.06], [0.3, -0.05], [0.3, 0.02], [0.24, 0.02], [0.24, 0.07], [0.18, 0.07], [0.18, 0.02], [-0.02, 0.0]]]],
		"clothes": [["o", [[-0.42, -0.2], [-0.1, -0.33], [0.3, -0.24], [0.45, 0.06], [0.2, 0.32], [-0.22, 0.27], [-0.46, 0.08]]]],
		"shoes": [["o", [[-0.4, -0.1], [-0.15, -0.14], [0.02, 0.02], [0.3, 0.06], [0.34, 0.17], [-0.4, 0.17]]], ["g", [[-0.4, 0.17], [0.34, 0.17], [0.34, 0.23], [-0.4, 0.23]]]],
	}
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.93, 0.95, 0.96))
		for x in int(size.x / 26):
			draw_line(Vector2(x * 26, 0), Vector2(x * 26, size.y), Color(0, 0, 0, 0.04))
		var bag := Rect2(size * 0.04, size * 0.92)
		draw_style_box(UI.box(Color(0.35, 0.6, 0.45, 0.16), 46, Color(0.2, 0.35, 0.3, 0.55), 5), bag)
		draw_arc(Vector2(size.x / 2, size.y * 0.05), 46, PI, TAU, 24, Color(0.2, 0.3, 0.3, 0.6), 7, true)
		var cols := {"o": Color(0.93, 0.52, 0.08, 0.72), "g": Color(0.25, 0.6, 0.3, 0.6), "b": Color(0.07, 0.2, 0.72, 0.8)}
		for it in items:
			var xf := Transform2D(it.rot, it.pos * size).scaled_local(Vector2.ONE * size.y * 0.42 * it.get("scale", 1.0))
			for part in SHAPES[it.type]:
				var pts := PackedVector2Array()
				for q in part[1]:
					pts.append(xf * Vector2(q[0], q[1]))
				draw_colored_polygon(pts, cols[part[0]])
				pts.append(pts[0])
				draw_polyline(pts, Color(cols[part[0]], 1.0).darkened(0.25), 1.5, true)

static func xray(items: Array) -> Control:
	var x := XRay.new()
	x.items = items
	x.custom_minimum_size = Vector2(590, 380)
	return x
