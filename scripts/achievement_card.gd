class_name AchievementCard
extends CanvasLayer

const ANIM_DURATION := 2.5
const HOLD_DURATION := 1.5
const BAR_W         := 640.0
const THRESHOLDS    := [0.30, 0.60, 0.90]

@onready var _game_lbl     := $card/game_lbl     as Label
@onready var _pct_lbl      := $card/pct_lbl      as Label
@onready var _score_lbl    := $card/score_lbl    as Label
@onready var _bar_fill     := $card/bar_bg/bar_fill as ColorRect
@onready var _stars        := [
	$card/star1 as Label,
	$card/star2 as Label,
	$card/star3 as Label,
]

signal finished

var _final_score  : int    = 0
var _expected     : int    = 1
var _final_pct    : float  = 0.0
var _star_count   : int    = 0
var _unlock_msg   : String = ""
var _unlock_label : Label  = null

func _ready() -> void:
	var btn := get_node_or_null("card/continue_btn")
	if btn:
		btn.visible = false

## Call before setup() to show a training-progress or unlock notification
## after the animation finishes (requires manual Continue press to dismiss).
func set_unlock_message(msg: String) -> void:
	_unlock_msg = msg

func setup(score: int, successes: int, expected: int, gname: String) -> void:
	_final_score = score
	_expected    = maxi(expected, 1)
	_final_pct   = minf(float(successes) / float(_expected), 1.0) * 100.0
	_game_lbl.text = gname
	_reset()
	_animate()

func _reset() -> void:
	_bar_fill.size = Vector2(0.0, _bar_fill.size.y)
	_pct_lbl.text   = "0%"
	_score_lbl.text = "Score: 0"
	for s: Label in _stars:
		s.text = "☆"
	_star_count = 0

func _animate() -> void:
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT)
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(_on_tick, 0.0, 100.0, ANIM_DURATION)
	if _unlock_msg == "":
		tw.tween_interval(HOLD_DURATION)
		tw.tween_callback(_close)
	else:
		tw.tween_interval(HOLD_DURATION * 0.4)
		tw.tween_callback(_show_unlock_message)


func _show_unlock_message() -> void:
	# Build a label on the CanvasLayer (screen-space, so position is absolute).
	_unlock_label = Label.new()
	_unlock_label.text = _unlock_msg
	_unlock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_unlock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_unlock_label.position = Vector2(560.0, 900.0)
	_unlock_label.size     = Vector2(800.0, 80.0)
	_unlock_label.add_theme_font_size_override("font_size", 26)
	if "🔓" in _unlock_msg:
		_unlock_label.add_theme_color_override("font_color", Color(0.2, 1.0, 0.45, 1.0))
	elif "normal" in _unlock_msg.to_lower():
		_unlock_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.2, 1.0))
	else:
		_unlock_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	add_child(_unlock_label)

	# Auto-close after a short display period so the game flow is not blocked.
	var tw := create_tween()
	tw.tween_interval(2.5)
	tw.tween_callback(_close)


func _on_tick(t: float) -> void:
	var pct: float = minf(t / 100.0, 1.0) * _final_pct
	_bar_fill.size = Vector2(BAR_W * pct / 100.0, _bar_fill.size.y)
	_pct_lbl.text   = "%d%%" % int(pct)
	var cur: int = int(float(_final_score) * pct / _final_pct) if _final_pct > 0.0 else _final_score
	_score_lbl.text = "Score: %d" % cur

	var earned := 0
	for thr: float in THRESHOLDS:
		if pct / 100.0 >= thr:
			earned += 1
	if earned != _star_count:
		_star_count = earned
		for i in 3:
			(_stars[i] as Label).text = "⭐" if i < earned else "☆"


func _close() -> void:
	finished.emit()
	queue_free()
