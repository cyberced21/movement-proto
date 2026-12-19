class_name FeelPanel
extends CanvasLayer
## The live tuning panel (Tab): pick a feel preset, then drag any variable while you play.
## Changes save themselves (user://feel.cfg) and come back next time. "Copy" puts the values that
## differ from Baseline on the clipboard, ready to paste back to whoever tunes the presets.

signal preset_changed(name: String)

var player: Player
var preset := "Baseline"
var _picker: OptionButton
var _rows := {}  # property -> {control, value_label}
var _panel: PanelContainer


func _ready() -> void:
	layer = 10
	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -470
	_panel.offset_top = 10
	_panel.offset_right = -10
	_panel.offset_bottom = -10
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.09, 0.11, 0.88)
	bg.set_corner_radius_all(6)
	bg.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	var box := VBoxContainer.new()
	_panel.add_child(box)
	var title := Label.new()
	title.text = "Feel  (Tab closes, [ ] switch preset)"
	title.add_theme_font_size_override("font_size", 20)
	box.add_child(title)
	var top := HBoxContainer.new()
	box.add_child(top)
	_picker = OptionButton.new()
	_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for n: String in Feel.ORDER:
		_picker.add_item(n)
	_picker.item_selected.connect(func(i: int) -> void: set_preset(Feel.ORDER[i]))
	_picker.focus_mode = Control.FOCUS_NONE
	top.add_child(_picker)
	var reset := Button.new()
	reset.text = "Reset"
	reset.tooltip_text = "Back to this preset's own values"
	reset.pressed.connect(func() -> void: set_preset(preset))
	reset.focus_mode = Control.FOCUS_NONE
	top.add_child(reset)
	var copy := Button.new()
	copy.text = "Copy"
	copy.tooltip_text = "Copy the values that differ from Baseline"
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(Feel.describe(player, preset)))
	copy.focus_mode = Control.FOCUS_NONE
	top.add_child(copy)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var group := ""
	for p: Array in Feel.PARAMS:
		if p[4] != group:
			group = p[4]
			var g := Label.new()
			g.text = group
			g.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35))
			list.add_child(g)
		list.add_child(_row(p))
	visible = false


func _row(p: Array) -> Control:
	var prop: String = p[0]
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = prop
	name_label.custom_minimum_size.x = 170
	name_label.tooltip_text = prop
	name_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(name_label)
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 56
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var control: Control
	if typeof(player.get(prop)) == TYPE_BOOL:
		var cb := CheckBox.new()
		cb.toggled.connect(func(on: bool) -> void: _changed(prop, on))
		control = cb
	else:
		var s := HSlider.new()
		s.min_value = p[1]
		s.max_value = p[2]
		s.step = p[3]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size.x = 160
		var is_int := typeof(player.get(prop)) == TYPE_INT
		s.value_changed.connect(func(v: float) -> void: _changed(prop, int(v) if is_int else v))
		control = s
	control.focus_mode = Control.FOCUS_NONE
	row.add_child(control)
	row.add_child(value_label)
	_rows[prop] = {"control": control, "label": value_label}
	return row


func toggle() -> void:
	visible = not visible
	player.ui_open = visible
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	if visible:
		refresh()


func set_preset(n: String) -> void:
	preset = n
	Feel.apply(player, n)
	Feel.save(player, n)
	refresh()
	preset_changed.emit(n)


## Moves to the next (+1) or previous (-1) preset.
func cycle(by: int) -> void:
	var i := Feel.ORDER.find(preset)
	set_preset(Feel.ORDER[wrapi(i + by, 0, Feel.ORDER.size())])


## Puts the sliders on the player's current values (without re-applying them).
func refresh() -> void:
	_picker.select(Feel.ORDER.find(preset))
	for prop: String in _rows:
		var v: Variant = player.get(prop)
		var c: Control = _rows[prop]["control"]
		if c is CheckBox:
			(c as CheckBox).set_pressed_no_signal(v)
		else:
			(c as HSlider).set_value_no_signal(float(v))
		_rows[prop]["label"].text = _fmt(v)


func _changed(prop: String, v: Variant) -> void:
	player.set(prop, v)
	_rows[prop]["label"].text = _fmt(v)
	Feel.save(player, preset)


static func _fmt(v: Variant) -> String:
	if typeof(v) == TYPE_FLOAT:
		return "%.2f" % v
	return str(v)
