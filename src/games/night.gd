extends "res://src/games/base_game.gd"
## Night Watch: a live surveillance shift. Switch cameras, tell intruders from residents and
## respond before they get through, while managing power and a single patrol guard.

const FEEDS := ["Main Gate", "North Fence", "Storehouse", "Housing Row", "Generator", "Water Tank"]
const BANDS := {"green": Color(0.1, 0.85, 0.25), "orange": Color(1.0, 0.5, 0.05), "blue": Color(0.1, 0.4, 1.0)}
const INTRUDERS := ["climber", "prowler", "loiter", "impostor"]

var feed := 0
var _wall_frame := 0
var wall_view := false
var events: Array = []
var actors := {}                 # event index -> Node3D
var floods: Array = []
var flash: SpotLight3D
var flash_on := false
var flood_on := false
var nv_on := false
var power_out := false
var breaker := 0.0
var guard_busy := 0.0
var fov_now := 55.0
const GUARD_ARRIVES := 2.2     # seconds for the patrol to reach the spot
const ESCORT_SPEED := 2.4
var overlay_fx: ColorRect
var feed_label: Label
var stamp_label: Label
var feed_buttons: Array = []
var alarm_flags := {}
var viewports: Array = []
var _ui_tick := 0.0
var _outage_at := -1.0

func title() -> String: return "Night Watch"
func ambience_name() -> String: return "amb_night"
func case_count(d: int) -> int: return mini(6 + d, 12)

func armband() -> String:
	return ["green", "orange", "blue"][day % 3]

func rules(_d: int) -> String:
	var t := "[color=#dbad4d][b]Tonight's patrol armband: %s[/b][/color]\n" % armband().to_upper()
	t += "• Watch six cameras. A blinking camera button means a sensor has tripped.\n"
	t += "• [b]INTRUDER[/b]: anyone hooded or masked who climbs, creeps or lingers at doors. The patrol guard responds.\n"
	t += "• [b]ALL CLEAR[/b]: residents carrying lanterns, guards with tonight's armband, stray dogs, loose tarps.\n"
	if day >= 2: t += "• Power can fail: go to [b]Breaker[/b] to restore it. Floodlights and night vision drain the battery.\n"
	if day >= 3:
		t += "• Impostors wear stolen guard uniforms: check the [b]armband colour[/b] (zoom in).\n• Some sensors are faulty. Check cameras that are not blinking.\n"
	return t + "\nA missed intruder or a false alarm counts as a mistake."

func facts() -> Array:
	return ["Tonight's armband: %s" % armband().to_upper()]

func coach_top() -> float: return 148.0

# ------------------------------------------------------------ world

func _origin(i: int) -> Vector3:
	return Vector3((i % 3) * 40.0, 0, -(i / 3) * 40.0)

func build_world() -> void:
	Scenery.environment(world, "night")
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in FEEDS.size():
		var o := _origin(i)
		var g := PlaneMesh.new()
		g.size = Vector2(30, 30)
		Scenery.mesh(world, g, Mats.pbr("ground" if i % 2 else "asphalt", Color.WHITE, 0.3, 0.95), o, Vector3.ZERO, false)
		Scenery.lamp(world, o + Vector3(-4.6, 0, -2.5), true, Color(1.0, 0.75, 0.45))
		var flood := SpotLight3D.new()
		flood.position = o + Vector3(1.0, 5.5, 4.0)
		flood.rotation = Vector3(-0.75, 0, 0)
		flood.spot_range = 16.0
		flood.spot_angle = 48.0
		flood.light_energy = 4.0
		flood.visible = false
		world.add_child(flood)
		floods.append(flood)
		match i:
			0:
				Scenery.gate(world, o + Vector3(0, 0, -5.0), 4.4)
				Scenery.barrier(world, o + Vector3(-3.8, 0, -1.8), 2.2, 0.3)
				Scenery.tower(world, o + Vector3(6.2, 0, -5.5))
			1:
				Scenery.fence(world, o + Vector3(0, 0, -4.0), 18.0)
				Scenery.building(world, o + Vector3(-7, 0, -11), Vector3(6, 5, 3), "concrete", true, 5)
				for k in 6:
					Scenery.crate(world, o + Vector3(3.5 + k % 3 * 0.6, 0, -2.6 - k / 3 * 0.6), 0.55, "wood", k * 0.3)
			2:
				Scenery.building(world, o + Vector3(0, 0, -7.5), Vector3(10, 4.2, 4), "brick", false, 8)
				Scenery.box(world, Vector3(1.3, 2.4, 0.1), o + Vector3(0.6, 1.2, -5.45), Mats.pbr("rust", Color.WHITE, 1.0, 0.6, 0.4))
				Scenery.text(world, "STORES — NO ACCESS", o + Vector3(0.6, 2.65, -5.42), 0.2, Color(0.9, 0.8, 0.5))
				for k in 4:
					Scenery.crate(world, o + Vector3(-3.6 + k * 0.7, 0, -4.6), 0.65, "wood", k * 0.2)
			3:
				for k in 3:
					Scenery.building(world, o + Vector3(-6 + k * 6, 0, -7.5), Vector3(4.6, 3.4, 3), ["plaster", "brick", "plaster"][k], false, 30 + k, true)
				Scenery.fence(world, o + Vector3(0, 0, -11.0), 20.0, 2.0)
			4:
				Scenery.box(world, Vector3(2.6, 1.5, 1.4), o + Vector3(-1.8, 0.75, -4.6), Mats.pbr("rust", Color(0.7, 0.8, 0.7), 0.8, 0.5, 0.5))
				Scenery.cyl(world, 0.12, 1.4, o + Vector3(-2.6, 2.2, -4.6), Mats.flat(Color(0.2, 0.2, 0.22), 0.5, 0.7))
				Scenery.smoke(world, o + Vector3(-2.6, 2.9, -4.6), 0.6)
				Scenery.fence(world, o + Vector3(0, 0, -6.5), 14.0)
				for k in 3:
					Scenery.cyl(world, 0.3, 0.85, o + Vector3(2.8 + k * 0.7, 0.43, -4.2), Mats.pbr("rust", Color.WHITE, 1.4, 0.6, 0.4))
			5:
				for x in [-1.2, 1.2]:
					for z in [-5.6, -7.6]:
						Scenery.cyl(world, 0.09, 3.0, o + Vector3(x - 2.0, 1.5, z), Mats.pbr("metal", Color(0.5, 0.5, 0.52), 1.0, 0.4, 0.7))
				Scenery.cyl(world, 1.9, 2.0, o + Vector3(-2.0, 4.0, -6.6), Mats.pbr("metal", Color(0.45, 0.55, 0.65), 0.6, 0.45, 0.6))
				Scenery.fence(world, o + Vector3(0, 0, -9.0), 18.0)
				pass
		# the surroundings of the chosen place, behind what each camera watches
		if i != 2 and i != 3:
			Places.backdrop(world, place, -12.5, o, true)
		else:
			Places.backdrop(world, place, -14.0, o, true)
		Scenery.security_camera(world, o + Vector3(-4.6, 3.6, -2.4), 0.6)
	flash = SpotLight3D.new()
	flash.spot_range = 18.0
	flash.spot_angle = 17.0
	flash.light_energy = 5.0
	flash.visible = false
	world.add_child(flash)
	_build_room(r)

## The surveillance room: a desk, the operator and a wall of live monitors.
func _build_room(r: RandomNumberGenerator) -> void:
	var o := Vector3(200, 0, 0)
	var g := PlaneMesh.new()
	g.size = Vector2(12, 10)
	Scenery.mesh(world, g, Mats.pbr("tiles", Color(0.35, 0.36, 0.4), 0.8), o, Vector3.ZERO, false)
	Scenery.box(world, Vector3(9, 4, 0.2), o + Vector3(0, 2, -2.2), Mats.pbr("plaster", Color(0.2, 0.23, 0.27), 0.6))
	for i in FEEDS.size():
		var sv := SubViewport.new()
		sv.size = Vector2i(384, 224)
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(sv)
		sv.world_3d = get_viewport().find_world_3d()
		var c := Camera3D.new()
		c.fov = 55
		c.environment = null
		sv.add_child(c)
		c.look_at_from_position(_cam_pos(i), _origin(i) + Vector3(0, 0.9, -3.2))
		c.current = true
		viewports.append(sv)
		var at := o + Vector3((i % 3 - 1) * 1.55, 2.55 - (i / 3) * 0.95, -2.05)
		Scenery.box(world, Vector3(1.46, 0.88, 0.08), at - Vector3(0, 0, 0.03), Mats.flat(Color(0.03, 0.03, 0.035), 0.3))
		var q := QuadMesh.new()
		q.size = Vector2(1.38, 0.8)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = sv.get_texture()
		Scenery.mesh(world, q, m, at + Vector3(0, 0, 0.02), Vector3.ZERO, false)
		Scenery.text(world, "CAM %d  %s" % [i + 1, FEEDS[i].to_upper()], at + Vector3(0, -0.34, 0.03), 0.07, Color(0.7, 1.0, 0.8))
	Scenery.desk(world, o + Vector3(0, 0, -0.6), 3.4)
	Scenery.chair(world, o + Vector3(-0.9, 0, 0.3), PI - 0.3)
	Scenery.person(world, Human.staff_spec(r, "guard"), o + Vector3(-2.5, 0, -1.3), 0.9)
	Scenery.omni(world, o + Vector3(0, 3.0, 1.0), Color(0.6, 0.72, 1.0), 0.8, 6.0)

func _cam_pos(i: int) -> Vector3:
	return _origin(i) + Vector3(-1.2 if i % 2 else 1.2, 3.4, 4.6)

# ------------------------------------------------------------ interface

func _build_hud() -> void:
	super()
	overlay_fx = ColorRect.new()
	overlay_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float night_vision = 0.0;
uniform float blackout = 0.0;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(0.12, 1.0, 0.35) * pow(l, 0.55) * 1.25, night_vision);
	c *= 0.9 + 0.1 * step(0.5, fract(FRAGCOORD.y / 4.0));
	c += (fract(sin(dot(FRAGCOORD.xy + TIME * 37.0, vec2(12.9, 78.2))) * 43758.5) - 0.5) * 0.05;
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 3.0) + floor(TIME * 20.0), vec2(41.3, 289.1))) * 9137.0);
	COLOR = vec4(mix(c, vec3(n * 0.09), blackout), 1.0);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	overlay_fx.material = mat
	hud.add_child(overlay_fx)
	hud.move_child(overlay_fx, 0)
	feed_label = UI.label("", 30, Color(0.85, 1.0, 0.9))
	feed_label.position = Vector2(24, 100)
	feed_label.add_theme_constant_override("outline_size", 8)
	feed_label.add_theme_color_override("font_outline_color", Color.BLACK)
	feed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(feed_label)

func _refresh_top() -> void:
	lbl_day.text = {"career": "Night %d" % day, "endless": "Endless %d" % day, "challenge": "Challenge", "daily": "Daily"}[mode]
	lbl_case.text = "Incidents %d" % index if mode == "endless" else "Incidents %d/%d" % [index, total]
	lbl_score.text = "Score %d   Power %d%%   Errors %d/%d" % [score, int(state.get("power", 100.0)), mistakes, lives()]

func _bar() -> void:
	for row in [tool_row, decision_row]:
		for c in row.get_children():
			row.remove_child(c)
			c.queue_free()
	feed_buttons.clear()
	for i in FEEDS.size():
		var b := UI.button("%d %s" % [i + 1, FEEDS[i]], _switch.bind(i), UI.NEUTRAL, Vector2(96, 56), 19)
		feed_buttons.append(b)
		tool_row.add_child(b)
	for t in tools():
		tool_row.add_child(UI.button(t[1], use_tool.bind(t[0]), UI.NEUTRAL, Vector2(96, 56), 19))
	_hq_button(Vector2(96, 56), 19)
	for d in decisions():
		decision_row.add_child(UI.button(d[1], decide.bind(d[0]), d[2], Vector2(170, 68), 24))
	_build_coach()

func tools() -> Array:
	return [["wall", "Wall"], ["nv", "Night Vision"], ["flood", "Floodlight"], ["torch", "Torch"], ["breaker", "Breaker"]]

func decisions() -> Array:
	return [["intruder", "INTRUDER", UI.BAD], ["clear", "ALL CLEAR", UI.GOOD]]

# ------------------------------------------------------------ shift

func shift_start() -> void:
	state.clock = 0.0
	state.done = []
	state.power = 100.0

func _make_events() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash("night|%d|%s|%s" % [day, mode, Save.today() if mode == "daily" else str(Save.data.games.night.shifts)])
	events.clear()
	var count := 120 if mode == "endless" else total
	var t := 6.0
	var quick := 1.0 / float(R.threat)
	for i in count:
		var d: int = day if mode != "endless" else 1 + i / 4
		var intruder := r.randf() < threat(0.5)
		var kind: String
		if intruder:
			var pool: Array = ["climber", "prowler", "loiter"]
			if d >= 3: pool += ["impostor", "impostor"]
			kind = pool[r.randi() % pool.size()]
		else:
			var pool: Array = ["patrol", "resident", "dog", "tarp"]
			kind = pool[r.randi() % (2 if d == 1 else 4)]
		var cam_i := r.randi() % FEEDS.size()
		for p in events:
			if p.cam == cam_i and p.start + p.dur > t:
				cam_i = (cam_i + 1) % FEEDS.size()
		var dur := maxf(11.0, (24.0 - d * 1.5) * quick)
		events.append({"i": i, "kind": kind, "cam": cam_i, "start": t, "dur": dur, "seed": r.randi(), "sensor": d < 3 or r.randf() > 0.3})
		t += maxf(6.0, (15.0 - d * 1.2) * quick) + r.randf_range(0.0, 3.0)
	_outage_at = r.randf_range(25.0, 55.0) if day >= 2 else -1.0

func next_case() -> void:
	close_dialog()
	if state.is_empty() or not state.has("done"):
		shift_start()
	state.done = state.done.map(func(x): return int(x))
	_make_events()
	_bar()
	phase = "inspect"
	_switch(0)
	Audio.play("siren", 1.6)

func _switch(i: int) -> void:
	feed = i
	wall_view = false
	for sv in viewports:
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	fov_now = 55.0
	_want_yaw = 0.0
	_want_pitch = 0.0
	Audio.play("click")

func _spawn(e: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = e.seed
	var n: Node3D
	var o := _origin(e.cam)
	if e.kind == "dog":
		n = _dog()
		world.add_child(n)
	elif e.kind == "tarp":
		n = Node3D.new()
		world.add_child(n)
		var cloth := Mats.pbr("fabric", Color(0.15, 0.25, 0.4), 2.0, 0.9, 0.0, false)
		for k in 4:
			Scenery.box(n, Vector3(0.45, 1.1 - k * 0.12, 0.05), Vector3(k * 0.42, 0.7, sin(k * 1.7) * 0.15), cloth, Vector3(0.1, k * 0.25, 0.12 * k))
	else:
		var spec := Human.random_spec(r)
		var o_: Dictionary = spec.outfit
		match e.kind:
			"climber", "prowler", "loiter":
				o_.merge({"shirt_rgb": Color(0.07, 0.07, 0.08), "pants_rgb": Color(0.05, 0.05, 0.06), "sleeve": 0.97, "jacket": false, "skirt": false, "backpack": r.randf() < 0.6, "tie": false}, true)
				spec.cap = Color(0.03, 0.03, 0.035)
				spec.mask = true
				spec.hair = "bald"
			"patrol", "impostor":
				spec = Human.staff_spec(r, "soldier")
				spec.gun = false
			"resident":
				spec.outfit.backpack = false
		n = Human.create(spec)
		world.add_child(n)
		if e.kind in ["patrol", "impostor"]:
			var band: String = armband()
			if e.kind == "impostor":
				band = BANDS.keys().filter(func(k): return k != armband())[r.randi() % 2]
			for side in [-1.0, 1.0]:
				Scenery.box(n, Vector3(0.11, 0.12, 0.13), Vector3(side * 0.24, 1.32 * n.height / 1.72, 0.02), Mats.flat(BANDS[band], 0.5, 0.0, 0.9))
		if e.kind == "resident":
			Scenery.box(n, Vector3(0.12, 0.18, 0.12), Vector3(0.34, 0.78, 0.18), Mats.flat(Color(1.0, 0.75, 0.3), 0.4, 0.0, 3.0))
			Scenery.omni(n, Vector3(0.45, 0.9, 0.35), Color(1.0, 0.7, 0.35), 0.8, 3.0)
	Scenery.blob(n, Vector3.ZERO, Vector2(0.8, 0.7))
	var side := 1.0 if r.randf() < 0.5 else -1.0
	n.set_meta("from", o + Vector3(-6.0 * side, 0, -2.6))
	n.set_meta("to", o + Vector3(4.5 * side, 0, -3.2))
	actors[e.i] = n
	_move_actor(e, n, 0.0)

func _dog() -> Node3D:
	var n := Node3D.new()
	var fur := Mats.pbr("fabric", Color(0.45, 0.33, 0.18), 5.0, 0.95, 0.0, false)
	var cap := func(r: float, h: float, at: Vector3, rot: Vector3):
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		Scenery.mesh(n, c, fur, at, rot)
	cap.call(0.14, 0.66, Vector3(0, 0.48, 0), Vector3(0, 0, PI / 2))
	cap.call(0.085, 0.3, Vector3(0.33, 0.62, 0), Vector3(0, 0, -0.7))
	Scenery.sphere(n, 0.11, Vector3(0.43, 0.74, 0), fur)
	cap.call(0.05, 0.2, Vector3(0.54, 0.71, 0), Vector3(0, 0, PI / 2))
	for z in [-0.09, 0.09]:
		for x in [-0.24, 0.24]:
			cap.call(0.042, 0.45, Vector3(x, 0.22, z), Vector3.ZERO)
	cap.call(0.035, 0.36, Vector3(-0.42, 0.55, 0), Vector3(0, 0, 1.0))
	return n

## Behaviour: each kind moves in its own recognisable way across its camera's area.
func _move_actor(e: Dictionary, n: Node3D, p: float) -> void:
	var a: Vector3 = n.get_meta("from")
	var b: Vector3 = n.get_meta("to")
	var o := _origin(e.cam)
	var at := a.lerp(b, p)
	var yaw := PI / 2 if b.x > a.x else -PI / 2
	var mode_ := "walk"
	var y := 0.0
	var sy := 1.0
	match e.kind:
		"climber":
			var spot_ := o + Vector3((a.x - o.x) * 0.25, 0, -3.6)
			if p < 0.4:
				at = a.lerp(spot_, p / 0.4)
			else:
				at = spot_ + Vector3(0, 0, -maxf(0.0, p - 0.85) * 6.0)
				yaw = PI
				mode_ = "showarm"
				y = clampf((p - 0.4) / 0.45, 0.0, 1.0) * 1.7
		"prowler":
			sy = 0.74
			at.z += sin(p * 17.0) * 0.5
		"loiter", "impostor":
			var door := o + Vector3(0.6, 0, -3.8)
			if p < 0.25:
				at = a.lerp(door, p / 0.25)
			else:
				at = door + Vector3(sin(p * 9.0) * (0.9 if e.kind == "impostor" else 0.25), 0, 0)
				yaw = sin(p * 14.0) * 1.6 + (PI if fmod(p, 0.3) < 0.15 else 0.0)
				mode_ = "idle"
		"tarp":
			at = o + Vector3(1.6, 0, -3.8)
			n.rotation.z = sin(p * 40.0) * 0.14
			yaw = 0.0
		"dog":
			at.z += sin(p * 12.0) * 0.8
			y = absf(sin(p * 90.0)) * 0.05
			yaw = 0.0 if b.x > a.x else PI
	n.position = at + Vector3(0, y, 0)
	n.rotation.y = yaw
	n.scale.y = sy
	if n is Human:
		n.mode = mode_

func _active_on(cam_i: int) -> int:
	for e in events:
		if actors.has(e.i) and e.cam == cam_i:
			return e.i
	return -1

func advice() -> String:
	return truth() if _active_on(feed) >= 0 and not power_out and not wall_view else ""

## Calls are charged once per incident on screen.
func _advice_key() -> int:
	return _active_on(feed)

func truth() -> String:
	var i := _active_on(feed)
	return "intruder" if i >= 0 and events[i].kind in INTRUDERS else "clear"

func decide(decision: String) -> void:
	if phase != "inspect" or power_out or overlay != null:
		return
	if decision == "intruder" and guard_busy > 0.0:
		say("Guard: Sandali lang, may inaasikaso pa ako. %d seconds." % ceili(guard_busy))
		return
	var i := _active_on(feed)
	if i < 0:
		if decision == "clear":
			say("Guard: Wala namang tao sa camera na 'yan.")
			return
		_score(false, -60, "Guard: False alarm, wala namang tao rito.", false)
		guard_busy = 8.0 * _guard_speed()
		return
	var e: Dictionary = events[i]
	var bad: bool = e.kind in INTRUDERS
	var good := (decision == "intruder") == bad
	var what: String = {"climber": "May umaakyat sa bakod!", "prowler": "May naka-mask na gumagapang sa dilim.", "loiter": "May naka-mask na nakatambay sa pinto.", "impostor": "Impostor! Mali ang armband niya.",
		"patrol": "Kasamahan nating guard pala.", "resident": "Residente lang na pauwi.", "dog": "Asong gala lang pala.", "tarp": "Trapal lang pala na nililipad ng hangin."}[e.kind]
	var how := ""
	if decision == "intruder":
		guard_busy = 7.0 * _guard_speed()
		how = "caught" if bad else "checked"
		_guard_response(e.cam, actors[i].position, how == "caught")
	var age: float = state.clock - e.start
	_resolve(i, how)
	_score(good, 100 + int(clampf(50.0 - age * 3.0, 0, 50)) if good else -80, what if good else "Mali ang tawag natin. " + what, good and bad)

func _guard_speed() -> float:
	return 0.5 if Save.has("guardradio") else 1.0

func _guard_response(cam_i: int, target: Vector3, escort: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = day
	var o := _origin(cam_i)
	var start := o + Vector3(8.0, 0, -0.8)
	var g := Scenery.person(world, Human.staff_spec(r, "soldier"), start, -PI / 2)
	var torch := SpotLight3D.new()
	torch.position = Vector3(0.2, 1.3, 0.3)
	torch.rotation = Vector3(-0.2, PI, 0)
	torch.spot_range = 9.0
	torch.spot_angle = 22.0
	torch.light_energy = 6.0
	g.add_child(torch)
	var meet := Vector3(target.x + 0.9, 0, target.z + 0.2)
	var tw := walk_route(g, [meet], maxf(2.0, start.distance_to(meet) / GUARD_ARRIVES))
	tw.tween_callback(func(): g.mode = "idle")
	tw.tween_property(g, "rotation:y", -PI / 2, 0.2)
	tw.tween_interval(0.5)
	# leaves the same way; when escorting, stays just behind the intruder
	tw.tween_callback(func():
		var out := walk_route(g, [o + Vector3(13.0 if escort else 12.0, 0, -0.9)], ESCORT_SPEED)
		out.tween_callback(g.queue_free))
	Audio.play("alarm")

## Ends an incident. Nobody just vanishes: "how" is "caught" (escorted out by the guard),
## "checked" (the guard looks, then they carry on) or "" (they carry on out of view).
func _resolve(i: int, how := "") -> void:
	if actors.has(i):
		var n: Node3D = actors[i]
		actors.erase(i)
		_exit_scene(events[i], n, how)
	alarm_flags.erase(events[i].cam)
	state.done.append(i)

func _exit_scene(e: Dictionary, n: Node3D, how: String) -> void:
	var o := _origin(e.cam)
	n.scale.y = 1.0
	if e.kind == "tarp":   # someone ties it down
		var flat := n.create_tween()
		if how != "": flat.tween_interval(GUARD_ARRIVES)
		flat.tween_property(n, "scale:y", 0.04, 0.7)
		flat.tween_callback(n.queue_free)
		return
	var down := Vector3(n.position.x, 0, n.position.z)
	n.create_tween().tween_property(n, "position", down, 0.25)
	n.position.y = 0.0
	var side: float = signf(n.get_meta("to").x - n.get_meta("from").x)
	var goal := o + (Vector3(12.0, 0, -1.2) if how == "caught" else Vector3(12.0 * side, 0, -3.2))
	var delay := 0.0 if how == "" else GUARD_ARRIVES + 0.6
	if n is Human:
		if how != "":
			n.mode = "idle"
		walk_route(n, [goal], ESCORT_SPEED if how == "caught" else 2.6, delay).tween_callback(n.queue_free)
	else:
		var run := n.create_tween()
		if delay > 0.0: run.tween_interval(delay)
		run.tween_callback(func(): n.rotation.y = 0.0 if goal.x > n.position.x else PI)
		run.tween_property(n, "position", goal, absf(goal.x - n.position.x) / 3.5)
		run.tween_callback(n.queue_free)

func _score(good: bool, points: int, text: String, stopped: bool) -> void:
	index += 1 if mode == "endless" or index < total else 0
	if good:
		correct += 1
		if stopped: caught += 1
	else:
		mistakes += 1
		if Save.has("union") and mistakes == 1:
			points = 0
		if spare_mistake():
			text += "  A commendation slip cancelled the mistake."
	score += points
	Save.record_decision("night", good, points, stopped, R.reward)
	if index < total:
		save_resume()
	Save.save()
	Audio.play("good" if good else "bad")
	say("%s  (%s%d)" % [text, "+" if points >= 0 else "", points], 4.5)
	_refresh_top()
	if mistakes >= lives():
		_end("The settlement no longer trusts its night watch.")

func _end(fail: String) -> void:
	phase = "done"
	_clear_actors()
	if fail != "":
		_game_over(fail)
	else:
		_finish()

func _clear_actors() -> void:
	for n in actors.values():
		n.queue_free()
	actors.clear()

func use_tool(t: String) -> void:
	if phase != "inspect":
		return
	match t:
		"wall":
			wall_view = not wall_view
			for sv in viewports:
				sv.render_target_update_mode = SubViewport.UPDATE_ONCE if wall_view else SubViewport.UPDATE_DISABLED
		"nv":
			nv_on = not nv_on
		"flood":
			flood_on = not flood_on
		"torch":
			flash_on = not flash_on
		"breaker":
			if power_out:
				breaker = 3.0
				say("Ni-re-reset na ang breaker.", 3.0)
				Audio.play("gate", 1.8)
			else:
				say("May kuryente pa. Battery, %d percent." % int(state.power), 3.0)
	Audio.play("beep")

# ------------------------------------------------------------ per frame

## The monitor wall redraws one screen every other frame, like real CCTV, instead of all six every frame.
func _refresh_wall() -> void:
	_wall_frame += 1
	if wall_view and _wall_frame % 2 == 0:
		viewports[(_wall_frame / 2) % viewports.size()].render_target_update_mode = SubViewport.UPDATE_ONCE

func _process(dt: float) -> void:
	_refresh_wall()
	_apply_camera(1.0 - exp(-dt * 8.0))
	if phase != "inspect" or overlay != null or pause_menu != null:
		return
	state.clock += dt
	guard_busy = maxf(0.0, guard_busy - dt)
	var drain := 0.1 + (1.3 if flood_on else 0.0) + (0.55 if nv_on else 0.0) + (0.25 if flash_on else 0.0)
	if Save.has("battery"): drain *= 0.6
	state.power = clampf(state.power - drain * dt, 0.0, 100.0)
	if not power_out and (state.power <= 0.0 or (_outage_at > 0 and state.clock >= _outage_at)):
		power_out = true
		_outage_at = -1.0
		Audio.play("siren", 0.6)
		say("Brownout! I-reset ang breaker!", 5.0)
	if breaker > 0.0:
		breaker -= dt
		if breaker <= 0.0:
			power_out = false
			state.power = maxf(state.power, 45.0)
			say("Okay na, may kuryente na ulit.", 3.0)
	for e in events:
		if e.i in state.done:
			continue
		if not actors.has(e.i):
			if state.clock >= e.start and state.clock < e.start + e.dur:
				_spawn(e)
				if e.sensor:
					alarm_flags[e.cam] = true
					Audio.play("beep", 0.7)
			elif state.clock >= e.start + e.dur:
				_expire(e)
		else:
			var p: float = (state.clock - e.start) / e.dur
			if p >= 1.0:
				_expire(e)
			else:
				_move_actor(e, actors[e.i], p)
		if phase != "inspect":
			return
	if mode != "endless" and (index >= total or state.done.size() >= events.size()):
		_end("")
		return
	_ui_tick -= dt
	if _ui_tick <= 0.0:
		_ui_tick = 0.25
		_refresh_top()
		for i in feed_buttons.size():
			var hot: bool = alarm_flags.has(i) and fmod(state.clock, 0.8) < 0.45
			feed_buttons[i].modulate = Color(2.2, 0.7, 0.5) if hot else (Color(1.5, 1.4, 0.8) if i == feed and not wall_view else Color.WHITE)
		var s: int = int(state.clock) * 2
		feed_label.text = ("CONTROL ROOM — tap a screen" if wall_view else "● REC   CAM %d  %s" % [feed + 1, FEEDS[feed].to_upper()]) + "   %02d:%02d" % [(22 + s / 3600) % 24, (s / 60) % 60] + ("   GUARD BUSY" if guard_busy > 0 else "") + ("   NO SIGNAL" if power_out else "")

func _expire(e: Dictionary) -> void:
	var bad: bool = e.kind in INTRUDERS
	_resolve(e.i)
	if bad:
		_score(false, -80, "Nakalusot ang intruder sa %s!" % FEEDS[e.cam], false)
	else:
		_score(true, 40, "Clear na sa %s, wala namang problema." % FEEDS[e.cam], false)

func _apply_camera(k: float) -> void:
	if viewports.is_empty():
		return
	var live := not power_out
	for i in floods.size():
		floods[i].visible = flood_on and live
	flash.visible = flash_on and live
	if overlay_fx:
		overlay_fx.material.set_shader_parameter("night_vision", 1.0 if nv_on and not wall_view else 0.0)
		overlay_fx.material.set_shader_parameter("blackout", 1.0 if power_out else 0.0)
	cam.fov = lerpf(cam.fov, 46.0 if wall_view else fov_now, k)
	cam.h_offset = 0.0
	if wall_view:
		cam.position = cam.position.lerp(Vector3(200, 2.2, 3.4), k)
		cam.look_at(Vector3(200, 1.95, -2.0))
		return
	var p := _cam_pos(feed)
	cam.position = p
	var aim := _origin(feed) + Vector3(sin(-_want_yaw) * 5.0, 0.9 + _want_pitch * 4.0, -3.2)
	cam.look_at(aim)
	flash.position = p + Vector3(0, -0.3, 0)
	flash.look_at_from_position(flash.position, aim)

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_touches[ev.index] = ev.position
			if _touches.size() == 1: _moved = 0.0
		else:
			if wall_view and _moved < 14.0:
				for i in FEEDS.size():
					var at := Vector3(200, 0, 0) + Vector3((i % 3 - 1) * 1.55, 2.55 - (i / 3) * 0.95, -2.05)
					var a := cam.unproject_position(at + Vector3(-0.69, 0.4, 0))
					var b := cam.unproject_position(at + Vector3(0.69, -0.4, 0))
					if Rect2(a, b - a).has_point(ev.position):
						_switch(i)
			_touches.erase(ev.index)
	elif ev is InputEventScreenDrag and not wall_view:
		_moved += ev.relative.length()
		if _touches.size() >= 2:
			var other := Vector2.ZERO
			for k in _touches:
				if k != ev.index: other = _touches[k]
			var before: float = (_touches.get(ev.index, ev.position) as Vector2).distance_to(other)
			var after: float = ev.position.distance_to(other)
			if after > 10.0:
				fov_now = clampf(fov_now * before / after, 18.0, 62.0)
		else:
			_want_yaw = clampf(_want_yaw + ev.relative.x * 0.003, -1.0, 1.0)
			_want_pitch = clampf(_want_pitch + ev.relative.y * 0.0015, -0.3, 0.45)
		_touches[ev.index] = ev.position
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: fov_now = maxf(fov_now * 0.88, 18.0)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: fov_now = minf(fov_now * 1.12, 62.0)

func go_back() -> void:
	if pause_menu:
		unpause()
	elif wall_view:
		use_tool("wall")
	elif overlay and phase == "inspect":
		close_dialog()
	else:
		pause()

func failure() -> String:
	return ""

func shift_report() -> String:
	return "\nIntruders stopped: [b]%d[/b]   Battery left: [b]%d%%[/b]" % [caught, int(state.get("power", 0))]
