extends SceneTree
func _init():
	var root3 := Node3D.new(); get_root().add_child(root3)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.25,0.28,0.32)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.65,0.75); env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	root3.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.7, 0.5, 0); sun.shadow_enabled = true; sun.light_energy = 1.1; sun.directional_shadow_max_distance = 12; root3.add_child(sun)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var t := Time.get_ticks_msec()
	var specs := [Human.random_spec(rng, {"male": true, "age": 0.15}), Human.random_spec(rng, {"male": false, "age": 0.2, "hair": "long"}), Human.random_spec(rng, {"male": true, "age": 0.9}), Human.staff_spec(rng, "police"), Human.random_spec(rng, {"condition": "zombie", "male": true}), Human.random_spec(rng, {"male": false, "condition":"infected", "marks":[{"kind":"bite","where":"forearm"},{"kind":"veins","where":"neck"}], "hair":"bob"})]
	specs[5].outfit.sleeve = 0.34
	var i := 0
	var hs := []
	for s in specs:
		var h := Human.create(s); h.position = Vector3((i - 2.5) * 0.68, 0, 0); root3.add_child(h); i += 1; hs.append(h)
	hs[4].mode = "zombie"; hs[5].mode = "showarm"
	print("build ms per human: ", (Time.get_ticks_msec() - t) / specs.size())
	var cam := Camera3D.new(); root3.add_child(cam); cam.fov = 30
	cam.look_at_from_position(Vector3(0, 1.1, 7.0), Vector3(0, 0.92, 0)); cam.make_current()
	for k in 8: await process_frame
	get_root().get_texture().get_image().save_png("/tmp/humans.png")
	cam.fov = 24
	for n in [[0,"a"],[1,"b"],[2,"c"],[4,"z"],[5,"f"]]:
		var f: Vector3 = hs[n[0]].face_point() + hs[n[0]].position
		cam.look_at_from_position(f + Vector3(0.25, 0.02, 1.25), f + Vector3(0, -0.06, 0))
		for k in 4: await process_frame
		var img := get_root().get_texture().get_image(); img.resize(640, 360)
		img.save_png("/tmp/face_%s.png" % n[1])
	quit()
