extends SceneTree
## Headless gameplay tests. godot --headless --path . -s tests/test_game.gd
var main: Node
var sv: Node
var fails := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("  FAIL: ", what)

func until(cond: Callable, limit := 3000) -> bool:
	for i in limit:
		if cond.call():
			return true
		await process_frame
	return false

func truth(id: String, g: Node) -> String:
	match id:
		"checkpoint": return "deny" if g.case.violations else "approve"
		"border": return "refuse" if g.case.violations else "clear"
		"zombie": return {"healthy": "allow", "odd": "allow", "bitten": "deny", "hidden": "deny", "early": "deny", "contaminated": "quarantine", "forged": "deny"}[g.case.kind]
	return g.truth()

func wrong(id: String, g: Node) -> String:
	var t := truth(id, g)
	for d in g.decisions():
		if id == "zombie" and g.case.kind in ["odd", "hidden", "early"] and d[0] == "quarantine": continue
		if d[0] != t: return d[0]
	return ""

func start(id: String, day: int, resume := false) -> Node:
	sv.data.games[id].day = day
	sv.data.games[id].tutorial = true
	var old: Node = main.screen
	main.goto_game(id, resume)
	await until(func(): return main.screen != old)
	var g: Node = main.screen
	g._begin()
	return g

func play_one(id: String, g: Node, correct: bool, use_tools := false) -> bool:
	if not await until(func(): return g.phase == "inspect"):
		check(false, id + " arrival never finished, phase " + g.phase)
		return false
	if use_tools:
		for t in g.tools():
			g.use_tool(t[0])
			await process_frame
			await process_frame
	if correct and id == "quarantine":   # free the wards so the ideal choice is always possible
		g.state.w.isolation = 0
		g.state.w.quarantine = 0
	var d := truth(id, g) if correct else wrong(id, g)
	var before: int = g.index
	g.decide(d)
	if g.index == before:       # ward, quarantine or vehicle full: take another acceptable option
		g.decide({"zombie": "deny", "evac": "hold"}.get(id, "clear"))
	await until(func(): return g.overlay != null)
	g._leave(d)
	return true

func start_mode(id: String, mode: String) -> Node:
	var old: Node = main.screen
	sv.data.games[id].tutorial = true
	sv.data.games[id].resume = {}
	main.goto_game(id, false, mode)
	await until(func(): return main.screen != old)
	var g: Node = main.screen
	g._begin()
	return g

## Plays the live surveillance shift; "good" answers every event correctly, otherwise ignores intruders.
func play_night(g: Node, good: bool) -> void:
	for f in 40000:
		if g.phase == "done": break
		if g.power_out and g.breaker <= 0.0:
			g.use_tool("breaker")
		if good:
			for e in g.events:
				if g.phase == "inspect" and g.actors.has(e.i) and g.state.clock > e.start + 1.0 and not g.power_out:
					g._switch(e.cam)
					var want: String = g.truth()
					if want == "intruder": g.guard_busy = minf(g.guard_busy, 0.0)
					g.decide(want)
		await process_frame

func night_tests() -> void:
	for day in [1, 4]:
		print("night day ", day, ": full shift, all events handled, every tool")
		sv.data.upgrades = {}
		var g: Node = await start("night", day)
		for t in ["wall", "wall", "nv", "flood", "torch", "breaker", "nv", "flood", "torch"]:
			g.use_tool(t)
			await process_frame
		await play_night(g, true)
		check(g.phase == "done" and g.overlay != null, "night shift finishes")
		check(g.mistakes == 0 and g.correct == g.total, "night day %d correct %d/%d mistakes %d" % [day, g.correct, g.total, g.mistakes])
		check(sv.data.games.night.day == day + 1, "night day advanced")
	print("night: resume, breach, false alarm, power")
	var g: Node = await start("night", 2)
	await until(func(): return not g.actors.is_empty())
	var e: Dictionary = g.events[g.actors.keys()[0]]
	g._switch(e.cam)
	g.decide(g.truth())
	var score: int = g.score
	sv.save(); sv.load_data()
	g = await start("night", 2, true)
	check(g.index == 1 and g.score == score and g.state.done.size() == 1, "night resumes")
	g.pause(); check(paused, "night pauses"); g.go_back(); check(not paused, "night unpauses")
	g.state.power = 0.0
	await process_frame
	await process_frame
	check(g.power_out, "empty battery causes outage")
	g.use_tool("breaker")
	await until(func(): return not g.power_out)
	check(not g.power_out, "breaker restores power")
	g.actors.values().map(func(n): n.visible = false)
	await play_night(g, false)
	check(g.phase == "done" and g.mistakes > 0, "ignoring intruders is punished (%d)" % g.mistakes)

func play_all(id: String, g: Node) -> void:
	for i in 60:
		if g.phase == "done": break
		if not await play_one(id, g, true): break
		await until(func(): return g.phase in ["inspect", "done"])
	await until(func(): return g.phase == "done" and g.overlay != null)

func mode_tests() -> void:
	sv.data.upgrades = {}
	for id in Modes.CHALLENGES:
		print("challenge: ", id)
		var g: Node = await start_mode(id, "challenge")
		if id == "night":
			await play_night(g, true)
		else:
			await play_all(id, g)
		check(sv.data.games[id].won, "%s challenge can be won (correct %d/%d, mistakes %d, caught %d)" % [id, g.correct, g.index, g.mistakes, g.caught])
	check(sv.data.achievements.has("challenge"), "challenger achievement")

	print("endless")
	var g: Node = await start_mode("checkpoint", "endless")
	for i in 22:
		await play_one("checkpoint", g, true)
	await until(func(): return g.phase == "inspect")
	check(g.day >= 6 and g.index == 22, "endless gets harder (day %d)" % g.day)
	g._finish()
	check(sv.data.games.checkpoint.endless_best == g.score and sv.data.achievements.has("endless"), "endless recorded")

	print("daily")
	var d := Modes.daily(sv.today())
	var credits: int = sv.data.credits
	g = await start_mode(d.game, "daily")
	if d.game == "night":
		await play_night(g, true)
	else:
		await play_all(d.game, g)
	check(sv.data.daily_won == sv.today() and sv.data.credits >= credits + 250, "daily %s win rewarded (%d/%d)" % [d.game, g.correct, g.index])
	check(Modes.daily("2031-01-01") == Modes.daily("2031-01-01"), "daily is deterministic")

	print("difficulty")
	sv.data.xp = 20000
	var seen := {}
	for diff in Modes.DIFF:
		sv.data.settings.difficulty = diff
		g = await start("border", 4)
		seen[diff] = [g.lives(), g.target(), g.state.k9, int(g.R.time)]
	check(seen.easy[0] > seen.expert[0] and seen.easy[1] < seen.expert[1] and seen.easy[2] > seen.hard[2] and seen.expert[3] == 60, "difficulty changes rules %s" % str(seen))
	await until(func(): return g.phase == "inspect")
	g.elapsed = 61.0
	await process_frame
	await process_frame
	check(g.mistakes == 1 and g.overlay != null, "expert timer expires into a mistake")
	g._leave("timeout")
	await until(func(): return g.phase == "inspect")
	check(g.index == 1, "game continues after a timeout")
	sv.data.settings.difficulty = "normal"
	check(sv.data.history.size() > 20, "history recorded")

## A real finger swipe over the document cards must move the panel (the Border Patrol bug).
func scroll_test() -> void:
	print("touch scrolling")
	for id in ["border", "checkpoint", "prison"]:
		var g: Node = await start(id, 5)
		await until(func(): return g.phase == "inspect")
		g.use_tool("docs")
		for i in 10: await process_frame
		var sc: ScrollContainer = g.panel_body.get_parent()
		var passing: bool = sc.find_children("*", "PanelContainer", true, false).all(func(c): return c.mouse_filter != Control.MOUSE_FILTER_STOP)
		check(sc.has_method("_open") and passing, id + " document cards pass swipes to the scroller")
	for p in ["games", "profile", "shop", "ranks", "achievements", "help", "settings", "challenges"]:
		main.goto_menu(p)
		await process_frame
		await process_frame
		var sc: Array = main.screen.content.find_children("*", "ScrollContainer", true, false)
		check(sc.size() == 1 and sc[0].has_method("_open"), p + " page scrolls by touch")

func dev_tests() -> void:
	print("developer switch (codes are not stored in this repository)")
	sv.data.credits = 5
	check(sv.submit_name("Maria") == "name" and sv.data.name == "Maria", "normal nickname")
	check(sv.submit_name("modi") == "name" and not sv.unlimited(), "other words are nicknames")
	sv.data.dev = "forged-token"
	check(not sv.unlimited(), "editing the save cannot enable it")
	sv.data.dev = ""

func update_tests() -> void:
	# loaded at run time: these scripts use the Save autoload, which is not ready when this file compiles
	var PL: GDScript = load("res://src/core/places.gd")
	var RK: GDScript = load("res://src/core/ranks.gd")
	print("places")
	sv.reset()
	for id in main.REGISTRY:
		check(PL.LIST.has(sv.place(id)), id + " has a default place")
	check(PL.LIST.size() == 11, "eleven places")
	for pid in PL.LIST:
		var holder := Node3D.new()
		root.add_child(holder)
		PL.backdrop(holder, pid, -10.0)
		check(holder.get_child_count() > 0, pid + " builds scenery")
		holder.queue_free()
	await process_frame
	sv.data.credits = 100
	check(not sv.buy_place("japan") and not sv.owns_place("japan"), "cannot buy a place without credits")
	sv.set_place("checkpoint", "japan")
	check(sv.place("checkpoint") != "japan", "locked place cannot be chosen")
	sv.data.credits = 5000
	check(sv.buy_place("japan") and sv.owns_place("japan") and sv.data.credits == 4200, "place bought once")
	check(not sv.buy_place("japan"), "place cannot be bought twice")
	for id in main.REGISTRY:
		for pid in ["japan", "mayon", "island"]:
			sv.set_place(id, pid)
			var g: Node = await start(id, 4)
			await until(func(): return g.phase == "inspect" or id == "night")
			check(g.place == pid, "%s opens in %s" % [id, pid])
			sv.data.games[id].resume = {}

	print("ranks")
	sv.reset()
	check(RK.index_of(0) == 0 and RK.title() == "Trainee", "starts as trainee")
	check(RK.Config.count() == 30 and RK.index_of(199) == 0 and RK.index_of(200) == 1 and RK.index_of(10 ** 7) == RK.Config.count() - 1, "rank thresholds")
	var before: int = sv.data.credits
	sv.data.xp = 3800
	var lines: Array = sv.check_ranks()
	check(not lines.is_empty() and RK.title() == "Sergeant" and sv.data.credits > before, "promotion pays a bonus")
	before = sv.data.credits
	check(sv.check_ranks().is_empty() and sv.data.credits == before, "promotion paid only once")
	for id in main.REGISTRY:
		check(RK.GAME_TITLES[id].size() == RK.GAME_STEPS.size() and RK.game_title(id) != "", id + " titles")

	for i in range(1, RK.Config.count()):
		check(RK.xp_for(i) > RK.xp_for(i - 1), "ladder rises at " + RK.name_of(i))
		var b: Control = RK.badge(i, 56)
		root.add_child(b)
		await process_frame
		b.queue_free()

	print("performance and diagnostics")
	check(root.msaa_3d == Viewport.MSAA_DISABLED and int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) == 0, "3D MSAA stays off")
	var phone := Vector2i(2772, 1280)
	check(is_equal_approx(main.render_scale("balanced", phone), 900.0 / 1280.0), "balanced renders 900 lines")
	check(main.render_scale("saver", phone) < main.render_scale("balanced", phone) and main.render_scale("sharp", phone) == 1.0, "presets differ")
	check(main.render_scale("balanced", Vector2i(1280, 720)) == 1.0, "small screens are not upscaled")
	main.perf._idle = 0.0
	sv.data.settings.graphics = "balanced"
	check(main.perf.target_fps() == 60, "60 fps while touching")
	main.goto_menu()
	await process_frame
	main.perf._idle = 60.0
	check(main.perf.target_fps() == 30, "30 fps when idle")
	sv.data.settings.graphics = "saver"
	main.perf._idle = 0.0
	check(main.perf.target_fps() == 30, "saver stays at 30")
	sv.data.settings.graphics = "balanced"
	main.perf._write()
	var log_now = JSON.parse_string(FileAccess.get_file_as_string("user://session.json"))
	check(log_now is Dictionary and log_now.where == "Menu" and not log_now.clean, "session is recorded as running")
	main.perf.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	log_now = JSON.parse_string(FileAccess.get_file_as_string("user://session.json"))
	check(log_now.clean, "going to the background is not a crash")
	main.perf.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	main.perf.previous = {"seconds": 200, "peak": 900, "clean": false, "where": "Border Patrol"}
	check(main.perf.report().contains("CLOSED UNEXPECTEDLY (Border Patrol)"), "crash is reported")

	print("shop supplies, desk and perks")
	sv.reset()
	sv.data.credits = 20000
	check(sv.buy_supply("hint5") and sv.item_count("hint") == 5, "hint pack")
	check(sv.buy_supply("pardon") and sv.item_count("pardon") == 1, "commendation slip")
	for id in sv.UPGRADES:
		check(sv.buy(id), "buy " + id)
	for id in PL.DESK_ITEMS:
		check(sv.desk_item(id), "buy desk " + id)
	sv.desk_item("flag")
	check(sv.data.desk.has("flag") and not sv.data.desk.flag, "desk item can be hidden")
	sv.desk_item("flag")
	sv.data.credits = 50000
	for id in Modes.COSMETICS:
		check(sv.cosmetic(id), "cosmetic " + id)
		var g: Node = await start("checkpoint", 2)
		check(g.phase != "", "scene builds with " + id)
		sv.data.games.checkpoint.resume = {}
	sv.data.equipped = {"uniform": "", "team": "", "sky": ""}
	sv.data.upgrades = {}
	for id in main.REGISTRY:
		var g: Node = await start(id, 3)
		await until(func(): return g.phase == "inspect" and (id != "night" or not g.actors.is_empty()))
		var had: int = sv.item_count("hint")
		if had == 0:
			sv.buy_supply("hint5")
			had = sv.item_count("hint")
		if id == "night":
			g._switch(g.events[g.actors.keys()[0]].cam)
		g.call_hq()
		check(sv.item_count("hint") == had - 1, id + " Call HQ uses one call")
		g.call_hq()
		check(sv.item_count("hint") == had - 1, id + " second call on same case is free")
		sv.data.games[id].resume = {}
		if id != "night":
			sv.data.items.pardon = 1
			g.mistakes = g.fatal_mistakes() - 1
			await play_one(id, g, false)
			check(sv.item_count("pardon") == 0 and g.mistakes == g.fatal_mistakes() - 1, "%s slip cancels the fatal mistake (%d/%d)" % [id, g.mistakes, g.fatal_mistakes()])
			sv.data.games[id].resume = {}
	sv.data.items = {"hint": 3, "pardon": 1}
	var c: Node = await start_mode("checkpoint", "challenge")
	await until(func(): return c.phase == "inspect")
	c.call_hq()
	check(sv.item_count("hint") == 3, "no HQ calls in challenges")
	c.mistakes = c.fatal_mistakes() - 1
	await play_one("checkpoint", c, false)
	check(sv.item_count("pardon") == 1, "no slips in challenges")
	sv.data.games.checkpoint.resume = {}

	print("new menus")
	for p in ["ranks", "shop", "games", "home"]:
		main.goto_menu(p)
		await process_frame
		check(main.screen.page == p, "page " + p)
	main.screen.show_page("shop")
	for t in ["Equipment", "Supplies", "Places", "Desk", "Outfits & Skies"]:
		main.screen.shop_tab = t
		main.screen.show_page("shop")
		await process_frame
		check(main.screen.content.find_children("*", "ScrollContainer", true, false).size() == 1, "shop tab " + t)
	main.screen.show_page("games")
	main.screen._pick_place("border")
	check(main.screen.modal != null, "place picker opens")
	main.screen.go_back()
	check(main.screen.modal == null, "place picker closes")

func v140_tests() -> void:
	var RK: GDScript = load("res://src/core/ranks.gd")
	var GD: GDScript = load("res://src/core/guide.gd")
	var VO: GDScript = load("res://src/core/voice.gd")
	print("rank names")
	var official := ["Trainee", "Recruit", "Private", "Private First Class", "Lance Corporal", "Corporal",
		"Sergeant", "Staff Sergeant", "Sergeant First Class", "Master Sergeant", "Senior Master Sergeant", "Chief Master Sergeant",
		"Warrant Officer", "Senior Warrant Officer", "Chief Warrant Officer", "Inspector", "Senior Inspector", "Chief Inspector",
		"Second Lieutenant", "First Lieutenant", "Captain", "Major", "Lieutenant Colonel", "Colonel",
		"Brigadier General", "Major General", "Lieutenant General", "General", "Marshal", "Supreme Commander"]
	var insignia := ["circle1", "circle1", "chevron1", "chevron2", "chevron3", "chevron3*",
		"chevron1", "chevron2", "chevron3", "chevron3*", "chevron4*", "chevron5*",
		"diamond1", "diamond2", "diamond3", "diamond4", "diamond5", "diamond6",
		"bar1", "bar2", "bar3", "oak1", "oak1", "eagle1", "star1", "star2", "star3", "star4", "star5", "supreme1"]
	var metals := ["silver", "silver", "silver", "silver", "silver", "silver", "gold", "gold", "gold", "gold", "gold", "gold",
		"silver", "silver", "silver", "silver", "silver", "silver", "silver", "silver", "silver", "gold", "silver", "silver",
		"gold", "gold", "gold", "gold", "gold", "gold"]
	var fields := {1: "#14285a", 2: "#14285a", 3: "#0b5138", 4: "#1d47b4", 5: "#651226", 6: "#101f4a"}
	var borders := {1: "silver", 2: "gold", 3: "silver", 4: "silver", 5: "gold", 6: "gold"}
	var art := {}
	for i in 30:
		var r: Dictionary = RK.Config.rank(i)
		var division: int = mini(i / 6 + 1, 5) if i < 29 else 6
		check(r.id == i and r.title == official[i], "rank %d is %s" % [i, official[i]])
		check(r.division_id == division and r.field == fields[division] and r.border == borders[division], r.title + " division and colours")
		check(r.insignia + str(r.count) + ("*" if r.special.get("star", false) else "") == insignia[i] and r.metal == metals[i], r.title + " insignia")
		var img: Image = RK.texture(i).get_image()
		check(img.get_size() == Vector2i(512, 512) and img.has_mipmaps(), r.title + " badge loads")
		art[img.get_data().hex_encode().md5_text()] = true
		check(("Commander" in r.title) == (i == 29), r.title + " keeps Commander exclusive")
	check(art.size() == 30, "all badges differ")
	check(RK.Config.rank(0).special.hollow and RK.Config.rank(28).special.batons and RK.Config.rank(29).special.laurel, "special insignia")
	for post in RK.GAME_TITLES:
		for t in RK.GAME_TITLES[post]:
			check(not official.any(func(n): return n in t), "assignment title is not a rank: " + t)
	for a in sv.ACHIEVEMENTS.values():
		check(not "Commander" in str(a), "no Commander achievement: " + a[0])

	print("promotion screens")
	var PR: GDScript = load("res://src/core/promotion.gd")
	for i in 30:
		check(PR.tier_of(i) == (2 if i == 29 else (1 if i in [6, 12, 18, 24, 28] else 0)), "presentation level of rank %d" % i)
	sv.reset()
	for i in range(1, 30):
		sv.data.xp = RK.xp_for(i)
		var lines: Array = sv.check_ranks()
		check(sv.data.rank_paid == i and sv.promotions == [i] and str(lines[0]).contains(official[i]), "promotion to " + official[i])
		var host := Node.new()
		root.add_child(host)
		var p: Node = PR.show_pending(host)
		await process_frame
		check(p.current == i and sv.promotions.is_empty(), "screen shows " + official[i])
		p.next()
		host.queue_free()
	sv.reset()
	sv.data.xp = 3800
	sv.check_ranks()
	var host2 := Node.new()
	root.add_child(host2)
	var p2: Node = PR.show_pending(host2)
	check(p2.current == 1 and p2.queue.size() == 5, "several promotions are shown in order, none skipped")
	p2.skip()
	check(p2.current == 6, "can skip to the newest")
	host2.queue_free()
	await process_frame

	print("guides")
	sv.reset()
	for id in main.REGISTRY:
		var info: Dictionary = GD.info(id)
		check(info.goal != "" and not info.steps.is_empty() and not info.decide.is_empty(), id + " has a guide")
		if id == "night": continue
		var g: Node = await start(id, 12)
		await until(func(): return g.phase == "inspect")
		var tool_ids: Array = g.tools().map(func(t): return t[0])
		for st in info.steps:
			check(st[0] == "" or st[0] in tool_ids, "%s guide step names a real tool: %s" % [id, st[0]])
		var decisions: Array = g.decisions().map(func(d): return d[0])
		for d in info.decide:
			check(d[0] in decisions, "%s guide names a real decision: %s" % [id, d[0]])
		for d in decisions:
			check(info.decide.any(func(x): return x[0] == d), "%s explains decision %s" % [id, d])
		sv.data.games[id].resume = {}
	var sup: Node = await start("supply", 4)
	await until(func(): return sup.phase == "inspect")
	sup.use_tool("labels")
	await process_frame
	check(sup.panel_body != null and sup.panel_body.find_children("*", "Button", true, false).size() >= 1, "all labels can be listed")
	sv.data.games.supply.resume = {}

	print("people walk out after a decision")
	for id in ["border", "evac", "checkpoint", "prison"]:
		var g: Node = await start(id, 4)
		await until(func(): return g.phase == "inspect")
		var who: Node3D = g.subject
		var from: Vector3 = who.global_position
		g.decide(truth(id, g))
		await until(func(): return g.overlay != null)
		g._leave(truth(id, g))
		await process_frame
		await process_frame
		check(is_instance_valid(who) and who.global_position.distance_to(from) < 1.5, id + " does not jump away at once")
		sv.data.games[id].resume = {}

	print("voices")
	check(VO.is_filipino("fil-PH") and VO.is_filipino("tl_PH") and not VO.is_filipino("en-US"), "Filipino voices only")
	check(VO.profile({"male": true, "seed": 3}, [], {}).is_empty(), "no voice, no speech")
	var a: Dictionary = VO.profile({"male": true, "age": 0.3, "seed": 11}, ["v1", "v2", "v3"], {})
	check(a == VO.profile({"male": true, "age": 0.3, "seed": 11}, ["v1", "v2", "v3"], {}), "a person keeps one voice")
	var different := {}
	for i in 40: different[str(VO.profile({"male": i % 2 == 0, "age": (i % 5) * 0.2, "seed": i * 977}, ["v1", "v2"], {}))] = true
	check(different.size() > 10, "voices vary between people")
	check(VO.profile({"male": false, "seed": 5}, ["v1", "v2"], {"v2": "women", "v1": "men"}).voice == "v2", "assigned voices are respected")
	check(VO.profile({"male": true, "seed": 5}, ["v1"], {"v1": "off"}).is_empty(), "a voice can be switched off")
	check(VO.clean("“Opo.”  (+5)") == "Opo.", "only the line is read aloud")

	print("update from the previous version")
	var old := {"xp": 40000, "credits": 1234, "name": "Jhoms", "rank_paid": RK.index_of(40000), "ladder": 2,
		"games": {"supply": {"day": 6, "tutorial": true, "xp": 900}}, "settings": {"sfx": 0.5, "difficulty": "hard"}}
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(old)); f.close()
	DirAccess.remove_absolute("user://save.json.bak")
	sv.load_data()
	check(sv.data.xp == 40000 and sv.data.credits == 1234 and sv.data.name == "Jhoms", "progress is kept")
	check(sv.data.games.supply.day == 6 and sv.data.settings.difficulty == "hard", "days and settings are kept")
	check(sv.data.settings.voices and sv.data.settings.coach, "new settings start on")
	check(not sv.data.games.supply.tutorial, "new instructions are shown once")
	check(sv.check_ranks().is_empty(), "renamed ranks pay no extra bonus")
	sv.reset()
	sv.data.xp = 500
	sv.save()
	sv.save()

func _run() -> void:
	sv = root.get_node("Save")
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://save.json.bak")
	sv.load_data()
	Engine.time_scale = 12.0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame

	print("menu pages")
	for p in ["home", "games", "profile", "achievements", "shop", "help", "settings", "home"]:
		main.screen.show_page(p)
		await process_frame
		check(main.screen.page == p, "page " + p)
	main.screen.show_page("settings")
	main.screen.go_back()
	check(main.screen.page == "home", "back returns home")
	main.screen.go_back()
	check(main.screen.modal != null, "back on home asks before quitting")
	main.screen.go_back()

	print("real tap on the Mini-Games button")
	await process_frame
	await process_frame
	var target: Button = null
	for b in main.screen.content.find_children("*", "Button", true, false):
		if b.text == "Mini-Games": target = b
	var at: Vector2 = root.get_final_transform() * target.get_global_rect().get_center()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		await process_frame
	await process_frame
	check(main.screen.page == "games", "tapping Mini-Games opens the list (page=%s)" % main.screen.page)

	for id in ["checkpoint", "zombie", "border", "quarantine", "prison", "evac", "supply"]:
		for day in [1, 6]:
			print(id, " day ", day, ": full shift, all correct, every tool")
			sv.data.games[id].erase("stock")
			var g: Node = await start(id, day)
			var n: int = g.total
			for i in n:
				if not await play_one(id, g, true, true): break
				if g.phase == "done": break
			await until(func(): return g.phase == "done" and g.overlay != null)
			check(g.correct == n, "%s day %d correct %d/%d" % [id, day, g.correct, n])
			check(g.score >= g.target(), "%s day %d score %d target %d" % [id, day, g.score, g.target()])
			check(sv.data.games[id].day == day + 1, "%s day advanced" % id)
			check(sv.data.games[id].resume.is_empty(), "%s resume cleared" % id)

		print(id, ": resume after leaving mid-shift")
		var g: Node = await start(id, 3)
		await play_one(id, g, true)
		await play_one(id, g, true)
		await until(func(): return g.phase == "inspect")
		var expected: String = g.case.name
		var score: int = g.score
		sv.save()
		sv.load_data()
		check(int(sv.data.games[id].resume.get("index", -1)) == 2, id + " resume persisted to disk")
		g = await start(id, 3, true)
		await until(func(): return g.phase == "inspect")
		check(g.index == 2 and g.score == score, "%s resumed at same point (%d, %d)" % [id, g.index, g.score])
		check(g.case.name == expected, "%s same traveller after resume" % id)

		print(id, ": pause, back button, interruption")
		g.pause()
		check(paused and g.pause_menu != null, id + " pauses")
		g.go_back()
		check(not paused, id + " back resumes")
		g.interrupt()
		check(paused, id + " pauses on app interruption")
		g.unpause()

		print(id, ": wrong decisions have consequences")
		sv.data.upgrades = {}
		g = await start(id, 4)
		var before_world: String = str(g.state)
		await play_one(id, g, false)
		check(g.mistakes == 1 and g.score < 0, "%s penalty applied (score %d)" % [id, g.score])
		var over := false
		for i in g.total - 1:
			if g.phase == "done": break
			if not await play_one(id, g, false): break
		await until(func(): return g.phase == "done" and g.overlay != null)
		check(g.phase == "done", id + " bad shift ends")
		check(sv.data.games[id].day == 4, id + " day not advanced after bad shift")
		if id in ["zombie", "quarantine"]:
			check(str(g.state) != before_world, id + " world state changed")
		sv.data.games[id].erase("settlement")
		sv.data.games[id].erase("wards")
		sv.data.games[id].erase("stock")

	await night_tests()
	await mode_tests()
	await scroll_test()
	dev_tests()

	var keep: String = JSON.stringify(sv.data)
	await update_tests()
	await v140_tests()
	sv.data = JSON.parse_string(keep)

	print("progression, shop, settings, persistence")
	check(sv.data.xp > 0 and sv.level() > 1, "xp and level")
	check(sv.data.achievements.has("all8") and sv.data.achievements.has("first") and sv.data.achievements.has("perfect") and sv.data.achievements.has("tour"), "achievements")
	var credits: int = sv.data.credits
	check(sv.buy("uv") == (credits >= 300), "shop purchase")
	check(not sv.buy("uv"), "cannot buy twice")
	sv.data.settings.music = 0.25
	sv.data.settings.mute = true
	sv.data.name = "Tester"
	root.get_node("Audio").apply()
	check(AudioServer.is_bus_mute(0), "mute works")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.25), "music volume works")
	var snapshot: int = sv.data.xp
	sv.save()
	sv.load_data()
	check(sv.data.name == "Tester" and sv.data.xp == snapshot and sv.data.settings.mute, "save/load round trip")
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	sv.load_data()
	check(sv.data.xp > 0, "corrupt save falls back to backup")
	sv.data.settings.mute = true
	sv.reset()
	check(sv.data.xp == 0 and sv.data.settings.mute, "reset keeps settings")

	print("\n%d checks, %d failures" % [checks, fails])
	quit(1 if fails else 0)
