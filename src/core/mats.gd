class_name Mats
## Cached PBR materials built from the generated textures.

static var _cache := {}

static func tex(n: String) -> Texture2D:
	return load("res://assets/textures/" + n)

## Textured material using world-space triplanar mapping (for scenery and props).
static func pbr(name: String, tint := Color.WHITE, scale := 0.5, rough := 0.85, metal := 0.0, world := true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s" % [name, tint, scale, rough, metal, world]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(name + ".jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = tex(name + "_n.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE * scale
	m.roughness = rough
	m.metallic = metal
	m.vertex_color_use_as_albedo = true
	_cache[key] = m
	return m

static func flat(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var key := "f|%s|%s|%s|%s" % [c, rough, metal, emit]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emit
	_cache[key] = m
	return m

static func glass(c := Color(0.7, 0.85, 0.95, 0.12)) -> StandardMaterial3D:
	return flat(c, 0.05, 0.3)
