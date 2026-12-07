# NeuroDash server integration + subtle UI: full change record

Everything changed in the HyperCube Godot 4.6 project, in enough detail to redo it from a clean checkout.

**Before stashing:** `scripts/neurodash.gd`, `scripts/services.gd` and `scripts/server_ui.gd` are *untracked*. A plain `git stash` leaves them behind. Use `git stash -u` (or copy them out) or they are lost. Assets `*.import` changes in git status (`bomb.png.import`, `SkySprite.png.import`) are unrelated.

Starting point: commit `ac0837a`. Not verified against a live server; headless project load shows no new errors (two older autoload errors for `hypercube_mechanism.gd` and `game_defs.gd` not inheriting `Node` already existed).

---

## Part A. Server features

### A1. New file `scripts/neurodash.gd` (autoload `NeuroDash`)

Ported from the MARS app's `core/neurodash.gd` (the file already existed in the repo, copied from MARS, and referenced classes absent in HyperCube). If you need it again, copy the MARS original and apply these **6 adaptations**:

1. `const DEFAULT_DEVICE = "MOBBO"` -> `"HyperCube"`.
2. In `config()`, assessment root:
   `SessionPaths.file_path_root.path_join("data/fullassessment")` -> `Datamanager.get_data_root().path_join("fullassessment")`.
3. In `config()`, patient dir:
   `PatientRecords.patient_dir() if PatientRecords.user_id != "" else ""` -> `current_patient_dir()`.
4. New helper placed before `home()`:
   ```gdscript
   ## Folder of the logged-in patient ("" when nobody is logged in).
   func current_patient_dir() -> String:
   	if Appdata.user_data == null or Appdata.user_data.hospital_id == "": return ""
   	return Datamanager.get_user_path(Appdata.user_data.hospital_id)
   ```
5. In `upload_session()`:
   `if PatientRecords.user_id != "": set_value("last_patient_dir", PatientRecords.patient_dir())`
   -> `if current_patient_dir() != "": set_value("last_patient_dir", current_patient_dir())`.
6. `_ready()` uses `Services.session_lost` and `Services.message`; `value()`/`set_value()` use `Services.settings` / `Services.save()`, so `Services` must exist (see A2).

Contents (unchanged from MARS apart from the above): signals `sync_finished, upload_finished, lock_lost, status_changed, test_finished`; defaults server `192.168.0.104`, port `5000`, UDP nudge port `5001`, heartbeat 30 s, buffer 64 KiB. Settings under `[neurodash]` in `user://application.cfg`: `enabled, server_ip, server_port, device_id, client_id, patients_file, assessment_root, assessment_state, last_patient_dir`. Env overrides: `NEURODASH_SERVER_IP/PORT/PATIENTS_FILE`, `NEURODASH_SEND_RAW=1`.
Wire protocol: 4-byte big-endian length + JSON header + optional payload (actions `sync`, plain CSV upload, `assessment`, `claim_user`, `release`). Functions: `parse_address, set_server, test_connection, config, patients_file, sync_task/sync_patients, assigned_patients, send_file_task, upload_task/upload_session, find_assessments, fingerprint, build_zip, send_new_assessments, claim_task/claim, release/release_blocking, renew_claim, holder_text, UDP nudge listener, run(task, done)` (thread helper). Fail-open rule: unreachable server = allowed.

Data root: debug build `res://data/` globalized, release `{exe}_data/` (`Datamanager.get_data_root()`); patient folder `get_user_path(id)` ends in `/`.

### A2. New file `scripts/services.gd` (autoload `Services`)

Full content as it stands:

```gdscript
extends Node
## Autoload "Services": settings (user://application.cfg), login/logout orchestration for the NeuroDash
## server, the trial-end upload hook, and the hidden developer toggle (Ctrl+Shift+X).
## Server work itself lives in NeuroDash. Nothing here can block therapy: every call fails open.
signal session_checked(allowed, message)
signal advanced_changed

var settings = ConfigFile.new()
var session_lost = false
var login_pending = false
var message = "NeuroDash off"
## Developer widgets (server settings button) are only visible while this is true.
var advanced = false

func _ready() -> void:
	settings.load("user://application.cfg")

func save() -> void:
	settings.save("user://application.cfg")

## Scripted test runs must never reach the real server on this computer.
static func scripted() -> bool:
	return "--script" in OS.get_cmdline_args()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.ctrl_pressed and event.shift_pressed and event.keycode == KEY_X:
		advanced = not advanced
		advanced_changed.emit()
		get_viewport().set_input_as_handled()

## Frees the patient for other laptops, then quits. (Window close is handled in AppData._notification.)
func quit_app() -> void:
	NeuroDash.release_blocking()
	get_tree().quit()

## Asks the server whether this laptop may train `id`. Emits session_checked.
func login(id: String) -> void:
	if login_pending: return
	session_lost = false
	if scripted() or not NeuroDash.enabled():
		session_checked.emit(true, "")
		return
	login_pending = true
	var box: Array = []
	NeuroDash.claim(id, func(result): box.append(result))
	while box.is_empty(): await get_tree().process_frame
	login_pending = false
	var granted = bool(box[0].granted)
	if not granted: session_lost = true
	session_checked.emit(granted, "" if granted else NeuroDash.holder_text(id, box[0].holder))

## Called after the trial's sessions.csv row is on disk: upload, and confirm the lock is still ours.
func trial_ended() -> void:
	if scripted() or not NeuroDash.enabled(): return
	NeuroDash.upload_session()
	NeuroDash.renew_claim()

func logout() -> void:
	NeuroDash.release()
	session_lost = false

## "Upload data now". Returns what was started.
func upload_all() -> String:
	if not NeuroDash.enabled(): return "NeuroDash is off. Switch it on in the developer screen (Ctrl+Shift+X)."
	NeuroDash.upload_session()
	return "Uploading sessions, config and assessments to the NeuroDash server…"

func neurodash(login_mode: bool) -> void:
	if login_mode: NeuroDash.sync_patients()
	else: NeuroDash.upload_session()
	message = "NeuroDash: working…"
```

Differences from the MARS version: the `_notification(WM_CLOSE_REQUEST)` handler and `set_auto_accept_quit(false)` were **removed** (AppData already owns window-close; having both caused a double quit). No local-agent / legacy-uploader code; only the built-in client.

### A3. `project.godot`: register autoloads (first in the `[autoload]` list, Services before NeuroDash)

```
[autoload]

Services="*res://scripts/services.gd"
NeuroDash="*res://scripts/neurodash.gd"
Appdata="*uid://boav8wcd70qdt"
...
```

### A4. `scripts/app_data_trial.gd`: upload after each trial (in `stop_trial`)

```gdscript
# was: Datamanager.append_session_row(Appdata.user_data.hospital_id, session_row)
if Datamanager.append_session_row(Appdata.user_data.hospital_id, session_row):
	Services.trial_ended()   # row is on disk: upload + renew patient lock (never blocks)
```
Effect: after the row is written, `sessions/sessions.csv`, `configdata.csv`, then finished assessments are sent; skipped if NeuroDash is off, an upload is already running, the write failed, or the server is unreachable (next trial catches up). Sends the whole file each time.

### A5. `scripts/appdata.gd`: release the lock on window close (`_notification`)

```gdscript
# was: get_tree().quit()
Services.quit_app()   # releases the NeuroDash patient lock, then quits
```

### A6. `scripts/main.gd` (login screen)

In `_ready()`, right after the `_disc_btn = get_node_or_null(...)` line:
```gdscript
Services.logout()   # back at the login screen: free any patient this laptop held
var server_ui := Control.new()
server_ui.set_script(load("res://scripts/server_ui.gd"))
add_child(server_ui)
```
In `_on_login_pressed()`, after the `Datamanager.user_exists` check and before `Appdata.initilize_user(hospital_id)`:
```gdscript
# One laptop per patient: ask the NeuroDash server (fails open if unreachable or disabled).
if login_button: login_button.disabled = true
var verdict: Array = []
Services.session_checked.connect(func(allowed, msg): verdict.append([allowed, msg]), CONNECT_ONE_SHOT)
Services.login(hospital_id)
while verdict.is_empty():
	await get_tree().process_frame
if login_button: login_button.disabled = false
if not verdict[0][0]:
	_animate_message(verdict[0][1])
	return
```
The signal is connected *before* `Services.login()` because the disabled/offline path emits synchronously; awaiting afterwards would hang.

### A7. New file `scripts/server_ui.gd` (built in code, no `.tscn` edits)

Adds the **Refresh patient list** button + status line (bottom-left) and the developer panel (toggle `Ctrl+Shift+X`: enable checkbox, server address with validation, device name, laptop name, Test connection, Fetch patient list, Upload data now). Auto-refreshes on open when NeuroDash is enabled. Full content (includes the subtle styling from Part B):

```gdscript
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
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(24, -90)
	add_child(box)
	refresh_btn = Button.new()
	refresh_btn.text = "↻  Refresh patient list"
	refresh_btn.flat = true
	refresh_btn.add_theme_font_size_override("font_size", 14)
	refresh_btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	refresh_btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.85))
	refresh_btn.pressed.connect(refresh_patients)
	box.add_child(refresh_btn)
	sync_label = Label.new()
	sync_label.add_theme_font_size_override("font_size", 12)
	sync_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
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
	panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	panel.position = Vector2(-460, -230)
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
```

### A8. Behaviour and caveats

- Patient lock is done by the built-in client over TCP (`claim_user` at login, 30 s heartbeat, `release` on logout/quit). No Python agent (`agent.py`) is used. If `agent.py`/`sender.py` also runs on the laptop, device and laptop names must match (defaults: device `HyperCube`, laptop = `hostname` output).
- The client is **off by default**: enable via `Ctrl+Shift+X` -> "Use the built-in client", set address, Test connection.
- HyperCube's `sessions.csv` has 19 columns (`SESSION_HEADER` in `data_manager.gd`), not the 24 MARS columns in the guide. Not changed: confirm the server accepts it.
- No server-side registration: a server-assigned patient must still be created through the existing Sign up screen.
- Assessments are looked for in `{data root}/fullassessment/<patient>/<left|right|both>/<A1..>` with a `<timepoint>.locked` marker; the folder does not exist by default.

---

## Part B. Subtle UI (remove neon look)

### B1. Font swap in 20 scenes

Replace the Tilt Neon font reference with Inter in every `.tscn`:

- old: `uid="uid://btw3w8gykgilf" path="res://assets/fonts/TiltNeon-Regular-VariableFont_XROT,YROT.ttf"`
- new: `uid="uid://3p1l4qgo4t2" path="res://assets/fonts/Inter-VariableFont_opsz,wght.ttf"`

Command used (from project root, Git Bash):
```bash
grep -rl "TiltNeon" scene scenes | xargs sed -i 's#uid://btw3w8gykgilf" path="res://assets/fonts/TiltNeon-Regular-VariableFont_XROT,YROT.ttf"#uid://3p1l4qgo4t2" path="res://assets/fonts/Inter-VariableFont_opsz,wght.ttf"#'
```
Scenes touched: `scene/{achievement_card, buttons_assessment, game_selection, grip_assessment, handle_assessment, knob_assessment, main, mechanism, mode_select, pinch_assessment, pinch_button_assessment, signup, tripod_assessment}.tscn`, `scene/catch_game/catch_game.tscn`, `scene/hattrick/ht_game.tscn`, `scene/juicer/ui.tscn`, `scene/rainandrise/rnr_game.tscn`, `scene/safecrossing3D/sc3d_game.tscn`, `scene/tablewipping/tw_game.tscn`, `scenes/safecrossing/sc_ui.tscn`. Font file kept in `assets/fonts/`. CLAUDE.md still names Tilt Neon as the UI theme font: update if you keep this.

### B2. Colour muting

`scripts/main.gd` (login screen):

| Where | Old | New |
|---|---|---|
| `COLOR_CONNECTED` | `Color(0.216, 0.941, 0.094, 1)` | `Color(0.55, 0.72, 0.58, 1)` |
| `COLOR_DISCONNECTED` | `Color(1.0, 0.2, 0.2, 1)` | `Color(0.78, 0.50, 0.48, 1)` |
| port-list dot (HyperCube port) | `Color(0.2, 0.9, 0.3, 1)` | `Color(0.55, 0.72, 0.58, 1)` |
| port name label (HyperCube) | `Color(0.85, 1.0, 0.85, 1)` | `Color(0.85, 0.9, 0.86, 1)` |
| connect button (HyperCube) | `Color(0.1, 0.5, 0.1, 1)` | `Color(0.25, 0.38, 0.3, 1)` |
| connect button (other) | `Color(0.2, 0.2, 0.35, 1)` | `Color(0.22, 0.24, 0.28, 1)` |

`scripts/signup.gd`:

| Old | New |
|---|---|
| focus glow `Color(0.2, 0.8, 1, 0.2)` | `Color(1, 1, 1, 0.25)` |
| errors `Color(1, 0.5, 0.5, 1)` | `Color(0.8, 0.58, 0.56, 1)` |
| success `Color(0.2, 1, 0.4, 1)` | `Color(0.6, 0.76, 0.64, 1)` |
| warnings `Color(1, 0.8, 0.2, 1)` | `Color(0.82, 0.72, 0.5, 1)` |

Applied with `sed` replacements of those literals. **Not changed:** bright colours inside the games and assessment scripts (~20 files: `angle_gauge, knob_gauge, juicer/*, hattrick/ht_ui, rainandrise/*, tablewipping/tw_ui, catch_game, safecrossing3D, *_assessment`).

---

## Redo checklist

1. `git stash -u` (or copy the 3 untracked scripts), then check out clean.
2. Create `services.gd` (A2), `neurodash.gd` (A1, from MARS + 6 adaptations), `server_ui.gd` (A7).
3. Edit `project.godot` (A3), `app_data_trial.gd` (A4), `appdata.gd` (A5), `main.gd` (A6 + B2), `signup.gd` (B2).
4. Run the font `sed` (B1).
5. Verify: `Godot --headless --path . --quit-after 5` shows no new errors; open login screen, press `Ctrl+Shift+X`, enable the client, Test connection, Refresh.
