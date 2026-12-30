class_name Human
extends Node3D
## A realistic, skinned 3D person generated from the CC0 MakeHuman base mesh.
## Appearance comes from a "spec" dictionary so the same person can be rebuilt (e.g. for ID photos).

static var _data := {}
static var _blob := PackedByteArray()

const SKIN_TONES := [Color(1.0, 0.95, 0.91), Color(0.96, 0.9, 0.83), Color(0.93, 0.82, 0.71), Color(0.8, 0.66, 0.53), Color(0.64, 0.49, 0.39), Color(0.48, 0.36, 0.29)]
const BODY_VERTS := 13380          # body vertices come first in the base mesh; the rest are helpers
const HAIR_COLORS := [Color(0.06, 0.045, 0.035), Color(0.16, 0.09, 0.05), Color(0.32, 0.19, 0.09), Color(0.55, 0.43, 0.26), Color(0.26, 0.12, 0.07), Color(0.55, 0.55, 0.56)]
const SHIRTS := [Color(0.22, 0.3, 0.45), Color(0.5, 0.14, 0.14), Color(0.2, 0.33, 0.24), Color(0.62, 0.6, 0.55), Color(0.16, 0.16, 0.18), Color(0.55, 0.42, 0.22), Color(0.36, 0.22, 0.4), Color(0.75, 0.75, 0.78), Color(0.12, 0.36, 0.42)]
const PANTS := [Color(0.1, 0.12, 0.2), Color(0.09, 0.09, 0.1), Color(0.28, 0.22, 0.15), Color(0.25, 0.27, 0.3), Color(0.14, 0.2, 0.32)]

var spec: Dictionary
var skel: Skeleton3D
var skin_res: Skin
var heads := PackedVector3Array()      # global bone head positions (rest)
var pos := PackedVector3Array()        # morphed vertex positions in metres
var nrm := PackedVector3Array()
var height := 1.7
var mode := "idle"                      # idle, walk, present, zombie, zwalk, sit
var talking := 0.0
var _t := 0.0
var _blink := 2.0
var _pose_due := 0.0
var _shape_now := {}
var _bones := {}
var _body_mi: MeshInstance3D
var _expr := {}
var _meshes: Array = []
var _eye_l := Vector3.ZERO
var _eye_r := Vector3.ZERO
var _dom := PackedByteArray()
var _arm_t := PackedFloat32Array()

# ------------------------------------------------------------------ data

static func _load() -> void:
	if not _data.is_empty():
		return
	var f := FileAccess.open("res://assets/human/human.bin", FileAccess.READ)
	var n := f.get_32()
	_data = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	_blob = f.get_buffer(f.get_length() - 4 - n)
	for key in ["pos", "bi", "bw"]:
		_data[key + "_a"] = _bytes(_data[key], 1 if key == "bi" else 4)
	_data.pos_f = (_data.pos_a as PackedByteArray).to_float32_array()
	_data.bw_f = (_data.bw_a as PackedByteArray).to_float32_array()
	for p in _data.parts.values():
		p.src_a = _bytes(p.src, 4).to_int32_array()
		p.uv_f = _bytes(p.uv, 4).to_float32_array()
		p.idx_a = _bytes(p.idx, 4).to_int32_array()
	for t in _data.targets.values():
		t.i_a = _bytes(t.i, 4).to_int32_array()
		t.d_f = _bytes(t.d, 4).to_float32_array()

static func _bytes(ref: Array, size: int) -> PackedByteArray:
	return _blob.slice(int(ref[0]), int(ref[0]) + int(ref[1]) * size)

# ------------------------------------------------------------------ spec

static func random_spec(rng: RandomNumberGenerator, opt := {}) -> Dictionary:
	var male: bool = opt.get("male", rng.randf() < 0.55)
	var age: float = opt.get("age", pow(rng.randf(), 1.4))
	var tone := rng.randi_range(0, 5)
	var race := {"caucasian": 0.0, "african": 0.0, "asian": 0.0}
	if tone >= 4:
		race.african = rng.randf_range(0.6, 1.0)
		race.caucasian = 1.0 - race.african
	else:
		race.asian = rng.randf_range(0.6, 1.0) if rng.randf() < 0.4 else rng.randf_range(0.0, 0.2)
		race.caucasian = 1.0 - race.asian
	var feats := {}
	for k in ["nose", "nose_len", "nose_curve", "chin_w", "chin_h", "jaw", "chin_p", "head_w", "head_h", "head_fat", "mouth_w", "lip_u", "lip_l", "cheek", "cheekb", "eye", "brow", "ear"]:
		feats[k] = rng.randf_range(-0.7, 0.7)
	var hair_i := rng.randi_range(0, 4)
	if age > 0.65:
		hair_i = 5
	var styles := ["short", "short", "buzz", "medium", "bald"] if male else ["long", "long", "bun", "medium", "bob"]
	var long_sleeve := rng.randf() < 0.6
	var spec := {
		"male": male, "age": age, "weight": clampf(rng.randfn(0.0, 0.4), -0.8, 0.9),
		"height": rng.randf_range(-0.5, 0.5), "race": race, "tone": tone, "features": feats,
		"shape": ["square", "round", "oval", "triangular", "diamond", "rectangular"][rng.randi() % 6], "shape_w": rng.randf_range(0.1, 0.6),
		"hair": styles[rng.randi() % styles.size()], "hair_color": hair_i,
		"eyes": ["brown", "dark", "brown", "blue", "green"][rng.randi() % 5] if tone < 3 else ["brown", "dark"][rng.randi() % 2],
		"beard": male and rng.randf() < 0.18,
		"glasses": rng.randf() < 0.16,
		"outfit": {"shirt": rng.randi() % SHIRTS.size(), "pants": rng.randi() % PANTS.size(), "sleeve": 0.97 if long_sleeve else 0.34,
			"jacket": rng.randf() < 0.28, "jacket_color": rng.randi() % SHIRTS.size(), "skirt": not male and rng.randf() < 0.22,
			"backpack": rng.randf() < 0.15, "tie": male and rng.randf() < 0.12},
		"condition": "healthy", "marks": [],
	}
	for k in opt:
		spec[k] = opt[k]
	return spec

## Uniformed staff (officers, medics, guards).
static func staff_spec(rng: RandomNumberGenerator, kind: String) -> Dictionary:
	var team: String = Save.data.equipped.team
	if team != "":
		rng.state = hash("%s|%d" % [team, rng.state])
	var s := random_spec(rng, {"age": rng.randf_range(0.05, 0.5)})
	s.hair = "short" if s.male else "bun"
	s.glasses = false
	var o: Dictionary = s.outfit
	o.jacket = false; o.skirt = false; o.backpack = false; o.tie = false; o.sleeve = 0.97
	match kind:
		"police":
			o.shirt_rgb = Color(0.12, 0.17, 0.3); o.pants_rgb = Color(0.07, 0.08, 0.12); s.cap = Color(0.07, 0.09, 0.16); o.badge = true
		"medic":
			o.shirt_rgb = Color(0.25, 0.55, 0.55); o.pants_rgb = Color(0.22, 0.45, 0.47); o.coat = true; s.mask = true
		"soldier":
			o.shirt_rgb = Color(0.25, 0.28, 0.17); o.pants_rgb = Color(0.2, 0.22, 0.14); s.cap = Color(0.2, 0.23, 0.14); o.vest = Color(0.16, 0.17, 0.12); s.gun = true
		"guard":
			o.shirt_rgb = Color(0.55, 0.62, 0.72); o.pants_rgb = Color(0.08, 0.09, 0.11); o.vest = Color(0.85, 0.6, 0.05); s.cap = Color(0.1, 0.12, 0.16)
	var uniform: String = Save.data.equipped.uniform
	if uniform != "" and kind in ["police", "guard"]:
		o.shirt_rgb = Modes.UNIFORMS[uniform]; o.pants_rgb = Modes.UNIFORMS[uniform] * 0.55
		if s.has("cap"): s.cap = Modes.UNIFORMS[uniform] * 0.8
	return s

static func create(p_spec: Dictionary) -> Human:
	var h := Human.new()
	h.spec = p_spec
	h._build()
	return h

# ------------------------------------------------------------------ geometry

func _build() -> void:
	_load()
	_morph()
	_make_skeleton()
	_classify()
	_make_body()
	_make_eyes()
	_make_clothes()
	_make_hair()
	_make_props()
	_make_marks()
	_t = randf() * 10.0
	_pose(0.0)

func _weights_for_macros() -> Dictionary:
	var w := {}
	var g: String = "male" if spec.male else "female"
	var age: float = spec.age
	var wt: float = spec.weight
	var ages := {"young": 1.0 - age, "old": age}
	var wts := {"min": maxf(-wt, 0.0), "average": 1.0 - absf(wt), "max": maxf(wt, 0.0)}
	for a in ages:
		for k in wts:
			w["u_%s_%s_%s" % [g, a, k]] = ages[a] * wts[k]
		for r in spec.race:
			w["r_%s_%s_%s" % [r, g, a]] = ages[a] * spec.race[r]
	var hv: float = spec.height
	w["h_%s_%s" % [g, "max" if hv > 0 else "min"]] = absf(hv)
	for k in spec.features:
		var v: float = spec.features[k]
		w[k + ("+" if v > 0 else "-")] = absf(v)
		if k in ["cheek", "cheekb", "eye", "ear"]:
			w[k + "_r" + ("+" if v > 0 else "-")] = absf(v)
	w["shape_" + spec.shape] = spec.shape_w
	return w

func _morph() -> void:
	var base: PackedFloat32Array = _data.pos_f
	var n: int = int(_data.nv)
	pos.resize(n)
	for i in n:
		pos[i] = Vector3(base[i * 3], base[i * 3 + 1], base[i * 3 + 2])
	var w := _weights_for_macros()
	for name in w:
		var amt: float = w[name]
		if amt < 0.01 or not _data.targets.has(name):
			continue
		var t: Dictionary = _data.targets[name]
		var idx: PackedInt32Array = t.i_a
		var d: PackedFloat32Array = t.d_f
		for k in idx.size():
			var j := k * 3
			pos[idx[k]] += Vector3(d[j], d[j + 1], d[j + 2]) * amt
	# decimetres -> metres, feet on the floor
	var src: PackedInt32Array = _data.parts.body.src_a
	var lo := 1e9
	var hi := -1e9
	for i in src:
		lo = minf(lo, pos[i].y)
		hi = maxf(hi, pos[i].y)
	for i in n:
		pos[i] = (pos[i] - Vector3(0, lo, 0)) * 0.1
	height = (hi - lo) * 0.1
	# smooth normals over the shared (unsplit) vertices
	nrm.resize(n)
	for part in _data.parts.values():
		var ps: PackedInt32Array = part.src_a
		var ix: PackedInt32Array = part.idx_a
		for k in range(0, ix.size(), 3):
			var a := ps[ix[k]]
			var b := ps[ix[k + 1]]
			var c := ps[ix[k + 2]]
			var f := (pos[b] - pos[a]).cross(pos[c] - pos[a])
			nrm[a] += f; nrm[b] += f; nrm[c] += f
	for i in n:
		nrm[i] = nrm[i].normalized()

func _mean(ids: Array) -> Vector3:
	var s := Vector3.ZERO
	for i in ids:
		s += pos[int(i)]
	return s / ids.size()

func _make_skeleton() -> void:
	skel = Skeleton3D.new()
	add_child(skel)
	skin_res = Skin.new()
	var bones: Array = _data.bones
	heads.resize(bones.size())
	for i in bones.size():
		var b: Dictionary = bones[i]
		heads[i] = _mean(b.head)
		skel.add_bone(b.name)
		_bones[b.name] = i
		var par := int(b.parent)
		var local := heads[i]
		if par >= 0:
			skel.set_bone_parent(i, par)
			local -= heads[par]
		skel.set_bone_rest(i, Transform3D(Basis(), local))
		skin_res.add_bind(i, Transform3D(Basis(), -heads[i]))
	skel.reset_bone_poses()
	var part: PackedInt32Array = _data.parts.eyes.src_a
	var ln := 0
	var rn := 0
	for i in part:
		if pos[i].x > 0: _eye_l += pos[i]; ln += 1
		else: _eye_r += pos[i]; rn += 1
	_eye_l /= maxi(ln, 1)
	_eye_r /= maxi(rn, 1)

func _classify() -> void:
	var bi: PackedByteArray = _data.bi_a
	var n := pos.size()
	_dom.resize(n)
	_arm_t.resize(n)
	var kind := []
	for b in _data.bones:
		var nm: String = b.name
		var k := 0 # torso
		if nm.begins_with("upperarm") or nm.begins_with("lowerarm") or nm.begins_with("hand") or nm.begins_with("index") or nm.begins_with("middle") or nm.begins_with("pinky") or nm.begins_with("ring") or nm.begins_with("thumb"):
			k = 1 # arm
		elif nm == "head": k = 2
		elif nm.begins_with("neck"): k = 3
		elif nm.begins_with("thigh") or nm.begins_with("calf") or nm.begins_with("foot") or nm.begins_with("ball"):
			k = 4 # leg
		kind.append(k)
	var sh_l := heads[_bones.upperarm_l]
	var wr_l := heads[_bones.hand_l]
	var axis := wr_l - sh_l
	var len2 := axis.length_squared()
	for i in n:
		_dom[i] = kind[bi[i * 4]]
		if _dom[i] == 1:
			var p := pos[i]
			p.x = absf(p.x)
			_arm_t[i] = (p - sh_l).dot(axis) / len2

## Signed distance (metres) of vertex i inside a garment; positive = covered.
func _cover(i: int, g: Dictionary) -> float:
	var p := pos[i]
	var d := _dom[i]
	match g.kind:
		"top":
			if d == 1:
				return (g.sleeve - _arm_t[i]) * 0.55
			if d == 0 or d == 3:
				return minf(g.neck - p.y - maxf(0.0, g.vneck - absf(p.x)) * g.vdepth * float(p.z > 0), p.y - g.hem)
			return -1.0
		"pants":
			if d == 0 or d == 4:
				return minf(g.waist - p.y, p.y - g.hem)
			if d == 1 and _arm_t[i] < 0:
				return -1.0
			return -1.0
		"shoes":
			if d == 4:
				return g.top - p.y
			return -1.0
		"mask":
			if d == 2 or d == 3:
				var e := (_eye_l + _eye_r) * 0.5
				return minf(minf(e.y - 0.028 - p.y, p.y - (e.y - 0.125)), p.z - (e.z - 0.055))
			return -1.0
		"beard":
			if d == 2 or d == 3:
				var e := (_eye_l + _eye_r) * 0.5
				var mouth := e.y - 0.075
				var lips := 0.014 - Vector2(p.x * 0.6, p.y - mouth).length()
				return minf(minf(minf(e.y - 0.048 - p.y, p.y - (e.y - 0.15)), p.z - (e.z - 0.07)), -lips)
			return -1.0
		"gloves":
			return (_arm_t[i] - 0.93) * 0.55 if d == 1 else -1.0
		"hair":
			if d != 2 and d != 3:
				return -1.0
			var e := (_eye_l + _eye_r) * 0.5
			var z := p.z - e.z
			var thr: float
			if z > -0.015: thr = e.y + 0.062 - minf(absf(p.x), 0.05) * 0.1
			elif z > -0.085: thr = lerpf(e.y - 0.002, e.y + 0.062, clampf((z + 0.085) / 0.07, 0.0, 1.0))
			else: thr = lerpf(e.y - 0.07, e.y - 0.002, clampf((z + 0.14) / 0.055, 0.0, 1.0))
			return p.y - thr - g.get("raise", 0.0)
	return -1.0

func _garment_list() -> Array:
	var o: Dictionary = spec.outfit
	var neck_y := heads[_bones.neck_01].y
	var waist := heads[_bones.spine_01].y + 0.05
	var list := []
	var shirt_c: Color = o.get("shirt_rgb", SHIRTS[int(o.shirt) % SHIRTS.size()])
	var pants_c: Color = o.get("pants_rgb", PANTS[int(o.pants) % PANTS.size()])
	list.append({"kind": "top", "sleeve": float(o.sleeve), "torn": spec.condition == "zombie", "neck": neck_y + 0.015, "vneck": 0.05, "vdepth": 0.9, "hem": waist - 0.11, "color": shirt_c, "off": 0.0095, "smooth": 4})
	list.append({"kind": "pants", "waist": waist, "hem": 0.07, "color": pants_c, "off": 0.0065, "smooth": 6})
	if o.get("jacket", false):
		list.append({"kind": "top", "sleeve": 0.96, "neck": neck_y + 0.005, "vneck": 0.085, "vdepth": 2.2, "hem": waist - 0.14, "color": SHIRTS[int(o.get("jacket_color", 4)) % SHIRTS.size()] * 0.7, "off": 0.022, "smooth": 7})
	if o.get("coat", false):
		list.append({"kind": "top", "sleeve": 0.95, "neck": neck_y, "vneck": 0.08, "vdepth": 2.6, "hem": waist - 0.19, "color": Color(0.86, 0.88, 0.9), "off": 0.022, "smooth": 7})
		list.append({"kind": "gloves", "color": Color(0.25, 0.45, 0.8), "off": 0.002, "smooth": 0, "rough": 0.35})
	if o.has("vest"):
		list.append({"kind": "top", "sleeve": -0.02, "neck": neck_y - 0.03, "vneck": 0.07, "vdepth": 1.4, "hem": waist - 0.02, "color": o.vest, "off": 0.028, "smooth": 8})
	if spec.get("mask", false):
		list.append({"kind": "mask", "color": Color(0.55, 0.75, 0.82), "off": 0.011, "smooth": 3})
	if spec.get("beard", false):
		list.append({"kind": "beard", "color": HAIR_COLORS[spec.hair_color] * 0.75, "off": 0.0025, "smooth": 1, "tex": "hair.jpg"})
	return list

## Builds one skinned surface from a part, with optional per-source-vertex offsets/alpha/colour.
func _surface(part: String, verts: PackedVector3Array, keep := PackedByteArray(), alpha := PackedFloat32Array(), ao := false, uv_scale := 1.0, shapes := []) -> ArrayMesh:
	var p: Dictionary = _data.parts[part]
	var src: PackedInt32Array = p.src_a
	var uv: PackedFloat32Array = p.uv_f
	var idx: PackedInt32Array = p.idx_a
	var remap := PackedInt32Array()
	remap.resize(src.size())
	remap.fill(-1)
	var used := PackedInt32Array()
	var out_idx := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		var a := idx[k]
		var b := idx[k + 1]
		var c := idx[k + 2]
		if not keep.is_empty() and (keep[src[a]] == 0 and keep[src[b]] == 0 and keep[src[c]] == 0):
			continue
		for q in [a, c, b]:          # Godot uses clockwise front faces
			if remap[q] < 0:
				remap[q] = used.size()
				used.append(q)
			out_idx.append(remap[q])
	if used.is_empty():
		return null
	var n := used.size()
	var av := PackedVector3Array(); av.resize(n)
	var an := PackedVector3Array(); an.resize(n)
	var au := PackedVector2Array(); au.resize(n)
	var ac := PackedColorArray(); ac.resize(n)
	var ab := PackedInt32Array(); ab.resize(n * 4)
	var aw := PackedFloat32Array(); aw.resize(n * 4)
	var bi: PackedByteArray = _data.bi_a
	var bw: PackedFloat32Array = _data.bw_f
	var concave := PackedFloat32Array()
	if ao:
		concave = _concavity(src, idx)
	for i in n:
		var q := used[i]
		var s := src[q]
		av[i] = verts[s]
		an[i] = nrm[s]
		au[i] = Vector2(uv[q * 2], uv[q * 2 + 1]) * uv_scale
		var shade := 1.0
		if ao:
			shade = 1.0 - clampf(concave[s] * 70.0, 0.0, 0.3)
		ac[i] = Color(shade, shade, shade, 1.0 if alpha.is_empty() else clampf(0.5 + alpha[s] * 60.0, 0.0, 1.0))
		for j in 4:
			ab[i * 4 + j] = bi[s * 4 + j]
			aw[i * 4 + j] = bw[s * 4 + j]
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = av
	arr[Mesh.ARRAY_NORMAL] = an
	arr[Mesh.ARRAY_TEX_UV] = au
	arr[Mesh.ARRAY_COLOR] = ac
	arr[Mesh.ARRAY_BONES] = ab
	arr[Mesh.ARRAY_WEIGHTS] = aw
	arr[Mesh.ARRAY_INDEX] = out_idx
	var mesh := ArrayMesh.new()
	var blends := []
	if not shapes.is_empty():
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for name in shapes:
			mesh.add_blend_shape(name)
			var full := PackedVector3Array(av)
			var t: Dictionary = _data.targets["x_" + name]
			var ti: PackedInt32Array = t.i_a
			var td: PackedFloat32Array = t.d_f
			var delta := {}
			for k in ti.size():
				delta[ti[k]] = Vector3(td[k * 3], td[k * 3 + 1], td[k * 3 + 2]) * 0.1
			for i in n:
				var s := src[used[i]]
				if delta.has(s):
					full[i] += delta[s]
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = full
			b[Mesh.ARRAY_NORMAL] = an
			blends.append([b[Mesh.ARRAY_VERTEX], b[Mesh.ARRAY_NORMAL]])
	var bs := []
	for e in blends:
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		b[Mesh.ARRAY_VERTEX] = e[0]
		b[Mesh.ARRAY_NORMAL] = e[1]
		bs.append(b)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bs)
	return mesh

func _concavity(src: PackedInt32Array, idx: PackedInt32Array) -> PackedFloat32Array:
	var sum := PackedVector3Array(); sum.resize(pos.size())
	var cnt := PackedInt32Array(); cnt.resize(pos.size())
	for k in range(0, idx.size(), 3):
		for j in 3:
			var a := src[idx[k + j]]
			var b := src[idx[k + (j + 1) % 3]]
			sum[a] += pos[b]; cnt[a] += 1
	var out := PackedFloat32Array(); out.resize(pos.size())
	for i in pos.size():
		if cnt[i] > 0:
			out[i] = (sum[i] / cnt[i] - pos[i]).dot(nrm[i])
	return out

func _attach(mesh: Mesh, mat: Material, shadows := true) -> MeshInstance3D:
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.skin = skin_res
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.4, 2))
	_meshes.append(mi)
	return mi

func _skin_material() -> StandardMaterial3D:
	var kind: String = "male" if spec.male else "female"
	if spec.age > 0.6: kind += "_old"
	var tint: Color = SKIN_TONES[spec.tone]
	var rough := 0.62
	match spec.condition:
		"zombie": kind = "zombie"
		"infected":
			tint = tint.lerp(Color(0.85, 0.93, 0.9), 0.55); rough = 0.4
		"fever":
			tint = tint * Color(1.04, 0.9, 0.88); rough = 0.42
		"pale":
			tint = tint.lerp(Color(1.0, 1.02, 1.04), 0.35)
	var m := StandardMaterial3D.new()
	m.albedo_texture = Mats.tex("skin_%s.jpg" % kind)
	m.albedo_color = tint
	m.roughness = rough
	m.metallic_specular = 0.35
	m.vertex_color_use_as_albedo = true
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.8
	return m

func _make_body() -> void:
	var keep := PackedByteArray()
	keep.resize(pos.size())
	keep.fill(1)
	var list := _garment_list()
	for i in BODY_VERTS:
		if _dom[i] == 4 and pos[i].y < 0.085:
			keep[i] = 0
	for g in list:
		if g.kind in ["mask", "beard", "gloves"]:
			continue
		for i in BODY_VERTS:
			if keep[i] == 1 and _cover(i, g) > 0.03:
				keep[i] = 0
	var shapes := []
	for s in ["blink", "talk", "frown", "worry"]:
		if _data.targets.has("x_" + s):
			shapes.append(s)
	var mesh := _surface("body", pos, keep, PackedFloat32Array(), true, 1.0, shapes)
	_body_mi = _attach(mesh, _skin_material())
	for i in shapes.size():
		_expr[shapes[i]] = i
	var teeth := _surface("teeth", pos)
	_attach(teeth, Mats.flat(Color(0.62, 0.5, 0.42) if spec.condition != "zombie" else Color(0.3, 0.2, 0.1), 0.35), false)

func _make_eyes() -> void:
	var colour: String = spec.eyes
	if spec.condition == "zombie": colour = "zombie"
	elif spec.condition == "infected": colour = "red"
	var m := StandardMaterial3D.new()
	m.albedo_texture = Mats.tex("eye_%s.jpg" % colour)
	m.albedo_color = Color(0.88, 0.86, 0.86)
	m.roughness = 0.12
	_attach(_surface("eyes", pos), m, false)

func _smooth(v: PackedVector3Array, mask: PackedByteArray, iterations: int) -> void:
	var p: Dictionary = _data.parts.body
	var src: PackedInt32Array = p.src_a
	var idx: PackedInt32Array = p.idx_a
	var tris := PackedInt32Array()
	for k in range(0, idx.size(), 3):
		var a := src[idx[k]]
		var b := src[idx[k + 1]]
		var c := src[idx[k + 2]]
		if mask[a] + mask[b] + mask[c] > 0:
			tris.append(a); tris.append(b); tris.append(c)
	var sum := PackedVector3Array(); sum.resize(v.size())
	var cnt := PackedInt32Array(); cnt.resize(v.size())
	for it in iterations:
		sum.fill(Vector3.ZERO)
		cnt.fill(0)
		for k in range(0, tris.size(), 3):
			var a := tris[k]
			var b := tris[k + 1]
			var c := tris[k + 2]
			if mask[a]:
				sum[a] += v[b]; cnt[a] += 1
			if mask[b]:
				sum[b] += v[c]; cnt[b] += 1
			if mask[c]:
				sum[c] += v[a]; cnt[c] += 1
		for k in tris.size():
			var a := tris[k]
			if cnt[a] > 0:
				v[a] = v[a].lerp(sum[a] / cnt[a], 0.7)
				cnt[a] = 0

func _garment(g: Dictionary, mat: Material = null, skip := 0.0) -> void:
	var n := pos.size()
	var sd := PackedFloat32Array(); sd.resize(n)
	var mask := PackedByteArray(); mask.resize(n)
	var v := PackedVector3Array(pos)
	sd.fill(-1.0)
	for i in BODY_VERTS:
		sd[i] = _cover(i, g)
		if sd[i] > -0.02:
			mask[i] = 1
	if g.smooth > 0:
		_smooth(v, mask, g.smooth)
	var off: float = g.off
	for i in n:
		if mask[i]:
			var fold := 0.0
			if g.kind in ["top", "pants"]:
				var p := pos[i]
				fold = (sin(p.y * 95.0 + sin(p.x * 31.0) * 2.0) * sin(p.x * 47.0 + p.z * 53.0)) * 0.0022
			var out := (v[i] - pos[i]).dot(nrm[i])
			var loose := 0.0
			if g.kind == "pants" and _dom[i] == 4:
				loose = 0.011 * clampf((heads[_bones.pelvis].y - 0.2 - pos[i].y) / 0.25, 0.0, 1.0)
			elif g.kind == "hair":
				loose = (sin(pos[i].x * 310.0) * sin(pos[i].z * 270.0 + pos[i].y * 190.0)) * off * 0.35
			v[i] += nrm[i] * (off + fold + loose + maxf(0.0, -out))
		var p0 := pos[i]
		if g.kind == "hair":
			sd[i] += sin(p0.x * 420.0 + p0.z * 160.0) * sin(p0.y * 260.0 + p0.z * 330.0) * 0.006
		elif g.kind == "beard":
			sd[i] += sin(p0.x * 520.0) * sin(p0.y * 610.0 + p0.z * 300.0) * 0.007 - 0.003
		if g.get("torn", false) and sin(p0.x * 37.0 + p0.y * 13.0) * sin(p0.y * 41.0) * sin(p0.z * 53.0 + p0.x * 17.0) > 0.28:
			sd[i] = -0.012
	var keep := PackedByteArray(); keep.resize(n)
	for i in n:
		keep[i] = 1 if sd[i] > skip else 0
	if mat == null:
		var m := StandardMaterial3D.new()
		m.albedo_color = g.color
		var tn: String = g.get("tex", "fabric.jpg")
		m.albedo_texture = Mats.tex(tn)
		if tn == "fabric.jpg":
			m.normal_enabled = true
			m.normal_texture = Mats.tex("fabric_n.jpg")
			m.normal_scale = 0.3
		m.uv1_scale = Vector3.ONE * (14.0 if tn == "fabric.jpg" else 40.0)
		m.roughness = g.get("rough", 0.9)
		m.metallic_specular = 0.25
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = m
	_attach(_surface("body", v, keep, sd, true), mat)

func _make_clothes() -> void:
	for g in _garment_list():
		_garment(g)
	_make_shoes()
	if spec.outfit.get("skirt", false):
		var v := PackedVector3Array(pos)
		for i in _data.parts.skirt.src_a:
			v[i] += nrm[i] * 0.012
		var m := Mats.flat(PANTS[int(spec.outfit.pants) % PANTS.size()] * 1.3, 0.9).duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_attach(_surface("skirt", v), m)

func _make_shoes() -> void:
	var leather := Color(0.045, 0.032, 0.025) if int(spec.outfit.pants) % 2 == 0 else Color(0.13, 0.08, 0.045)
	var m := Mats.flat(leather, 0.38)
	var sole := Mats.flat(Color(0.02, 0.02, 0.02), 0.85)
	for side in ["l", "r"]:
		var bone: int = _bones["foot_" + side]
		var a := heads[bone]
		var toe := 0.0
		var heel := 1.0
		var cx := 0.0
		var cnt := 0
		var hw := 0.0
		for i in _data.parts.body.src_a:
			var p := pos[i]
			if _dom[i] == 4 and p.y < 0.07 and (p.x > 0) == (side == "l"):
				toe = maxf(toe, p.z); heel = minf(heel, p.z); cx += p.x; cnt += 1
		cx /= maxi(cnt, 1)
		for i in _data.parts.body.src_a:
			var p := pos[i]
			if _dom[i] == 4 and p.y < 0.07 and (p.x > 0) == (side == "l"):
				hw = maxf(hw, absf(p.x - cx))
		hw += 0.008
		var length := toe - heel + 0.022
		var mid := (toe + heel) * 0.5
		var ball := SphereMesh.new()
		ball.radius = 0.5; ball.height = 1.0
		var upper := _prop(bone, ball, m, Vector3(cx, 0.036, mid))
		upper.scale = Vector3(hw * 2.05, 0.09, length)
		var collar := _prop(bone, _cyl(0.043, 0.052, 0.085), m, Vector3(a.x, 0.078, a.z + 0.004))
		collar.scale.x = 1.05
		var sm := _prop(bone, _cyl(0.5, 0.5, 0.022), sole, Vector3(cx, 0.012, mid))
		sm.scale = Vector3(hw * 2.08, 1.0, length * 0.99)

func _make_hair() -> void:
	var style: String = spec.hair
	if style == "bald" or (spec.has("cap") and not spec.male):
		if style == "bald":
			return
	var colour: Color = HAIR_COLORS[spec.hair_color]
	var m := StandardMaterial3D.new()
	m.albedo_texture = Mats.tex("hair.jpg")
	m.albedo_color = colour * (0.9 if spec.hair_color == 5 else 1.35)
	m.uv1_scale = Vector3(9, 9, 1)
	m.roughness = 0.55
	m.metallic_specular = 0.3
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var thick := {"buzz": 0.0025, "short": 0.009, "medium": 0.017, "long": 0.017, "bun": 0.01, "bob": 0.019}
	var g := {"kind": "hair", "color": colour, "off": thick.get(style, 0.008), "smooth": 2, "tex": "hair.jpg", "raise": 0.008 if spec.age > 0.7 and spec.male else 0.0}
	_garment(g, m, 0.0)
	var e := (_eye_l + _eye_r) * 0.5
	var head_i: int = _bones.head
	if style == "bun":
		var s := SphereMesh.new()
		s.radius = 0.05; s.height = 0.085
		_prop(head_i, s, m, Vector3(0, e.y + 0.02, e.z - 0.185))
	if style in ["long", "bob", "medium"] and not spec.male or style == "long":
		_curtain(e, m, {"long": 0.27, "bob": 0.115, "medium": 0.16}.get(style, 0.2))

## Hanging hair behind and beside the face, lofted as a partial cylinder.
func _curtain(e: Vector3, mat: Material, length: float) -> void:
	var top := 0.0
	var half := 0.0
	var back := 10.0
	for i in pos.size():
		if _dom[i] == 2 and pos[i].y < 3.0:
			top = maxf(top, pos[i].y)
			if absf(pos[i].y - e.y) < 0.01 and pos[i].z < e.z - 0.05:
				half = maxf(half, absf(pos[i].x))
				back = minf(back, pos[i].z)
	var front := e.z - 0.055
	var cz := (front + back) * 0.5
	var rz := (front - back) * 0.5 + 0.022
	var rx := half + 0.014
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 9
	var cols := 24
	var head_i: int = _bones.head
	var spine_i: int = _bones.spine_03
	var pts := []
	for r in rows + 1:
		var f := float(r) / rows
		for c in cols + 1:
			var a := lerpf(deg_to_rad(5), deg_to_rad(-185), float(c) / cols)
			var flare := 1.0 + sin(f * PI * 0.8) * 0.12 + f * 0.08
			var wave := sin(c * 1.7 + r * 0.9) * 0.005 * f
			var p := Vector3(cos(a) * (rx + wave) * flare, e.y + 0.052 - f * length - sin(c * 2.3) * 0.008 * f, cz + sin(a) * (rz + wave + f * 0.02))
			pts.append([p, Vector2(float(c) / cols * 6.0, f * 2.0), f, a])
	for r in rows:
		for c in cols:
			var q := [r * (cols + 1) + c, r * (cols + 1) + c + 1, (r + 1) * (cols + 1) + c + 1, (r + 1) * (cols + 1) + c]
			for k in [0, 1, 2, 0, 2, 3]:
				var d: Array = pts[q[k]]
				var f: float = d[2]
				var sw := clampf((f - 0.45) * 1.2, 0.0, 0.7)
				st.set_color(Color.WHITE)
				st.set_normal(Vector3(cos(d[3]), 0.15, sin(d[3])).normalized())
				st.set_uv(d[1])
				st.set_bones(PackedInt32Array([head_i, spine_i, 0, 0]))
				st.set_weights(PackedFloat32Array([1.0 - sw, sw, 0, 0]))
				st.add_vertex(d[0])
	_attach(st.commit(), mat)

## Rigid accessory following a bone; position is in body rest space.
func _prop(bone: int, mesh: Mesh, mat: Material, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var att := BoneAttachment3D.new()
	skel.add_child(att)
	att.bone_idx = bone
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at - heads[bone]
	mi.rotation = rot
	att.add_child(mi)
	return mi

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _cyl(rt: float, rb: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = 20
	return c

## Frontmost surface point near height y at lateral offset x.
func _front(y: float, x: float) -> float:
	var z := -1.0
	for i in _data.parts.body.src_a:
		if (_dom[i] == 0 or _dom[i] == 3) and absf(pos[i].y - y) < 0.03 and absf(pos[i].x - x) < 0.035:
			z = maxf(z, pos[i].z)
	return z

func _make_props() -> void:
	var e := (_eye_l + _eye_r) * 0.5
	var head_i: int = _bones.head
	var chest: int = _bones.spine_03
	var o: Dictionary = spec.outfit
	if spec.get("glasses", false):
		var frame := Mats.flat(Color(0.05, 0.05, 0.06), 0.3, 0.6)
		for p in [_eye_l, _eye_r]:
			var t := TorusMesh.new()
			t.inner_radius = 0.0215; t.outer_radius = 0.0245; t.rings = 24
			_prop(head_i, t, frame, Vector3(p.x, p.y - 0.002, e.z + 0.033), Vector3(PI / 2, 0, 0))
			_prop(head_i, _box(Vector3(0.003, 0.003, 0.11)), frame, Vector3(p.x * 2.05, p.y + 0.004, e.z - 0.02))
		_prop(head_i, _box(Vector3(0.022, 0.003, 0.003)), frame, Vector3(0, e.y + 0.004, e.z + 0.034))
	if spec.has("cap"):
		var top := 0.0
		for i in _data.parts.body.src_a:
			top = maxf(top, pos[i].y)
		var cap := Mats.pbr("fabric", spec.cap, 6.0, 0.8, 0.0, false)
		var base_y := e.y + 0.052
		var h := top + 0.028 - base_y
		_prop(head_i, _cyl(0.103, 0.092, h), cap, Vector3(0, base_y + h * 0.5, e.z - 0.078))
		_prop(head_i, _box(Vector3(0.12, 0.009, 0.07)), Mats.flat(Color(0.03, 0.03, 0.04), 0.25), Vector3(0, base_y + 0.004, e.z + 0.028), Vector3(0.22, 0, 0))
		_prop(head_i, _box(Vector3(0.026, 0.03, 0.006)), Mats.flat(Color(0.85, 0.68, 0.25), 0.25, 0.9), Vector3(0, base_y + h * 0.6, e.z + 0.022))
	var ny := heads[_bones.neck_01].y
	if o.get("badge", false):
		var gold := Mats.flat(Color(0.86, 0.68, 0.24), 0.25, 0.9)
		_prop(chest, _cyl(0.024, 0.024, 0.006), gold, Vector3(0.075, ny - 0.17, _front(ny - 0.17, 0.075) + 0.013), Vector3(PI / 2, 0, 0))
		_prop(chest, _box(Vector3(0.06, 0.016, 0.005)), Mats.flat(Color(0.75, 0.78, 0.8), 0.3, 0.8), Vector3(-0.075, ny - 0.165, _front(ny - 0.165, -0.075) + 0.012))
	var buttons: bool = not o.has("vest") and not o.get("coat", false)
	if o.get("tie", false):
		var red := Mats.flat(Color(0.35, 0.03, 0.05), 0.5)
		for k in 6:
			var y := ny - 0.085 - k * 0.042
			_prop(chest if k < 3 else _bones.spine_02, _box(Vector3(0.026 + k * 0.003, 0.046, 0.004)), red, Vector3(0, y, _front(y, 0.0) + 0.012))
	elif buttons and not o.get("jacket", false):
		var btn := Mats.flat(Color(0.42, 0.42, 0.4), 0.4)
		for k in 5:
			var y := ny - 0.11 - k * 0.07
			_prop(chest if k < 2 else _bones.spine_02, _cyl(0.0065, 0.0065, 0.003), btn, Vector3(0, y, _front(y, 0.0) + 0.0115), Vector3(PI / 2, 0, 0))
	if o.get("backpack", false):
		var y := ny - 0.22
		var zb := 10.0
		for i in _data.parts.body.src_a:
			if _dom[i] == 0 and absf(pos[i].y - y) < 0.05:
				zb = minf(zb, pos[i].z)
		var bag := Mats.pbr("fabric", Color(0.2, 0.22, 0.16), 5.0, 0.9, 0.0, false)
		var cm := CapsuleMesh.new()
		cm.radius = 0.11; cm.height = 0.42
		var mi := _prop(chest, cm, bag, Vector3(0, y, zb - 0.085))
		mi.scale = Vector3(1.35, 1.0, 0.8)
		for sx in [-0.1, 0.1]:
			for k in 4:
				var sy := y + 0.19 - k * 0.075
				_prop(chest if k < 2 else _bones.spine_02, _box(Vector3(0.028, 0.094, 0.006)), bag, Vector3(sx, sy, _front(sy, sx) + 0.01))
	if spec.get("gun", false):
		var black := Mats.flat(Color(0.03, 0.03, 0.035), 0.4, 0.7)
		var y := ny - 0.3
		var z := _front(y, 0.0) + 0.09
		_prop(chest, _box(Vector3(0.46, 0.065, 0.05)), black, Vector3(0.03, y, z), Vector3(0, 0, 0.45))
		_prop(chest, _box(Vector3(0.05, 0.11, 0.035)), black, Vector3(0.05, y - 0.06, z), Vector3(0, 0, 0.2))

## Wounds, rashes and infection veins drawn on the skin with decal textures.
func _make_marks() -> void:
	for m in spec.marks:
		var where: String = m.where
		var c := Vector3.ZERO
		var axis_u := Vector3.RIGHT
		var size := 0.075
		var facing := Vector3(0, 0, 1)
		var e := (_eye_l + _eye_r) * 0.5
		match where:
			"forearm":
				c = heads[_bones.lowerarm_l].lerp(heads[_bones.hand_l], 0.55)
				axis_u = (heads[_bones.hand_l] - heads[_bones.lowerarm_l]).normalized()
				size = 0.095
			"neck":
				c = Vector3(-0.045, heads[_bones.neck_01].y + 0.04, heads[_bones.neck_01].z + 0.03)
				facing = Vector3(-0.6, 0, 0.8)
				size = 0.085
			"face":
				c = Vector3(0.038, e.y - 0.05, e.z + 0.02)
				size = 0.065
			"chest":
				c = Vector3(0.02, heads[_bones.neck_01].y - 0.045, 0.1)
				size = 0.1
		var up := facing.cross(axis_u).normalized()
		var right := up.cross(facing).normalized()
		var best := 1e9
		var front := c.z
		for i in _data.parts.body.src_a:
			var d := pos[i] - c
			d.z = 0
			if d.length() < best and nrm[i].dot(facing) > 0.5:
				best = d.length(); front = pos[i].z
		c.z = front
		var p: Dictionary = _data.parts.body
		var src: PackedInt32Array = p.src_a
		var idx: PackedInt32Array = p.idx_a
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count := 0
		var bi: PackedByteArray = _data.bi_a
		var bw: PackedFloat32Array = _data.bw_f
		for k in range(0, idx.size(), 3):
			var tri := [src[idx[k]], src[idx[k + 2]], src[idx[k + 1]]]
			var ok := false
			for s in tri:
				if pos[s].distance_to(c) < size * 0.75 and nrm[s].dot(facing) > 0.0:
					ok = true
			if not ok:
				continue
			count += 1
			for s in tri:
				var d: Vector3 = pos[s] - c
				st.set_uv(Vector2(d.dot(right), -d.dot(up)) / size + Vector2(0.5, 0.5))
				st.set_normal(nrm[s])
				st.set_bones(PackedInt32Array([bi[s * 4], bi[s * 4 + 1], bi[s * 4 + 2], bi[s * 4 + 3]]))
				st.set_weights(PackedFloat32Array([bw[s * 4], bw[s * 4 + 1], bw[s * 4 + 2], bw[s * 4 + 3]]))
				st.add_vertex(pos[s] + nrm[s] * 0.0018)
		if count == 0:
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = Mats.tex(m.kind + ".png")
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_repeat = false
		mat.roughness = 0.35
		_attach(st.commit(), mat, false)

# ------------------------------------------------------------------ animation

var _grot := {}

func _set_local(bone: String, q: Quaternion) -> void:
	var i: int = _bones[bone]
	skel.set_bone_pose_rotation(i, q)
	var par := skel.get_bone_parent(i)
	_grot[i] = (_grot.get(par, Quaternion.IDENTITY) as Quaternion) * q

## Points a bone (towards its child) along a direction given in body space.
func _aim(bone: String, child: String, dir: Vector3) -> void:
	var i: int = _bones[bone]
	var par := skel.get_bone_parent(i)
	var gp: Quaternion = _grot.get(par, Quaternion.IDENTITY)
	var cur := gp * (heads[_bones[child]] - heads[i]).normalized()
	var w := Quaternion(cur, dir.normalized())
	_set_local(bone, (gp.inverse() * w * gp).normalized())

func _eq(x: float, y := 0.0, z := 0.0) -> Quaternion:
	return Quaternion.from_euler(Vector3(x, y, z))

func _pose(dt: float) -> void:
	_t += dt
	var t := _t
	_grot.clear()
	var walking := mode == "walk" or mode == "zwalk"
	var zombie := mode == "zombie" or mode == "zwalk"
	var breathe := sin(t * 1.7) * 0.014
	var sway := sin(t * 0.55) * 0.018
	var ph := t * (6.2 if mode == "walk" else 2.6)
	var bob := absf(sin(ph)) * 0.035 if walking else 0.0
	skel.set_bone_pose_position(_bones.pelvis, heads[_bones.pelvis] - heads[_bones.Root] + Vector3(sway * 0.25, bob - (0.015 if walking else 0.0), 0))
	_set_local("pelvis", _eq(0, sin(ph) * 0.07 if walking else 0.0, sway * 0.4))
	_set_local("spine_01", _eq((0.17 if zombie else 0.0) + breathe * 0.4, 0, -sway * 0.3))
	_set_local("spine_02", _eq((0.16 if zombie else 0.0) + breathe, -sin(ph) * 0.08 if walking else 0.0, -sway * 0.3))
	_set_local("spine_03", _eq(0.08 if zombie else breathe * 0.5, 0, 0.09 if zombie else 0.0))
	var nod := sin(t * 5.0) * 0.035 * talking + sin(t * 0.8) * 0.02
	var turn := sin(t * 0.37) * 0.07
	if zombie:
		_set_local("neck_01", _eq(-0.15, 0, 0.18 + sin(t * 1.3) * 0.08))
		_set_local("head", _eq(-0.12 + sin(t * 3.1) * 0.03, sin(t * 0.9) * 0.2, 0.2))
	else:
		_set_local("neck_01", _eq(nod * 0.4, turn * 0.4, 0))
		_set_local("head", _eq(nod, turn, sin(t * 0.6) * 0.015))
	for side in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		var swing := sin(ph + (PI if side == "l" else 0.0))
		var up: String = "upperarm_" + side
		var low: String = "lowerarm_" + side
		var hand: String = "hand_" + side
		_set_local("clavicle_" + side, _eq(0, 0, breathe * s * 0.5))
		var updir := Vector3(0.17 * s, -1.0, -0.02 + sway * s)
		var lowdir := Vector3(0.08 * s, -1.0, 0.16)
		if mode == "walk":
			updir.z = swing * 0.3
			lowdir.z = swing * 0.35 + 0.22
		elif zombie:
			updir = Vector3(0.22 * s, -0.55 if side == "l" else -0.85, 0.75 if side == "l" else 0.35) + Vector3(0, sin(t * 2.0 + s) * 0.08, 0)
			lowdir = Vector3(0.05 * s, -0.25 if side == "l" else -0.6, 1.0)
		elif mode == "present" and side == "r":
			updir = Vector3(-0.18, -0.85, 0.45)
			lowdir = Vector3(0.12, -0.12, 1.0)
		elif talking > 0.1 and side == "r":
			lowdir = Vector3(-0.05 * s, -0.55 + sin(t * 3.0) * 0.12, 0.8)
		if mode == "showarm" and side == "l":
			updir = Vector3(0.28, -0.8, 0.5)
			lowdir = Vector3(-0.45, 0.25, 0.85)
		_aim(up, low, updir)
		_aim(low, hand, lowdir)
		_set_local(hand, Quaternion.IDENTITY)
		for f in ["index", "middle", "ring", "pinky"]:
			for j in ["01", "02", "03"]:
				var b: String = "%s_%s_%s" % [f, j, side]
				if _bones.has(b):
					skel.set_bone_pose_rotation(_bones[b], Quaternion(Vector3(0.15, 0, 1).normalized(), -s * (0.2 if j == "01" else 0.28)))
		var th: String = "thigh_" + side
		var ca: String = "calf_" + side
		var ft: String = "foot_" + side
		var leg := -swing * (0.45 if mode == "walk" else 0.22) if walking else 0.0
		if mode == "zwalk" and side == "r":
			leg *= 0.35
		_set_local(th, _eq(leg, 0, sway * -0.2))
		var knee := maxf(0.0, cos(ph + (PI if side == "l" else 0.0))) * (0.75 if mode == "walk" else 0.3) if walking else 0.02
		_set_local(ca, _eq(knee))
		_set_local(ft, _eq(-knee * 0.5 - leg * 0.3))

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	talking = maxf(0.0, talking - dt * 0.35)
	# Skinning is redone on the GPU after every change, so standing people update 30 times a second.
	_pose_due += dt
	if _pose_due >= (0.0 if mode == "walk" or mode == "zwalk" else 0.032):
		_pose(_pose_due)
		_pose_due = 0.0
	_blink -= dt
	if _body_mi:
		_shape("blink", 1.0 if _blink < 0.11 else 0.1)
		var v := maxf(0.0, sin(_t * 17.0) * 0.5 + sin(_t * 11.0) * 0.3) * 0.55 * minf(talking, 1.0)
		if spec.condition == "zombie":
			v = 0.35 + sin(_t * 2.0) * 0.2
		_shape("talk", v)
		var mood: String = spec.get("mood", "")
		_shape("worry", 0.8 if mood == "nervous" else 0.0)
		_shape("frown", 0.6 if mood == "ill" else 0.0)
	if _blink <= 0.0:
		_blink = randf_range(1.8, 5.0) * (0.4 if spec.get("mood", "") == "nervous" else 1.0)

## Sets a facial expression only when it visibly changes.
func _shape(shape: String, value: float) -> void:
	if _expr.has(shape) and absf(float(_shape_now.get(shape, -1.0)) - value) > 0.02:
		_shape_now[shape] = value
		_body_mi.set_blend_shape_value(_expr[shape], value)

## Position of the face, for camera framing and ID photos.
func face_point() -> Vector3:
	return (_eye_l + _eye_r) * 0.5
