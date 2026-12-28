class_name UI
## Shared look and widget helpers.

const BG := Color(0.055, 0.075, 0.1, 0.93)
const PANEL := Color(0.09, 0.12, 0.16, 0.95)
const ACCENT := Color(0.86, 0.68, 0.3)
const TEXT := Color(0.92, 0.93, 0.95)
const DIM := Color(0.62, 0.67, 0.74)
const GOOD := Color(0.2, 0.55, 0.32)
const BAD := Color(0.66, 0.2, 0.18)
const WARN := Color(0.72, 0.5, 0.1)
const NEUTRAL := Color(0.17, 0.23, 0.31)

static var _theme: Theme

static func box(c: Color, radius := 10, border := Color(0, 0, 0, 0), bw := 0, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.border_color = border
	s.set_border_width_all(bw)
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font_size = 24
	t.set_stylebox("normal", "Button", box(NEUTRAL, 10, Color(1, 1, 1, 0.14), 1))
	t.set_stylebox("hover", "Button", box(NEUTRAL.lightened(0.08), 10, Color(1, 1, 1, 0.2), 1))
	t.set_stylebox("pressed", "Button", box(NEUTRAL.lightened(0.2), 10, ACCENT, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.12, 0.14, 0.17, 0.8), 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.52, 0.56))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14, Color(1, 1, 1, 0.08), 1, 16))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font_size("normal_font_size", "RichTextLabel", 23)
	t.set_font_size("bold_font_size", "RichTextLabel", 23)
	t.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.07, 0.1), 8, ACCENT, 1))
	for state in [["scroll", Color(1, 1, 1, 0.1)], ["grabber", ACCENT], ["grabber_highlight", ACCENT], ["grabber_pressed", ACCENT]]:
		var sb := box(state[1], 6, Color.TRANSPARENT, 0, 0)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		t.set_stylebox(state[0], "VScrollBar", sb)
	_theme = t
	return t

static func label(text: String, size := 24, color := TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func button(text: String, action: Callable, color := NEUTRAL, min_size := Vector2(150, 64), size := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	if color != NEUTRAL:
		b.add_theme_stylebox_override("normal", box(color, 10, color.lightened(0.3), 1))
		b.add_theme_stylebox_override("hover", box(color.lightened(0.1), 10, color.lightened(0.35), 1))
		b.add_theme_stylebox_override("pressed", box(color.lightened(0.22), 10, Color.WHITE, 2))
	b.pressed.connect(func():
		Audio.play("click")
		action.call())
	return b

static func vbox(sep := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func scroll(content: Control) -> ScrollContainer:
	var s: ScrollContainer = preload("res://src/core/touch_scroll.gd").new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s

static func rich(text: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.text = text
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

## Full-screen dimmed dialog with a title, body widgets and a button row.
static func modal(parent: Node, title: String, body: Array, buttons: Array, width := 980.0) -> Control:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.66)
	root.theme = theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 0)
	center.add_child(panel)
	var v := vbox(14)
	panel.add_child(v)
	var t := label(title, 40, ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var inner := vbox(10)
	for w in body:
		inner.add_child(w)
	var sc := scroll(inner)
	v.add_child(sc)
	var row := hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in buttons:
		row.add_child(b)
	v.add_child(row)
	parent.add_child(root)
	var fit := func():
		if is_instance_valid(sc) and sc.is_inside_tree():
			sc.custom_minimum_size.y = minf(inner.get_combined_minimum_size().y, root.size.y - 260)
	inner.minimum_size_changed.connect(fit)
	root.resized.connect(fit)
	fit.call_deferred()
	return root
