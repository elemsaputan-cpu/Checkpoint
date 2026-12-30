extends SceneTree
## Draws the 30 rank badges from src/core/rank_config.gd as vector art (SVG, kept in docs/badges/)
## and renders them to the PNGs the game loads (assets/ranks/).
##   godot --headless --path . -s tools/build_badges.gd

const Config := preload("res://src/core/rank_config.gd")
## The one shield used by every badge, on a 512 x 512 canvas.
const SHIELD := "M52 44 Q154 20 256 12 Q358 20 460 44 L460 270 C460 384 366 446 256 500 C146 446 52 384 52 270 Z"
const METAL := {
	"silver": ["#ffffff", "#c3ccda", "#6f7b90", "#eef2f8", "#8b96aa", "#3d475a"],
	"gold": ["#fff6c8", "#f3c955", "#96660f", "#ffe9a0", "#bd8a22", "#5f3d06"],
}

var defs := ""
var uid := 0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/ranks")
	DirAccess.make_dir_recursive_absolute("res://docs/badges")
	for id in Config.count():
		var svg := build(Config.rank(id))
		var f := FileAccess.open("res://docs/badges/badge_%02d.svg" % id, FileAccess.WRITE)
		f.store_string(svg)
		f.close()
		var img := Image.new()
		var err := img.load_svg_from_string(svg, 1.0)
		assert(err == OK)
		img.save_png(Config.ASSET % id)
		print("badge %02d %s %s" % [id, Config.rank(id).title, img.get_size()])
	quit()


# ---------------------------------------------------------------- basics

func n(v: float) -> String:
	return "%.1f" % v


func gradient(stops: Array, x1 := 0.0, y1 := 0.0, x2 := 1.0, y2 := 1.0) -> String:
	uid += 1
	var s := '<linearGradient id="g%d" x1="%s" y1="%s" x2="%s" y2="%s">' % [uid, x1, y1, x2, y2]
	for i in stops.size():
		s += '<stop offset="%.3f" stop-color="%s"/>' % [float(i) / (stops.size() - 1), stops[i]]
	defs += s + "</linearGradient>"
	return "url(#g%d)" % uid


func radial(inner: String, outer: String) -> String:
	uid += 1
	defs += '<radialGradient id="g%d" cx="0.5" cy="0.34" r="0.72"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [uid, inner, outer]
	return "url(#g%d)" % uid


func path(d: String, fill: String, extra := "") -> String:
	return '<path d="%s" fill="%s" %s/>' % [d, fill, extra]


func poly(points: Array) -> String:
	var d := "M"
	for i in points.size():
		d += ("" if i == 0 else " L") + "%s %s" % [n(points[i].x), n(points[i].y)]
	return d + " Z"


## A raised metal piece: cast shadow, metal face, dark edge.
func emblem(d: String, metal: String, edge := 3.5) -> String:
	var m: Array = METAL[metal]
	return path(d, "#000000", 'opacity="0.45" transform="translate(3,8)" fill-rule="evenodd"') \
		+ path(d, gradient([m[0], m[1], m[3], m[4]], 0.1, 0.0, 0.7, 1.0), 'stroke="%s" stroke-width="%s" stroke-linejoin="round" fill-rule="evenodd"' % [m[5], n(edge)])


func line(a: Vector2, b: Vector2, color: String, width: float, opacity := 1.0) -> String:
	return '<path d="M%s %s L%s %s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" opacity="%s"/>' % [n(a.x), n(a.y), n(b.x), n(b.y), color, n(width), opacity]


func circle(c: Vector2, r: float, fill: String, extra := "") -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="%s" %s/>' % [n(c.x), n(c.y), n(r), fill, extra]


func inset(d: float, fill: String, extra := "") -> String:
	var sx := 1.0 - 2.0 * d / 408.0
	var sy := 1.0 - 2.0 * d / 488.0
	return path(SHIELD, fill, 'transform="translate(%.3f,%.3f) scale(%.5f,%.5f)" %s' % [256.0 * (1.0 - sx), 256.0 * (1.0 - sy), sx, sy, extra])


# ---------------------------------------------------------------- shield

func shield(r: Dictionary) -> String:
	var m: Array = METAL[r.border]
	var base := Color(r.field)
	var s := path(SHIELD, "#000000", 'opacity="0.35" transform="translate(0,8)"')
	s += path(SHIELD, m[5])
	s += inset(5, gradient([m[0], m[1], m[2], m[3], m[4], m[0], m[2]]))
	s += inset(20, gradient([m[2], m[4], m[0], m[2], m[3]]))
	s += inset(27, "#070a12")
	s += inset(32, radial("#" + base.lightened(0.22).to_html(false), "#" + base.darkened(0.55).to_html(false)))
	s += inset(41, "none", 'stroke="%s" stroke-width="2.5" opacity="0.55"' % m[1])
	# fine engraved lines and a soft reflection across the enamel
	for i in 9:
		var x := 130.0 + i * 31.0
		s += line(Vector2(x, 62), Vector2(x, 400 - absf(x - 256) * 0.45), "#ffffff", 1.5, 0.05)
	s += path("M80 66 Q256 30 432 66 L432 150 Q270 178 80 250 Z", "#ffffff", 'opacity="0.09"')
	# rivets
	for p: Vector2 in [Vector2(68, 56), Vector2(444, 56), Vector2(68, 262), Vector2(444, 262), Vector2(256, 484)]:
		s += circle(p, 5.5, m[5]) + circle(p + Vector2(-1.3, -1.3), 3.0, m[0])
	return s


# ---------------------------------------------------------------- insignia

## Five-pointed star cut in ten facets, light on one side of each point and darker on the other.
func star(c: Vector2, r: float, metal: String) -> String:
	var m: Array = METAL[metal]
	var pts := []
	for i in 10:
		var a := -PI / 2 + i * PI / 5
		pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.43))
	var s := path(poly(pts), "#000000", 'opacity="0.45" transform="translate(3,8)"')
	for i in 10:
		var shade: String = (m[0] if i % 2 == 0 else m[4])
		if i >= 2 and i <= 6:
			shade = m[3] if i % 2 == 0 else m[2]
		s += path(poly([c, pts[i], pts[(i + 1) % 10]]), shade)
	s += path(poly(pts), "none", 'stroke="%s" stroke-width="%s" stroke-linejoin="round"' % [m[5], n(maxf(2.0, r * 0.045))])
	return s + circle(c, r * 0.08, m[0])


func chevrons(count: int, metal: String, crowned: bool) -> String:
	var m: Array = METAL[metal]
	var half: float = [122.0, 122.0, 122.0, 122.0, 108.0, 100.0][count]
	var thick: float = [42.0, 42.0, 38.0, 36.0, 27.0, 23.0][count]
	var gap: float = [0.0, 0.0, 60.0, 52.0, 43.0, 40.0][count]
	var rise: float = [86.0, 86.0, 76.0, 68.0, 56.0, 52.0][count]
	var star_r: float = [0.0, 52.0, 46.0, 40.0, 34.0, 32.0][count] if crowned else 0.0
	var height := (count - 1) * gap + rise + thick + (star_r * 2 + 6 if crowned else 0.0)
	var y := 246.0 - height / 2.0
	var s := ""
	if crowned:
		s += star(Vector2(256, y + star_r), star_r, metal)
		y += star_r * 2 + 6
	for i in count:
		var t := y + i * gap
		var d := poly([Vector2(256 - half, t + rise), Vector2(256, t), Vector2(256 + half, t + rise),
			Vector2(256 + half, t + rise + thick), Vector2(256, t + thick), Vector2(256 - half, t + rise + thick)])
		s += emblem(d, metal)
		s += line(Vector2(256 - half + 6, t + rise + 4), Vector2(256, t + 5), m[0], 3.0, 0.9)
		s += line(Vector2(256, t + 5), Vector2(256 + half - 6, t + rise + 4), m[0], 3.0, 0.9)
		s += line(Vector2(256 - half + 8, t + rise + thick * 0.55), Vector2(256, t + thick * 0.55), m[2], 2.5, 0.8)
		s += line(Vector2(256, t + thick * 0.55), Vector2(256 + half - 8, t + rise + thick * 0.55), m[2], 2.5, 0.8)
	return s


func ring(c: Vector2, outer: float, inner: float) -> String:
	var d := ""
	for r: float in [outer, inner]:
		d += "M%s %s A%s %s 0 1 0 %s %s A%s %s 0 1 0 %s %s Z " % [n(c.x - r), n(c.y), n(r), n(r), n(c.x + r), n(c.y), n(r), n(r), n(c.x - r), n(c.y)]
	return d


func circle_insignia(hollow: bool) -> String:
	var c := Vector2(256, 240)
	var m: Array = METAL.silver
	if hollow:
		return emblem(ring(c, 106, 66), "silver") + path(ring(c, 96, 93), m[0], 'fill-rule="evenodd" opacity="0.9"')
	return circle(c + Vector2(3, 8), 102, "#000000", 'opacity="0.45"') \
		+ circle(c, 102, gradient([m[0], m[1], m[2]]), 'stroke="%s" stroke-width="4"' % m[5]) \
		+ circle(c, 82, gradient([m[2], m[1], m[0]]), 'stroke="%s" stroke-width="2"' % m[4]) \
		+ circle(c, 66, gradient([m[0], m[3], m[1], m[4]])) \
		+ circle(c + Vector2(-22, -24), 16, "#ffffff", 'opacity="0.75"')


func diamond(c: Vector2, w: float, h: float) -> String:
	var m: Array = METAL.silver
	var t := c - Vector2(0, h / 2)
	var r := c + Vector2(w / 2, 0)
	var b := c + Vector2(0, h / 2)
	var l := c - Vector2(w / 2, 0)
	var s := path(poly([t, r, b, l]), "#000000", 'opacity="0.45" transform="translate(3,8)"')
	s += path(poly([t, c, l]), m[0]) + path(poly([t, r, c]), m[1]) + path(poly([l, c, b]), m[4]) + path(poly([c, r, b]), m[2])
	s += path(poly([t, r, b, l]), "none", 'stroke="%s" stroke-width="3.5" stroke-linejoin="round"' % m[5])
	var k := 0.46
	s += path(poly([c.lerp(t, k), c.lerp(r, k), c.lerp(b, k), c.lerp(l, k)]), gradient([m[0], m[1], m[3]]), 'stroke="%s" stroke-width="1.5"' % m[4])
	return s


func diamonds(count: int) -> String:
	var size: Vector2 = [Vector2.ZERO, Vector2(170, 230), Vector2(130, 186), Vector2(120, 156), Vector2(112, 136), Vector2(100, 128), Vector2(92, 112)][count]
	var at: Array = {
		1: [Vector2(256, 240)],
		2: [Vector2(184, 240), Vector2(328, 240)],
		3: [Vector2(184, 188), Vector2(328, 188), Vector2(256, 318)],
		4: [Vector2(256, 140), Vector2(176, 232), Vector2(336, 232), Vector2(256, 324)],
		5: [Vector2(146, 190), Vector2(256, 190), Vector2(366, 190), Vector2(201, 316), Vector2(311, 316)],
		6: [Vector2(154, 162), Vector2(256, 162), Vector2(358, 162), Vector2(205, 272), Vector2(307, 272), Vector2(256, 382)],
	}[count]
	var s := ""
	for p: Vector2 in at:
		s += diamond(p, size.x, size.y)
	return s


func bars(count: int) -> String:
	var m: Array = METAL.silver
	var w := 58.0
	var gap := 28.0
	var x := 256.0 - (count * w + (count - 1) * gap) / 2.0
	var s := ""
	for i in count:
		var d := "M%s 134 Q%s 120 %s 120 L%s 120 Q%s 120 %s 134 L%s 346 Q%s 360 %s 360 L%s 360 Q%s 360 %s 346 Z" % [n(x), n(x), n(x + 14), n(x + w - 14), n(x + w), n(x + w), n(x + w), n(x + w), n(x + w - 14), n(x + 14), n(x), n(x)]
		s += emblem(d, "silver")
		s += path("M%s 138 L%s 132 L%s 348 L%s 342 Z" % [n(x + 9), n(x + 23), n(x + 23), n(x + 9)], "#ffffff", 'opacity="0.75"')
		s += path("M%s 134 L%s 140 L%s 340 L%s 346 Z" % [n(x + w - 9), n(x + w - 20), n(x + w - 20), n(x + w - 9)], m[2], 'opacity="0.75"')
		x += w + gap
	return s


func oak(metal: String, acorns: bool) -> String:
	var m: Array = METAL[metal]
	# right half of a lobed leaf, from the tip down to the stalk: [control, control, point]
	var half := [
		[Vector2(30, 2), Vector2(40, 26), Vector2(24, 48)],
		[Vector2(70, 28), Vector2(104, 62), Vector2(52, 100)],
		[Vector2(116, 84), Vector2(150, 142), Vector2(66, 158)],
		[Vector2(116, 164), Vector2(108, 224), Vector2(42, 208)],
		[Vector2(62, 232), Vector2(40, 254), Vector2(9, 244)],
	]
	var top := Vector2(256, 96)
	var d := "M256 96"
	for c in half:
		d += " C%s %s %s %s %s %s" % [n(top.x + c[0].x), n(top.y + c[0].y), n(top.x + c[1].x), n(top.y + c[1].y), n(top.x + c[2].x), n(top.y + c[2].y)]
	d += " L263 392 L249 392 L247 340"
	for i in range(half.size() - 1, -1, -1):
		var c: Array = half[i]
		var to: Vector2 = half[i - 1][2] if i > 0 else Vector2.ZERO
		d += " C%s %s %s %s %s %s" % [n(top.x - c[1].x), n(top.y + c[1].y), n(top.x - c[0].x), n(top.y + c[0].y), n(top.x - to.x), n(top.y + to.y)]
	var s := emblem(d + " Z", metal, 4.0)
	s += line(Vector2(256, 118), Vector2(256, 384), m[2], 7.0) + line(Vector2(253, 118), Vector2(253, 340), m[0], 2.5)
	for v: Array in [[166, 36, 126], [228, 82, 184], [288, 74, 252], [322, 36, 296]]:
		for side: float in [-1.0, 1.0]:
			s += line(Vector2(256, v[0]), Vector2(256 + side * v[1], v[2]), m[2], 4.5)
			s += line(Vector2(256, v[0] - 4), Vector2(256 + side * (v[1] - 6), v[2] - 2), m[0], 1.8)
	if acorns:
		for side: float in [-1.0, 1.0]:
			# an acorn hanging outward from the stalk: stem, pointed nut, cross-hatched cap
			var at := Vector2(256 + side * 62, 366)
			var turn := -side * 0.6
			var p := func(x: float, y: float) -> String:
				var v := at + Vector2(x, y).rotated(turn)
				return "%s %s" % [n(v.x), n(v.y)]
			var q := func(x: float, y: float) -> Vector2: return at + Vector2(x, y).rotated(turn)
			s += line(Vector2(256, 350), q.call(0, -26), m[1], 8.0)
			s += emblem("M%s C%s %s %s C%s %s %s Z" % [p.call(-19, -2), p.call(-21, 30), p.call(-7, 44), p.call(0, 52), p.call(7, 44), p.call(21, 30), p.call(19, -2)], metal, 3.0)
			s += line(q.call(-9, 8), q.call(-6, 34), m[0], 4.0)
			s += emblem("M%s C%s %s %s C%s %s %s Z" % [p.call(-26, 2), p.call(-24, -36), p.call(24, -36), p.call(26, 2), p.call(12, 10), p.call(-12, 10), p.call(-26, 2)], metal, 3.0)
			for k in [-16, -4, 8]:
				s += line(q.call(k, 2), q.call(k + 12, -20), m[2], 2.5)
				s += line(q.call(-k, 2), q.call(-k - 12, -20), m[2], 2.5)
	return s


func eagle() -> String:
	var m: Array = METAL.silver
	var s := ""
	for side: float in [-1.0, 1.0]:
		var p := func(x: float, y: float) -> String: return "%s %s" % [n(256 + side * x), n(y)]
		# flight feathers, longest at the top
		for i in 6:
			var tip := Vector2(166 - i * 15, 112 + i * 40)
			var root_at := Vector2(30, 190 + i * 17)
			var mid := root_at.lerp(tip, 0.55)
			s += emblem("M%s Q%s %s Q%s %s Z" % [p.call(root_at.x, root_at.y), p.call(mid.x - 6, mid.y - 34), p.call(tip.x, tip.y), p.call(mid.x + 4, mid.y + 22), p.call(root_at.x, root_at.y + 30)], "silver", 3.0)
			s += line(Vector2(256 + side * (root_at.x + 12), root_at.y + 6), Vector2(256 + side * (tip.x - 24), tip.y + 10), m[2], 2.5, 0.9)
		# covert feathers over the shoulder
		s += emblem("M%s C%s %s %s C%s %s %s Z" % [p.call(20, 196), p.call(52, 150), p.call(100, 132), p.call(146, 122), p.call(112, 176), p.call(78, 214), p.call(24, 250)], "silver", 3.0)
		# legs and talons
		s += emblem("M%s L%s L%s L%s Z" % [p.call(14, 300), p.call(46, 340), p.call(34, 356), p.call(6, 318)], "silver", 3.0)
		for t in 3:
			s += line(Vector2(256 + side * (40), 350), Vector2(256 + side * (26 + t * 18), 372), m[1], 7.0)
	# tail fan
	for i in [-2, 2, -1, 1, 0]:
		s += emblem("M%s 312 Q%s 372 %s %s Q%s %s %s 312 Z" % [n(244), n(256 + i * 30 - 24), n(256 + i * 34), n(408 - absf(i) * 14), n(256 + i * 30 + 24), n(372), n(268)], "silver", 3.0)
	# body, neck and head turned to the eagle's right
	s += emblem("M256 176 C298 188 304 262 282 308 C272 330 264 340 256 344 C248 340 240 330 230 308 C208 262 214 188 256 176 Z", "silver")
	s += emblem("M228 200 C222 164 224 132 246 116 C262 104 290 108 296 132 C300 156 286 178 284 202 C268 190 244 190 228 200 Z", "silver")
	s += emblem("M238 130 C220 126 198 134 192 162 C204 152 214 154 220 158 C226 150 234 148 244 148 Z", "silver", 3.5)
	s += circle(Vector2(246, 130), 6.0, "#111a30") + circle(Vector2(244, 128), 2.0, "#ffffff")
	# shield on the breast
	s += emblem("M228 222 L284 222 L284 262 C284 286 270 298 256 306 C242 298 228 286 228 262 Z", "silver", 3.0)
	for x in [242, 256, 270]:
		s += line(Vector2(x, 246), Vector2(x, 288 if x == 256 else 282), "#1d47b4", 6.0)
	s += line(Vector2(234, 236), Vector2(278, 236), "#1d47b4", 8.0)
	return s


func baton(from: Vector2, to: Vector2) -> String:
	var dir := (to - from).normalized()
	var side := Vector2(-dir.y, dir.x)
	var rod := func(a: Vector2, b: Vector2, w: float) -> String:
		return poly([a + side * w, b + side * w, b - side * w, a - side * w])
	var s := emblem(rod.call(from, to, 13.0), "silver", 3.0)
	s += line(from + side * 4, to + side * 4, "#ffffff", 3.0, 0.8)
	for end: Array in [[from, from + dir * 34], [to - dir * 34, to]]:
		s += emblem(rod.call(end[0], end[1], 17.0), "gold", 3.0)
	s += emblem(rod.call(from.lerp(to, 0.5) - dir * 7, from.lerp(to, 0.5) + dir * 7, 16.0), "gold", 2.5)
	return s + circle(from, 14, METAL.gold[1], 'stroke="%s" stroke-width="3"' % METAL.gold[5]) + circle(to, 14, METAL.gold[1], 'stroke="%s" stroke-width="3"' % METAL.gold[5])


func stars(count: int, batons: bool) -> String:
	var s := ""
	if batons:
		s += baton(Vector2(158, 238), Vector2(340, 402)) + baton(Vector2(354, 238), Vector2(172, 402))
		var at := [[Vector2(132, 216), 36.0], [Vector2(186, 146), 40.0], [Vector2(256, 124), 52.0], [Vector2(326, 146), 40.0], [Vector2(380, 216), 36.0]]
		for a in at:
			s += star(a[0], a[1], "gold")
		return s
	var places: Array = {
		1: [Vector2(256, 236)],
		2: [Vector2(178, 236), Vector2(334, 236)],
		3: [Vector2(256, 156), Vector2(176, 292), Vector2(336, 292)],
		4: [Vector2(180, 164), Vector2(332, 164), Vector2(180, 312), Vector2(332, 312)],
	}[count]
	var r: float = [0.0, 128.0, 80.0, 78.0, 72.0][count]
	for p: Vector2 in places:
		s += star(p, r, "gold")
	return s


func supreme(surrounding: int) -> String:
	var m: Array = METAL.gold
	var s := ""
	var c := Vector2(256, 252)
	# sunburst behind the grand star
	for i in 24:
		var a := i * TAU / 24.0
		var far := 132.0 if i % 2 == 0 else 104.0
		s += path(poly([c, c + Vector2(cos(a - 0.05), sin(a - 0.05)) * far, c + Vector2(cos(a + 0.05), sin(a + 0.05)) * far]), m[1], 'opacity="0.28"')
	# laurel branches rising from a knot at the foot
	for side: float in [-1.0, 1.0]:
		var stem := ""
		for k in 9:
			var a := PI / 2 - side * (0.14 + k * 0.235)
			var at := c + Vector2(cos(a), sin(a)) * 142.0
			stem += ("M" if k == 0 else " L") + "%s %s" % [n(at.x), n(at.y)]
		s += path(stem, "none", 'stroke="%s" stroke-width="6" stroke-linecap="round"' % m[4])
		for k in 8:
			var a := PI / 2 - side * (0.26 + k * 0.235)
			var at := c + Vector2(cos(a), sin(a)) * 142.0
			var up := Vector2(sin(a), -cos(a)) * side
			var out := Vector2(cos(a), sin(a))
			var leaf := 40.0 - k * 1.6
			for lean: float in [-1.0, 1.0]:
				var tip := at + (up * 0.82 + out * 0.55 * lean).normalized() * leaf
				var normal := (tip - at).orthogonal().normalized() * leaf * 0.3
				var mid := at.lerp(tip, 0.5)
				s += emblem("M%s %s Q%s %s %s %s Q%s %s %s %s Z" % [n(at.x), n(at.y), n(mid.x + normal.x), n(mid.y + normal.y), n(tip.x), n(tip.y), n(mid.x - normal.x), n(mid.y - normal.y), n(at.x), n(at.y)], "gold", 2.0)
				s += line(at, at.lerp(tip, 0.8), m[2], 1.8)
	s += emblem("M232 392 L256 378 L280 392 L272 404 L286 426 L266 420 L256 404 L246 420 L226 426 L240 404 Z", "gold", 3.0)
	# the surrounding stars arch over the grand star
	for i in surrounding:
		var a := deg_to_rad(214.0 + i * (112.0 / (surrounding - 1)))
		s += star(Vector2(256, 268) + Vector2(cos(a), sin(a)) * 166.0, 27.0 if i == surrounding / 2 else 21.0, "silver")
	s += star(c, 98, "gold")
	s += star(c, 40, "silver")
	return s


func insignia(r: Dictionary) -> String:
	match r.insignia:
		"circle": return circle_insignia(r.special.get("hollow", false))
		"chevron": return chevrons(r.count, r.metal, r.special.get("star", false))
		"diamond": return diamonds(r.count)
		"bar": return bars(r.count)
		"oak": return oak(r.metal, r.special.get("acorns", false))
		"eagle": return eagle()
		"star": return stars(r.count, r.special.get("batons", false))
		"supreme": return supreme(r.special.surrounding)
	push_error("Unknown insignia " + str(r.insignia))
	return ""


func build(r: Dictionary) -> String:
	defs = ""
	uid = 0
	var body := shield(r) + insignia(r)
	return '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512"><title>%d %s</title><defs>%s</defs>%s</svg>' % [r.id, r.title.xml_escape(), defs, body]
