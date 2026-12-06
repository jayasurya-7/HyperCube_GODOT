class_name CatchGameUI

extends CanvasLayer

@onready var score_label = $Control/ScoreLabel
@onready var timer_label = $Control/TimerLabel
@onready var start_board = $Control/StartBoard
@onready var hands_spread_bar = $Control/HandsSpreadBar
@onready var game_over_board = $Control/GameOverBoard
@onready var game_over_label = $Control/GameOverBoard/ContentVBox/GameOverLabel
@onready var results_label = $Control/GameOverBoard/ContentVBox/ResultsLabel
@onready var exit_button = $Control/ExitButton
@onready var success_popup = $SuccessPopup
@onready var failure_popup = $FailurePopup
@onready var go_pct_label:    Label         = $Control/GameOverBoard/ContentVBox/PctLabel
@onready var go_stat1_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat1HBox
@onready var go_stat1_val:    Label         = $Control/GameOverBoard/ContentVBox/Stat1HBox/ValueLabel
@onready var go_stat2_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat2HBox
@onready var go_stat2_val:    Label         = $Control/GameOverBoard/ContentVBox/Stat2HBox/ValueLabel
@onready var go_stat3_hbox:   HBoxContainer = $Control/GameOverBoard/ContentVBox/Stat3HBox
@onready var go_stat3_val:    Label         = $Control/GameOverBoard/ContentVBox/Stat3HBox/ValueLabel
@onready var go_btn_hbox:     HBoxContainer = $Control/GameOverBoard/ContentVBox/BtnHBox
@onready var restart_button:  Button        = $Control/GameOverBoard/ContentVBox/BtnHBox/RestartButton
@onready var menu_button:     Button        = $Control/GameOverBoard/ContentVBox/BtnHBox/MenuButton
@onready var go_unlock_lbl:   Label         = $Control/GameOverBoard/ContentVBox/UnlockLabel

var _popup_timer: float = 0.0
const POPUP_DURATION: float = 0.3

signal exit_pressed
signal restart_pressed


func _ready() -> void:
	game_over_board.visible = false
	exit_button.visible = true
	success_popup.visible = false
	failure_popup.visible = false

	score_label.text = "Score: 0"
	timer_label.text = "Time: 60.0s"

	restart_button.pressed.connect(func(): restart_pressed.emit())
	exit_button.pressed.connect(_on_exit_pressed)
	menu_button.pressed.connect(_on_menu_pressed)


func _process(delta: float) -> void:
	if _popup_timer > 0:
		_popup_timer -= delta
		var progress = 1.0 - (_popup_timer / POPUP_DURATION)
		var scale_amount = 1.0 + (1.0 - progress) * 0.3
		var alpha = 1.0 - progress

		if success_popup.visible:
			success_popup.scale = Vector2(scale_amount, scale_amount)
			success_popup.modulate.a = alpha
		elif failure_popup.visible:
			failure_popup.scale = Vector2(scale_amount, scale_amount)
			failure_popup.modulate.a = alpha
	else:
		success_popup.visible = false
		failure_popup.visible = false


func setup(duration: float) -> void:
	game_over_board.visible = false
	timer_label.text = "Time: %.1fs" % duration


func update_score(score: int) -> void:
	score_label.text = "Score: %d" % score
	score_label.self_modulate = Color.GREEN if score > 0 else Color.RED


func update_timer(time_left: float) -> void:
	timer_label.text = "⏱️ Time: %.1fs" % time_left
	if time_left <= 0:
		timer_label.self_modulate = Color.RED
	elif time_left < 10:
		timer_label.self_modulate = Color.YELLOW
	elif time_left < 30:
		timer_label.self_modulate = Color.ORANGE
	else:
		timer_label.self_modulate = Color.WHITE


func update_hands_spread(spread_ratio: float) -> void:
	if hands_spread_bar:
		hands_spread_bar.value = spread_ratio * 100.0


func show_success() -> void:
	success_popup.visible = true
	success_popup.modulate.a = 1.0
	success_popup.scale = Vector2(1.0, 1.0)
	_popup_timer = POPUP_DURATION


func show_failure() -> void:
	failure_popup.visible = true
	failure_popup.modulate.a = 1.0
	failure_popup.scale = Vector2(1.0, 1.0)
	_popup_timer = POPUP_DURATION


func show_playing() -> void:
	start_board.visible = false
	game_over_board.visible = false
	exit_button.visible = true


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
	print("🏁 Catch Over | Score:%d | success=%d / expected=%d | %.1f%%" % [score, success, expected, pct])


func _go_pct_color(pct: float) -> Color:
	if pct >= 75.0: return Color(0.2, 0.9, 0.3, 1.0)
	if pct >= 50.0: return Color(1.0, 0.6, 0.1, 1.0)
	return Color(1.0, 0.25, 0.25, 1.0)


func _on_exit_pressed() -> void:
	exit_pressed.emit()


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://scene/game_selection.tscn")
