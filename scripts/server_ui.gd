extends Control
## NeuroDash widgets for the login screen, built in code (no scene edits):
##   * "Refresh patient list" button + status line, bottom-left, always visible
##   * Developer panel (Ctrl+Shift+X): enable client, server address, test connection,
##     device / laptop names, fetch list, upload now. Every change is saved at once.

var refresh_btn: Button
var sync_label: Label
var panel: PanelContainer
var enabled_check: CheckBox
var address_edit: LineEdit
var address_label: Label
var device_edit: LineEdit
var client_edit: LineEdit
var info_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_refresh()
	_build_panel()
	NeuroDash.sync_finished.connect(_on_sync_finished)
	NeuroDash.test_finished.connect(func(r): _say(address_label, r.message, r.ok))
	NeuroDash.status_changed.connect(func(): info_label.text = NeuroDash.status)
	Services.advanced_changed.connect(func(): panel.visible = Services.advanced)
	panel.visible = Services.advanced
	if NeuroDash.enabled() and not Services.scripted():
		refresh_patients()   # refresh automatically when the login screen opens


func _build_refresh() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(1090, 890)   # just under the Login card (1920x1080 layout)
	add_child(box)
	refresh_btn = Button.new()
	refresh_btn.text = "↻  Refresh patient list"
	refresh_btn.flat = true
	refresh_btn.add_theme_font_size_override("font_size", 14)
	refresh_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	refresh_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.85))
	refresh_btn.pressed.connect(refresh_patients)
	box.add_child(refresh_btn)
	sync_label = Label.new()
	sync_label.add_theme_font_size_override("font_size", 12)
	sync_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	box.add_child(sync_label)


func refresh_patients() -> void:
	if NeuroDash.syncing:
		return
	if not NeuroDash.enabled():
		_say(sync_label, "NeuroDash is off (Ctrl+Shift+X to enable).", false)
		return
	refresh_btn.disabled = true
	refresh_btn.text = "Refreshing…"
	NeuroDash.sync_patients()


func _on_sync_finished(result: Dictionary) -> void:
	refresh_btn.disabled = false
	refresh_btn.text = "↻  Refresh patient list"
	_say(sync_label, result.message, result.ok)


func _say(label: Label, text: String, ok: bool) -> void:
	label.text = text
	label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.65, 1) if ok else Color(0.78, 0.55, 0.52, 1))


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(1420, 110)   # top-right, over the login card
	panel.custom_minimum_size = Vector2(430, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.12, 0.14, 0.92)
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	margin.add_child(v)

	var title := Label.new()
	title.text = "Server settings"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	v.add_child(title)

	enabled_check = CheckBox.new()
	enabled_check.text = "Use the built-in client"
	enabled_check.button_pressed = NeuroDash.enabled()
	enabled_check.toggled.connect(func(on): NeuroDash.set_value("enabled", on))
	v.add_child(enabled_check)

	address_edit = _field(v, "Server address (host[:port])", NeuroDash.server_address(), "")
	address_edit.text = NeuroDash.server_address()
	address_edit.text_submitted.connect(_save_address)
	address_edit.focus_exited.connect(func(): _save_address(address_edit.text))
	address_label = Label.new()
	address_label.add_theme_font_size_override("font_size", 13)
	v.add_child(address_label)

	device_edit = _field(v, "Device name", "", NeuroDash.DEFAULT_DEVICE + " (automatic)")
	device_edit.text = NeuroDash.explicit("device_id")
	device_edit.text_changed.connect(func(t): NeuroDash.set_value("device_id", t))
	client_edit = _field(v, "This laptop's name", "", NeuroDash.computer_name() + " (automatic)")
	client_edit.text = NeuroDash.explicit("client_id")
	client_edit.text_changed.connect(func(t): NeuroDash.set_value("client_id", t))

	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(_button("Test connection", func(): NeuroDash.test_connection()))
	row.add_child(_button("Fetch patient list", refresh_patients))
	row.add_child(_button("Upload data now", func(): info_label.text = Services.upload_all()))

	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(info_label)


func _field(parent: Control, caption: String, _initial: String, placeholder: String) -> LineEdit:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", 13)
	parent.add_child(l)
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	parent.add_child(e)
	return e


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(action)
	return b


func _save_address(text: String) -> void:
	if NeuroDash.set_server(text):
		_say(address_label, "Saved: " + NeuroDash.server_address(), true)
	else:
		_say(address_label, "Not a valid address. Use host or host:port.", false)
