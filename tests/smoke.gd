extends SceneTree
## Renders each mini-game and every tool; used for visual review and as selection-card source.
var main: Node
func _init() -> void:
	_run.call_deferred()

func wait(s: float) -> void:
	var frames := int(s * 30)
	for i in frames:
		if i == frames - 3: RenderingServer.render_loop_enabled = true
		elif i < frames - 3: RenderingServer.render_loop_enabled = false
		await process_frame
	RenderingServer.render_loop_enabled = true

func shot(n: String) -> void:
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png("/tmp/%s.png" % n)

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://save.json.bak")
	root.get_node("Save").load_data()
	var only := OS.get_environment("ONLY")
	var day := int(OS.get_environment("DAY")) if OS.get_environment("DAY") != "" else 4
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await wait(1.0)
	if only in ["", "menu"]:
		await shot("menu")
		for p in ["games", "challenges", "profile", "shop", "settings", "help"]:
			main.screen.show_page(p)
			await wait(0.3)
			await shot("menu_" + p)
	for id in ["checkpoint", "zombie", "border", "quarantine", "prison", "evac", "night", "supply"]:
		if only != "" and only != id: continue
		var sv: Node = root.get_node("Save")
		sv.data.games[id].day = day
		sv.data.games[id].tutorial = true
		main.goto_game(id)
		await wait(0.5)
		var g: Node = main.screen
		await shot(id + "_brief")
		g._begin()
		await wait(7.0)
		await shot(id + "_arrive")
		for t in g.tools():
			g.use_tool(t[0])
			await wait(3.0 if t[0] == "k9" else 1.2)
			await shot(id + "_" + t[0])
		g.decide(g.decisions()[0][0])
		await wait(1.6)
		await shot(id + "_result")
	quit()
