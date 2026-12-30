class_name Scenery
## Procedural, textured 3D environment pieces shared by every mini-game.

static func mesh(parent: Node3D, m: Mesh, mat: Material, at: Vector3, rot := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, at: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, mat, at, rot)

static func cyl(parent: Node3D, r: float, h: float, at: Vector3, mat: Material, rot := Vector3.ZERO, top := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if top < 0 else top
	c.height = h
	c.radial_segments = 18
	c.rings = 1
	return mesh(parent, c, mat, at, rot)

static func sphere(parent: Node3D, r: float, at: Vector3, mat: Material) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	return mesh(parent, s, mat, at)

static func text(parent: Node3D, t: String, at: Vector3, size := 0.2, color := Color.WHITE, rot := Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.position = at
	l.rotation = rot
	l.font_size = 96
	l.pixel_size = size / 96.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	parent.add_child(l)
	return l

## Side profile (x = length axis, y = height) extruded across "width" with bevelled edges.
static func extrude(profile: PackedVector2Array, width: float, bevel := 0.04, taper_from := 1e9, taper := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var centre := Vector2.ZERO
	for p in profile:
		centre += p
	centre /= profile.size()
	var inner := PackedVector2Array()
	for p in profile:
		inner.append(p + (centre - p).limit_length(bevel))
	var rings := [[-width / 2, inner], [-width / 2 + bevel, profile], [width / 2 - bevel, profile], [width / 2, inner]]
	var pt := func(r: int, i: int) -> Vector3:
		var p: Vector2 = rings[r][1][i]
		var z: float = rings[r][0]
		if p.y > taper_from:
			z *= 1.0 - taper * clampf((p.y - taper_from) / 0.6, 0.0, 1.0)
		return Vector3(p.x, p.y, z)
	var area := 0.0
	var n := profile.size()
	for i in n:
		area += profile[i].cross(profile[(i + 1) % n])
	var flip := area > 0.0
	var tri := func(a: Vector3, b: Vector3, c: Vector3):
		if flip:
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		else:
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	for r in 3:
		for i in n:
			var j := (i + 1) % n
			tri.call(pt.call(r, i), pt.call(r + 1, i), pt.call(r + 1, j))
			tri.call(pt.call(r, i), pt.call(r + 1, j), pt.call(r, j))
	for r in [0, 3]:
		var ids := Geometry2D.triangulate_polygon(rings[r][1])
		for k in range(0, ids.size(), 3):
			var a: Vector3 = pt.call(r, ids[k])
			var b: Vector3 = pt.call(r, ids[k + 1])
			var c: Vector3 = pt.call(r, ids[k + 2])
			var normal := (c - a).cross(b - a)        # Godot front faces are clockwise
			if (normal.z > 0) == (r == 3):
				st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			else:
				st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
	st.generate_normals()
	return st.commit()

# ------------------------------------------------------------------ atmosphere

static func environment(world: Node3D, mood: String) -> WorldEnvironment:
	var moods := {
		#         sky top                   horizon                   ambient                  amb  sun colour               sun  angle  fog
		"day": [Color(0.25, 0.42, 0.68), Color(0.68, 0.72, 0.76), Color(0.62, 0.68, 0.8), 0.6, Color(1.0, 0.94, 0.84), 1.25, -0.85, 0.006],
		"dusk": [Color(0.12, 0.14, 0.28), Color(0.82, 0.46, 0.28), Color(0.55, 0.5, 0.64), 0.65, Color(1.0, 0.68, 0.45), 1.1, -0.45, 0.012],
		"overcast": [Color(0.3, 0.33, 0.36), Color(0.48, 0.48, 0.45), Color(0.6, 0.62, 0.62), 0.75, Color(0.82, 0.85, 0.86), 0.7, -0.9, 0.028],
		"night": [Color(0.015, 0.025, 0.06), Color(0.09, 0.11, 0.18), Color(0.3, 0.36, 0.55), 0.6, Color(0.55, 0.65, 0.95), 0.55, -0.7, 0.02],
		"sunrise": [Color(0.3, 0.38, 0.62), Color(0.96, 0.68, 0.62), Color(0.68, 0.6, 0.7), 0.7, Color(1.0, 0.8, 0.68), 1.05, -0.35, 0.01],
		"rain": [Color(0.2, 0.23, 0.28), Color(0.38, 0.4, 0.42), Color(0.55, 0.6, 0.66), 0.72, Color(0.75, 0.8, 0.88), 0.55, -0.9, 0.026],
		"indoor": [Color(0.2, 0.22, 0.25), Color(0.4, 0.42, 0.45), Color(0.7, 0.73, 0.8), 0.42, Color(1.0, 0.95, 0.87), 0.6, -0.95, 0.0],
	}
	var m: Array = moods[mood]
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = m[0]
	sm.sky_horizon_color = m[1]
	sm.ground_horizon_color = m[1]
	sm.ground_bottom_color = m[1].darkened(0.6)
	sm.sun_angle_max = 8.0
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = m[2]
	e.ambient_light_energy = m[3]
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	if m[7] > 0:
		e.fog_enabled = true
		e.fog_light_color = m[1]
		e.fog_density = m[7]
		e.fog_sky_affect = 0.2
	we.environment = e
	world.add_child(we)
	if mood == "rain":
		rain(world, 450)
	var sun := DirectionalLight3D.new()
	sun.light_color = m[4]
	sun.light_energy = m[5]
	sun.rotation = Vector3(m[6], 0.55, 0)
	sun.shadow_enabled = Save.data.settings.shadows
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 14.0
	sun.shadow_opacity = 0.85
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.7, 0.78, 1.0)
	fill.light_energy = 0.22
	fill.rotation = Vector3(-0.2, -0.9, 0)
	world.add_child(fill)
	return we

static func omni(world: Node3D, at: Vector3, color: Color, energy := 1.0, reach := 6.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	world.add_child(l)
	return l

static func rain(world: Node3D, amount := 500) -> void:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 0.7
	p.preprocess = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(8, 0.2, 5)
	p.position = Vector3(0, 6, -3)
	p.direction = Vector3(0.1, -1, 0)
	p.spread = 2.0
	p.initial_velocity_min = 9.0
	p.initial_velocity_max = 11.0
	p.gravity = Vector3(0, -6, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.78, 0.9, 0.35)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.mesh = q
	world.add_child(p)

static func smoke(world: Node3D, at: Vector3, scale := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.position = at
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 12.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.12, 0.05, 0)
	p.scale_amount_min = 0.8 * scale
	p.scale_amount_max = 1.8 * scale
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.55))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(0.16, 0.15, 0.14, 1))
	g2.set_color(1, Color(0.16, 0.15, 0.14, 0))
	gt.gradient = g2
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	q.material = m
	p.mesh = q
	world.add_child(p)

## Soft contact shadow (ambient-occlusion stand-in) under people and objects.
static func blob(parent: Node3D, at: Vector3, size: Vector2, strength := 0.55) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = size
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, strength))
	g.set_color(1, Color(0, 0, 0, 0))
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gt
	return mesh(parent, q, m, at + Vector3(0, 0.006, 0), Vector3.ZERO, false)

# ------------------------------------------------------------------ structures

static func ground(world: Node3D, tex: String, size: Vector2, scale := 0.4) -> void:
	var p := PlaneMesh.new()
	p.size = size
	mesh(world, p, Mats.pbr(tex, Color.WHITE, scale, 0.95), Vector3.ZERO, Vector3.ZERO, false)

static func barrier(world: Node3D, at: Vector3, length := 2.0, yaw := 0.0, striped := true) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	world.add_child(n)
	var prof := PackedVector2Array([Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.3, 0.1), Vector2(0.14, 0.3), Vector2(0.1, 0.85), Vector2(-0.1, 0.85), Vector2(-0.14, 0.3), Vector2(-0.3, 0.1)])
	mesh(n, extrude(prof, length, 0.02), Mats.pbr("concrete", Color.WHITE, 0.9), Vector3.ZERO, Vector3(0, PI / 2, 0))
	if striped:
		for i in int(length / 0.4):
			box(n, Vector3(0.18, 0.12, 0.004), Vector3(-length / 2 + 0.25 + i * 0.4, 0.6, 0.122), Mats.flat(Color(0.85, 0.62, 0.08) if i % 2 == 0 else Color(0.08, 0.08, 0.08), 0.6))
	blob(n, Vector3.ZERO, Vector2(length + 0.3, 1.1))
	return n

static func barrier_line(world: Node3D, from: Vector3, count: int) -> void:
	for i in count:
		barrier(world, from + Vector3(i * 2.15, 0, 0), 2.0)

static func fence(world: Node3D, at: Vector3, length: float, height := 2.6) -> void:
	var steel := Mats.pbr("metal", Color(0.6, 0.62, 0.65), 1.0, 0.45, 0.7)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var wire := CylinderMesh.new()
	wire.top_radius = 0.006
	wire.bottom_radius = 0.006
	wire.height = height * 1.25
	wire.radial_segments = 4
	wire.rings = 1
	mm.mesh = wire
	var n := int(length / 0.22)
	mm.instance_count = n * 2
	for i in n:
		for k in 2:
			var b := Basis(Vector3(0, 0, 1), 0.65 if k == 0 else -0.65)
			mm.set_instance_transform(i * 2 + k, Transform3D(b, at + Vector3(-length / 2 + i * 0.22, height / 2, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = steel
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	for i in int(length / 2.4) + 1:
		cyl(world, 0.045, height + 0.3, at + Vector3(-length / 2 + i * 2.4, (height + 0.3) / 2, 0), steel)
	cyl(world, 0.03, length, at + Vector3(0, height, 0), steel, Vector3(0, 0, PI / 2))
	for i in int(length / 0.35):
		var t := TorusMesh.new()
		t.inner_radius = 0.14
		t.outer_radius = 0.155
		t.rings = 10
		t.ring_segments = 4
		mesh(world, t, steel, at + Vector3(-length / 2 + i * 0.35, height + 0.22, 0), Vector3(0.3, 0, PI / 2), false)

static func gate(world: Node3D, at: Vector3, width := 5.0, open := false) -> Node3D:
	var n := Node3D.new()
	n.position = at
	world.add_child(n)
	var con := Mats.pbr("concrete", Color(0.85, 0.85, 0.85), 0.45)
	var rust := Mats.pbr("rust", Color.WHITE, 0.5, 0.55, 0.45)
	var doors := Node3D.new()
	doors.name = "doors"
	n.add_child(doors)
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.8, 4.2, 0.9), Vector3(s * (width / 2 + 0.4), 2.1, 0), con)
		box(n, Vector3(0.95, 0.18, 1.05), Vector3(s * (width / 2 + 0.4), 4.28, 0), con)
		box(n, Vector3(5.0, 3.0, 0.5), Vector3(s * (width / 2 + 3.3), 1.5, -0.1), con)
		var d := Node3D.new()
		d.position = Vector3(s * width / 4, 0, 0)
		doors.add_child(d)
		box(d, Vector3(width / 2 - 0.04, 3.2, 0.12), Vector3(0, 1.62, 0), rust)
		for k in 5:
			box(d, Vector3(0.07, 3.2, 0.05), Vector3(-width / 4 + 0.12 + k * (width / 2 - 0.24) / 4, 1.62, 0.08), rust)
		box(d, Vector3(width / 2, 0.12, 0.08), Vector3(0, 2.6, 0.1), rust)
		box(d, Vector3(width / 2, 0.12, 0.08), Vector3(0, 0.6, 0.1), rust)
		if open:
			d.position.x = s * width * 0.62
			d.position.z = -0.25
	box(n, Vector3(width + 1.6, 0.3, 0.4), Vector3(0, 3.9, 0), rust)
	return n

static func tower(world: Node3D, at: Vector3, guard_rng: RandomNumberGenerator = null) -> void:
	var rust := Mats.pbr("rust", Color(0.8, 0.8, 0.8), 0.7, 0.6, 0.3)
	var wood := Mats.pbr("wood", Color(0.75, 0.7, 0.65), 0.8)
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			cyl(world, 0.08, 4.0, at + Vector3(x, 2.0, z), rust)
	for k in 3:
		box(world, Vector3(2.2, 0.06, 0.05), at + Vector3(0, 1.0 + k, 0.82), rust, Vector3(0, 0, 0.55 if k % 2 == 0 else -0.55))
	box(world, Vector3(2.1, 0.14, 2.1), at + Vector3(0, 4.0, 0), wood)
	for z in [-1.0, 1.0]:
		box(world, Vector3(2.1, 0.6, 0.07), at + Vector3(0, 4.37, z), wood)
		box(world, Vector3(0.07, 0.6, 2.0), at + Vector3(z, 4.37, 0), wood)
	for x in [-0.95, 0.95]:
		for z in [-0.95, 0.95]:
			box(world, Vector3(0.08, 2.1, 0.08), at + Vector3(x, 5.1, z), wood)
	box(world, Vector3(2.5, 0.1, 2.5), at + Vector3(0, 6.2, 0), rust, Vector3(0.06, 0, 0))
	if guard_rng:
		var h := Human.create(Human.staff_spec(guard_rng, "soldier"))
		h.position = at + Vector3(0, 4.07, 0.4)
		world.add_child(h)

static func building(world: Node3D, at: Vector3, size: Vector3, tex: String, damaged: bool, seed: int, lit := false) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var wall := Mats.pbr(tex, Color(0.82, 0.82, 0.84), 0.45)
	var frame := Mats.flat(Color(0.1, 0.1, 0.11), 0.6)
	var pane := Mats.flat(Color(0.12, 0.18, 0.25), 0.08, 0.6)
	var glow := Mats.flat(Color(1.0, 0.82, 0.5), 0.5, 0.0, 1.3)
	box(world, size, at + Vector3(0, size.y / 2, 0), wall)
	box(world, Vector3(size.x + 0.3, 0.25, size.z + 0.3), at + Vector3(0, size.y, 0), Mats.pbr("concrete", Color(0.7, 0.7, 0.7), 0.5))
	var cols := int(size.x / 1.4)
	var floors := int(size.y / 1.5)
	for f in floors:
		for c in cols:
			var p := at + Vector3(-size.x / 2 + (c + 0.5) * size.x / cols, 0.95 + f * 1.45, size.z / 2)
			var broken := damaged and r.randf() < 0.4
			box(world, Vector3(0.72, 0.92, 0.06), p, frame)
			if not broken:
				box(world, Vector3(0.6, 0.8, 0.02), p + Vector3(0, 0, 0.035), glow if lit and r.randf() < 0.3 else pane)
				box(world, Vector3(0.03, 0.8, 0.02), p + Vector3(0, 0, 0.05), frame)
			box(world, Vector3(0.82, 0.07, 0.14), p + Vector3(0, -0.5, 0.05), wall)
	if damaged:
		for k in 7:
			var s := r.randf_range(0.25, 0.9)
			box(world, Vector3(s, s * 0.7, s), at + Vector3(r.randf_range(-size.x / 2, size.x / 2), s * 0.2, size.z / 2 + r.randf_range(0.2, 1.4)), wall, Vector3(r.randf(), r.randf() * 3, r.randf() * 0.6))
		for k in 4:
			box(world, Vector3(r.randf_range(0.4, 1.2), r.randf_range(0.4, 1.4), size.z), at + Vector3(r.randf_range(-size.x / 2, size.x / 2), size.y + 0.3, 0), wall, Vector3(0, 0, r.randf_range(-0.5, 0.5)))

static func city(world: Node3D, z: float, count: int, seed: int, damaged := false) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var x := -count * 2.6
	for i in count:
		var w := r.randf_range(3.6, 5.6)
		building(world, Vector3(x + w / 2, 0, z - r.randf() * 3.0), Vector3(w, r.randf_range(4.5, 10.0), 3.0), ["plaster", "brick", "concrete"][r.randi() % 3], damaged, seed + i, true)
		x += w + r.randf_range(0.2, 1.0)

static func lamp(world: Node3D, at: Vector3, on: bool, color := Color(1.0, 0.82, 0.55)) -> void:
	var steel := Mats.pbr("metal", Color(0.4, 0.42, 0.45), 1.0, 0.4, 0.7)
	cyl(world, 0.07, 4.4, at + Vector3(0, 2.2, 0), steel, Vector3.ZERO, 0.045)
	box(world, Vector3(0.6, 0.05, 0.08), at + Vector3(0.28, 4.38, 0), steel)
	box(world, Vector3(0.34, 0.09, 0.2), at + Vector3(0.55, 4.34, 0), steel)
	box(world, Vector3(0.28, 0.02, 0.16), at + Vector3(0.55, 4.29, 0), Mats.flat(color, 0.3, 0.0, 2.5 if on else 0.0))
	if on:
		omni(world, at + Vector3(0.55, 4.0, 0), color, 1.4, 7.0)

static func crate(parent: Node3D, at: Vector3, s := 0.5, tex := "wood", yaw := 0.0, tint := Color.WHITE) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	parent.add_child(n)
	box(n, Vector3.ONE * s, Vector3(0, s / 2, 0), Mats.pbr(tex, tint, 1.6))
	var dark := Mats.pbr(tex, tint * 0.6, 1.6)
	for x in [-1, 1]:
		for y in [0, 1]:
			box(n, Vector3(0.05, 0.06, s + 0.02), Vector3(x * s / 2, y * s, 0), dark)
			box(n, Vector3(s + 0.02, 0.06, 0.05), Vector3(0, y * s, x * s / 2), dark)
	return n

## Desk with monitor, keyboard, document scanner and lamp. Top surface is at y = 0.92.
static func desk(world: Node3D, at: Vector3, width := 2.6) -> Node3D:
	var n := Node3D.new()
	n.position = at
	world.add_child(n)
	var wood := Mats.pbr("wood", Color.WHITE, 1.0, 0.45)
	var dark := Mats.pbr("metal", Color(0.25, 0.27, 0.3), 1.0, 0.4, 0.6)
	box(n, Vector3(width, 0.05, 0.75), Vector3(0, 0.895, 0), wood)
	box(n, Vector3(width - 0.1, 0.8, 0.04), Vector3(0, 0.46, -0.3), dark)
	for s in [-1, 1]:
		box(n, Vector3(0.05, 0.87, 0.65), Vector3(s * (width / 2 - 0.08), 0.435, 0), dark)
	# monitor at the right-hand end
	var m := Node3D.new()
	m.position = Vector3(width / 2 - 0.45, 0.92, -0.05)
	m.rotation.y = -0.45
	n.add_child(m)
	box(m, Vector3(0.5, 0.31, 0.03), Vector3(0, 0.27, 0), Mats.flat(Color(0.04, 0.04, 0.05), 0.3))
	box(m, Vector3(0.47, 0.28, 0.005), Vector3(0, 0.27, 0.018), Mats.flat(Color(0.04, 0.2, 0.3), 0.15, 0.0, 0.7))
	cyl(m, 0.02, 0.14, Vector3(0, 0.07, -0.02), dark)
	cyl(m, 0.11, 0.015, Vector3(0, 0.008, -0.02), dark)
	var sc := text(m, "SYSTEM ONLINE", Vector3(0, 0.27, 0.022), 0.042, Color(0.6, 0.95, 1.0))
	sc.name = "screen"
	box(n, Vector3(0.36, 0.02, 0.13), Vector3(width / 2 - 0.55, 0.93, 0.24), Mats.flat(Color(0.07, 0.07, 0.08), 0.5), Vector3(0, -0.3, 0))
	# flatbed document scanner
	box(n, Vector3(0.32, 0.07, 0.24), Vector3(-width / 2 + 0.34, 0.955, 0.05), Mats.flat(Color(0.12, 0.13, 0.15), 0.35))
	box(n, Vector3(0.26, 0.005, 0.18), Vector3(-width / 2 + 0.34, 0.992, 0.05), Mats.flat(Color(0.3, 0.8, 0.95), 0.1, 0.0, 0.6))
	# stamps and pen
	for i in 2:
		var p := Vector3(-width / 2 + 0.66 + i * 0.1, 0.92, 0.2)
		cyl(n, 0.032, 0.03, p + Vector3(0, 0.015, 0), Mats.flat([Color(0.1, 0.45, 0.2), Color(0.6, 0.08, 0.06)][i], 0.4))
		cyl(n, 0.013, 0.08, p + Vector3(0, 0.07, 0), wood)
		sphere(n, 0.022, p + Vector3(0, 0.115, 0), wood)
	cyl(n, 0.005, 0.15, Vector3(-0.35, 0.926, 0.26), Mats.flat(Color(0.05, 0.08, 0.3), 0.2, 0.5), Vector3(0, 0.6, PI / 2))
	blob(n, Vector3.ZERO, Vector2(width + 0.4, 1.3), 0.45)
	Places.decorate(n, width)
	return n

static func chair(world: Node3D, at: Vector3, yaw := 0.0) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	world.add_child(n)
	var m := Mats.pbr("fabric", Color(0.12, 0.18, 0.3), 3.0)
	var steel := Mats.flat(Color(0.5, 0.52, 0.55), 0.3, 0.8)
	box(n, Vector3(0.46, 0.06, 0.46), Vector3(0, 0.46, 0), m)
	box(n, Vector3(0.46, 0.5, 0.05), Vector3(0, 0.76, -0.22), m, Vector3(-0.08, 0, 0))
	for x in [-0.2, 0.2]:
		for z in [-0.2, 0.2]:
			cyl(n, 0.018, 0.44, Vector3(x, 0.22, z), steel)
	blob(n, Vector3.ZERO, Vector2(0.8, 0.8), 0.4)

static func wheel(parent: Node3D, at: Vector3, r: float) -> void:
	var rubber := Mats.flat(Color(0.025, 0.025, 0.028), 0.9)
	var t := TorusMesh.new()
	t.inner_radius = r * 0.55
	t.outer_radius = r
	t.rings = 24
	t.ring_segments = 12
	mesh(parent, t, rubber, at, Vector3(PI / 2, 0, 0))
	cyl(parent, r * 0.6, 0.16, at, Mats.flat(Color(0.55, 0.57, 0.6), 0.25, 0.9), Vector3(PI / 2, 0, 0))
	for k in 5:
		box(parent, Vector3(r * 1.05, r * 0.12, 0.175), at, Mats.flat(Color(0.3, 0.31, 0.34), 0.35, 0.8), Vector3(0, 0, k * PI / 5))

## Vehicle facing +X. Returns a node with metadata: cargo (opening door node), shells (body meshes for X-ray), floor height.
static func vehicle(parent: Node3D, kind: String, color: Color, plate: String) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.metallic = 0.3
	paint.roughness = 0.22
	paint.clearcoat_enabled = true
	paint.rim_enabled = true
	paint.rim = 0.35
	var glass := Mats.flat(Color(0.3, 0.45, 0.58), 0.04, 0.85)
	var dark := Mats.flat(Color(0.05, 0.05, 0.055), 0.55)
	var shells: Array = []
	var w := 1.85
	var length := 4.3
	var r := 0.36
	var add := func(profile: Array, width: float, mat: Material, tf := 1e9, tp := 0.0) -> MeshInstance3D:
		var mi := Scenery.mesh(n, Scenery.extrude(PackedVector2Array(profile), width, 0.06, tf, tp), mat, Vector3.ZERO)
		shells.append(mi)
		return mi
	var cargo := Node3D.new()
	n.add_child(cargo)
	var slab := func(size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
		var mi := Scenery.box(n, size, at, mat)
		shells.append(mi)
		return mi
	var liner := Mats.pbr("metal", Color(0.42, 0.43, 0.45), 1.2, 0.6, 0.4)
	match kind:
		"sedan":
			add.call([Vector2(-1.38, 0.3), Vector2(1.75, 0.3), Vector2(2.14, 0.4), Vector2(2.16, 0.72), Vector2(1.95, 0.86), Vector2(0.95, 0.98), Vector2(-1.38, 1.0)], w, paint)
			slab.call(Vector3(0.78, 0.2, w - 0.1), Vector3(-1.75, 0.42, 0), paint)
			for z in [-1.0, 1.0]:
				slab.call(Vector3(0.78, 0.48, 0.07), Vector3(-1.75, 0.74, z * (w / 2 - 0.06)), paint)
			slab.call(Vector3(0.07, 0.42, w - 0.1), Vector3(-2.12, 0.68, 0), paint)
			add.call([Vector2(-1.4, 0.98), Vector2(1.0, 0.96), Vector2(0.38, 1.45), Vector2(-0.75, 1.48)], w - 0.1, glass, 0.95, 0.2)
			add.call([Vector2(-0.85, 1.44), Vector2(0.45, 1.42), Vector2(0.3, 1.52), Vector2(-0.7, 1.54)], w - 0.36, paint)
			box(n, Vector3(0.07, 0.5, w - 0.28), Vector3(-0.2, 1.2, 0), paint)
			cargo.position = Vector3(-1.38, 1.02, 0)
		"van":
			length = 4.7; r = 0.38
			add.call([Vector2(0.4, 0.4), Vector2(2.1, 0.4), Vector2(2.36, 0.55), Vector2(2.36, 1.05), Vector2(1.7, 1.25), Vector2(1.15, 2.1), Vector2(0.4, 2.14)], w, paint)
			add.call([Vector2(1.72, 1.27), Vector2(1.2, 2.02), Vector2(0.55, 2.02), Vector2(0.55, 1.3)], w + 0.02, glass)
			slab.call(Vector3(2.78, 0.16, w), Vector3(-0.96, 0.5, 0), paint)
			slab.call(Vector3(2.78, 0.07, w - 0.06), Vector3(-0.96, 2.11, 0), paint)
			for z in [-1.0, 1.0]:
				slab.call(Vector3(2.78, 1.52, 0.06), Vector3(-0.96, 1.33, z * (w / 2 - 0.03)), paint)
				box(n, Vector3(2.5, 0.04, 0.02), Vector3(-0.96, 1.05, z * (w / 2 + 0.005)), dark)
			box(n, Vector3(0.04, 1.5, w - 0.14), Vector3(0.38, 1.34, 0), liner)
			cargo.position = Vector3(-2.36, 2.1, 0)
		"truck":
			length = 6.2; r = 0.48; w = 2.2
			add.call([Vector2(1.4, 0.6), Vector2(3.0, 0.6), Vector2(3.1, 0.8), Vector2(3.1, 1.7), Vector2(2.75, 2.5), Vector2(1.45, 2.55)], w, paint)
			add.call([Vector2(2.99, 1.72), Vector2(2.72, 2.38), Vector2(1.95, 2.38), Vector2(1.95, 1.72)], w + 0.02, glass)
			var skin := Mats.pbr("metal", Color(0.8, 0.8, 0.82), 0.7, 0.55, 0.4)
			slab.call(Vector3(4.35, 0.1, w + 0.1), Vector3(-0.93, 1.05, 0), liner)
			slab.call(Vector3(4.35, 0.08, w + 0.1), Vector3(-0.93, 2.9, 0), skin)
			slab.call(Vector3(0.06, 1.86, w + 0.1), Vector3(1.22, 1.98, 0), skin)
			for z in [-1.0, 1.0]:
				slab.call(Vector3(4.35, 1.86, 0.06), Vector3(-0.93, 1.98, z * (w / 2 + 0.02)), skin)
				for i in 9:
					box(n, Vector3(0.05, 1.82, 0.02), Vector3(-2.9 + i * 0.5, 1.98, z * (w / 2 + 0.06)), liner)
			box(n, Vector3(6.0, 0.2, 1.1), Vector3(0, 0.88, 0), dark)
			cargo.position = Vector3(-3.12, 2.9, 0)
		_: # pickup
			length = 4.6; r = 0.41
			add.call([Vector2(-0.95, 0.45), Vector2(2.0, 0.42), Vector2(2.3, 0.6), Vector2(2.3, 1.05), Vector2(2.0, 1.15), Vector2(-0.95, 1.15)], w, paint)
			add.call([Vector2(-0.85, 1.13), Vector2(1.15, 1.13), Vector2(0.6, 1.82), Vector2(-0.8, 1.85)], w - 0.08, glass, 1.1, 0.14)
			add.call([Vector2(-0.93, 1.8), Vector2(0.66, 1.77), Vector2(0.5, 1.92), Vector2(-0.88, 1.95)], w - 0.22, paint)
			for x in [-0.86, 0.1]:
				box(n, Vector3(0.09, 0.7, w - 0.2), Vector3(x, 1.48, 0), paint)
			slab.call(Vector3(1.37, 0.24, w - 0.08), Vector3(-1.62, 0.63, 0), liner)
			for z in [-1.0, 1.0]:
				slab.call(Vector3(1.37, 0.66, 0.08), Vector3(-1.62, 0.84, z * (w / 2 - 0.05)), paint)
			cargo.position = Vector3(-2.31, 0.66, 0)
	var axles: Array = [length / 2 - 0.72, -length / 2 + 0.75]
	if kind == "truck":
		axles = [2.35, -1.55, -2.5]
	for x in axles:
		for s in [-1.0, 1.0]:
			wheel(n, Vector3(x, r, s * (w / 2 - 0.02)), r)
			cyl(n, r * 1.16, 0.04, Vector3(x, r + 0.02, s * (w / 2 - 0.12)), dark, Vector3(PI / 2, 0, 0))
	var front: float = length / 2 if kind != "truck" else 3.1
	var rear: float = -length / 2 if kind != "truck" else -3.12
	var ly := 0.68 if kind == "sedan" else (0.85 if kind != "truck" else 1.0)
	for s in [-1.0, 1.0]:
		box(n, Vector3(0.05, 0.11, 0.34), Vector3(front + 0.005, ly, s * (w / 2 - 0.34)), Mats.flat(Color(0.95, 0.95, 0.85), 0.1, 0.3, 0.8))
		box(n, Vector3(0.05, 0.13, 0.26), Vector3(rear - 0.005, ly + 0.1, s * (w / 2 - 0.24)), Mats.flat(Color(0.7, 0.04, 0.02), 0.2, 0.2, 0.6))
		box(n, Vector3(0.1, 0.14, 0.2), Vector3(front - (1.35 if kind != "truck" else 1.1), ly + (0.42 if kind == "sedan" else 0.55), s * (w / 2 + 0.11)), dark)
	box(n, Vector3(0.06, 0.2, w * 0.45), Vector3(front + 0.01, ly - 0.05, 0), dark)
	for k in 3:
		box(n, Vector3(0.012, 0.018, w * 0.43), Vector3(front + 0.045, ly - 0.11 + k * 0.06, 0), Mats.flat(Color(0.6, 0.62, 0.65), 0.2, 0.9))
	for x in [front, rear]:
		box(n, Vector3(0.12, 0.17, w - 0.05), Vector3(x, 0.46 if kind != "truck" else 0.72, 0), dark)
		var sx: float = signf(x)
		box(n, Vector3(0.012, 0.14, 0.52), Vector3(x + sx * 0.068, 0.5 if kind != "truck" else 0.75, 0), Mats.flat(Color(0.92, 0.92, 0.86), 0.5))
		text(n, plate, Vector3(x + sx * 0.078, 0.5 if kind != "truck" else 0.75, 0), 0.095, Color(0.03, 0.04, 0.1), Vector3(0, sx * PI / 2, 0))
	# cargo door: trunk lid, rear door (top hinge) or tailgate (bottom hinge)
	var open_angle := -1.75
	match kind:
		"sedan":
			box(cargo, Vector3(0.78, 0.045, w - 0.16), Vector3(-0.39, 0.0, 0), paint)
			open_angle = -1.9
		"van":
			box(cargo, Vector3(0.06, 1.68, w - 0.06), Vector3(0.0, -0.84, 0), paint)
		"truck":
			box(cargo, Vector3(0.06, 1.86, w + 0.06), Vector3(0.0, -0.93, 0), Mats.pbr("metal", Color(0.7, 0.71, 0.73), 0.8, 0.5, 0.5))
		_:
			box(cargo, Vector3(0.07, 0.5, w - 0.16), Vector3(0.0, 0.25, 0), paint)
			open_angle = 1.7
	n.set_meta("open_angle", open_angle)
	blob(n, Vector3.ZERO, Vector2(length + 1.0, w + 0.9), 0.75)
	n.set_meta("cargo", cargo)
	n.set_meta("shells", shells)
	n.set_meta("length", length)
	n.set_meta("rear", rear)
	n.set_meta("kind", kind)
	return n

# ------------------------------------------------------------------ Part 2 props

static func security_camera(world: Node3D, at: Vector3, yaw := 0.0) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	world.add_child(n)
	var body := Mats.flat(Color(0.82, 0.83, 0.85), 0.35, 0.4)
	box(n, Vector3(0.06, 0.06, 0.24), Vector3(0, 0.1, -0.12), body)
	box(n, Vector3(0.14, 0.12, 0.3), Vector3(0, 0, 0.06), body, Vector3(0.35, 0, 0))
	cyl(n, 0.045, 0.05, Vector3(0, -0.06, 0.22), Mats.flat(Color(0.02, 0.02, 0.03), 0.1, 0.8), Vector3(PI / 2 + 0.35, 0, 0))
	sphere(n, 0.012, Vector3(0.05, 0.03, 0.19), Mats.flat(Color(1, 0.1, 0.05), 0.4, 0.0, 2.0))

## A wall of vertical steel bars centred on "at".
static func bars(world: Node3D, at: Vector3, width: float, height := 3.0) -> void:
	var steel := Mats.pbr("metal", Color(0.45, 0.47, 0.5), 1.0, 0.4, 0.8)
	var n := int(width / 0.16) + 1
	for i in n:
		cyl(world, 0.018, height, at + Vector3(-width / 2 + i * width / maxi(n - 1, 1), height / 2, 0), steel)
	for y in [0.15, height * 0.55, height - 0.05]:
		box(world, Vector3(width + 0.06, 0.07, 0.06), at + Vector3(0, y, 0), steel)

## Walk-through metal detector. Returns the indicator mesh so it can change colour.
static func detector(world: Node3D, at: Vector3) -> MeshInstance3D:
	var grey := Mats.flat(Color(0.55, 0.57, 0.6), 0.4, 0.5)
	for x in [-0.55, 0.55]:
		box(world, Vector3(0.14, 2.2, 0.5), at + Vector3(x, 1.1, 0), grey)
		box(world, Vector3(0.02, 1.8, 0.3), at + Vector3(x * 0.86, 1.1, 0), Mats.flat(Color(0.1, 0.12, 0.14), 0.3))
	box(world, Vector3(1.24, 0.2, 0.5), at + Vector3(0, 2.3, 0), grey)
	return box(world, Vector3(0.4, 0.09, 0.02), at + Vector3(0, 2.3, 0.26), Mats.flat(Color(0.2, 0.9, 0.3), 0.3, 0.0, 1.5))

## Passenger bus facing +X with real window openings.
static func bus(parent: Node3D, color: Color, sign_text: String) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.metallic = 0.25
	paint.roughness = 0.3
	var glass := Mats.flat(Color(0.22, 0.34, 0.45), 0.05, 0.8)
	var dark := Mats.flat(Color(0.05, 0.05, 0.055), 0.55)
	var prof := PackedVector2Array([Vector2(-4.0, 0.55), Vector2(3.7, 0.55), Vector2(4.0, 0.8), Vector2(4.0, 1.55), Vector2(-4.0, 1.55)])
	mesh(n, extrude(prof, 2.4, 0.08), paint, Vector3.ZERO)
	box(n, Vector3(7.95, 0.22, 2.4), Vector3(0, 2.72, 0), paint)
	for i in 7:
		var x := -3.9 + i * 1.3
		box(n, Vector3(0.1, 1.1, 2.4), Vector3(x, 2.1, 0), paint)
		if i < 6:
			box(n, Vector3(1.2, 1.05, 2.34), Vector3(x + 0.65, 2.1, 0), glass)
	box(n, Vector3(0.08, 1.1, 2.3), Vector3(3.95, 2.1, 0), glass)
	for z in [-1.0, 1.0]:
		box(n, Vector3(7.9, 0.1, 0.02), Vector3(0, 1.3, z * 1.21), Mats.flat(Color(0.92, 0.92, 0.9), 0.4))
		for x in [-2.7, 2.6]:
			wheel(n, Vector3(x, 0.52, z * 1.14), 0.52)
		box(n, Vector3(0.05, 0.14, 0.34), Vector3(4.02, 1.0, z * 0.75), Mats.flat(Color(0.98, 0.96, 0.85), 0.1, 0.3, 1.2))
		box(n, Vector3(0.05, 0.16, 0.24), Vector3(-4.02, 1.1, z * 0.85), Mats.flat(Color(0.75, 0.04, 0.02), 0.2, 0.2, 0.8))
	# open passenger door with a lit frame and a step
	box(n, Vector3(0.85, 1.95, 0.02), Vector3(2.6, 1.55, 1.22), dark)
	var trim := Mats.flat(Color(0.95, 0.92, 0.7), 0.4, 0.0, 0.6)
	for x in [2.14, 3.06]:
		box(n, Vector3(0.07, 2.0, 0.05), Vector3(x, 1.55, 1.24), trim)
	box(n, Vector3(0.99, 0.07, 0.05), Vector3(2.6, 2.56, 1.24), trim)
	box(n, Vector3(0.95, 0.09, 0.3), Vector3(2.6, 0.4, 1.34), dark)
	text(n, sign_text, Vector3(-0.2, 1.05, 1.23), 0.3, Color.WHITE)
	blob(n, Vector3.ZERO, Vector2(9.0, 3.4), 0.75)
	return n

static func rubble(world: Node3D, at: Vector3, spread: float, count: int, seed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var con := Mats.pbr("concrete", Color(0.8, 0.78, 0.74), 0.8)
	var brick := Mats.pbr("brick", Color.WHITE, 1.0)
	for i in count:
		var s := r.randf_range(0.12, 0.6)
		box(world, Vector3(s * r.randf_range(0.8, 1.8), s * 0.5, s), at + Vector3(r.randf_range(-spread, spread), s * 0.18, r.randf_range(-spread * 0.5, spread * 0.5)), con if i % 3 else brick, Vector3(r.randf() * 0.5, r.randf() * 3.0, r.randf() * 0.5))

static func fire(world: Node3D, at: Vector3, scale := 1.0, light := true) -> void:
	var p := CPUParticles3D.new()
	p.amount = 36
	p.lifetime = 0.9
	p.preprocess = 1.0
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35 * scale
	p.direction = Vector3(0, 1, 0)
	p.spread = 14.0
	p.initial_velocity_min = 0.9 * scale
	p.initial_velocity_max = 2.2 * scale
	p.gravity = Vector3(0, 1.0, 0)
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.82, 0.3, 0.95))
	grad.set_color(1, Color(0.8, 0.12, 0.02, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.7) * scale
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var gt := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1))
	g2.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g2
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = gt
	q.material = m
	p.mesh = q
	world.add_child(p)
	if light:
		omni(world, at + Vector3(0, 0.8, 0.3), Color(1.0, 0.5, 0.15), 1.6 * scale, 6.0)

## Person placed in a scene with a contact shadow.
static func person(world: Node3D, spec: Dictionary, at: Vector3, yaw := 0.0) -> Human:
	var h := Human.create(spec)
	h.position = at
	h.rotation.y = yaw
	world.add_child(h)
	blob(h, Vector3.ZERO, Vector2(0.8, 0.7))
	return h
