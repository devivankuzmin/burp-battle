extends Control
## Burp Battle — first playable prototype.
## 2–4 players take turns burping into one microphone.
## Louder and longer burps score more points. 3 rounds, highest total wins.

enum State { MENU, CALIBRATE, READY, COUNTDOWN, BURP, RESULT, FINAL, INTRO }

const PARTY_ROUNDS := 3
const SOLO_TRIES := 5
const SAVE_PATH := "user://records.cfg"
const BOARD_SIZE := 10
const BOARD_SHOWN := 5
const CALIBRATE_TIME := 2.0
const COUNTDOWN_TIME := 3.0
const BURP_TIME := 4.0
const PLAYER_COLORS: Array[Color] = [
	Color(0.95, 0.35, 0.30),
	Color(0.30, 0.65, 0.95),
	Color(0.40, 0.85, 0.40),
	Color(0.95, 0.80, 0.25),
]

const TEXT := {
	"en": {
		"title": "BURP BATTLE",
		"menu": "Solo record or party for 2 to 4\nTalk into the mic: the bar below should move.\nMic: %s",
		"quiet": "QUIET PLEASE",
		"measuring": "Measuring room noise...",
		"round": "ROUND %d / %d",
		"ready": "%s, get ready!\n\nDrink your soda. Press SPACE or the button.",
		"burp_now": "BURP NOW!\n\n%.1f s",
		"points": "Points: %d",
		"result": "%s: %d points\nLoudest: %d dB   Length: %.1f s\n\nPress SPACE.",
		"wins": "%s WINS!",
		"again": "\nPress SPACE to play again.",
		"player": "Player %d",
		"v0": "A tiny hiccup...",
		"v1": "Not bad!",
		"v2": "BIG BURP!",
		"v3": "LEGENDARY BURP!!!",
		"no_mic": "no microphone found",
		"try": "BURP %d / %d",
		"woo": "WOOO!",
		"enter_name": "TOP 10! Type your name and press ENTER",
		"board_title": "BAR RECORDS",
		"anon": "Burper",
		"b_tap": "TAP TO START", "boom": "BOOM!", "ios_hint": "iPhone: Share, Add to Home Screen\nthen it opens fullscreen", "rotate": "Rotate your phone", "tap_info": "Allow the microphone when asked",
		"b_solo": "SOLO", "b_party": "%d players", "b_mic": "Change mic", "b_lang": "Русский",
		"b_go": "GO!", "b_next": "Next", "b_menu": "Menu",
		"record": "NEW RECORD!",
		"solo_final": "Total: %d\nBest total: %d\nBest single burp: %d\n",
		"solo_title": "YOUR SCORE: %d",
		"new_best": "NEW BEST TOTAL!",
		"best_line": "Record burp: %d   Record total: %d",
	},
	"ru": {
		"title": "БИТВА ОТРЫЖЕК",
		"menu": "Один на рекорд или компанией до 4\nСкажите что-нибудь в микрофон: полоска должна двигаться.\nМикрофон: %s",
		"quiet": "ТИШИНА",
		"measuring": "Меряю шум в комнате...",
		"round": "РАУНД %d / %d",
		"ready": "%s, приготовься!\n\nВыпей газировки. Жми ПРОБЕЛ или кнопку.",
		"burp_now": "РЫГАЙ!\n\n%.1f с",
		"points": "Очки: %d",
		"result": "%s: %d очков\nГромкость: %d дБ   Длина: %.1f с\n\nЖми ПРОБЕЛ.",
		"wins": "ПОБЕДИЛ %s!",
		"again": "\nПРОБЕЛ: сыграть ещё раз.",
		"player": "Игрок %d",
		"v0": "Это икота...",
		"v1": "Неплохо!",
		"v2": "МОЩНАЯ ОТРЫЖКА!",
		"v3": "ЛЕГЕНДАРНАЯ ОТРЫЖКА!!!",
		"no_mic": "микрофон не найден",
		"try": "ОТРЫЖКА %d / %d",
		"woo": "УУУУ!",
		"enter_name": "ТОП-10! Введи имя и нажми ENTER",
		"board_title": "РЕКОРДЫ БАРА",
		"anon": "Рыгун",
		"b_tap": "НАЖМИ, ЧТОБЫ НАЧАТЬ", "boom": "БУМ!", "ios_hint": "iPhone: Поделиться, На экран «Домой»\nи игра откроется на весь экран", "rotate": "Поверни телефон", "tap_info": "Разреши микрофон, когда спросит",
		"b_solo": "ОДИН", "b_party": "%d игрока", "b_mic": "Микрофон", "b_lang": "English",
		"b_go": "ПОЕХАЛИ!", "b_next": "Дальше", "b_menu": "Меню",
		"record": "НОВЫЙ РЕКОРД!",
		"solo_final": "Сумма: %d\nЛучшая сумма: %d\nЛучшая отрыжка: %d\n",
		"solo_title": "ТВОЙ СЧЁТ: %d",
		"new_best": "НОВЫЙ ЛУЧШИЙ СЧЁТ!",
		"best_line": "Рекорд отрыжки: %d   Рекорд суммы: %d",
	},
}

var lang := "en"
var mic_index := 0
var state: State = State.MENU
var player_count := 2
var rounds := PARTY_ROUNDS
var best_burp := 0.0
var best_total := 0.0
var hype := 0.0          # how excited the bar crowd is, 0..1
var anim_time := 0.0
var current_player := 0
var current_round := 1
var totals: Array[float] = []
var timer := 0.0

# Microphone
var capture: AudioEffectCapture
var mic_player: AudioStreamPlayer
var level_db := -80.0          # smoothed current loudness
var noise_db := -60.0          # room noise measured during calibration
var threshold_db := -45.0      # sound above this counts as a burp
var calib_sum := 0.0
var calib_count := 0

# Current turn
var turn_score := 0.0
var turn_peak_db := -80.0
var turn_duration := 0.0

# UI
var title_label: Label
var info_label: Label
var name_edit: LineEdit
var button_row: HBoxContainer
var buttons_key := ""
var shown_loud := 0.0          # meter value, smoothed so it does not jitter

# Sound: short synthesized effects and a replay of the last burp.
var sfx: AudioStreamPlayer
var replay: AudioStreamPlayer
var recorded := PackedVector2Array()
var last_beep := 0

var art := {}                  # textures from res://art
var stage: Control             # holds all UI, centred on screens wider than 16:9
var so := Vector2.ZERO         # stage offset
var crowd: Array = []
var spawn_timer := 2.0
var cheer_t := 0.0
var base_so := Vector2.ZERO
var shake := 0.0
var shake_off := Vector2.ZERO
var door_sw := {-1: 0.0, 1: 0.0}
var fx: Array = []
var glow: Control
var glow_tex: GradientTexture2D
var boom_player: AudioStreamPlayer

const LEFT_SLOTS: Array[float] = [225.0, 345.0, 465.0]
const RIGHT_SLOTS: Array[float] = [815.0, 935.0, 1055.0]
const LANTERNS: Array[float] = [-150.0, 90.0, 330.0, 950.0, 1190.0, 1430.0]
const BULB_COLORS: Array[Color] = [Color("ffd23f"), Color("ff4f6d"), Color("4fe08a"), Color("3fd8ff"), Color("ff9a3a")]
const LOOK_COUNT := 12
const GROUND := 566.0
const MAX_CROWD := 8
var ui_font: SystemFont

# Leaderboard: top BOARD_SIZE solo totals, each {"name": String, "score": int}.
# Stored on this computer for now. When the game has a Steam app ID,
# _submit_to_steam() sends the same score to a Steam world leaderboard.
var board: Array = []
var waiting_name := false
var pending_score := 0
var score_label: Label


func _ready() -> void:
	_build_ui()
	_load_records()
	_setup_mic()
	base_so = ((size - Vector2(1280, 720)) / 2.0).max(Vector2.ZERO).floor()
	so = base_so
	_spawn_initial()
	if OS.has_feature("web"):
		_enter_intro()
	else:
		_enter_menu()


# ---------- Setup ----------

func _build_ui() -> void:
	_load_art()
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = grad
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 256
	glow_tex.height = 256
	glow = Control.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow_mat := CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = glow_mat
	glow.draw.connect(_draw_glow)
	stage.add_child(glow)
	boom_player = AudioStreamPlayer.new()
	boom_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(boom_player)
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Segoe UI Black", "Arial Black", "Arial"])
	ui_font.font_weight = 900
	var ui_theme := Theme.new()
	ui_theme.default_font = ui_font
	ui_theme.set_stylebox("normal", "Button", _box(Color("ffc93c"), 18, Color("1b0f1e"), 6))
	ui_theme.set_stylebox("hover", "Button", _box(Color("ffe07a"), 18, Color("1b0f1e"), 6))
	ui_theme.set_stylebox("pressed", "Button", _box(Color("f29d2c"), 18, Color("1b0f1e"), 2))
	for item in ["font_color", "font_hover_color", "font_pressed_color"]:
		ui_theme.set_color(item, "Button", Color("2a1233"))
	ui_theme.set_stylebox("normal", "LineEdit", _box(Color("fff6df"), 16, Color("ff4fa0"), 4))
	ui_theme.set_color("font_color", "LineEdit", Color("2a1233"))
	theme = ui_theme
	score_label = _make_label(22, Vector2(0, 8))
	title_label = _make_label(62, Vector2(0, 42))
	info_label = _make_label(24, Vector2(0, 158))
	title_label.add_theme_color_override("font_color", Color("ffd23f"))
	title_label.add_theme_color_override("font_outline_color", Color("1b0f1e"))
	title_label.add_theme_color_override("font_shadow_color", Color("e0307a"))
	title_label.add_theme_constant_override("outline_size", 16)
	title_label.add_theme_constant_override("shadow_offset_y", 7)
	title_label.add_theme_constant_override("shadow_outline_size", 16)
	info_label.add_theme_color_override("font_color", Color("fff6df"))
	info_label.add_theme_constant_override("line_spacing", 2)
	name_edit = LineEdit.new()
	name_edit.max_length = 16
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.add_theme_font_size_override("font_size", 30)
	name_edit.position = Vector2(440, 330)
	name_edit.size = Vector2(400, 56)
	name_edit.visible = false
	name_edit.text_submitted.connect(_on_name_entered)
	stage.add_child(name_edit)
	button_row = HBoxContainer.new()
	button_row.position = Vector2(0, 590)
	button_row.size = Vector2(1280, 58)
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 14)
	stage.add_child(button_row)
	sfx = AudioStreamPlayer.new()
	sfx.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(sfx)
	replay = AudioStreamPlayer.new()
	replay.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	replay.volume_db = 6.0
	add_child(replay)


func _make_label(font_size: int, pos: Vector2) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.position = pos
	label.size = Vector2(1280, font_size * 4)
	stage.add_child(label)
	return label


func _setup_mic() -> void:
	var idx := AudioServer.get_bus_index("Mic")
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "Mic")
	capture = AudioEffectCapture.new()
	AudioServer.add_bus_effect(idx, capture)
	# Muted so the player does not hear their own burp through the speakers.
	AudioServer.set_bus_mute(idx, true)

	mic_player = AudioStreamPlayer.new()
	mic_player.stream = AudioStreamMicrophone.new()
	mic_player.bus = "Mic"
	mic_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	add_child(mic_player)
	if not OS.has_feature("web"):
		mic_player.play()


# ---------- Main loop ----------

func _process(delta: float) -> void:
	base_so = ((size - Vector2(1280, 720)) / 2.0).max(Vector2.ZERO).floor()
	shake = maxf(shake - delta, 0.0)
	shake_off = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake * 12.0
	so = base_so + shake_off
	stage.position = so
	glow.queue_redraw()
	_read_mic(delta)
	_update_crowd(delta)
	_update_fx(delta)
	anim_time += delta
	_update_hype(delta)
	_update_buttons()
	var target_loud := clampf((level_db + 60.0) / 60.0, 0.0, 1.0)
	shown_loud = lerpf(shown_loud, target_loud, minf(delta * (14.0 if target_loud > shown_loud else 4.0), 1.0))

	match state:
		State.CALIBRATE:
			timer -= delta
			calib_sum += level_db
			calib_count += 1
			if timer <= 0.0:
				noise_db = calib_sum / maxi(calib_count, 1)
				threshold_db = maxf(noise_db + 12.0, -50.0)
				_enter_ready()
		State.COUNTDOWN:
			timer -= delta
			info_label.text = "%s\n\n%d" % [_player_name(current_player), int(ceil(timer))]
			if int(ceil(timer)) != last_beep and timer > 0.0:
				last_beep = int(ceil(timer))
				_beep([660.0], 0.12)
			if timer <= 0.0:
				_enter_burp()
		State.BURP:
			timer -= delta
			if level_db > threshold_db:
				# Louder above the room noise = more points per second.
				turn_score += (level_db - threshold_db) * delta * 10.0
				turn_duration += delta
			turn_peak_db = maxf(turn_peak_db, level_db)
			info_label.text = _t("burp_now") % maxf(timer, 0.0)
			score_label.text = _t("points") % int(turn_score)
			if timer <= 0.0:
				_enter_result()

	queue_redraw()


func _read_mic(delta: float) -> void:
	var frames := capture.get_frames_available()
	if frames <= 0:
		return
	var buf := capture.get_buffer(frames)
	if state == State.BURP:
		recorded.append_array(buf)
	var sum := 0.0
	for v in buf:
		sum += (v.x * v.x + v.y * v.y) * 0.5
	var rms := sqrt(sum / buf.size())
	var db := linear_to_db(maxf(rms, 0.00001))
	# Rise fast, fall slowly so the meter is readable.
	if db > level_db:
		level_db = lerpf(level_db, db, 0.6)
	else:
		level_db = lerpf(level_db, db, minf(delta * 6.0, 1.0))


# ---------- States ----------

func _enter_intro() -> void:
	state = State.INTRO
	title_label.text = _t("title")
	info_label.text = _t("tap_info")
	if _is_ios() and not _is_standalone():
		info_label.text += "\n\n" + _t("ios_hint")
	score_label.text = ""


func _enter_menu() -> void:
	state = State.MENU
	title_label.text = _t("title")
	info_label.text = _t("menu") % _mic_name()
	score_label.text = _t("best_line") % [int(best_burp), int(best_total)]


func _start_game(count: int) -> void:
	player_count = count
	rounds = SOLO_TRIES if count == 1 else PARTY_ROUNDS
	totals.clear()
	for i in player_count:
		totals.append(0.0)
	current_player = 0
	current_round = 1
	state = State.CALIBRATE
	timer = CALIBRATE_TIME
	calib_sum = 0.0
	calib_count = 0
	title_label.text = _t("quiet")
	info_label.text = _t("measuring")
	score_label.text = ""


func _enter_ready() -> void:
	state = State.READY
	if player_count == 1:
		title_label.text = _t("try") % [current_round, rounds]
	else:
		title_label.text = _t("round") % [current_round, rounds]
	info_label.text = _t("ready") % _player_name(current_player)
	score_label.text = _totals_text()


func _enter_countdown() -> void:
	state = State.COUNTDOWN
	timer = COUNTDOWN_TIME
	last_beep = 0
	replay.stop()
	sfx.stop()


func _enter_burp() -> void:
	state = State.BURP
	timer = BURP_TIME
	turn_score = 0.0
	turn_peak_db = -80.0
	turn_duration = 0.0
	recorded.clear()
	capture.clear_buffer()


func _enter_result() -> void:
	state = State.RESULT
	totals[current_player] += turn_score
	title_label.text = _verdict(turn_score)
	if turn_score > best_burp and turn_score > 0.0:
		best_burp = turn_score
		_save_records()
		title_label.text = _t("record")
	info_label.text = _t("result") % [
		_player_name(current_player), int(turn_score), int(turn_peak_db), turn_duration]
	score_label.text = _totals_text()
	# Little fanfare, then the burp played back.
	_beep([523.0, 659.0, 784.0], 0.12)
	cheer_t = 3.0 if turn_score >= 60.0 else 1.2
	if turn_score >= 100.0:
		_confetti(60)
		_blast_fullest()
	get_tree().create_timer(0.5).timeout.connect(_play_replay)


func _next_turn() -> void:
	current_player += 1
	if current_player >= player_count:
		current_player = 0
		current_round += 1
	if current_round > rounds:
		_enter_final()
	else:
		_enter_ready()


func _enter_final() -> void:
	state = State.FINAL
	cheer_t = 5.0
	_confetti(90)
	if player_count == 1:
		_enter_solo_final()
		return
	var order: Array = range(player_count)
	order.sort_custom(func(a, b): return totals[a] > totals[b])
	title_label.text = _t("wins") % _player_name(order[0]).to_upper()
	var lines := ""
	for place in order.size():
		var p: int = order[place]
		lines += "%d. %s — %d\n" % [place + 1, _player_name(p), int(totals[p])]
	info_label.text = lines + _t("again")
	score_label.text = ""


func _enter_solo_final() -> void:
	var total := totals[0]
	title_label.text = _t("solo_title") % int(total)
	var extra := ""
	if total > best_total:
		best_total = total
		_save_records()
		extra = _t("new_best") + "\n"
	score_label.text = ""
	pending_score = int(total)
	_submit_to_steam(pending_score)
	if pending_score > 0 and _qualifies(pending_score):
		waiting_name = true
		info_label.text = extra + _t("enter_name")
		name_edit.text = ""
		name_edit.visible = true
		name_edit.grab_focus()
	else:
		_show_board(extra)


func _on_name_entered(text: String) -> void:
	var player_name := text.strip_edges()
	if player_name.is_empty():
		player_name = _t("anon")
	board.append({"name": player_name, "score": pending_score})
	board.sort_custom(func(a, b): return a["score"] > b["score"])
	if board.size() > BOARD_SIZE:
		board.resize(BOARD_SIZE)
	_save_records()
	name_edit.visible = false
	name_edit.release_focus()
	waiting_name = false
	_show_board("")


func _show_board(extra: String) -> void:
	var lines := extra + _t("board_title") + "\n"
	for i in mini(board.size(), BOARD_SHOWN):
		var entry: Dictionary = board[i]
		lines += "%d. %s  %d\n" % [i + 1, entry["name"], entry["score"]]
	info_label.text = lines + _t("again")


func _qualifies(score: int) -> bool:
	if board.size() < BOARD_SIZE:
		return true
	var last: Dictionary = board[board.size() - 1]
	return score > int(last["score"])


func _submit_to_steam(_score: int) -> void:
	# Plugs in later: needs the GodotSteam add-on and the game's Steam app ID
	# (you get the app ID after paying the Steam Direct fee).
	# Then: find the leaderboard "best_total" and upload _score to it.
	if not Engine.has_singleton("Steam"):
		return


# ---------- Records ----------

func _load_records() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_burp = cfg.get_value("records", "best_burp", 0.0)
		best_total = cfg.get_value("records", "best_total", 0.0)
		board = cfg.get_value("records", "board", [])


func _save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_burp", best_burp)
	cfg.set_value("records", "best_total", best_total)
	cfg.set_value("records", "board", board)
	cfg.save(SAVE_PATH)


# ---------- Input ----------

func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	if key >= KEY_KP_1 and key <= KEY_KP_4:
		key = (KEY_1 + (key - KEY_KP_1)) as Key
	_press(key)


func _press(key: Key) -> void:
	if state == State.MENU or state == State.READY:
		_beep([880.0], 0.05)
	match state:
		State.INTRO:
			if key == KEY_SPACE or key == KEY_ENTER:
				mic_player.play()
				_beep([660.0, 880.0], 0.08)
				if OS.has_feature("web") and not _is_ios():
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				_enter_menu()
		State.MENU:
			if key == KEY_1 or key == KEY_2 or key == KEY_3 or key == KEY_4:
				_start_game(int(key - KEY_0))
			elif key == KEY_M:
				_next_mic()
				_enter_menu()
			elif key == KEY_L:
				lang = "ru" if lang == "en" else "en"
				_enter_menu()
		State.READY:
			if key == KEY_SPACE or key == KEY_ENTER:
				_enter_countdown()
		State.RESULT:
			if key == KEY_SPACE or key == KEY_ENTER:
				_next_turn()
		State.FINAL:
			if waiting_name:
				return
			if key == KEY_SPACE or key == KEY_ENTER:
				_enter_menu()
	if key == KEY_ESCAPE and not waiting_name and state != State.INTRO:
		_enter_menu()


# ---------- Buttons and sound ----------

func _update_buttons() -> void:
	var key := "%d|%s|%s" % [state, lang, waiting_name]
	if key == buttons_key:
		return
	buttons_key = key
	for child in button_row.get_children():
		button_row.remove_child(child)
		child.queue_free()
	match state:
		State.MENU:
			_add_button(_t("b_solo"), KEY_1)
			for n in [2, 3, 4]:
				_add_button(_t("b_party") % n, (KEY_0 + n) as Key)
			_add_button(_t("b_mic"), KEY_M)
			_add_button(_t("b_lang"), KEY_L)
		State.INTRO:
			_add_button(_t("b_tap"), KEY_SPACE)
		State.READY:
			_add_button(_t("b_go"), KEY_SPACE)
			_add_button(_t("b_menu"), KEY_ESCAPE)
		State.RESULT:
			_add_button(_t("b_next"), KEY_SPACE)
			_add_button(_t("b_menu"), KEY_ESCAPE)
		State.FINAL:
			if not waiting_name:
				_add_button(_t("b_menu"), KEY_SPACE)


func _add_button(text: String, key: Key) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(150, 52)
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(_press.bind(key))
	button_row.add_child(button)


func _beep(notes: Array, length: float) -> void:
	var rate := 22050
	var per_note := int(rate * length)
	var data := PackedByteArray()
	data.resize(per_note * notes.size() * 2)
	for n in notes.size():
		for i in per_note:
			var fade := 1.0 - float(i) / per_note
			var v := sin(TAU * float(notes[n]) * i / rate) * 0.35 * fade
			data.encode_s16((n * per_note + i) * 2, int(v * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	sfx.stream = wav
	sfx.play()


func _play_replay() -> void:
	if state != State.RESULT or recorded.is_empty():
		return
	var data := PackedByteArray()
	data.resize(recorded.size() * 4)
	for i in recorded.size():
		data.encode_s16(i * 4, int(clampf(recorded[i].x, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 4 + 2, int(clampf(recorded[i].y, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = int(AudioServer.get_mix_rate())
	wav.data = data
	replay.stream = wav
	replay.play()


# ---------- Helpers ----------

func _is_ios() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("/iPhone|iPad|iPod/.test(navigator.userAgent)"))


func _is_standalone() -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("(window.navigator.standalone === true) || window.matchMedia('(display-mode: standalone)').matches || window.matchMedia('(display-mode: fullscreen)').matches"))



func _t(key: String) -> String:
	return TEXT[lang][key]


func _mic_name() -> String:
	if AudioServer.get_input_device_list().is_empty():
		return _t("no_mic")
	return AudioServer.input_device


func _next_mic() -> void:
	var devices := AudioServer.get_input_device_list()
	if devices.is_empty():
		return
	mic_index = (mic_index + 1) % devices.size()
	AudioServer.input_device = devices[mic_index]
	# Restart the microphone stream so the new device is used.
	mic_player.stop()
	mic_player.play()


func _player_name(i: int) -> String:
	return _t("player") % (i + 1)


func _totals_text() -> String:
	var parts: PackedStringArray = []
	for i in totals.size():
		parts.append("%s: %d" % [_player_name(i), int(totals[i])])
	return "   ".join(parts)


func _verdict(score: float) -> String:
	if score < 20.0:
		return _t("v0")
	if score < 100.0:
		return _t("v1")
	if score < 250.0:
		return _t("v2")
	return _t("v3")


# ---------- Drawing ----------

func _update_hype(delta: float) -> void:
	var target := 0.1
	if state == State.BURP and level_db > threshold_db:
		target = clampf((level_db - threshold_db) / 25.0, 0.3, 1.0)
	elif state == State.RESULT:
		target = clampf(turn_score / 250.0, 0.05, 1.0)
	hype = lerpf(hype, target, minf(delta * 3.0, 1.0))


func _load_art() -> void:
	var names: Array[String] = ["bg", "counter"]
	for i in LOOK_COUNT:
		for frame in ["idle", "cheer", "drink", "eat", "soot"]:
			names.append("q%d_%s" % [i, frame])
	for n in 4:
		names.append("bowl%d" % n)
	names.append("doorframe")
	names.append("doorleaf")
	for i in 4:
		for mood in ["idle", "ready", "burp"]:
			names.append("hero%d_%s" % [i, mood])
	for n in names:
		art[n] = load("res://art/%s.svg" % n)


func _box(fill: Color, radius: int, border: Color, drop: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_border_width_all(4)
	box.border_color = border
	box.shadow_color = Color(0.1, 0.04, 0.1, 0.55)
	box.shadow_size = 1
	box.shadow_offset = Vector2(0, drop)
	box.content_margin_left = 18
	box.content_margin_right = 18
	return box


func _draw_card() -> void:
	if info_label.text.is_empty():
		return
	var font := info_label.get_theme_font("font")
	var text_size := font.get_multiline_string_size(
		info_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 24)
	var lines := info_label.get_line_count()
	var width := clampf(text_size.x + 90.0, 420.0, 900.0)
	var height := lines * info_label.get_line_height() + (lines - 1) * 2 + 32
	if name_edit.visible:
		height += 90
	draw_style_box(_box(Color(0.10, 0.04, 0.13, 0.86), 24, Color("ff4fa0"), 8),
		Rect2((1280.0 - width) / 2.0, 142, width, height))


func _draw_hero(loud: float) -> void:
	if state == State.FINAL:
		return
	var mood := "idle"
	if state == State.COUNTDOWN or state == State.CALIBRATE:
		mood = "ready"
	elif state == State.BURP and level_db > threshold_db:
		mood = "burp"
	var tex: Texture2D = art["hero%d_%s" % [current_player % 4, mood]]
	var side := 205.0 + (loud * 55.0 if mood == "burp" else sin(anim_time * 2.5) * 4.0)
	var center := Vector2(640.0, 468)
	if mood == "burp":
		center += Vector2(randf_range(-4, 4), randf_range(-3, 3)) * loud
		for i in 4:
			var t := fmod(anim_time * 1.4 + i * 0.25, 1.0)
			var wave := Color(0.72, 1.0, 0.35, (1.0 - t) * 0.9)
			var r := side * 0.5 + 8.0 + t * 150.0
			draw_arc(center, r, deg_to_rad(-34), deg_to_rad(34), 24, wave, 11.0 * (1.0 - t) + 3.0, true)
			draw_arc(center, r, deg_to_rad(146), deg_to_rad(214), 24, wave, 11.0 * (1.0 - t) + 3.0, true)
	var k := side / 258.0
	draw_texture_rect(tex, Rect2(center - Vector2(129.0, 185.0) * k, Vector2(258.0, 300.0) * k), false)


# ---------- The crowd: they come through the doors, eat beans, swell up and go BOOM ----------

func _door_x(side: int) -> float:
	return (-base_so.x + 62.0) if side < 0 else (1280.0 + base_so.x - 62.0)


func _slots() -> Array[float]:
	var out: Array[float] = []
	out.append_array(LEFT_SLOTS)
	out.append_array(RIGHT_SLOTS)
	if base_so.x >= 110.0:
		out.append(105.0)
		out.append(1175.0)
	return out


func _slot_taken(sx: float) -> bool:
	for p in crowd:
		if is_equal_approx(p.sx, sx):
			return true
	return false


func _spawn_patron(sx: float, instant: bool) -> void:
	var used: Array = []
	for q in crowd:
		used.append(q.look)
	var look := randi() % LOOK_COUNT
	for i in 20:
		if look not in used:
			break
		look = randi() % LOOK_COUNT
	var side := -1 if sx < 640.0 else 1
	crowd.append({
		"sx": sx, "side": side, "look": look,
		"x": sx if instant else _door_x(side),
		"state": "idle" if instant else "walk",
		"t": randf_range(0.5, 3.0), "full": randf_range(0.0, 0.5) if instant else 0.0,
		"bowl": 3, "phase": randf() * 6.0, "greed": randf_range(0.8, 1.4), "soot": false,
	})
	if not instant:
		door_sw[side] = 1.0


func _spawn_initial() -> void:
	for sx in _slots():
		if randf() < 0.7:
			_spawn_patron(sx, true)


func _update_crowd(delta: float) -> void:
	cheer_t = maxf(cheer_t - delta, 0.0)
	for side in [-1, 1]:
		door_sw[side] = maxf(door_sw[side] - delta * 1.2, 0.0)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = randf_range(2.5, 6.0)
		if crowd.size() < MAX_CROWD:
			var free: Array[float] = []
			for sx in _slots():
				if not _slot_taken(sx):
					free.append(sx)
			if not free.is_empty():
				_spawn_patron(free.pick_random(), false)
	for p in crowd.duplicate():
		p.t -= delta
		if p.soot and randf() < delta * 5.0:
			_smoke(Vector2(p.x, GROUND - 235.0))
		match p.state:
			"walk":
				p.x = move_toward(p.x, p.sx, 200.0 * delta)
				if is_equal_approx(p.x, p.sx):
					p.state = "idle"
					p.t = randf_range(0.8, 2.5)
			"idle":
				if p.t <= 0.0:
					_next_action(p)
			"drink":
				if p.t <= 0.0:
					p.full = minf(p.full + 0.05 * p.greed, 1.0)
					p.state = "idle"
					p.t = randf_range(1.0, 3.0)
			"eat":
				if p.t <= 0.0:
					p.bowl = maxi(p.bowl - 1, 0)
					p.full = minf(p.full + 0.28 * p.greed, 1.0)
					p.state = "idle"
					p.t = randf_range(0.6, 1.8)
			"rumble":
				if p.t <= 0.0:
					# Nothing loud while the microphone is listening: wait for the turn to end.
					if state == State.BURP or state == State.CALIBRATE:
						p.t = 0.5
					else:
						_pop(p)
			"dazed":
				if p.t <= 0.0:
					p.state = "leave"
			"leave":
				var out := _door_x(p.side)
				p.x = move_toward(p.x, out, 170.0 * delta)
				if is_equal_approx(p.x, out):
					door_sw[p.side] = 1.0
					crowd.erase(p)


func _next_action(p: Dictionary) -> void:
	if p.full >= 1.0:
		p.state = "rumble"
		p.t = 2.0
		return
	if p.bowl == 0 and randf() < 0.4:
		p.bowl = 3
	var r := randf()
	if p.bowl > 0 and r < 0.55:
		p.state = "eat"
		p.t = 3.0
	elif r < 0.85:
		p.state = "drink"
		p.t = 2.2
	else:
		p.t = randf_range(0.8, 1.8)


func _blast_fullest() -> void:
	var best: Dictionary = {}
	for p in crowd:
		if p.state == "walk" or p.state == "leave" or p.state == "dazed" or p.state == "rumble":
			continue
		if p.full >= 0.45 and (best.is_empty() or p.full > best.full):
			best = p
	if not best.is_empty():
		best.full = 1.0
		best.state = "rumble"
		best.t = 0.9


func _pop(p: Dictionary) -> void:
	var at := Vector2(p.x, GROUND - 110.0)
	for i in 28:
		fx.append({"k": "bean", "x": at.x, "y": at.y, "vx": randf_range(-1.0, 1.0) * 460.0,
			"vy": randf_range(-1.0, 0.2) * 560.0 - 100.0, "life": randf_range(1.0, 1.7), "max": 1.7,
			"rot": 0.0, "vr": 0.0, "size": randf_range(4.0, 7.5),
			"col": Color("8f3b1f") if i % 2 == 0 else Color("b9602c")})
	for i in 10:
		_smoke(at + Vector2(randf_range(-40, 40), randf_range(-40, 40)))
	for i in 9:
		var ang := TAU * i / 9.0
		fx.append({"k": "star", "x": at.x, "y": at.y, "vx": cos(ang) * 340.0, "vy": sin(ang) * 340.0 - 200.0,
			"life": 0.9, "max": 0.9, "rot": randf() * TAU, "vr": randf_range(-6.0, 6.0), "size": randf_range(9.0, 15.0), "col": Color("ffd23f")})
	fx.append({"k": "ring", "x": at.x, "y": at.y, "vx": 0.0, "vy": 0.0, "life": 0.6, "max": 0.6, "rot": 0.0, "vr": 0.0, "size": 1.0, "col": Color.WHITE})
	fx.append({"k": "flash", "x": at.x, "y": at.y, "vx": 0.0, "vy": 0.0, "life": 0.45, "max": 0.45, "rot": 0.0, "vr": 0.0, "size": 1.0, "col": Color.WHITE})
	fx.append({"k": "text", "x": at.x, "y": at.y - 90.0, "vx": 0.0, "vy": -40.0, "life": 1.4, "max": 1.4, "rot": 0.0, "vr": 0.0, "size": 1.0, "col": Color("ffd23f")})
	shake = 0.6
	cheer_t = 1.8
	_boom()
	p.state = "dazed"
	p.soot = true
	p.full = 0.12
	p.bowl = 0
	p.t = 2.4


func _smoke(at: Vector2) -> void:
	fx.append({"k": "smoke", "x": at.x, "y": at.y, "vx": randf_range(-30.0, 30.0), "vy": randf_range(-90.0, -40.0),
		"life": randf_range(0.8, 1.4), "max": 1.4, "rot": 0.0, "vr": 0.0, "size": randf_range(14.0, 26.0), "col": Color.WHITE})


func _confetti(count: int) -> void:
	for i in count:
		fx.append({"k": "conf", "x": randf_range(-base_so.x, 1280.0 + base_so.x), "y": randf_range(-60.0, 0.0),
			"vx": randf_range(-60.0, 60.0), "vy": randf_range(120.0, 260.0), "life": randf_range(3.0, 4.5), "max": 4.5,
			"rot": randf() * TAU, "vr": randf_range(-8.0, 8.0), "size": 1.0, "col": BULB_COLORS[randi() % BULB_COLORS.size()]})


func _update_fx(delta: float) -> void:
	for f in fx.duplicate():
		f.life -= delta
		if f.life <= 0.0:
			fx.erase(f)
			continue
		match f.k:
			"bean", "star":
				f.vy += 900.0 * delta
				f.x += f.vx * delta
				f.y += f.vy * delta
				f.rot += f.vr * delta
			"conf":
				f.x += (f.vx + sin(anim_time * 4.0 + f.rot) * 50.0) * delta
				f.y += f.vy * delta
				f.rot += f.vr * delta
			"smoke", "text":
				f.x += f.vx * delta
				f.y += f.vy * delta


func _boom() -> void:
	var rate := 22050
	var n := int(rate * 0.6)
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 7.0)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.18)
		var v := (lp * 0.9 + sin(TAU * (70.0 - 40.0 * t) * t) * 0.8) * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	boom_player.stream = wav
	boom_player.play()


func _draw_patrons() -> void:
	for p in crowd:
		var moving: bool = p.state == "walk" or p.state == "leave"
		var cheer: bool = (hype > 0.5 or cheer_t > 0.0) and not moving and p.state != "rumble" and p.state != "dazed"
		var frame := "idle"
		if p.soot:
			frame = "soot"
		elif cheer:
			frame = "cheer"
		elif p.state == "drink" or p.state == "eat":
			frame = p.state
		var tex: Texture2D = art["q%d_%s" % [p.look, frame]]
		var full: float = p.full
		var pulse := 0.03 * sin(anim_time * 18.0) if full > 0.75 else 0.0
		var w: float = 180.0 * (1.0 + 0.5 * full + pulse)
		var h: float = 243.0 * (1.0 + 0.06 * full)
		var x: float = p.x
		var lift := sin(anim_time * 2.0 + p.phase) * 1.5
		var rot := 0.0
		if moving:
			lift = absf(sin(anim_time * 11.0 + p.phase)) * 9.0
			rot = sin(anim_time * 11.0 + p.phase) * 0.07
		elif p.state == "dazed":
			rot = sin(anim_time * 6.0) * 0.08
		elif cheer:
			lift = absf(sin(anim_time * (3.0 + hype * 7.0) + p.phase)) * (6.0 + hype * 26.0)
		elif p.state == "eat":
			lift = absf(sin(anim_time * 9.0)) * 3.0
		elif p.state == "rumble":
			x += sin(anim_time * 60.0) * (2.0 + 5.0 * clampf(1.0 - p.t / 2.0, 0.0, 1.0))
		var heat := clampf((full - 0.35) / 0.65, 0.0, 1.0)
		var tint := Color(1.0, 1.0 - 0.55 * heat, 1.0 - 0.6 * heat)
		draw_set_transform(so + Vector2(x, GROUND - lift), rot)
		draw_texture_rect(tex, Rect2(-w / 2.0, -h, w, h), false, tint)
		draw_set_transform(so)
		if full >= 0.3 and not moving and p.state != "dazed":
			var gw := 62.0
			var gy := GROUND - h - 30.0 - lift
			var gcol := Color("4fe08a").lerp(Color("ffd23f"), clampf(full / 0.5, 0.0, 1.0))
			gcol = gcol.lerp(Color("ff3b4f"), clampf((full - 0.5) / 0.5, 0.0, 1.0))
			draw_rect(Rect2(x - gw / 2.0 - 3.0, gy - 3.0, gw + 6.0, 14.0), Color("1b0f1e"))
			draw_rect(Rect2(x - gw / 2.0, gy, gw * full, 8.0), gcol)
			if full > 0.85 and int(anim_time * 6.0) % 2 == 0:
				draw_string_outline(ui_font, Vector2(x - 8.0, gy - 8.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 10, Color("1b0f1e"))
				draw_string(ui_font, Vector2(x - 8.0, gy - 8.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color("ff3b4f"))
		if cheer and hype > 0.65 and (int(anim_time * 3.0 + p.phase) % 3) == 0:
			var at := Vector2(x - 42.0, GROUND - h - 36.0 - lift)
			draw_string_outline(ui_font, at, _t("woo"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color("1b0f1e"))
			draw_string(ui_font, at, _t("woo"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("ffd23f"))


func _draw_bowls() -> void:
	for p in crowd:
		if p.state == "walk" or p.state == "leave" or p.state == "dazed":
			continue
		draw_texture_rect(art["bowl%d" % p.bowl], Rect2(p.x - 45.0, 536.0, 90, 56), false)


func _draw_doors(front: bool) -> void:
	for side in [-1, 1]:
		var cx := _door_x(side)
		if not front:
			draw_texture_rect(art["doorframe"], Rect2(cx - 62.0, 316.0, 124, 250), false)
			continue
		var sw: float = door_sw[side]
		var open_amount := clampf(sin(sw * PI * 3.0), 0.0, 1.0) if sw > 0.0 else 0.0
		var lw := 56.0 * (1.0 - 0.8 * open_amount)
		draw_texture_rect(art["doorleaf"], Rect2(cx - 56.0, 400.0, lw, 154), false)
		draw_texture_rect(art["doorleaf"], Rect2(cx + 56.0, 400.0, -lw, 154), false)


func _draw_string_lights() -> void:
	var idx := 0
	for seg in [[-base_so.x - 40.0, 330.0], [950.0, 1280.0 + base_so.x + 40.0]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		var prev := Vector2(x0, 38.0)
		var x := x0
		while x <= x1:
			var pt := Vector2(x, 38.0 + 20.0 * sin(PI * fmod(x - x0, 220.0) / 220.0))
			draw_line(prev, pt, Color("1a0f0a"), 2.0)
			prev = pt
			x += 11.0
		var bx := x0 + 22.0
		while bx < x1:
			var bp := Vector2(bx, 38.0 + 20.0 * sin(PI * fmod(bx - x0, 220.0) / 220.0) + 7.0)
			var col := _bulb_color(idx)
			draw_circle(bp, 7.0, Color("1b0f1e"))
			draw_circle(bp, 5.5, col)
			draw_circle(bp + Vector2(-1.5, -2.0), 1.8, Color(1, 1, 1, 0.8 * col.a))
			bx += 44.0
			idx += 1


func _bulb_color(idx: int) -> Color:
	var base := BULB_COLORS[idx % BULB_COLORS.size()]
	var lit := sin(anim_time * 3.5 - idx * 0.6) > -0.15
	if hype > 0.55 or cheer_t > 0.0:
		lit = sin(anim_time * 9.0 + idx * 1.3) > -0.55
	return Color(base, 1.0) if lit else Color(base.darkened(0.7), 0.5)


func _draw_glow() -> void:
	var t := anim_time
	var boost := 0.5 + 0.35 * hype + (0.2 if cheer_t > 0.0 else 0.0)
	for x in LANTERNS:
		var fl := 0.88 + 0.08 * sin(t * 13.0 + x) + 0.04 * sin(t * 29.0 + x * 2.0)
		var r := 170.0 * fl * (0.9 + 0.3 * hype)
		glow.draw_texture_rect(glow_tex, Rect2(Vector2(x, 130.0) - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1.0, 0.7, 0.3, boost * fl))
	var idx := 0
	for seg in [[-base_so.x - 40.0, 330.0], [950.0, 1280.0 + base_so.x + 40.0]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		var bx := x0 + 22.0
		while bx < x1:
			var col := _bulb_color(idx)
			if col.a > 0.9:
				var bp := Vector2(bx, 38.0 + 20.0 * sin(PI * fmod(bx - x0, 220.0) / 220.0) + 7.0)
				glow.draw_texture_rect(glow_tex, Rect2(bp - Vector2(34, 34), Vector2(68, 68)), false, Color(col, 0.55))
			bx += 44.0
			idx += 1
	var spot := 0.07 + 0.12 * hype + (0.2 * shown_loud if state == State.BURP else 0.0)
	glow.draw_polygon(PackedVector2Array([Vector2(600, 40), Vector2(680, 40), Vector2(790, 566), Vector2(490, 566)]),
		PackedColorArray([Color(1, 0.95, 0.75, spot), Color(1, 0.95, 0.75, spot), Color(1, 0.9, 0.6, spot * 0.15), Color(1, 0.9, 0.6, spot * 0.15)]))
	if state == State.BURP and level_db > threshold_db:
		var r2 := 150.0 + 90.0 * shown_loud
		glow.draw_texture_rect(glow_tex, Rect2(Vector2(640, 468) - Vector2(r2, r2), Vector2(r2, r2) * 2.0), false, Color(0.6, 1.0, 0.3, 0.25 * shown_loud))
	for f in fx:
		if f.k == "flash":
			var a: float = clampf(f.life / f.max, 0.0, 1.0)
			var r3 := 260.0 * (1.5 - a)
			glow.draw_texture_rect(glow_tex, Rect2(Vector2(f.x, f.y) - Vector2(r3, r3), Vector2(r3, r3) * 2.0), false, Color(1.0, 0.85, 0.5, a * 0.9))


func _draw_fx() -> void:
	for f in fx:
		var a: float = clampf(f.life / f.max, 0.0, 1.0)
		var pos := Vector2(f.x, f.y)
		match f.k:
			"bean":
				draw_circle(pos, f.size + 1.5, Color("2e1a12"))
				draw_circle(pos, f.size, f.col)
			"smoke":
				draw_circle(pos, f.size * (1.8 - a), Color(0.35, 0.35, 0.38, a * 0.7))
			"star":
				var pts := PackedVector2Array()
				for i in 8:
					var rr: float = f.size if i % 2 == 0 else f.size * 0.4
					pts.append(pos + Vector2(cos(f.rot + i * PI / 4.0), sin(f.rot + i * PI / 4.0)) * rr)
				draw_colored_polygon(pts, Color(f.col, a))
			"ring":
				draw_arc(pos, (1.0 - a) * 240.0 + 20.0, 0.0, TAU, 48, Color(1, 0.9, 0.5, a), 12.0 * a + 2.0)
			"text":
				var fs := int(54.0 * (1.0 + 0.4 * (1.0 - a)))
				var tx := _t("boom")
				var tw := ui_font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string_outline(ui_font, pos - Vector2(tw / 2.0, 0.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 14, Color(0.1, 0.05, 0.07, a))
				draw_string(ui_font, pos - Vector2(tw / 2.0, 0.0), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.85, 0.2, a))
			"conf":
				draw_set_transform(so + pos, f.rot)
				draw_rect(Rect2(-5, -3, 10, 6), f.col)
				draw_set_transform(so)


func _draw_meter(loud: float) -> void:
	var bar := Rect2(Vector2(290, 664), Vector2(700, 30))
	draw_style_box(_box(Color("12060f"), 15, Color("ffd9a0"), 5), bar.grow(7))
	var cells := 35
	var step := bar.size.x / cells
	for i in cells:
		var f := float(i) / cells
		var col := Color("4fe08a") if f < 0.55 else (Color("ffd23f") if f < 0.8 else Color("ff4f6d"))
		if f >= loud:
			col = Color(col, 0.13)
		draw_rect(Rect2(bar.position.x + i * step + 2.0, bar.position.y + 2.0, step - 4.0, bar.size.y - 4.0), col)
	if state != State.MENU:
		var tx := bar.position.x + bar.size.x * clampf((threshold_db + 60.0) / 60.0, 0.0, 1.0)
		draw_line(Vector2(tx, bar.position.y - 10), Vector2(tx, bar.end.y + 10), Color.WHITE, 4.0)


func _draw() -> void:
	var loud := shown_loud
	draw_rect(Rect2(Vector2.ZERO, size), Color("1a0b1d"))
	draw_set_transform(so)
	draw_rect(Rect2(-so.x - 20.0, -so.y - 20.0, size.x + 40.0, so.y + 20.0), Color("3d2012"))
	draw_rect(Rect2(-so.x - 20.0, 716.0, size.x + 40.0, so.y + 40.0), Color("120704"))
	draw_texture_rect(art["bg"], Rect2(-320, 0, 1920, 720), false)
	_draw_string_lights()
	_draw_doors(false)
	_draw_patrons()
	_draw_doors(true)
	draw_texture_rect(art["counter"], Rect2(-320, 540, 1920, 180), false)
	_draw_bowls()
	_draw_card()
	_draw_hero(loud)
	_draw_fx()
	_draw_meter(loud)
	draw_set_transform(Vector2.ZERO)
	var win := DisplayServer.window_get_size()
	if win.y > win.x:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.04, 0.13, 0.94))
		var msg := "↻  " + _t("rotate")
		var at := Vector2(0, size.y * 0.5)
		draw_string_outline(ui_font, at, msg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 64, 14, Color("1b0f1e"))
		draw_string(ui_font, at, msg, HORIZONTAL_ALIGNMENT_CENTER, size.x, 64, Color("ffd23f"))
