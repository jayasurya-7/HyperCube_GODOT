class_name RNRUI
extends CanvasLayer

@onready var score_label:     Label       = $Control/ScoreLabel
@onready var timer_label:     Label       = $Control/TimerLabel
@onready var exit_button:     Button      = $Control/ExitButton
@onready var start_board:     TextureRect = $Control/StartBoard
@onready var game_over_board: TextureRect = $Control/GameOverBoard
@onready var results_label:   Label       = $Control/GameOverBoard/ContentVBox/ResultsLabel
@onready var go_pct_label:    Label       = $Control/GameOverBoard/ContentVBox/PctLabel
@onready var go_stat1_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat1HBox
@onready var go_stat1_val:    Label       = $Control/GameOverBoard/ContentVBox/Stat1HBox/ValueLabel
@onready var go_stat2_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat2HBox
@onready var go_stat2_val:    Label       = $Control/GameOverBoard/ContentVBox/Stat2HBox/ValueLabel
@onready var go_stat3_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat3HBox
@onready var go_stat3_val:    Label       = $Control/GameOverBoard/ContentVBox/Stat3HBox/ValueLabel
@onready var go_btn_hbox:     HBoxContainer = $Control/GameOverBoard/ContentVBox/BtnHBox
@onready var restart_button:  Button      = $Control/GameOverBoard/ContentVBox/BtnHBox/RestartButton
@onready var menu_button:     Button      = $Control/GameOverBoard/ContentVBox/BtnHBox/MenuButton
@onready var go_unlock_lbl:   Label       = $Control/GameOverBoard/ContentVBox/UnlockLabel
@onready var success_popup:   Control     = $SuccessPopup
@onready var failure_popup:   Control     = $FailurePopup

var target_timer_ctrl: Control = null

func _ready() -> void:
	game_over_board.visible = false
	exit_button.visible     = true
	success_popup.visible   = false
	failure_popup.visible   = false

	var ttc := Control.new()
	ttc.set_script(load("res://scripts/juicer/TargetTimerControl.gd"))
	ttc.custom_minimum_size = Vector2(90, 90)
	ttc.visible = false
	add_child(ttc)
	ttc.size = Vector2(90, 90)
	target_timer_ctrl = ttc

	restart_button.pressed.connect(func(): get_parent().restart_game())
	menu_button.pressed.connect(func():    get_parent().go_to_menu())
	exit_button.pressed.connect(func():    get_parent().exit_game())


# ============================================================
# SCREEN STATES
# ============================================================
func show_start() -> void:
	start_board.visible     = true
	game_over_board.visible = false
	exit_button.visible     = true


func show_playing() -> void:
	start_board.visible     = false
	game_over_board.visible = false
	exit_button.visible     = true


func show_game_over(score: int, success: int, spawned: int, expected: int) -> void:
	exit_button.visible     = false
	game_over_board.visible = true
	results_label.visible   = false

	var pct       := (float(success) / float(expected) * 100.0) if expected > 0 else 0.0
	var final_col := _go_pct_color(pct)

	go_stat1_val.text = "%d  /  %d" % [success, expected]
	go_stat2_val.text = str(score)
	go_stat3_val.text = str(spawned)

	var msg: String = Appdata.pending_unlock_msg
	go_unlock_lbl.visible = msg != ""
	if msg != "":
		go_unlock_lbl.text = msg
		go_unlock_lbl.self_modulate = Color(0.25, 1.0, 0.45, 1.0) if "🔓" in msg else Color(1.0, 0.7, 0.2, 1.0)
		go_unlock_lbl.modulate.a = 0.0

	go_pct_label.text        = "0%"
	go_pct_label.modulate.a  = 0.0
	go_stat1_hbox.modulate.a = 0.0
	go_stat2_hbox.modulate.a = 0.0
	go_stat3_hbox.modulate.a = 0.0
	go_btn_hbox.modulate.a   = 0.0

	var tw := create_tween()
	tw.tween_property(go_pct_label, "modulate:a", 1.0, 0.3)
	tw.tween_method(func(v: float):
		go_pct_label.text = "%.0f%%" % v
		go_pct_label.self_modulate = Color(0.3, 0.9, 1.0, 1.0).lerp(final_col, v / maxf(pct, 1.0))
	, 0.0, pct, 2.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func(): go_pct_label.self_modulate = final_col)
	for hbox: HBoxContainer in [go_stat1_hbox, go_stat2_hbox, go_stat3_hbox]:
		tw.tween_interval(0.1)
		tw.tween_property(hbox, "modulate:a", 1.0, 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.2)
	tw.tween_property(go_btn_hbox, "modulate:a", 1.0, 0.35).set_ease(Tween.EASE_OUT)
	if msg != "":
		tw.tween_interval(0.2)
		tw.tween_property(go_unlock_lbl, "modulate:a", 1.0, 0.4).set_ease(Tween.EASE_OUT)

	restart_button.grab_focus()


func _go_pct_color(pct: float) -> Color:
	if pct >= 75.0: return Color(0.2, 0.9, 0.3, 1.0)
	if pct >= 50.0: return Color(1.0, 0.6, 0.1, 1.0)
	return Color(1.0, 0.25, 0.25, 1.0)


# ============================================================
# VALUE UPDATES
# ============================================================
func update_score(new_score: int) -> void:
	score_label.text = "Score: %d" % new_score


func update_timer(time_left: float) -> void:
	timer_label.text = "⏱️ Time: %.0fs" % maxf(time_left, 0.0)
	if time_left <= 10.0:
		timer_label.self_modulate = Color.RED
	elif time_left < 30.0:
		timer_label.self_modulate = Color.YELLOW
	else:
		timer_label.self_modulate = Color.WHITE


func show_target_timer(enabled: bool) -> void:
	if target_timer_ctrl:
		target_timer_ctrl.visible = enabled


func update_target_timer(time_left: float, time_max: float) -> void:
	if target_timer_ctrl and target_timer_ctrl.visible:
		target_timer_ctrl.set_time(time_left, time_max)


func set_target_timer_pos(seed_x: float) -> void:
	if target_timer_ctrl:
		const SEED_Y := 1000.0
		var w := target_timer_ctrl.size.x
		target_timer_ctrl.position = Vector2(seed_x - w * 0.5, SEED_Y - 150.0)


func show_success_popup() -> void:
	_show_popup(success_popup, Color(0.0, 1.0, 0.35), false)


func show_failure_popup() -> void:
	_show_popup(failure_popup, Color(1.0, 0.08, 0.08), true)


func _show_popup(popup: Control, label_color: Color, do_shake: bool) -> void:
	var lbl := popup.get_child(0) as Label
	if lbl:
		lbl.add_theme_color_override("font_color", label_color)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 6)

	popup.visible    = true
	popup.modulate.a = 0.0
	popup.scale      = Vector2(0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(popup, "scale", Vector2(1.7, 1.7), 0.22) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(popup, "modulate:a", 1.0, 0.15)
	tw.tween_property(popup, "scale", Vector2(1.0, 1.0), 0.14) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)

	if do_shake:
		var ox := popup.position.x
		for i in range(5):
			tw.tween_property(popup, "position:x", ox + (10.0 if i % 2 == 0 else -10.0), 0.04)
		tw.tween_property(popup, "position:x", ox, 0.03)

	tw.tween_interval(0.85)
	tw.tween_property(popup, "modulate:a", 0.0, 0.4) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): popup.visible = false)
