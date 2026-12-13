extends Control

const Model = preload("res://scripts/GameModel.gd")
const FONT = preload("res://assets/fonts/NotoSansKR-Regular.ttf")
const BG := Color("101b30")
const PANEL := Color("192d43")
const EDGE := Color("345067")
const CREAM := Color("fff1d3")
const CYAN := Color("65e0dc")
const GOLD := Color("ffcb77")
const CORAL := Color("fa817b")
var game = Model.new()
var clock := 0.0
var board := Rect2()
var cell := 64.0
var button := Rect2()
var flash := 0.0
var invalid := Vector2i(-1,-1)
var hop_from := Vector2.ZERO
var hop_to := Vector2.ZERO
var hop_time := 0.0
var save_path := "user://knightstep_save.json"
var best := 0
var sound: AudioStreamPlayer
var paused_state := "play"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	best = load_best(save_path)
	sound = AudioStreamPlayer.new()
	add_child(sound)
	queue_redraw()

static func load_best(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return 0
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary and data.get("version", 0) == 1:
		return maxi(0, int(data.get("best", 0)))
	return 0

static func save_best(path: String, value: int) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": 1, "best": value}))
	f.flush()
	return f.get_error() == OK

func _tone(freq: float, duration: float, volume: float = 0.22) -> void:
	var rate := 22050
	var sample := AudioStreamWAV.new()
	sample.format = AudioStreamWAV.FORMAT_16_BITS
	sample.mix_rate = rate
	sample.stereo = false
	var data := PackedByteArray()
	data.resize(int(rate * duration) * 2)
	for i in range(data.size() / 2):
		var t := float(i) / rate
		var envelope := pow(1.0 - t / duration, 2.0)
		var wave := sin(TAU * (freq * t - 110.0 * t * t)) + 0.25 * sin(TAU * freq * 2.0 * t)
		var v := int(clampf(wave * envelope * volume, -1, 1) * 32767)
		data[i * 2] = v & 255
		data[i * 2 + 1] = (v >> 8) & 255
	sample.data = data
	sound.stream = sample
	sound.play()

func _process(delta: float) -> void:
	if game.state in ["play", "tutorial"]:
		clock += delta
		while clock >= 0.25:
			clock -= 0.25
			var before: Vector2i = game.player
			game.step()
			if before != game.player:
				hop_from = Vector2(before)
				hop_to = Vector2(game.player)
				hop_time = 0.22
			if game.last_event == "stomp":
				flash = 0.30
				_tone(360.0 + game.combo * 65.0, 0.16)
			elif game.last_event == "hurt":
				flash = 0.42
				_tone(140.0, 0.26)
			elif game.last_event == "jump":
				_tone(240.0, 0.09, 0.11)
			if game.state == "win" and game.stomps > best:
				best = game.stomps
				if not save_best(save_path, best):
					push_warning("Local high-score storage unavailable; play continues")
	flash = maxf(0, flash - delta)
	hop_time = maxf(0, hop_time - delta)
	queue_redraw()

func _begin() -> void:
	game.start(game.seed_index)
	clock = 0
	flash = 0
	hop_time = 0

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if game.state in ["play", "tutorial"]:
			paused_state = game.state
			game.state = "pause"
		elif game.state == "pause":
			game.state = paused_state
		return
	if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
		if game.state in ["title", "win", "fail"]:
			_begin()
		elif game.state == "pause":
			game.state = paused_state
		return
	if game.state == "title" and event.keycode in [KEY_LEFT, KEY_RIGHT]:
		game.seed_index = posmod(game.seed_index + (1 if event.keycode == KEY_RIGHT else -1), 4)
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_8:
		_jump(event.keycode - KEY_1)

func _jump(index: int) -> void:
	if not game.queue_jump(index):
		invalid = game.destination(index)
		flash = 0.16
		return
	if game.state == "tutorial":
		clock = 0.25

func _gui_input(event: InputEvent) -> void:
	var point := Vector2(-1,-1)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		point = event.position
	elif event is InputEventScreenTouch and event.pressed:
		point = event.position
	if point.x < 0:
		return
	if game.state in ["title", "win", "fail", "pause"]:
		if button.has_point(point):
			if game.state == "pause":
				game.state = paused_state
			else:
				_begin()
		elif game.state == "title":
			game.seed_index = posmod(game.seed_index + 1, 4)
		return
	if board.has_point(point):
		var p := Vector2i(int((point.x - board.position.x) / cell), int((point.y - board.position.y) / cell))
		var index := GameModel.OFFSETS.find(p - game.player)
		if index >= 0:
			_jump(index)
		else:
			invalid = p
			flash = 0.16

func _label(text: String, pos: Vector2, size_px: int, color: Color = CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	draw_string(FONT, pos, text, align, width, size_px, color)

func _center(p: Vector2i) -> Vector2:
	return board.position + (Vector2(p) + Vector2(0.5,0.5)) * cell

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	# Original midnight-courier theme: ink-blue grid, warm enamel knight, coral moths,
	# cyan route lights. Heavy outlines and stitched details remain legible at phone scale.
	for i in 12:
		var px := fposmod(float(i * 173 + 37), maxf(w, 1))
		var py := fposmod(float(i * 251 + 41), maxf(h, 1))
		draw_circle(Vector2(px, py), 1.5, EDGE)
	var margin := maxf(12, minf(w * 0.035, 32))
	# Keep both HUD rows below the subtitle even in the 690px Web canvas.
	var top := 170.0
	var bottom := 114.0 if h > 690 else 64.0
	cell = floorf(minf((w - margin * 2.0) / 7.0, (h - top - bottom) / 7.0))
	board = Rect2(Vector2((w - cell * 7) * 0.5, top), Vector2.ONE * cell * 7)
	var headline := mini(39, maxi(22, int(w / 18)))
	_label("KNIGHTSTEP  /  나이트스텝", Vector2(margin, 43), headline, CREAM)
	_label("SWARM  ·  야간 배달 작전", Vector2(margin, 70), 15, CYAN)
	if game.state in ["title", "tutorial"]:
		_label("빛나는 칸으로 L자 점프 · 실시간 4박자", Vector2(margin, top - 48), 17)
	else:
		_label("%02d:%02d    STOMP %02d/12    ♥ %d    ×%d" % [int((240-game.ticks)/4)/60, int((240-game.ticks)/4)%60, game.stomps, game.health, game.combo], Vector2(margin, top - 48), mini(19, maxi(12, int(w/24))), CREAM)
	_label("BEST %02d  ·  SEED %d" % [best, game.seed_index + 1], Vector2(margin, top - 18), 14, GOLD)
	draw_rect(board.grow(8), EDGE, false, 3)
	for y in 7:
		for x in 7:
			var p := Vector2i(x,y)
			var rect := Rect2(board.position + Vector2(x,y)*cell + Vector2.ONE*2, Vector2.ONE*(cell-4))
			draw_rect(rect, PANEL if (x+y)%2==0 else Color("20384c"))
			draw_rect(rect.grow(-3), Color("29445a"), false, 1)
			if game.blocks.has(p):
				draw_rect(rect.grow(-5), EDGE)
				draw_line(rect.position + Vector2(8,rect.size.y-8), rect.end-Vector2(8,rect.size.y-8), GOLD, 3)
	for i in 8:
			var dest: Vector2i = game.destination(i)
			if game.valid_cell(dest) and game.state in ["tutorial", "play"]:
				var center := _center(dest)
				var active: bool = game.cooldown <= 1
				draw_circle(center, cell*0.37, Color(CYAN, 0.16 if active else 0.055))
				draw_arc(center, cell*0.36, 0, TAU, 32, CYAN if active else EDGE, 2)
				_label(str(i+1), center + Vector2(-cell*0.38, -cell*0.22), maxi(12,int(cell*0.20)), CYAN if active else EDGE)
	for enemy in game.enemies:
		var at: Vector2 = _center(enemy.pos)
		var target: Vector2 = _center(enemy.target)
		if enemy.target != enemy.pos:
			draw_arc(target, cell*0.30, 0, TAU, 28, CORAL, 2 if enemy.count == 2 else 4)
			_label(str(enemy.count), target + Vector2(-5,5), 14, CORAL)
		_draw_moth(at, int(enemy.kind))
	var player_at := _center(game.player)
	if hop_time > 0:
		var progress := 1.0 - hop_time / 0.22
		player_at = board.position + (hop_from.lerp(hop_to, progress) + Vector2(0.5,0.5)) * cell
		player_at.y -= sin(progress * PI) * cell * 0.45
	_draw_knight(player_at)
	if flash > 0:
		if invalid.x >= 0 and game.valid_cell(invalid):
			var mark := _center(invalid)
			draw_line(mark-Vector2(10,10), mark+Vector2(10,10), CORAL, 4)
			draw_line(mark-Vector2(-10,10), mark+Vector2(-10,10), CORAL, 4)
		else:
			draw_rect(board, Color(CREAM if game.last_event == "stomp" else CORAL, flash*0.12))
	else:
		invalid = Vector2i(-1,-1)
	var foot := board.end.y + 27
	if game.state == "tutorial":
		_label("첫 점프: 1번의 나방을 밟으세요! 시계는 대기 중", Vector2(margin,foot), mini(17,maxi(12,int(w/25))), GOLD)
	elif game.state == "play":
		_label("1–8: 점프  ·  ESC: 일시정지  ·  빛나는 칸 터치", Vector2(margin,foot), mini(16,maxi(11,int(w/27))), CREAM)
	else:
		var overlay := Rect2(board.position + Vector2(12,cell*1.8), Vector2(board.size.x-24,cell*3.45))
		draw_rect(overlay, Color("102237"))
		draw_rect(overlay, CYAN, false, 3)
		var title := "밤의 배달부" if game.state == "title" else ("배달 완료!" if game.state == "win" else ("작전 실패" if game.state == "fail" else "일시정지"))
		_label(title, overlay.position + Vector2(18,cell*0.68), mini(30,maxi(20,int(w/15))), CREAM)
		var desc := "60초 안에 12마리 밟기" if game.state == "title" else ("STOMPS %d  ·  BEST %d" % [game.stomps,best] if game.state != "pause" else "ESC 로 돌아가기")
		_label(desc, overlay.position + Vector2(18,cell*1.28), mini(17,maxi(12,int(w/27))), GOLD)
		button = Rect2(overlay.position + Vector2(18,cell*1.67), Vector2(overlay.size.x-36,cell*0.77))
		draw_rect(button, GOLD)
		_label("시작 / 재시작  엔터" if game.state != "pause" else "계속하기", button.position + Vector2(13,button.size.y*0.67), mini(19,maxi(14,int(w/22))), BG)
		if game.state == "title":
			_label("씨앗 %d / 4  ·  좌우키 또는 바깥 터치로 변경" % [game.seed_index+1], overlay.position + Vector2(18,cell*3.0), mini(14,maxi(11,int(w/29))), CYAN)
	if game.state in ["tutorial", "play"]:
		button = Rect2()

func _draw_moth(at: Vector2, kind: int) -> void:
	var r := cell * 0.25
	var wings := PackedVector2Array([at+Vector2(-r*1.3,-r*.6),at+Vector2(-r*.15,-r*.35),at+Vector2(-r*.35,r*.9),at+Vector2(-r*1.2,r*.4)])
	draw_colored_polygon(wings, CORAL if kind == 0 else GOLD)
	var right := PackedVector2Array()
	for p in wings:
		right.append(Vector2(at.x*2-p.x,p.y))
	draw_colored_polygon(right, CORAL if kind == 0 else GOLD)
	draw_circle(at, r*.45, BG)
	draw_circle(at+Vector2(0,-r*.35), r*.3, CREAM)
	draw_line(at+Vector2(-r*.2,-r*.55),at+Vector2(-r*.6,-r*1.05), CREAM,2)
	draw_line(at+Vector2(r*.2,-r*.55),at+Vector2(r*.6,-r*1.05), CREAM,2)

func _draw_knight(at: Vector2) -> void:
	var r := cell * .30
	draw_circle(at+Vector2(0,r*.95), r*.88, Color("0a1423"))
	draw_colored_polygon(PackedVector2Array([at+Vector2(-r*.9,r*.45),at+Vector2(-r*.7,-r*.8),at+Vector2(0,-r*1.3),at+Vector2(r*.75,-r*.7),at+Vector2(r*.95,r*.65)]), GOLD)
	draw_circle(at+Vector2(0,-r*.14), r*.58, CREAM)
	draw_rect(Rect2(at+Vector2(-r*.5,-r*.07), Vector2(r, r*.23)), BG)
	draw_circle(at+Vector2(r*.17,-r*.40), r*.10, BG)
	draw_line(at+Vector2(-r*.9,r*.36), at+Vector2(-r*1.18,r*.85), CYAN, 3)
	if game.shield > 0:
		draw_arc(at,r*1.25,0,TAU,32,CYAN,3)
