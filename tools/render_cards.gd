extends SceneTree
## Renders the mini-game selection cards from the real environments.
## godot --path . -s tools/render_cards.gd
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for id in main.REGISTRY.keys():
		main.goto_game(id)
		for k in 6: await process_frame
		var g: Node = main.screen
		g.close_dialog()
		g.hud.visible = false
		g.rng.seed = 12
		g.index = 0
		g.shift_start()
		g.case = g.make_case(0)
		if id != "night":
			g.spawn_subject(g.case.spec)
			g.arrive()
		else:
			g.state.clear()
			g.next_case()
			g.state.clock = 20.0
		for i in 210:
			RenderingServer.render_loop_enabled = i > 204
			await process_frame
		var img := root.get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var crop := img.get_region(Rect2i(int(w * 0.18), int(h * 0.04), int(w * 0.66), int(h * 0.82)) if id != "border" else Rect2i(int(w * 0.08), 0, int(w * 0.84), h))
		crop.resize(528, 400, Image.INTERPOLATE_LANCZOS)
		crop.convert(Image.FORMAT_RGB8)
		crop.save_jpg("res://assets/textures/card_%s.jpg" % id, 0.9)
	quit()
