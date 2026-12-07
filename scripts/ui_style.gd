extends Node
## Autoload "UiStyle": one professional look for every screen, applied as nodes enter the tree.
## No scene files are edited: remove this autoload to get the old look back.
## Game sprites and artwork are left alone; only UI controls are restyled.

# Colour tokens from the MARS HOMER design guide, section 3.
const BG          := Color("111827")
const PANEL       := Color(0.043, 0.090, 0.141, 0.73)
const BUTTON      := Color(0.122, 0.188, 0.251, 0.65)
const BUTTON_H    := Color(0.180, 0.302, 0.369, 0.80)
const BORDER      := Color("405169")
const ACCENT      := Color("0d9488")
const ACCENT_DEEP := Color("0f766e")
const FOCUS       := Color("38bdf8")
const TEXT        := Color("f3f4f6")
const MUTED       := Color("b6c4d6")
const CTA         := Color("2fd0ee")
const CTA_INK     := Color("04283b")
const Backdrop    := preload("res://scripts/backdrop.gd")

const TILES := ["handle", "grip force", "knob", "fine knob", "key knob", "tripod grasp", "pinch", "buttons"]

var _backdrop: CanvasLayer

const CTA_WORDS    := ["go", "save", "start", "continue", "submit", "play"]
const FILLED_WORDS := ["select", "next", "login"]
const DANGER_WORDS := ["exit", "disconnect", "quit", "stop", "logout"]
const FONT := preload("res://assets/mars/AtkinsonHyperlegibleNext.ttf")


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.set_default_clear_color(BG)
	ThemeDB.fallback_font = FONT
	get_tree().root.theme = _theme()
	_make_backdrop()
	get_tree().node_added.connect(func(n): _style.call_deferred(n))
	_style_tree.call_deferred(get_tree().root)   # the first scene is already in the tree


func _theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 22
	theme.set_stylebox("normal", "Button", _box(BUTTON, BORDER))
	theme.set_stylebox("hover", "Button", _box(BUTTON_H, ACCENT, 10, 2))
	theme.set_stylebox("pressed", "Button", _box(ACCENT.darkened(0.45), ACCENT, 10, 2))
	theme.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, FOCUS, 10, 3))
	theme.set_stylebox("normal", "LineEdit", _box(BG, BORDER, 8))
	theme.set_stylebox("focus", "LineEdit", _box(BG, FOCUS, 8, 3))
	theme.set_stylebox("panel", "PanelContainer", _box(PANEL, BORDER, 14))
	theme.set_color("font_color", "Label", TEXT)
	return theme


func _make_backdrop() -> void:
	_backdrop = CanvasLayer.new()
	_backdrop.layer = -10
	var scene := Backdrop.new()
	scene.set_meta("styled", true)
	_backdrop.add_child(scene)
	add_child(_backdrop)


## Menu and assessment scenes live directly in res://scene; games live in sub-folders.
func _is_menu() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path.get_base_dir() == "res://scene"


## Menus get the backdrop; 3D and 2D game worlds keep their own scenery.
func _process(_delta: float) -> void:
	if _backdrop != null:
		_backdrop.visible = _is_menu()


func _style_tree(node: Node) -> void:
	_style(node)
	for child in node.get_children():
		_style_tree(child)


func _style(node) -> void:
	if not is_instance_valid(node):
		return
	if node is Sprite2D:
		_sprite_card(node)
		return
	if not node is Control:
		return
	if node is Button:
		_button(node)
	elif node is LineEdit or node is TextEdit:
		_line_edit(node)
	elif node is Panel or node is PanelContainer:
		_panel(node)
	elif node is Label:
		_label(node)
	elif node is TextureRect:
		_artwork(node)
	elif node is ColorRect:
		_background(node)


## Neon window frames are hidden; neon "Card" artwork becomes a flat card of the same size.
func _artwork(t: TextureRect) -> void:
	if t.texture == null:
		return
	var file := t.texture.resource_path
	if file.begins_with("res://assets/ui/Window"):
		t.self_modulate.a = 0.0
	elif file.begins_with("res://assets/ui/Card"):
		var inset := _inset(t.texture)
		var card := Panel.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.show_behind_parent = true
		card.set_meta("styled", true)
		card.position = t.size * Vector2(inset.x, inset.y)
		card.size = t.size * Vector2(1.0 - inset.x - inset.z, 1.0 - inset.y - inset.w)
		var style := _card()
		t.texture = null
		t.add_child(card)
		card.add_theme_stylebox_override("panel", style)


## The mechanism screen draws two of its neon cards as sprites.
func _sprite_card(sprite: Sprite2D) -> void:
	if sprite.texture == null or sprite.texture.resource_path != "res://assets/ui/panels.png":
		return
	var rect := sprite.get_rect().grow_individual(-12, -12, -12, -12)
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.show_behind_parent = true
	card.set_meta("styled", true)
	card.position = rect.position
	card.size = rect.size
	card.add_theme_stylebox_override("panel", _card())
	sprite.texture = null
	sprite.add_child(card)


## Transparent padding around a texture as fractions (left, top, right, bottom).
func _inset(tex: Texture2D) -> Vector4:
	var img := tex.get_image()
	if img == null:
		return Vector4.ZERO
	if img.is_compressed():
		img.decompress()
	var used := img.get_used_rect()
	var size := Vector2(img.get_size())
	return Vector4(used.position.x / size.x, used.position.y / size.y,
		(size.x - used.end.x) / size.x, (size.y - used.end.y) / size.y)


func _box(fill: Color, border: Color, radius: int = 10, width: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.anti_aliasing = true
	return s


func _card() -> StyleBoxFlat:
	var s := _box(Color(0.039, 0.078, 0.129, 0.72), Color(1, 1, 1, 0.16), 28)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 18
	s.shadow_offset = Vector2(0, 8)
	return s


## Keeps the hue (so easy / normal / hard still read) but removes the glare.
func _calm(c: Color) -> Color:
	if c.s <= 0.5:
		return c
	return Color.from_hsv(c.h, 0.45, minf(c.v, 0.85), c.a)


## Button variants from section 6.1: bright CTA, filled primary, danger, ghost pill, selection tile.
func _button(b: Button) -> void:
	# Icon-only and flat buttons are game or indicator elements: leave them.
	if b.flat or b.text.strip_edges() == "" or b is CheckBox or b is CheckButton:
		return
	var words := b.text.to_lower().strip_edges()
	var first := words.trim_prefix("▶").strip_edges()
	var normal := _box(BUTTON, BORDER)
	var hover := _box(BUTTON_H, ACCENT, 10, 2)
	var pressed := _box(Color("07514b"), ACCENT, 10, 2)
	var ink := TEXT
	if first in CTA_WORDS:
		normal = _box(CTA, Color("a8f0ff"), 30)
		hover = _box(Color("5de0f7"), Color.WHITE, 30, 2)
		pressed = _box(CTA.darkened(0.15), Color.WHITE, 30, 2)
		normal.shadow_color = Color(0.2, 0.85, 1.0, 0.42)
		normal.shadow_size = 13
		ink = CTA_INK
	elif first in FILLED_WORDS or words == "register":
		normal = _box(ACCENT_DEEP, ACCENT, 12)
		hover = _box(ACCENT, FOCUS, 12, 2)
	elif first in DANGER_WORDS:
		normal = _box(Color("5a2430"), Color("c4566b"))
		hover = _box(Color("7a2f3f"), Color("ff8aa0"), 10, 2)
	elif words in TILES:
		normal = _box(Color(0.09, 0.122, 0.169, 0.55), Color(1, 1, 1, 0.10), 24)
		hover = _box(Color(0.20, 0.23, 0.27, 0.70), Color(1, 1, 1, 0.50), 24, 2)
		pressed = _box(Color(0.051, 0.271, 0.341, 0.88), FOCUS, 24, 3)
	elif words == "back":
		normal = _box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.28), 30)
		hover = _box(Color(1, 1, 1, 0.15), Color(1, 1, 1, 0.60), 30, 2)
	if b.toggle_mode:   # segmented switch
		pressed = _box(ACCENT_DEEP, ACCENT, 26)
		normal = _box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.18), 26)
	if normal.shadow_size == 0:
		normal.shadow_color = Color(0, 0, 0, 0.35)
		normal.shadow_size = 6
		normal.shadow_offset = Vector2(0, 3)
	var pad := Vector4.ZERO
	var old := b.get_theme_stylebox("normal")
	if old is StyleBoxTexture and old.texture != null:
		pad = _inset(old.texture) * Vector4(b.size.x, b.size.y, b.size.x, b.size.y)
		if b.size.y > 150:   # tall tiles carry a caption just below them
			pad.y += 8
			pad.w += 30
	var radius := normal.corner_radius_top_left
	var boxes := {
		"normal": normal,
		"hover": hover,
		"pressed": pressed,
		"disabled": _box(Color(0.071, 0.114, 0.149, 0.65), Color.TRANSPARENT, radius, 0),
		"focus": _box(Color.TRANSPARENT, FOCUS, radius, 3),
	}
	for key in boxes:
		var box: StyleBoxFlat = boxes[key]
		box.expand_margin_left = -pad.x
		box.expand_margin_top = -pad.y
		box.expand_margin_right = -pad.z
		box.expand_margin_bottom = -pad.w
		b.add_theme_stylebox_override(key, box)
	b.add_theme_font_override("font", FONT)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", MUTED.darkened(0.4))
	b.add_theme_constant_override("outline_size", 0)


func _lift(b: Button, amount: float) -> void:
	if b.disabled:
		return
	b.pivot_offset = b.size / 2.0
	b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT) \
		.tween_property(b, "scale", Vector2(amount, amount), 0.16)


func _line_edit(e: Control) -> void:
	var field := _box(BG, BORDER, 8)
	if e.get_theme_stylebox("normal") is StyleBoxTexture and e.size.y > 80:
		field.expand_margin_top = -18   # keep clear of the caption above
		field.expand_margin_bottom = -8
		field.content_margin_top = 32
	e.add_theme_stylebox_override("normal", field)
	e.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, FOCUS, 8, 3))
	e.add_theme_font_override("font", FONT)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", Color(MUTED, 0.75))
	e.add_theme_color_override("caret_color", TEXT)


func _panel(p: Control) -> void:
	if p.has_meta("styled"):
		return
	var current := p.get_theme_stylebox("panel")
	if current is StyleBoxTexture:
		p.add_theme_stylebox_override("panel", _card())
	elif current is StyleBoxFlat and p.has_theme_stylebox_override("panel"):
		var s: StyleBoxFlat = current.duplicate()
		s.border_color = _calm(s.border_color)
		s.shadow_size = 0
		if s.bg_color.v < 0.3 and s.bg_color.a > 0.5:
			s.bg_color = Color(PANEL, s.bg_color.a)
		p.add_theme_stylebox_override("panel", s)


func _label(l: Label) -> void:
	if l.text.begins_with("HyperCube.."):
		_logo(l)
		return
	if l.text.ends_with("..") and not l.text.ends_with("..."):
		l.text = l.text.trim_suffix("..")
		_title(l)
		return
	if l.text == "SELECT DIFFICULTY":
		_title(l)
		return
	l.add_theme_font_override("font", _weight(650) if l.get_theme_font_size("font_size") >= 30 else FONT)
	if l.has_theme_color_override("font_color"):
		l.add_theme_color_override("font_color", _calm(l.get_theme_color("font_color")))


func _weight(wght: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	return f


## Page titles: one size, one weight, always fully on screen.
func _title(l: Label) -> void:
	if l.global_position.y < 0.0:   # some titles start above the screen edge
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.global_position.y = 56.0
	l.add_theme_font_override("font", _weight(650))
	l.add_theme_font_size_override("font_size", 52)
	l.add_theme_color_override("font_color", TEXT)
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and not l.has_meta("barred"):
		l.set_meta("barred", true)
		var bar := Panel.new()
		bar.set_meta("styled", true)
		bar.add_theme_stylebox_override("panel", _box(ACCENT, ACCENT, 4, 0))
		bar.position = Vector2(-26, 14)
		bar.size = Vector2(8, 46)
		l.add_child(bar)


## Isometric cube mark: three faces in the brand colours.
func _cube_mark(side: float) -> Node2D:
	var mark := Node2D.new()
	var h := side * 0.5
	var w := side * 0.866
	var faces := [
		[Color("5eead4"), [Vector2(0, -side), Vector2(w, -h), Vector2(0, 0), Vector2(-w, -h)]],
		[Color("0f766e"), [Vector2(-w, -h), Vector2(0, 0), Vector2(0, side), Vector2(-w, h)]],
		[Color("0d9488"), [Vector2(0, 0), Vector2(w, -h), Vector2(w, h), Vector2(0, side)]],
	]
	for face in faces:
		var poly := Polygon2D.new()
		poly.color = face[0]
		poly.polygon = PackedVector2Array(face[1])
		poly.antialiased = true
		mark.add_child(poly)
	return mark


func _logo(l: Label) -> void:
	l.text = "HyperCube"
	l.add_theme_font_override("font", _weight(650))
	l.add_theme_color_override("font_color", TEXT)
	l.add_theme_font_size_override("font_size", 84)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size.y = 120
	l.global_position = Vector2(220, 60)
	var mark := _cube_mark(62.0)
	mark.position = Vector2(-70, 78)
	l.add_child(mark)
	var sub := Label.new()
	sub.text = "HAND REHABILITATION PLATFORM"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", MUTED)
	sub.position = Vector2(4, 118)
	l.add_child(sub)


## Full-screen dark backdrops take the palette colour; coloured game scenery is untouched.
func _background(r: ColorRect) -> void:
	if r.has_meta("styled"):
		return
	if r.size.x >= 1700 and r.size.y >= 900 and r.color.v < 0.3 and r.color.a > 0.9 and _is_menu():
		r.self_modulate.a = 0.0
