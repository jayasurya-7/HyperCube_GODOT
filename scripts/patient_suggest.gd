extends PanelContainer
## Drop-down under the login field: patients on this computer plus the ones the NeuroDash
## server assigned to this device (patients.json). Typing filters; a click picks.

signal picked(id: String)

const ROW_H := 46
const VISIBLE_ROWS := 5

var field: LineEdit
var rows: VBoxContainer
var scroll: ScrollContainer


func setup(login_field: LineEdit) -> void:
	field = login_field


func _ready() -> void:
	visible = false
	z_index = 20
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	var solid := StyleBoxFlat.new()   # opaque, so the buttons underneath do not show through
	solid.bg_color = Color("111c2b")
	solid.border_color = Color("405169")
	solid.set_border_width_all(1)
	solid.set_corner_radius_all(12)
	solid.set_content_margin_all(8)
	set_meta("styled", true)
	add_theme_stylebox_override("panel", solid)

	field.focus_entered.connect(refresh)
	field.gui_input.connect(_on_field_input)
	field.text_changed.connect(func(_t): refresh())
	NeuroDash.sync_finished.connect(func(_r):
		if visible or field.has_focus():
			refresh())


## [{id, local}] for every known patient, sorted by ID.
static func all_patients() -> Array:
	var found := {}
	var root := DirAccess.open(Datamanager.get_data_root())
	if root != null:
		for folder in root.get_directories():
			if Datamanager.user_exists(folder):
				found[folder.to_lower()] = {"id": folder, "local": true}
	for patient in NeuroDash.assigned_patients():
		var key: String = patient.id.to_lower()
		if key != "" and not found.has(key):
			found[key] = {"id": patient.id, "local": false}
	var list := found.values()
	list.sort_custom(func(a, b): return a.id.naturalnocasecmp_to(b.id) < 0)
	return list


## Prefix matches first, then matches anywhere in the ID.
static func matching(query: String) -> Array:
	var wanted := query.strip_edges().to_lower()
	var starts: Array = []
	var inside: Array = []
	for patient in all_patients():
		var lower: String = patient.id.to_lower()
		if wanted == "" or lower.begins_with(wanted):
			starts.append(patient)
		elif lower.contains(wanted):
			inside.append(patient)
	return starts + inside


func refresh() -> void:
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	var found := matching(field.text)
	# Nothing to suggest, or the ID is already typed in full: stay out of the way of GO.
	if found.is_empty() or (found.size() == 1 and found[0].id == field.text.strip_edges()):
		visible = false
		return
	for patient in found:
		var row := Button.new()
		row.text = patient.id
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.focus_mode = Control.FOCUS_NONE   # a click must not take focus from the field
		row.custom_minimum_size = Vector2(0, ROW_H)
		row.add_theme_font_size_override("font_size", 20)
		row.pressed.connect(_pick.bind(patient.id))
		rows.add_child(row)
	var shown := mini(found.size(), VISIBLE_ROWS)
	scroll.custom_minimum_size = Vector2(0, shown * (ROW_H + 4))
	var rect := field.get_global_rect()
	global_position = Vector2(rect.position.x, rect.end.y + 4)
	custom_minimum_size = Vector2(rect.size.x, 0)
	reset_size()
	visible = true


func _pick(id: String) -> void:
	field.text = id
	field.caret_column = id.length()
	visible = false
	picked.emit(id)


func _on_field_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not visible:
		refresh()   # clicking an already focused field reopens the list


## A click anywhere else, or Esc, closes the list.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		visible = false
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = get_global_mouse_position()
		if not get_global_rect().has_point(at) and not field.get_global_rect().has_point(at):
			visible = false
