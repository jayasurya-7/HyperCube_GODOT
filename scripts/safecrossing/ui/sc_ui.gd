class_name SCUI

extends CanvasLayer

@onready var score_label = $MarginContainer/VBoxContainer/ScoreLabel
@onready var distance_label = $MarginContainer/VBoxContainer/DistanceLabel
@onready var speed_label = $MarginContainer/VBoxContainer/SpeedLabel
@onready var phase_label = $MarginContainer/VBoxContainer/PhaseLabel
@onready var signal_label = $MarginContainer/VBoxContainer/SignalLabel
@onready var timer_label = $MarginContainer/VBoxContainer/TimerLabel
@onready var start_board = $StartBoard
@onready var exit_button = $ExitButton
@onready var game_over_board = $GameOverBoard
@onready var game_over_label = $GameOverBoard/ContentVBox/GameOverLabel
@onready var final_score_label = $GameOverBoard/ContentVBox/FinalScoreLabel
@onready var final_distance_label = $GameOverBoard/ContentVBox/FinalDistanceLabel
@onready var go_pct_label:    Label         = $GameOverBoard/ContentVBox/PctLabel
@onready var go_stat1_hbox:   HBoxContainer = $GameOverBoard/ContentVBox/Stat1HBox
@onready var go_stat1_val:    Label         = $GameOverBoard/ContentVBox/Stat1HBox/ValueLabel
@onready var go_stat2_hbox:   HBoxContainer = $GameOverBoard/ContentVBox/Stat2HBox
@onready var go_stat2_val:    Label         = $GameOverBoard/ContentVBox/Stat2HBox/ValueLabel
@onready var go_stat3_hbox:   HBoxContainer = $GameOverBoard/ContentVBox/Stat3HBox
@onready var go_stat3_val:    Label         = $GameOverBoard/ContentVBox/Stat3HBox/ValueLabel
@onready var go_btn_hbox:     HBoxContainer = $GameOverBoard/ContentVBox/BtnHBox
@onready var restart_button = $GameOverBoard/ContentVBox/BtnHBox/RestartButton
@onready var menu_button = $GameOverBoard/ContentVBox/BtnHBox/MenuButton
@onready var go_unlock_lbl:   Label         = $GameOverBoard/ContentVBox/UnlockLabel
@onready var success_popup = $SuccessPopup
@onready var failure_popup = $FailurePopup
@onready var time_up_popup = $TimeUpPopup

var _score_feedback_timer: float = 0.0
var _score_feedback_duration: float = 0.4
var _popup_timer: float = 0.0
var _popup_duration: float = 0.8
var _original_score_color: Color
var _current_score: int = 0

func _ready() -> void:
	game_over_board.visible = false
	exit_button.visible = true
	start_board.visible = true

	distance_label.visible = false
	speed_label.visible = false
	phase_label.visible = false
	signal_label.visible = false

	SCGameManager.score_changed.connect(_on_score_changed)
	SCGameManager.game_state_changed.connect(_on_game_state_changed_ui)

	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(_on_menu_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	score_label.text = "Score: 0"
	timer_label.text = "⏱️ Time: 60.0s"

	_original_score_color = score_label.self_modulate

func _process(delta: float) -> void:
	if _score_feedback_timer > 0:
		_score_feedback_timer -= delta
		var progress = 1.0 - (_score_feedback_timer / _score_feedback_duration)
		var scale_amount = 1.0 + sin(progress * PI) * 0.3
		score_label.scale = Vector2(scale_amount, scale_amount)
		score_label.self_modulate = Color.YELLOW.lerp(_original_score_color, progress)
	else:
		score_label.scale = Vector2(1.0, 1.0)
		score_label.self_modulate = _original_score_color

	if _popup_timer > 0:
		_popup_timer -= delta
		var progress = 1.0 - (_popup_timer / _popup_duration)
		var scale_amount = 1.0 + (1.0 - progress) * 0.3
		var alpha = 1.0 - progress
		if success_popup.visible:
			success_popup.scale = Vector2(scale_amount, scale_amount)
			success_popup.modulate.a = alpha
		elif failure_popup.visible:
			failure_popup.scale = Vector2(scale_amount, scale_amount)
			failure_popup.modulate.a = alpha
		elif time_up_popup.visible:
			time_up_popup.scale = Vector2(scale_amount, scale_amount)
			time_up_popup.modulate.a = alpha
	else:
		success_popup.visible = false
		failure_popup.visible = false
		time_up_popup.visible = false

func _on_game_state_changed_ui(new_state: String) -> void:
	match new_state:
		"start", "playing", "success", "failure":
			start_board.visible = false
			exit_button.visible = true
			game_over_board.visible = false
		"game_over", "stopped":
			exit_button.visible = false
		"waiting":
			start_board.visible = true
			exit_button.visible = true

func _on_score_changed(new_score: int) -> void:
	_current_score = new_score
	score_label.text = "Score: %d" % new_score

func update_score_display(new_score: int) -> void:
	_current_score = new_score
	score_label.text = "Score: %d" % new_score
	show_score_popup()

func show_score_popup() -> void:
	_score_feedback_timer = _score_feedback_duration
	score_label.scale = Vector2(1.0, 1.0)
	score_label.self_modulate = Color.YELLOW
	show_success_popup()

func show_success_popup() -> void:
	success_popup.visible = true
	success_popup.modulate.a = 1.0
	success_popup.scale = Vector2(1.0, 1.0)
	_popup_timer = _popup_duration

func show_failure_popup() -> void:
	failure_popup.visible = true
	failure_popup.modulate.a = 1.0
	failure_popup.scale = Vector2(1.0, 1.0)
	_popup_timer = _popup_duration

func show_time_up_popup() -> void:
	time_up_popup.visible = true
	time_up_popup.modulate.a = 1.0
	time_up_popup.scale = Vector2(1.0, 1.0)
	_popup_timer = _popup_duration

func show_game_over(score: int = 0, targets: int = 0, successes: int = 0, failures: int = 0) -> void:
	exit_button.visible          = false
	start_board.visible          = false
	game_over_board.visible      = true
	game_over_label.visible      = false
	final_score_label.visible    = false
	final_distance_label.visible = false

	var pct       := (float(successes) / float(targets) * 100.0) if targets > 0 else 0.0
	var final_col := _go_pct_color(pct)

	go_stat1_val.text = "%d  /  %d" % [successes, targets]
	go_stat2_val.text = str(score)
	go_stat3_val.text = str(successes + failures)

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


func _on_exit_pressed() -> void:
	get_tree().paused = true
	show_game_over(_current_score, 0, 0, 0)

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scene/game_selection.tscn")

func update_timer_display(time_remaining: float) -> void:
	timer_label.text = "⏱️ Time: %.1fs" % time_remaining
	if time_remaining <= 0.0:
		timer_label.self_modulate = Color.RED
	elif time_remaining < 10.0:
		timer_label.self_modulate = Color.YELLOW
	elif time_remaining < 30.0:
		timer_label.self_modulate = Color.ORANGE
	else:
		timer_label.self_modulate = Color.WHITE

## Stub methods kept so sc_game.gd calls don't error
func update_phase_display(_phase_name: String, _time_remaining: float) -> void:
	pass

func update_signal_display(_is_green: bool) -> void:
	pass
