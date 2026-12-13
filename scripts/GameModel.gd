class_name GameModel
extends RefCounted

const OFFSETS := [Vector2i(-1,-2), Vector2i(1,-2), Vector2i(2,-1), Vector2i(2,1), Vector2i(1,2), Vector2i(-1,2), Vector2i(-2,1), Vector2i(-2,-1)]
const LIMIT := 240
const GOAL := 12
const SEEDS := [7017, 12983, 41719, 63031]
var seed_index := 0
var rng_state := 7017
var player := Vector2i(3, 3)
var enemies: Array[Dictionary] = []
var blocks: Array[Vector2i] = [Vector2i(0, 3), Vector2i(6, 3)]
var state := "title"
var ticks := 0
var cooldown := 0
var shield := 0
var invulnerable := 0
var health := 3
var stomps := 0
var combo := 0
var last_stomp_tick := -1000
var queued := -1
var last_event := ""
var replay: Array[int] = []

func start(index: int = 0) -> void:
	seed_index = posmod(index, SEEDS.size())
	rng_state = SEEDS[seed_index]
	player = Vector2i(3, 3)
	enemies = [{"pos": Vector2i(2, 1), "target": Vector2i(2, 1), "count": 2, "kind": 0}]
	state = "tutorial"
	ticks = 0
	cooldown = 0
	shield = 0
	invulnerable = 0
	health = 3
	stomps = 0
	combo = 0
	last_stomp_tick = -1000
	queued = -1
	last_event = ""
	replay.clear()

func valid_cell(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < 7 and p.y >= 0 and p.y < 7 and not blocks.has(p)

func destination(index: int) -> Vector2i:
	if index < 0 or index >= OFFSETS.size():
		return Vector2i(-1,-1)
	return player + OFFSETS[index]

func legal(index: int) -> bool:
	return state in ["tutorial", "play"] and cooldown == 0 and valid_cell(destination(index))

func queue_jump(index: int) -> bool:
	# Buffer during the final cooldown tick; step() commits at the exact 0.5s boundary.
	if state not in ["tutorial", "play"] or cooldown > 1 or not valid_cell(destination(index)):
		return false
	queued = index
	return true

func _random(maximum: int) -> int:
	rng_state = int((rng_state * 1664525 + 1013904223) % 2147483647)
	return rng_state % maximum

func _next_target(origin: Vector2i) -> Vector2i:
	var delta := player - origin
	var options: Array[Vector2i] = []
	if abs(delta.x) >= abs(delta.y):
		options = [origin + Vector2i(signi(delta.x),0), origin + Vector2i(0,signi(delta.y))]
	else:
		options = [origin + Vector2i(0,signi(delta.y)), origin + Vector2i(signi(delta.x),0)]
	for next in options:
		if next != origin and valid_cell(next):
			return next
	return origin

func _spawn() -> void:
	if enemies.size() >= 4:
		return
	var cells: Array[Vector2i] = []
	for y in 7:
		for x in 7:
			var p := Vector2i(x,y)
			if (x == 0 or x == 6 or y == 0 or y == 6) and valid_cell(p) and p != player:
				var occupied := false
				for enemy in enemies:
					if enemy.pos == p:
						occupied = true
				if not occupied:
					cells.append(p)
	if cells.is_empty():
		return
	var p := cells[_random(cells.size())]
	enemies.append({"pos": p, "target": _next_target(p), "count": 2, "kind": _random(2)})

func step() -> void:
	if state != "play" and state != "tutorial":
		return
	last_event = ""
	if state == "tutorial" and queued < 0:
		return
	if state == "play":
		ticks += 1
	if cooldown > 0:
		cooldown -= 1
	if invulnerable > 0:
		invulnerable -= 1
	if queued >= 0:
		var choice := queued
		queued = -1
		if legal(choice):
			player = destination(choice)
			cooldown = 2
			replay.append(choice)
			var stomped := false
			for i in range(enemies.size() - 1, -1, -1):
				if enemies[i].pos == player:
					enemies.remove_at(i)
					stomped = true
			if stomped:
				combo = mini(combo + 1, 5) if ticks - last_stomp_tick <= 8 else 1
				last_stomp_tick = ticks
				stomps += 1
				shield = 2
				last_event = "stomp"
			else:
				combo = 0
				last_event = "jump"
			if state == "tutorial":
				state = "play"
			if stomps >= GOAL:
				state = "win"
				return
	if state == "play":
		for i in enemies.size():
			var enemy := enemies[i]
			enemy.count -= 1
			if enemy.count <= 0:
				enemy.pos = enemy.target
				enemy.target = _next_target(enemy.pos)
				enemy.count = 2
			enemies[i] = enemy
		for enemy in enemies:
			if enemy.pos == player and shield <= 0 and invulnerable <= 0:
				health -= 1
				invulnerable = 3
				last_event = "hurt"
				break
		if health <= 0:
			state = "fail"
		elif ticks >= LIMIT:
			state = "fail"
		elif ticks % 8 == 0:
			_spawn()
	if shield > 0:
		shield -= 1
