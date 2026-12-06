extends Node
class_name DataStructure

const CONFIG_HEADER = ["DateTime", "HospitalID", "Name", "Age", "Location", "AffectedLimb"]
const SESSION_HEADER = ["SessionNumber", "DateTime", "TrialNumberDay", "TrialNumberSession", "TrialStartTime", "TrialStopTime", "Mechanism", "GameName", "GameParameter", "GameDuration", "SuccessRate", "CurrentTargets", "CurrentHits", "CurrentMisses", "CumulativeTargets", "CumulativeHits", "CumulativeMisses", "RawDataFileName", "ExpectedTarget"]
const RAW_HEADER = ["DeviceRunTime", "Force1", "Force2", "Angle1", "Angle2", "Angle3", "Angle4", "Distance1", "Distance2", "Button1", "Button2", "Button3", "Button4", "Button5", "Button6", "Button7", "Button8", "GameState", "PlayerX", "PlayerY", "TargetX", "TargetY"]

func get_formatted_datetime() -> String:
	var dt = Time.get_datetime_dict_from_system()
	return "%02d-%02d-%04d %02d:%02d:%02d" % [dt.day, dt.month, dt.year, dt.hour, dt.minute, dt.second]

func get_data_root() -> String:
	if OS.is_debug_build():
		return ProjectSettings.globalize_path("res://data/")
	else:
		return OS.get_executable_path().get_basename() + "_data/"

func get_user_path(hospital_id: String) -> String:
	return get_data_root() + hospital_id + "/"

func user_exists(hospital_id: String) -> bool:
	var config_path = get_user_path(hospital_id) + "configdata.csv"
	return FileAccess.file_exists(config_path)
	

func create_file_structure(hospital_id: String) -> bool:
	var base_path = get_user_path(hospital_id)
	var dirs = ["sessions", "rawdata", "rom", "applog", "errorlog"]

	for dir_name in dirs:
		var dir_path = base_path + dir_name
		var error = DirAccess.make_dir_recursive_absolute(dir_path)
		if error != OK:
			push_error("Failed to create directory: %s" % dir_path)
			return false
	return true

func create_session_file(hospital_id: String) -> bool:
	var user_path = get_user_path(hospital_id)
	var sessions_dir = user_path + "sessions/"

	if not DirAccess.dir_exists_absolute(sessions_dir):
		var error = DirAccess.make_dir_absolute(sessions_dir)
		if error != OK:
			push_error("Failed to create sessions directory: %s" % sessions_dir)
			return false

	var filepath = sessions_dir + "sessions.csv"
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if not file:
		push_error("Failed to create sessions file: %s" % filepath)
		return false

	file.store_csv_line(SESSION_HEADER)
	return true

func save_config(data: Dictionary) -> bool:
	var hospital_id = data.get("HospitalID", "")
	if hospital_id == "":
		return false

	var user_path = get_user_path(hospital_id)
	if not DirAccess.dir_exists_absolute(user_path):
		var error = DirAccess.make_dir_absolute(user_path)
		if error != OK:
			push_error("Failed to create user directory: %s" % user_path)
			return false

	var filepath = user_path + "configdata.csv"
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if not file:
		push_error("Failed to create config file: %s" % filepath)
		return false

	file.store_line(":Location: %s" % data.get("Location", ""))
	file.store_line(":Device: %s" % Appdata.device_name)
	file.store_line(":User: %s" % hospital_id)

	file.store_csv_line(CONFIG_HEADER)

	var row = []
	for header in CONFIG_HEADER:
		row.append(str(data.get(header, "")))
	file.store_csv_line(row)

	return true

func load_config(hospital_id: String) -> Dictionary:
	var filepath = get_user_path(hospital_id) + "configdata.csv"
	var config_data = {}

	var file = FileAccess.open(filepath, FileAccess.READ)
	if not file:
		return config_data

	var line_num = 0
	while not file.eof_reached():
		var line = file.get_line()
		if line == "":
			continue

		if line.begins_with(":"):
			continue

		if line_num == 0:
			line_num += 1
			continue

		var values = line.split(",")
		if values.size() == CONFIG_HEADER.size():
			for i in range(CONFIG_HEADER.size()):
				config_data[CONFIG_HEADER[i]] = values[i]
			break
		line_num += 1

	return config_data

func get_raw_filename(session: int, trial: int, movement: String, game: String) -> String:
	return "raw-s%02d-t%03d-%s-%s.csv" % [session, trial, game.to_lower(), movement.to_lower()]

func get_rom_file_path(mechanism: String) -> String:
	if Appdata.user_data.hospital_id == "":
		push_error("DataManager: hospital_id not set in AppData")
		return ""
	var rom_dir = get_user_path(Appdata.user_data.hospital_id) + "rom/"
	return rom_dir + mechanism.to_lower().replace(" ", "_") + "_rom.csv"

func append_session_row(hospital_id: String, row: Array) -> bool:
	var filepath = get_user_path(hospital_id) + "sessions/sessions.csv"
	var file = FileAccess.open(filepath, FileAccess.READ_WRITE)
	if not file:
		return false

	file.seek_end()
	file.store_csv_line(row)
	return true

func create_raw_file(filepath: String) -> bool:
	var file = FileAccess.open(filepath, FileAccess.WRITE)
	if not file:
		return false
	file.store_csv_line(RAW_HEADER)
	return true

func append_raw_row(filepath: String, row: Array) -> bool:
	var file = FileAccess.open(filepath, FileAccess.READ_WRITE)
	if not file:
		return false

	file.seek_end()
	var csv_row = []
	for val in row:
		csv_row.append(str(val))
	file.store_csv_line(csv_row)
	return true

func load_csv(filepath: String) -> Array:
	var data = []
	var file = FileAccess.open(filepath, FileAccess.READ)
	if not file:
		return data

	var headers = []
	var line_num = 0
	while not file.eof_reached():
		var line = file.get_line()
		if line == "":
			continue

		if line.begins_with(":"):
			continue

		if line_num == 0:
			headers = line.split(",")
			line_num += 1
			continue

		var values = line.split(",")
		var row_dict = {}
		for i in range(headers.size()):
			if i < values.size():
				row_dict[headers[i]] = values[i]
		data.append(row_dict)
		line_num += 1

	return data


## Parse "DD-MM-YYYY HH:MM:SS" → unix seconds for comparison.
func _parse_datetime_to_unix(dt_str: String) -> int:
	var parts := dt_str.strip_edges().split(" ")
	if parts.size() != 2:
		return 0
	var d := parts[0].split("-")
	var t := parts[1].split(":")
	if d.size() != 3 or t.size() != 3:
		return 0
	return Time.get_unix_time_from_datetime_dict({
		"day": int(d[0]), "month": int(d[1]), "year": int(d[2]),
		"hour": int(t[0]), "minute": int(t[1]), "second": int(t[2])
	})


## Returns training status for the first 3 normal trials after the most recent assessment.
## unlock rule: trials 1+2 both >50%  →  unlock after trial 2.
##              2 of first 3 >50%     →  unlock after trial 3.
##              3 trials done, <2 above 50% → permanently failed (normal-only).
## Keys: trial_count, trial_rates (Array[float]), n_above_50, unlocked, failed.
func get_mechanism_training_status(hospital_id: String, mechanism_name: String) -> Dictionary:
	# Find the datetime of the most recent assessment from the ROM file.
	var rom_path := get_user_path(hospital_id) + "rom/" \
		+ mechanism_name.to_lower().replace(" ", "_") + "_rom.csv"
	var last_assessment_unix := 0
	if FileAccess.file_exists(rom_path):
		var rom_rows := load_csv(rom_path)
		if not rom_rows.is_empty():
			last_assessment_unix = _parse_datetime_to_unix(rom_rows[-1].get("DateTime", ""))

	# Collect the first 3 normal-difficulty trials that occurred after the assessment.
	var sessions_path := get_user_path(hospital_id) + "sessions/sessions.csv"
	var rows          := load_csv(sessions_path)
	var trial_rates: Array = []

	for row: Dictionary in rows:
		if trial_rates.size() >= 3:
			break
		if row.get("Mechanism", "") != mechanism_name:
			continue
		if not row.get("GameParameter", "").begins_with("N|"):
			continue
		if last_assessment_unix > 0:
			var t := _parse_datetime_to_unix(row.get("TrialStartTime", ""))
			if t <= last_assessment_unix:
				continue
		trial_rates.append(float(row.get("SuccessRate", "0")))

	var count    := trial_rates.size()
	var n_above  := 0
	for r: float in trial_rates:
		if r > 50.0:
			n_above += 1

	var unlocked := false
	var failed   := false
	if count >= 2 and trial_rates[0] > 50.0 and trial_rates[1] > 50.0:
		unlocked = true
	elif count >= 3:
		if n_above >= 2:
			unlocked = true
		else:
			failed = true

	return {
		"trial_count": count,
		"trial_rates": trial_rates,
		"n_above_50":  n_above,
		"unlocked":    unlocked,
		"failed":      failed,
	}
