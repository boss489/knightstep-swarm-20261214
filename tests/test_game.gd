extends SceneTree

const Model = preload("res://scripts/GameModel.gd")
const Main = preload("res://scripts/Main.gd")
const FontAsset = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
var failures := 0
var checks := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)

func _initialize() -> void:
	var g = Model.new()
	g.start()
	check(g.state == "tutorial" and g.ticks == 0, "tutorial starts frozen")
	for i in 4:
		g.step()
	check(g.ticks == 0 and g.enemies[0].count == 2, "tutorial clock/enemy freeze")
	g.player = Vector2i(3,3)
	check(g.OFFSETS.size() == 8 and g.OFFSETS.duplicate().size() == 8, "eight knight directions")
	var count := 0
	for i in 8:
		if g.valid_cell(g.destination(i)):
			count += 1
	check(count == 8, "center eight legal")
	g.player = Vector2i(0,0)
	count = 0
	for i in 8:
		if g.valid_cell(g.destination(i)):
			count += 1
	check(count == 2, "corner two legal")
	check(not g.queue_jump(0), "out of bounds denied")
	g.start()
	check(g.queue_jump(0), "tutorial first stomp accepted")
	g.step()
	check(g.state == "play" and g.stomps == 1 and g.ticks == 0 and g.shield == 1, "tutorial stomp starts wave and shield")
	check(not g.queue_jump(1), "cooldown refuses immediate jump")
	g.step()
	check(g.cooldown == 1, "cooldown first tick")
	check(g.queue_jump(5), "last-tick input buffered")
	g.step()
	check(g.player == Vector2i(1,3) and g.cooldown == 2, "buffered jump lands exactly two ticks later")
	check(g.combo == 0, "empty landing breaks combo")
	g.start()
	g.queue_jump(0)
	g.step()
	g.enemies.clear()
	g.enemies.append({"pos": Vector2i(2,1), "target": Vector2i(3,3), "count": 1, "kind": 0})
	g.player = Vector2i(3,3)
	g.cooldown = 0
	g.queue_jump(0)
	g.step()
	check(g.stomps == 2 and g.enemies.is_empty(), "stomp removed target before enemy move")
	check(g.combo == 2, "stomp chain within eight ticks")
	g.last_stomp_tick = g.ticks - 9
	g.cooldown = 0
	g.enemies.append({"pos": g.destination(4), "target": g.player, "count": 1, "kind": 0})
	g.queue_jump(4)
	g.step()
	check(g.combo == 1, "combo expires after two seconds")
	g.start()
	g.queue_jump(0)
	g.step()
	g.enemies.clear()
	g.enemies.append({"pos": g.player, "target": g.player, "count": 2, "kind": 0})
	g.step()
	check(g.health == 3, "stomp shield protects next tick")
	g.step()
	check(g.health == 2 and g.invulnerable == 3, "contact hurts after shield")
	g.step()
	check(g.health == 2, "invulnerability blocks duplicate damage")
	g.health = 1
	g.invulnerable = 0
	g.step()
	check(g.state == "fail" and g.health == 0, "zero health fails")
	g.start()
	check(g.state == "tutorial" and g.health == 3 and g.stomps == 0 and g.ticks == 0 and g.combo == 0 and g.rng_state == g.SEEDS[0], "retry resets state and seed")
	g.queue_jump(0)
	g.step()
	g.ticks = 7
	g.enemies.clear()
	g.step()
	check(g.enemies.size() == 1, "spawn on eight tick")
	for i in 12:
		g._spawn()
	check(g.enemies.size() == 4, "spawn cap four")
	var replay_cells: Array[Vector2i] = []
	for e in g.enemies:
		replay_cells.append(e.pos)
		check(g.valid_cell(e.pos) and e.pos != g.player, "spawn valid")
	g.start()
	g.queue_jump(0)
	g.step()
	g.ticks = 7
	g.enemies.clear()
	g.step()
	for i in 12:
		g._spawn()
	for i in 4:
		check(g.enemies[i].pos == replay_cells[i], "seeded replay spawn %d" % i)
	g.start()
	g.queue_jump(0)
	g.step()
	g.ticks = 239
	g.stomps = 11
	g.cooldown = 0
	g.player = Vector2i(3,3)
	g.enemies.clear()
	g.enemies.append({"pos": Vector2i(2,1), "target": Vector2i(3,1), "count": 1, "kind": 0})
	g.queue_jump(0)
	g.step()
	check(g.state == "win" and g.ticks == 240 and g.stomps == 12, "twelfth stomp wins deadline tie")
	g.start()
	g.queue_jump(0)
	g.step()
	g.ticks = 239
	g.enemies.clear()
	g.step()
	check(g.state == "fail", "timeout without target fails")
	var path := "user://knightstep_test_save.json"
	check(Main.save_best(path, 18), "local score write")
	check(Main.load_best(path) == 18, "local score read")
	check(Main.load_best("user://missing_knightstep_test.json") == 0, "missing save defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for ch in "나이트스텝밤의배달부시작재작전실패완료씨앗계속하기빛나는칸점프마리밟고초버티기":
		check(FontAsset.has_char(ch.unicode_at(0)), "Korean glyph " + ch)
	print("GAME TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
