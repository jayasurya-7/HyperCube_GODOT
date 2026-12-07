class_name AppData
extends Node


const COM_PORT: String = "COM15"
const BAUD_RATE: int = 115200
const device_name: String = "HyperCube"
var current_session_number: int 
var start_time:String
var trial_start_time:float
var trail_stop_time:float

var user_data: HyperCubeUserData
var selected_mechanism : HyperCubeMechanism
var selected_game : HyperCubeGame
var target_game_scene: String = ""
var reassessing: bool = false
var pending_unlock_msg: String = ""

func initilize_user(hospital_id: String) -> void:
	# Initialize user data
	start_time = Datamanager.get_formatted_datetime()
	user_data = HyperCubeUserData.new(hospital_id)
	selected_mechanism = null
	selected_game = null

	# Update current session number - get last session number from history and increment it
	if user_data.session_data_table.size() > 0:
		# Get the last row from session data table
		var last_row = user_data.session_data_table[-1]
		var parts = last_row.split(",")
		# SessionNumber is in parts[0] (first column)
		var last_session_number = int(parts[0]) if parts.size() > 0 else 0
		current_session_number = last_session_number + 1
	else:
		# No sessions exist, start with session 1
		current_session_number = 1

	
	print("✓ Current session number set to: %d" % current_session_number)

func _ready() -> void:
	get_tree().auto_accept_quit = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if HCcomm and HCcomm.device_is_connected:
			HCcomm.disconnect_device()
		Services.quit_app()   # releases the NeuroDash patient lock, then quits


func initialize_connection(port: String = "") -> void:
	var target_port: String = port if port != "" else COM_PORT
	if HCcomm == null:
		push_error("AppData: HCcomm not set")
		return
	HCcomm.connect_device(target_port, BAUD_RATE)

static func close_connection() -> void:
	if HCcomm == null:
		return
	HCcomm.disconnect_device()



func set_mechanism(mech_name: String,) -> void:
	selected_mechanism = HyperCubeMechanism.new(mech_name,current_session_number)

func set_game(game_name: String) -> void:
	selected_game = HyperCubeGame.new(game_name, selected_mechanism.name)


func show_achievement(_score: int, _successes: int, _expected: int) -> void:
	pending_unlock_msg = ""
	if selected_mechanism != null and user_data != null:
		var status := Datamanager.get_mechanism_training_status(
			user_data.hospital_id, selected_mechanism.name)
		pending_unlock_msg = _build_unlock_message(status)


func _build_unlock_message(status: Dictionary) -> String:
	var count   : int  = status.get("trial_count", 0)
	var n_above : int  = status.get("n_above_50", 0)
	var unlocked: bool = status.get("unlocked", false)
	var failed  : bool = status.get("failed", false)

	if count == 0:
		return ""
	if unlocked:
		return "🔓  Easy & Hard unlocked!"
	if failed:
		return "🔒  Normal mode only — keep practicing"
	var need := 2 - n_above
	return "⏳  Trial %d / 3 — need %d more above 50%% to unlock" % [count, need]
