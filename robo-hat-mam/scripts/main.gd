extends Node

const LogicEngine = preload("res://scripts/logic_engine.gd")
const SaveManager = preload("res://scripts/save_manager.gd")
const SoundManager = preload("res://scripts/sound_manager.gd")
const UIIcons = preload("res://scripts/ui_icons.gd")

const TILE_SIZE := 1.0
const ROBOT_SCENE := preload("res://scenes/Robot.tscn")
const LEVEL_COUNT := 10

const CARD_META := {
	"FORWARD": {"icon": "⬆", "name": "Đi thẳng", "short": "⬆", "tag": "DI CHUYỂN", "color": Color(0.18, 0.56, 0.96, 1), "badge": Color(0.36, 0.72, 1.0, 1)},
	"LEFT": {"icon": "↺", "name": "Rẽ trái", "short": "↺", "tag": "XOAY", "color": Color(0.16, 0.65, 0.92, 1), "badge": Color(0.38, 0.79, 0.98, 1)},
	"RIGHT": {"icon": "↻", "name": "Rẽ phải", "short": "↻", "tag": "XOAY", "color": Color(0.16, 0.65, 0.92, 1), "badge": Color(0.38, 0.79, 0.98, 1)},
	"JUMP": {"icon": "⤴", "name": "Nhảy", "short": "⤴", "tag": "VƯỢT CẢN", "color": Color(0.12, 0.42, 0.88, 1), "badge": Color(0.28, 0.6, 0.98, 1)},
	"INTERACT": {"icon": "✋", "name": "Đẩy / Bấm", "short": "✋", "tag": "TƯƠNG TÁC", "color": Color(0.96, 0.5, 0.12, 1), "badge": Color(1.0, 0.68, 0.28, 1)},
	"LOOP_2": {"icon": "🔁", "name": "Lặp x2", "short": "x2[", "tag": "CẤU TRÚC", "color": Color(0.58, 0.32, 0.9, 1), "badge": Color(0.73, 0.5, 0.98, 1)},
	"LOOP_3": {"icon": "🔁", "name": "Lặp x3", "short": "x3[", "tag": "CẤU TRÚC", "color": Color(0.58, 0.32, 0.9, 1), "badge": Color(0.73, 0.5, 0.98, 1)},
	"LOOP_4": {"icon": "🔁", "name": "Lặp x4", "short": "x4[", "tag": "CẤU TRÚC", "color": Color(0.58, 0.32, 0.9, 1), "badge": Color(0.73, 0.5, 0.98, 1)},
	"LOOP_END": {"icon": "]", "name": "Hết lặp", "short": "]", "tag": "CẤU TRÚC", "color": Color(0.44, 0.25, 0.72, 1), "badge": Color(0.6, 0.42, 0.85, 1)}
}

@onready var viewport_area: SubViewportContainer = $UI/Root/ViewportArea
@onready var camera_pivot: Node3D = $UI/Root/ViewportArea/SubViewport/World/CameraPivot
@onready var camera_3d: Camera3D = $UI/Root/ViewportArea/SubViewport/World/CameraPivot/Camera3D
@onready var board_root: Node3D = $UI/Root/ViewportArea/SubViewport/World/Board
@onready var entities_root: Node3D = $UI/Root/ViewportArea/SubViewport/World/Entities

@onready var btn_levels: Button = $UI/Root/TopBar/HBox/BtnLevels
@onready var level_title_lbl: Label = $UI/Root/TopBar/HBox/TitleBox/LevelTitle
@onready var level_goal_lbl: Label = $UI/Root/TopBar/HBox/TitleBox/LevelGoal
@onready var btn_mute: Button = $UI/Root/TopBar/HBox/BtnMute

@onready var status_toast: PanelContainer = $UI/Root/StatusToast
@onready var status_lbl: Label = $UI/Root/StatusToast/StatusLabel

@onready var lbl_count: Label = $UI/Root/BottomPanel/Margin/VBox/ProgramHeader/LblCount
@onready var program_scroll: ScrollContainer = $UI/Root/BottomPanel/Margin/VBox/ProgramPanel/ProgramScroll
@onready var program_bar: HBoxContainer = $UI/Root/BottomPanel/Margin/VBox/ProgramPanel/ProgramScroll/ProgramBar
@onready var card_palette: GridContainer = $UI/Root/BottomPanel/Margin/VBox/CardPalette

@onready var btn_play: Button = $UI/Root/BottomPanel/Margin/VBox/ControlBar/BtnPlay
@onready var btn_step: Button = $UI/Root/BottomPanel/Margin/VBox/ControlBar/BtnStep
@onready var btn_reset: Button = $UI/Root/BottomPanel/Margin/VBox/ControlBar/BtnReset
@onready var btn_clear: Button = $UI/Root/BottomPanel/Margin/VBox/ControlBar/BtnClear

@onready var level_modal: ColorRect = $UI/Root/LevelModal
@onready var btn_close_levels: Button = $UI/Root/LevelModal/Center/Panel/Margin/VBox/Header/BtnCloseLevels
@onready var level_grid: GridContainer = $UI/Root/LevelModal/Center/Panel/Margin/VBox/LevelGrid

@onready var win_modal: ColorRect = $UI/Root/WinModal
@onready var win_stars_lbl: Label = $UI/Root/WinModal/Center/Panel/Margin/VBox/WinStars
@onready var win_detail_lbl: Label = $UI/Root/WinModal/Center/Panel/Margin/VBox/WinDetail
@onready var btn_retry: Button = $UI/Root/WinModal/Center/Panel/Margin/VBox/Btns/BtnRetry
@onready var btn_next: Button = $UI/Root/WinModal/Center/Panel/Margin/VBox/Btns/BtnNext

var engine := LogicEngine.new()
var save_mgr := SaveManager.new()
var sound_mgr: SoundManager

var levels: Array[Dictionary] = []
var current_level_idx: int = 0
var program: Array[String] = []
var expanded_steps: Array = []
var step_cursor: int = 0

var is_running: bool = false
var is_stepping: bool = false
var has_failed: bool = false
var has_won: bool = false
var run_token: int = 0
var active_card_idx: int = -1
var error_card_idx: int = -1

# 3D node maps
var robot_node: Node3D
var robot_visual: Node3D
var tile_nodes: Dictionary = {} # Vector2i -> Node3D
var collectible_nodes: Dictionary = {} # int -> Node3D
var crate_nodes: Dictionary = {} # int -> Node3D
var switch_nodes: Dictionary = {} # String -> Node3D
var gate_nodes: Dictionary = {} # Vector2i -> Node3D
var goal_beacons: Array[Node3D] = []
var bob_time: float = 0.0

# Camera drag orbit
var is_dragging: bool = false
var last_drag_x: float = 0.0
var orbit_yaw: float = 0.0


func _ready() -> void:
	save_mgr.load_data()
	sound_mgr = SoundManager.new()
	add_child(sound_mgr)
	sound_mgr.set_muted(save_mgr.muted)
	_update_mute_button()

	_style_control_buttons()
	_load_all_levels()
	_connect_signals()
	get_viewport().size_changed.connect(_on_viewport_size_changed)

	if levels.size() > 0:
		load_level_by_index(0)


func _process(delta: float) -> void:
	bob_time += delta
	for id in collectible_nodes.keys():
		var node: Node3D = collectible_nodes[id]
		if is_instance_valid(node) and node.visible:
			node.position.y = 0.44 + sin(bob_time * 3.2 + float(id)) * 0.08
			node.rotation.y += delta * 1.8
	for beacon in goal_beacons:
		if is_instance_valid(beacon):
			beacon.position.y = 0.52 + sin(bob_time * 2.6) * 0.07
			beacon.rotation.y += delta * 1.4


func _style_control_buttons() -> void:
	_apply_button_color(btn_play, Color(0.16, 0.72, 0.36, 1), Color.WHITE, 14)
	_apply_button_color(btn_step, Color(0.2, 0.56, 0.92, 1), Color.WHITE, 14)
	_apply_button_color(btn_reset, Color(0.95, 0.62, 0.14, 1), Color.WHITE, 14)
	_apply_button_color(btn_clear, Color(0.86, 0.32, 0.3, 1), Color.WHITE, 14)
	_apply_button_color(btn_next, Color(0.16, 0.72, 0.36, 1), Color.WHITE, 14)
	_apply_button_color(btn_retry, Color(0.24, 0.52, 0.86, 1), Color.WHITE, 14)


func _apply_button_color(btn: Button, bg: Color, fg: Color, radius: int, lip: int = 5, border_col: Color = Color(0, 0, 0, 0)) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.corner_radius_top_left = radius
	normal.corner_radius_top_right = radius
	normal.corner_radius_bottom_right = radius
	normal.corner_radius_bottom_left = radius
	normal.border_width_top = 2
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.border_width_bottom = lip
	if border_col.a > 0.0:
		normal.border_color = border_col
	else:
		normal.border_color = bg.darkened(0.24)
	normal.shadow_color = Color(0.08, 0.14, 0.24, 0.18)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 2)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.1)
	pressed.border_width_bottom = 2
	pressed.shadow_size = 1

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = bg.lerp(Color(0.75, 0.79, 0.84, 1), 0.6)
	disabled.border_color = disabled.bg_color.darkened(0.16)
	disabled.shadow_size = 0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.96, 0.98, 0.8))


func _make_badge_style(bg: Color, radius: int, border_w: int = 0, border_col: Color = Color.WHITE) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_right = radius
	sb.corner_radius_bottom_left = radius
	if border_w > 0:
		sb.border_width_top = border_w
		sb.border_width_left = border_w
		sb.border_width_right = border_w
		sb.border_width_bottom = border_w
		sb.border_color = border_col
	return sb


func _connect_signals() -> void:
	btn_play.pressed.connect(_on_play_pressed)
	btn_step.pressed.connect(_on_step_pressed)
	btn_reset.pressed.connect(_on_reset_pressed)
	btn_clear.pressed.connect(_on_clear_pressed)
	btn_mute.pressed.connect(_on_mute_pressed)
	btn_levels.pressed.connect(_on_open_levels)
	btn_close_levels.pressed.connect(func(): level_modal.visible = false)
	btn_retry.pressed.connect(_on_retry_pressed)
	btn_next.pressed.connect(_on_next_pressed)
	viewport_area.gui_input.connect(_on_viewport_gui_input)


func _load_all_levels() -> void:
	levels.clear()
	for i in range(1, LEVEL_COUNT + 1):
		var path := "res://levels/level_%02d.json" % i
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var text := file.get_as_text()
		file.close()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			levels.append(parsed)


func load_level_by_index(idx: int) -> void:
	if idx < 0 or idx >= levels.size():
		return
	run_token += 1
	current_level_idx = idx
	is_running = false
	is_stepping = false
	has_failed = false
	has_won = false
	active_card_idx = -1
	error_card_idx = -1
	step_cursor = 0
	expanded_steps = []
	program.clear()
	win_modal.visible = false
	level_modal.visible = false
	_hide_status()

	engine.load_level(levels[idx])
	_rebuild_palette()
	_rebuild_program_bar()
	_rebuild_3d_scene()
	_fit_camera()
	_update_header()
	_update_controls_state()

	var hint := str(levels[idx].get("hint", ""))
	if hint != "":
		_show_status(hint)


func _reset_world_only(clear_error: bool = true) -> void:
	run_token += 1
	is_running = false
	is_stepping = false
	has_failed = false
	has_won = false
	active_card_idx = -1
	if clear_error:
		error_card_idx = -1
	step_cursor = 0
	expanded_steps = []
	win_modal.visible = false
	engine.reset()
	_rebuild_3d_scene()
	_rebuild_program_bar()
	_update_header()
	_update_controls_state()
	if clear_error:
		_hide_status()


func _update_header() -> void:
	var lv: Dictionary = levels[current_level_idx]
	var id := int(lv.get("id", current_level_idx + 1))
	var title := str(lv.get("title", "Màn %d" % id))
	level_title_lbl.text = "Màn %d: %s" % [id, title]
	var col := engine.get_collected_count()
	var total_col := engine.get_total_collectibles()
	var saved_stars := save_mgr.get_stars(id)
	level_goal_lbl.text = "Mầm: %d/%d  •  3 sao ≤ %d thẻ  •  %d/3 sao" % [col, total_col, engine.optimal_cards, saved_stars]
	lbl_count.text = "%d / %d thẻ" % [program.size(), engine.optimal_cards]


func _update_mute_button() -> void:
	btn_mute.text = "Tắt" if save_mgr.muted else "Loa"


func _show_status(msg: String) -> void:
	status_lbl.text = msg
	status_toast.visible = true


func _hide_status() -> void:
	status_toast.visible = false


func _on_viewport_size_changed() -> void:
	if levels.is_empty():
		return
	var allowed: Array = levels[current_level_idx].get("available_cards", ["FORWARD", "LEFT", "RIGHT"])
	_apply_responsive_layout(allowed.size())


func _apply_responsive_layout(card_count: int) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	var is_landscape := vp_size.x > vp_size.y
	var bottom_panel: Control = $UI/Root/BottomPanel
	var top_bar: Control = $UI/Root/TopBar

	if is_landscape:
		# Side-by-side: 3D on left 56%, UI panel on right 44%
		var hsplit := 0.56
		viewport_area.anchor_left = 0.0
		viewport_area.anchor_top = 0.0
		viewport_area.anchor_right = hsplit
		viewport_area.anchor_bottom = 1.0
		viewport_area.offset_left = 0.0
		viewport_area.offset_top = 0.0
		viewport_area.offset_right = 0.0
		viewport_area.offset_bottom = 0.0

		top_bar.anchor_left = 0.0
		top_bar.anchor_top = 0.0
		top_bar.anchor_right = hsplit
		top_bar.anchor_bottom = 0.0
		top_bar.offset_left = 0.0
		top_bar.offset_top = 0.0
		top_bar.offset_right = 0.0
		top_bar.offset_bottom = 66.0

		status_toast.anchor_left = 0.0
		status_toast.anchor_top = 1.0
		status_toast.anchor_right = hsplit
		status_toast.anchor_bottom = 1.0
		status_toast.offset_left = 18.0
		status_toast.offset_top = -68.0
		status_toast.offset_right = -18.0
		status_toast.offset_bottom = -16.0

		bottom_panel.anchor_left = hsplit
		bottom_panel.anchor_top = 0.0
		bottom_panel.anchor_right = 1.0
		bottom_panel.anchor_bottom = 1.0
		bottom_panel.offset_left = 0.0
		bottom_panel.offset_top = 0.0
		bottom_panel.offset_right = 0.0
		bottom_panel.offset_bottom = 0.0

		card_palette.columns = 2 if card_count <= 4 else 3
		var c_h := 112 if card_count > 4 else 128
		for child in card_palette.get_children():
			if child is Button:
				child.custom_minimum_size = Vector2(0, c_h)
	else:
		# Mobile portrait: 3D on top, UI panel on bottom
		var is_two_rows := card_count > 4
		var vsplit := 0.54 if is_two_rows else 0.635
		viewport_area.anchor_left = 0.0
		viewport_area.anchor_top = 0.0
		viewport_area.anchor_right = 1.0
		viewport_area.anchor_bottom = vsplit
		viewport_area.offset_left = 0.0
		viewport_area.offset_top = 0.0
		viewport_area.offset_right = 0.0
		viewport_area.offset_bottom = 0.0

		top_bar.anchor_left = 0.0
		top_bar.anchor_top = 0.0
		top_bar.anchor_right = 1.0
		top_bar.anchor_bottom = 0.0
		top_bar.offset_left = 0.0
		top_bar.offset_top = 0.0
		top_bar.offset_right = 0.0
		top_bar.offset_bottom = 66.0

		status_toast.anchor_left = 0.0
		status_toast.anchor_top = vsplit
		status_toast.anchor_right = 1.0
		status_toast.anchor_bottom = vsplit
		status_toast.offset_left = 20.0
		status_toast.offset_top = -62.0
		status_toast.offset_right = -20.0
		status_toast.offset_bottom = -10.0

		bottom_panel.anchor_left = 0.0
		bottom_panel.anchor_top = vsplit
		bottom_panel.anchor_right = 1.0
		bottom_panel.anchor_bottom = 1.0
		bottom_panel.offset_left = 0.0
		bottom_panel.offset_top = 0.0
		bottom_panel.offset_right = 0.0
		bottom_panel.offset_bottom = 0.0

		card_palette.columns = 4 if card_count >= 4 else maxi(3, card_count)
		var c_h := 130 if is_two_rows else 168
		for child in card_palette.get_children():
			if child is Button:
				child.custom_minimum_size = Vector2(0, c_h)


func _rebuild_palette() -> void:
	for child in card_palette.get_children():
		child.queue_free()
	var allowed: Array = levels[current_level_idx].get("available_cards", ["FORWARD", "LEFT", "RIGHT"])
	var vp_size := get_viewport().get_visible_rect().size
	var is_landscape := vp_size.x > vp_size.y
	var is_two_rows := allowed.size() > 4
	var card_height := (112 if is_two_rows else 128) if is_landscape else (130 if is_two_rows else 168)

	for raw_cmd in allowed:
		var cmd := str(raw_cmd)
		if not CARD_META.has(cmd):
			continue
		var meta: Dictionary = CARD_META[cmd]
		var col: Color = meta["color"]
		var badge_col: Color = meta["badge"]

		var btn := Button.new()
		btn.text = ""
		btn.custom_minimum_size = Vector2(0, card_height)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_apply_button_color(btn, col, Color.WHITE, 18, 6)

		# Inner decorative card layout (ignores mouse so button receives click)
		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 8)
		pad.add_theme_constant_override("margin_top", 10)
		pad.add_theme_constant_override("margin_right", 8)
		pad.add_theme_constant_override("margin_bottom", 12)
		btn.add_child(pad)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 6)
		pad.add_child(vbox)

		# Soft circular/pill icon badge
		var icon_wrap := CenterContainer.new()
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon_wrap)

		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.custom_minimum_size = Vector2(58, 58)
		badge.add_theme_stylebox_override("panel", _make_badge_style(badge_col, 29, 2, Color(1, 1, 1, 0.55)))
		icon_wrap.add_child(badge)

		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		badge.add_child(icon_center)
		icon_center.add_child(UIIcons.make_card_icon(cmd, Color.WHITE, Vector2(38, 38)))

		# Card name
		var name_lbl := Label.new()
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.text = str(meta["name"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.28))
		name_lbl.add_theme_constant_override("shadow_offset_y", 2)
		vbox.add_child(name_lbl)

		# Tiny category pill
		var tag_wrap := CenterContainer.new()
		tag_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(tag_wrap)

		var tag_bg := PanelContainer.new()
		tag_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tstyle := _make_badge_style(Color(0, 0, 0, 0.18), 8)
		tstyle.content_margin_left = 8
		tstyle.content_margin_right = 8
		tstyle.content_margin_top = 1
		tstyle.content_margin_bottom = 1
		tag_bg.add_theme_stylebox_override("panel", tstyle)
		tag_wrap.add_child(tag_bg)

		var tag_lbl := Label.new()
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.text = str(meta["tag"])
		tag_lbl.add_theme_font_size_override("font_size", 10)
		tag_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 0.88))
		tag_bg.add_child(tag_lbl)

		btn.pressed.connect(func(): _on_add_card(cmd))
		card_palette.add_child(btn)

	_apply_responsive_layout(allowed.size())


func _rebuild_program_bar() -> void:
	for child in program_bar.get_children():
		child.queue_free()
	if program.is_empty():
		var placeholder := Label.new()
		placeholder.text = "Chạm vào thẻ ở dưới để thêm lệnh..."
		placeholder.add_theme_color_override("font_color", Color(0.42, 0.5, 0.6, 1))
		placeholder.add_theme_font_size_override("font_size", 17)
		placeholder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		program_bar.add_child(placeholder)
		return

	for i in range(program.size()):
		var cmd := program[i]
		var meta: Dictionary = CARD_META.get(cmd, {"short": cmd, "color": Color.GRAY})
		var col: Color = meta["color"]
		var is_active := (i == active_card_idx)
		var is_err := (i == error_card_idx)
		var fg := Color.WHITE
		var border_col := Color(0, 0, 0, 0)
		if is_err:
			col = Color(0.92, 0.22, 0.22, 1)
			border_col = Color(1.0, 0.86, 0.86, 1)
		elif is_active:
			col = Color(1.0, 0.8, 0.14, 1)
			fg = Color(0.18, 0.14, 0.04, 1)
			border_col = Color(1.0, 0.96, 0.72, 1)

		var btn := Button.new()
		btn.text = ""
		btn.custom_minimum_size = Vector2(62, 74)
		_apply_button_color(btn, col, fg, 14, 5, border_col)

		var vbox := VBoxContainer.new()
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_theme_constant_override("separation", 2)
		btn.add_child(vbox)

		var icon_wrap_p := CenterContainer.new()
		icon_wrap_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(icon_wrap_p)
		icon_wrap_p.add_child(UIIcons.make_card_icon(cmd, fg, Vector2(28, 28)))

		var num_wrap := CenterContainer.new()
		num_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(num_wrap)

		var num_bg := PanelContainer.new()
		num_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nstyle := _make_badge_style(Color(0, 0, 0, 0.22) if not is_active else Color(0, 0, 0, 0.12), 7)
		nstyle.content_margin_left = 7
		nstyle.content_margin_right = 7
		num_bg.add_theme_stylebox_override("panel", nstyle)
		num_wrap.add_child(num_bg)

		var num_lbl := Label.new()
		num_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num_lbl.text = str(i + 1)
		num_lbl.add_theme_font_size_override("font_size", 12)
		num_lbl.add_theme_color_override("font_color", fg)
		num_bg.add_child(num_lbl)

		var idx := i
		btn.disabled = is_running
		btn.pressed.connect(func(): _on_remove_card(idx))
		program_bar.add_child(btn)

	_update_header()


func _update_controls_state() -> void:
	var can_edit := not is_running
	for child in card_palette.get_children():
		if child is Button:
			child.disabled = not can_edit
	for child in program_bar.get_children():
		if child is Button:
			child.disabled = not can_edit
	btn_play.disabled = is_running or program.is_empty()
	btn_step.disabled = is_running or program.is_empty()
	btn_clear.disabled = is_running or program.is_empty()
	btn_reset.disabled = false


func _on_add_card(cmd: String) -> void:
	if is_running:
		return
	if has_failed or is_stepping or has_won:
		_reset_world_only(true)
	if program.size() >= 24:
		_show_status("Tối đa 24 thẻ trong một chương trình nhé!")
		return
	program.append(cmd)
	sound_mgr.play("click")
	_rebuild_program_bar()
	_update_controls_state()
	call_deferred("_scroll_program_end")


func _scroll_program_end() -> void:
	program_scroll.scroll_horizontal = int(program_scroll.get_h_scroll_bar().max_value)


func _on_remove_card(idx: int) -> void:
	if is_running:
		return
	if has_failed or is_stepping or has_won:
		_reset_world_only(true)
	if idx >= 0 and idx < program.size():
		program.remove_at(idx)
		sound_mgr.play("delete")
		_rebuild_program_bar()
		_update_controls_state()


func _on_clear_pressed() -> void:
	if is_running:
		return
	program.clear()
	sound_mgr.play("delete")
	_reset_world_only(true)


func _on_reset_pressed() -> void:
	sound_mgr.play("click")
	_reset_world_only(true)


func _on_mute_pressed() -> void:
	var new_val := not save_mgr.muted
	save_mgr.set_muted(new_val)
	sound_mgr.set_muted(new_val)
	_update_mute_button()
	if not new_val:
		sound_mgr.play("click")


func _on_open_levels() -> void:
	if is_running:
		return
	for child in level_grid.get_children():
		child.queue_free()
	for i in range(levels.size()):
		var lv: Dictionary = levels[i]
		var id := int(lv.get("id", i + 1))
		var unlocked := save_mgr.is_unlocked(id)
		var st := save_mgr.get_stars(id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 78)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 17)
		if unlocked:
			btn.text = ""
			var bg := Color(0.18, 0.62, 0.42, 1) if st > 0 else Color(0.22, 0.52, 0.88, 1)
			if i == current_level_idx:
				bg = Color(0.95, 0.58, 0.14, 1)
			_apply_button_color(btn, bg, Color.WHITE, 14)

			var lv_box := VBoxContainer.new()
			lv_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			lv_box.alignment = BoxContainer.ALIGNMENT_CENTER
			lv_box.add_theme_constant_override("separation", 4)
			btn.add_child(lv_box)

			var lv_lbl := Label.new()
			lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_lbl.text = "Màn %d" % id
			lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lv_lbl.add_theme_font_size_override("font_size", 19)
			lv_lbl.add_theme_color_override("font_color", Color.WHITE)
			lv_box.add_child(lv_lbl)

			var st_wrap := CenterContainer.new()
			st_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lv_box.add_child(st_wrap)
			st_wrap.add_child(UIIcons.make_star_row(st, 3, 20.0, 5.0))

			var target_idx := i
			btn.pressed.connect(func():
				sound_mgr.play("click")
				load_level_by_index(target_idx)
			)
		else:
			btn.text = "Khóa - Màn %d" % id
			btn.disabled = true
			_apply_button_color(btn, Color(0.62, 0.67, 0.72, 1), Color.WHITE, 14)
		level_grid.add_child(btn)
	level_modal.visible = true


func _on_retry_pressed() -> void:
	sound_mgr.play("click")
	_reset_world_only(true)


func _on_next_pressed() -> void:
	sound_mgr.play("click")
	if current_level_idx + 1 < levels.size():
		load_level_by_index(current_level_idx + 1)
	else:
		win_modal.visible = false
		_on_open_levels()


func _on_play_pressed() -> void:
	if is_running or program.is_empty():
		return
	_reset_world_only(true)
	expanded_steps = LogicEngine.expand_program(program)
	if expanded_steps.is_empty():
		_show_status("Khối lặp chưa có lệnh bên trong!")
		return
	is_running = true
	step_cursor = 0
	var my_token := run_token
	_update_controls_state()

	while step_cursor < expanded_steps.size():
		if my_token != run_token:
			return
		var item: Dictionary = expanded_steps[step_cursor]
		var cmd := str(item["cmd"])
		var card_idx := int(item["card_index"])
		active_card_idx = card_idx
		_rebuild_program_bar()
		var ev := engine.execute_step(cmd, card_idx, program.size())
		await _animate_event(ev, my_token)
		if my_token != run_token:
			return
		_update_header()
		step_cursor += 1
		if not bool(ev["ok"]):
			_handle_failure(str(ev["error"]), card_idx)
			return
		if bool(ev["win"]):
			await _handle_win(int(ev["stars"]), my_token)
			return

	is_running = false
	active_card_idx = -1
	_rebuild_program_bar()
	if not has_won:
		_handle_failure("Hết lệnh rồi mà chưa tới ô đích! Thử thêm thẻ nhé.", program.size() - 1)


func _on_step_pressed() -> void:
	if is_running or program.is_empty():
		return
	if has_failed or has_won:
		_reset_world_only(true)
	if not is_stepping:
		expanded_steps = LogicEngine.expand_program(program)
		if expanded_steps.is_empty():
			_show_status("Khối lặp chưa có lệnh bên trong!")
			return
		step_cursor = 0
		is_stepping = true

	if step_cursor >= expanded_steps.size():
		_handle_failure("Hết lệnh rồi mà chưa tới ô đích! Bấm Đặt lại hoặc thêm thẻ.", program.size() - 1)
		return

	is_running = true
	var my_token := run_token
	_update_controls_state()
	var item: Dictionary = expanded_steps[step_cursor]
	var cmd := str(item["cmd"])
	var card_idx := int(item["card_index"])
	active_card_idx = card_idx
	_rebuild_program_bar()
	var ev := engine.execute_step(cmd, card_idx, program.size())
	await _animate_event(ev, my_token)
	if my_token != run_token:
		return
	_update_header()
	step_cursor += 1
	is_running = false
	if not bool(ev["ok"]):
		_handle_failure(str(ev["error"]), card_idx)
		return
	if bool(ev["win"]):
		await _handle_win(int(ev["stars"]), my_token)
		return
	_update_controls_state()
	if step_cursor >= expanded_steps.size():
		_show_status("Đã chạy hết lệnh. Chưa tới đích — bấm Đặt lại hoặc thêm thẻ!")


func _handle_failure(msg: String, card_idx: int) -> void:
	is_running = false
	is_stepping = false
	has_failed = true
	active_card_idx = -1
	error_card_idx = card_idx
	_rebuild_program_bar()
	_update_controls_state()
	_show_status(msg)


func _handle_win(earned_stars: int, my_token: int) -> void:
	is_running = false
	is_stepping = false
	has_won = true
	active_card_idx = -1
	sound_mgr.play("win")
	var lv_id := int(levels[current_level_idx].get("id", current_level_idx + 1))
	save_mgr.record_win(lv_id, earned_stars, levels.size())
	_rebuild_program_bar()
	_update_header()
	_update_controls_state()

	# Happy celebration jump
	if is_instance_valid(robot_visual):
		var tw := create_tween()
		tw.tween_property(robot_visual, "position:y", 0.75, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(robot_visual, "position:y", 0.0, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(robot_visual, "position:y", 0.5, 0.15).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(robot_visual, "position:y", 0.0, 0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		if my_token != run_token:
			return

	win_stars_lbl.text = ""
	for child in win_stars_lbl.get_children():
		child.queue_free()
	var win_star_center := CenterContainer.new()
	win_star_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win_star_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	win_stars_lbl.add_child(win_star_center)
	win_star_center.add_child(UIIcons.make_star_row(earned_stars, 3, 52.0, 12.0))
	win_detail_lbl.text = "Dùng %d/%d thẻ  •  Hạt mầm %d/%d" % [
		program.size(), engine.optimal_cards,
		engine.get_collected_count(), engine.get_total_collectibles()
	]
	btn_next.text = "Màn tiếp >" if current_level_idx + 1 < levels.size() else "Danh sách màn"
	win_modal.visible = true


# ---------- 3D BUILDING ----------

func _grid_to_world(pos: Vector2i) -> Vector3:
	var wx := (float(pos.x) - float(engine.width - 1) * 0.5) * TILE_SIZE
	var wz := (float(pos.y) - float(engine.height - 1) * 0.5) * TILE_SIZE
	return Vector3(wx, 0.0, wz)


func _make_mat(color: Color, roughness: float = 0.85, emit: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emit
	return m


func _fit_camera() -> void:
	var max_dim := maxf(float(engine.width), float(engine.height))
	var dist := 2.6 + max_dim * 1.48
	camera_3d.position = Vector3(0.0, dist * 0.82, dist * 0.68)
	camera_3d.look_at(Vector3(0.0, 0.0, 0.1), Vector3.UP)
	orbit_yaw = 0.0
	camera_pivot.rotation.y = 0.0


func _on_viewport_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			is_dragging = mb.pressed
			last_drag_x = mb.position.x
	elif event is InputEventMouseMotion and is_dragging:
		var mm := event as InputEventMouseMotion
		var dx := mm.position.x - last_drag_x
		last_drag_x = mm.position.x
		orbit_yaw = clampf(orbit_yaw - dx * 0.008, -0.55, 0.55)
		camera_pivot.rotation.y = orbit_yaw


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _rebuild_3d_scene() -> void:
	_clear_children(board_root)
	_clear_children(entities_root)
	tile_nodes.clear()
	collectible_nodes.clear()
	crate_nodes.clear()
	switch_nodes.clear()
	gate_nodes.clear()
	goal_beacons.clear()

	# Diorama base platform under board (layered wood + stone rim)
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(engine.width * TILE_SIZE + 0.36, 0.28, engine.height * TILE_SIZE + 0.36)
	base.mesh = base_mesh
	base.material_override = _make_mat(Color(0.62, 0.45, 0.3, 1), 0.32)
	base.position = Vector3(0, -0.28, 0)
	board_root.add_child(base)

	var sub_base := MeshInstance3D.new()
	var sub_mesh := BoxMesh.new()
	sub_mesh.size = Vector3(engine.width * TILE_SIZE + 0.5, 0.22, engine.height * TILE_SIZE + 0.5)
	sub_base.mesh = sub_mesh
	sub_base.material_override = _make_mat(Color(0.42, 0.33, 0.25, 1), 0.36)
	sub_base.position = Vector3(0, -0.5, 0)
	board_root.add_child(sub_base)

	for y in range(engine.height):
		for x in range(engine.width):
			var pos := Vector2i(x, y)
			var t := engine.get_tile(pos)
			var wpos := _grid_to_world(pos)
			_spawn_tile(pos, t, wpos)

	# Collectibles (energy seeds)
	for c in engine.collectibles:
		var id := int(c["id"])
		var pos: Vector2i = c["pos"]
		var node := _create_collectible_node()
		node.position = _grid_to_world(pos) + Vector3(0, 0.42, 0)
		node.visible = not bool(c["collected"])
		entities_root.add_child(node)
		collectible_nodes[id] = node

	# Crates
	for cr in engine.crates:
		if bool(cr["filled_pit"]):
			continue
		var id := int(cr["id"])
		var pos: Vector2i = cr["pos"]
		var node := _create_crate_node()
		node.position = _grid_to_world(pos)
		entities_root.add_child(node)
		crate_nodes[id] = node

	# Switches
	for sw in engine.switches:
		var sw_id := str(sw["id"])
		var pos: Vector2i = sw["pos"]
		var node := _create_switch_node(bool(sw["active"]))
		node.position = _grid_to_world(pos)
		entities_root.add_child(node)
		switch_nodes[sw_id] = node

	# Gates
	for g in engine.gates:
		var pos: Vector2i = g["pos"]
		var node := _create_gate_node(bool(g["open"]))
		node.position = _grid_to_world(pos)
		entities_root.add_child(node)
		gate_nodes[pos] = node

	# Robot
	robot_node = ROBOT_SCENE.instantiate() as Node3D
	robot_visual = robot_node.get_node("Visual") as Node3D
	robot_node.position = _grid_to_world(engine.robot_pos)
	robot_node.rotation.y = -float(engine.robot_dir) * PI * 0.5
	entities_root.add_child(robot_node)


func _spawn_tile(pos: Vector2i, t: String, wpos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = wpos
	board_root.add_child(holder)

	var checker := (pos.x + pos.y) % 2 == 0
	var tile := MeshInstance3D.new()
	var box := BoxMesh.new()
	if t == LogicEngine.TILE_PIT:
		# Sunken glossy water surface
		box.size = Vector3(0.94, 0.12, 0.94)
		tile.material_override = _make_mat(Color(0.12, 0.62, 0.96, 1), 0.08, 0.08, 0.2)
		tile.position = Vector3(0, -0.17, 0)
		# Dark stone pond rim edges
		var rim_mat := _make_mat(Color(0.32, 0.48, 0.42, 1), 0.32)
		for rx in [[-0.45, 0.0, 0.08, 0.96], [0.45, 0.0, 0.08, 0.96], [0.0, -0.45, 0.96, 0.08], [0.0, 0.45, 0.96, 0.08]]:
			var rim := MeshInstance3D.new()
			var rmesh := BoxMesh.new()
			rmesh.size = Vector3(rx[2], 0.16, rx[3])
			rim.mesh = rmesh
			rim.material_override = rim_mat
			rim.position = Vector3(rx[0], -0.09, rx[1])
			holder.add_child(rim)
	elif t == LogicEngine.TILE_GOAL:
		# Golden shrine pedestal base
		box.size = Vector3(0.96, 0.24, 0.96)
		tile.material_override = _make_mat(Color(0.98, 0.8, 0.24, 1), 0.24, 0.12, 0.6)
		tile.position = Vector3(0, -0.08, 0)

		# Inner glowing emerald pad
		var pad := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.36
		cyl.bottom_radius = 0.4
		cyl.height = 0.07
		cyl.radial_segments = 8
		pad.mesh = cyl
		pad.material_override = _make_mat(Color(0.14, 0.88, 0.48, 1), 0.35, 0.55)
		pad.position = Vector3(0, 0.06, 0)
		holder.add_child(pad)

		# 4 corner shrine bollards
		var post_mat := _make_mat(Color(0.95, 0.72, 0.16, 1), 0.2, 0.0, 0.55)
		var gem_mat := _make_mat(Color(0.45, 1.0, 0.65, 1), 0.12, 0.9, 0.25)
		for cx in [-0.36, 0.36]:
			for cz in [-0.36, 0.36]:
				var post := MeshInstance3D.new()
				var pmesh := CylinderMesh.new()
				pmesh.top_radius = 0.06
				pmesh.bottom_radius = 0.08
				pmesh.height = 0.28
				pmesh.radial_segments = 6
				post.mesh = pmesh
				post.material_override = post_mat
				post.position = Vector3(cx, 0.16, cz)
				holder.add_child(post)

				var tip := MeshInstance3D.new()
				var tmesh := SphereMesh.new()
				tmesh.radius = 0.06
				tmesh.height = 0.12
				tmesh.radial_segments = 6
				tmesh.rings = 3
				tip.mesh = tmesh
				tip.material_override = gem_mat
				tip.position = Vector3(cx, 0.33, cz)
				holder.add_child(tip)

		# Soft vertical translucent light beam
		var beam := MeshInstance3D.new()
		var bmesh := CylinderMesh.new()
		bmesh.top_radius = 0.26
		bmesh.bottom_radius = 0.34
		bmesh.height = 1.15
		bmesh.radial_segments = 8
		beam.mesh = bmesh
		var beam_mat := StandardMaterial3D.new()
		beam_mat.albedo_color = Color(0.5, 1.0, 0.65, 0.18)
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = beam_mat
		beam.position = Vector3(0, 0.62, 0)
		holder.add_child(beam)

		# Floating rotating golden sprout-crystal beacon
		var beacon := Node3D.new()
		beacon.position = Vector3(0, 0.52, 0)
		var star := MeshInstance3D.new()
		var smesh := BoxMesh.new()
		smesh.size = Vector3(0.24, 0.24, 0.24)
		star.mesh = smesh
		star.rotation_degrees = Vector3(35, 45, 0)
		star.material_override = _make_mat(Color(1.0, 0.9, 0.25, 1), 0.2, 0.95)
		beacon.add_child(star)
		var ring_outer := MeshInstance3D.new()
		var rmesh := TorusMesh.new()
		rmesh.inner_radius = 0.19
		rmesh.outer_radius = 0.24
		rmesh.rings = 8
		rmesh.ring_segments = 6
		ring_outer.mesh = rmesh
		ring_outer.rotation_degrees = Vector3(90, 0, 0)
		ring_outer.material_override = _make_mat(Color(0.25, 0.98, 0.55, 1), 0.25, 0.85)
		beacon.add_child(ring_outer)
		holder.add_child(beacon)
		goal_beacons.append(beacon)
	elif t == LogicEngine.TILE_BRIDGE:
		box.size = Vector3(0.94, 0.2, 0.94)
		tile.material_override = _make_mat(Color(0.68, 0.46, 0.24, 1), 0.3)
		tile.position = Vector3(0, -0.1, 0)
		# Cute wooden plank stripes
		var plank_mat := _make_mat(Color(0.5, 0.31, 0.15, 1), 0.34)
		for pz in [-0.26, 0.0, 0.26]:
			var plank := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.9, 0.04, 0.05)
			plank.mesh = pm
			plank.material_override = plank_mat
			plank.position = Vector3(0, 0.02, pz)
			holder.add_child(plank)
	else:
		var floor_col := Color(0.56, 0.86, 0.42, 1) if checker else Color(0.49, 0.8, 0.36, 1)
		box.size = Vector3(0.96, 0.2, 0.96)
		tile.material_override = _make_mat(floor_col, 0.32)
		tile.position = Vector3(0, -0.1, 0)
	tile.mesh = box
	holder.add_child(tile)

	if t == LogicEngine.TILE_WALL:
		var variant := (pos.x * 7 + pos.y * 13) % 2
		if variant == 0:
			# Stylized low-poly pine tree
			var mound := MeshInstance3D.new()
			var mm := CylinderMesh.new()
			mm.top_radius = 0.34
			mm.bottom_radius = 0.42
			mm.height = 0.1
			mm.radial_segments = 6
			mound.mesh = mm
			mound.material_override = _make_mat(Color(0.42, 0.32, 0.2, 1), 0.36)
			mound.position = Vector3(0, 0.05, 0)
			holder.add_child(mound)

			var trunk := MeshInstance3D.new()
			var trm := CylinderMesh.new()
			trm.top_radius = 0.08
			trm.bottom_radius = 0.12
			trm.height = 0.34
			trm.radial_segments = 6
			trunk.mesh = trm
			trunk.material_override = _make_mat(Color(0.48, 0.3, 0.16, 1), 0.34)
			trunk.position = Vector3(0, 0.22, 0)
			holder.add_child(trunk)

			var cone_specs := [
				{"r": 0.44, "h": 0.38, "y": 0.48, "rot": 0.0, "col": Color(0.14, 0.56, 0.28, 1)},
				{"r": 0.34, "h": 0.34, "y": 0.72, "rot": 30.0, "col": Color(0.19, 0.68, 0.33, 1)},
				{"r": 0.22, "h": 0.30, "y": 0.94, "rot": 15.0, "col": Color(0.28, 0.78, 0.38, 1)}
			]
			for cs in cone_specs:
				var cone := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.0
				cm.bottom_radius = float(cs["r"])
				cm.height = float(cs["h"])
				cm.radial_segments = 6
				cone.mesh = cm
				cone.material_override = _make_mat(cs["col"], 0.26)
				cone.position = Vector3(0, float(cs["y"]), 0)
				cone.rotation_degrees = Vector3(0, float(cs["rot"]), 0)
				holder.add_child(cone)
		else:
			# Layered low-poly mossy boulder cluster
			var main_rock := MeshInstance3D.new()
			var mr := CylinderMesh.new()
			mr.top_radius = 0.26
			mr.bottom_radius = 0.4
			mr.height = 0.62
			mr.radial_segments = 6
			main_rock.mesh = mr
			main_rock.material_override = _make_mat(Color(0.5, 0.55, 0.62, 1), 0.3, 0.0, 0.12)
			main_rock.position = Vector3(-0.04, 0.31, 0.02)
			main_rock.rotation_degrees = Vector3(0, 22, 0)
			holder.add_child(main_rock)

			var moss := MeshInstance3D.new()
			var ms := CylinderMesh.new()
			ms.top_radius = 0.22
			ms.bottom_radius = 0.29
			ms.height = 0.12
			ms.radial_segments = 6
			moss.mesh = ms
			moss.material_override = _make_mat(Color(0.26, 0.7, 0.34, 1), 0.26)
			moss.position = Vector3(-0.04, 0.64, 0.02)
			moss.rotation_degrees = Vector3(0, 22, 0)
			holder.add_child(moss)

			var pebble := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.11
			pm.bottom_radius = 0.2
			pm.height = 0.32
			pm.radial_segments = 5
			pebble.mesh = pm
			pebble.material_override = _make_mat(Color(0.44, 0.48, 0.55, 1), 0.32, 0.0, 0.1)
			pebble.position = Vector3(0.26, 0.16, 0.18)
			pebble.rotation_degrees = Vector3(0, -35, 8)
			holder.add_child(pebble)

			var pebble2 := MeshInstance3D.new()
			var pm2 := CylinderMesh.new()
			pm2.top_radius = 0.08
			pm2.bottom_radius = 0.15
			pm2.height = 0.22
			pm2.radial_segments = 5
			pebble2.mesh = pm2
			pebble2.material_override = _make_mat(Color(0.58, 0.62, 0.68, 1), 0.28, 0.0, 0.12)
			pebble2.position = Vector3(-0.24, 0.11, -0.24)
			pebble2.rotation_degrees = Vector3(5, 18, -6)
			holder.add_child(pebble2)

	tile_nodes[pos] = holder


func _create_collectible_node() -> Node3D:
	var n := Node3D.new()
	var gem := MeshInstance3D.new()
	var oct := SphereMesh.new()
	oct.radius = 0.22
	oct.height = 0.44
	oct.radial_segments = 6
	oct.rings = 3
	gem.mesh = oct
	gem.material_override = _make_mat(Color(1.0, 0.84, 0.14, 1), 0.14, 0.55, 0.45)
	n.add_child(gem)

	var leaf := MeshInstance3D.new()
	var lbox := BoxMesh.new()
	lbox.size = Vector3(0.16, 0.05, 0.1)
	leaf.mesh = lbox
	leaf.material_override = _make_mat(Color(0.22, 0.9, 0.4, 1), 0.22, 0.2)
	leaf.position = Vector3(0.08, 0.25, 0)
	leaf.rotation_degrees = Vector3(0, 0, 28)
	n.add_child(leaf)
	return n


func _create_crate_node() -> Node3D:
	var n := Node3D.new()
	var box := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.72, 0.6, 0.72)
	box.mesh = bmesh
	box.material_override = _make_mat(Color(0.82, 0.54, 0.24, 1), 0.26)
	box.position = Vector3(0, 0.3, 0)
	n.add_child(box)

	var frame_mat := _make_mat(Color(0.52, 0.31, 0.12, 1), 0.32)
	for py in [0.06, 0.54]:
		var rim := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.78, 0.1, 0.78)
		rim.mesh = rm
		rim.material_override = frame_mat
		rim.position = Vector3(0, py, 0)
		n.add_child(rim)

	var brace := MeshInstance3D.new()
	var brm := BoxMesh.new()
	brm.size = Vector3(0.84, 0.08, 0.76)
	brace.mesh = brm
	brace.material_override = frame_mat
	brace.position = Vector3(0, 0.3, 0)
	brace.rotation_degrees = Vector3(0, 0, 38)
	n.add_child(brace)
	return n


func _create_switch_node(active: bool) -> Node3D:
	var n := Node3D.new()
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.34
	cyl.height = 0.12
	cyl.radial_segments = 8
	pad.mesh = cyl
	pad.material_override = _make_mat(Color(0.3, 0.35, 0.42, 1))
	pad.position = Vector3(0, 0.06, 0)
	n.add_child(pad)

	var btn := MeshInstance3D.new()
	btn.name = "ButtonTop"
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.2
	bcyl.bottom_radius = 0.22
	bcyl.height = 0.1
	bcyl.radial_segments = 8
	btn.mesh = bcyl
	btn.material_override = _make_mat(Color(0.2, 0.88, 0.42, 1) if active else Color(0.95, 0.36, 0.2, 1), 0.4, 0.45)
	btn.position = Vector3(0, 0.14 if not active else 0.08, 0)
	n.add_child(btn)
	return n


func _create_gate_node(is_open: bool) -> Node3D:
	var n := Node3D.new()
	for side in [-0.36, 0.36]:
		var pillar := MeshInstance3D.new()
		var pmesh := BoxMesh.new()
		pmesh.size = Vector3(0.16, 0.85, 0.16)
		pillar.mesh = pmesh
		pillar.material_override = _make_mat(Color(0.28, 0.32, 0.4, 1))
		pillar.position = Vector3(side, 0.425, 0)
		n.add_child(pillar)

	var barrier := MeshInstance3D.new()
	barrier.name = "Barrier"
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.62, 0.55, 0.1)
	barrier.mesh = bmesh
	barrier.material_override = _make_mat(Color(1.0, 0.24, 0.28, 0.9), 0.25, 0.9)
	barrier.position = Vector3(0, 0.4, 0)
	barrier.visible = not is_open
	n.add_child(barrier)
	return n


# ---------- ANIMATIONS ----------

func _animate_event(ev: Dictionary, my_token: int) -> void:
	var action := str(ev["action"])
	match action:
		"turn":
			sound_mgr.play("turn")
			var target_yaw := -float(ev["to_dir"]) * PI * 0.5
			var current_yaw := robot_node.rotation.y
			var diff := wrapf(target_yaw - current_yaw, -PI, PI)
			var tw := create_tween()
			tw.tween_property(robot_node, "rotation:y", current_yaw + diff, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			await tw.finished

		"move":
			sound_mgr.play("step")
			var target_pos := _grid_to_world(ev["to_pos"])
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(robot_node, "position", target_pos, 0.26).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
			var bob := create_tween()
			bob.tween_property(robot_visual, "position:y", 0.1, 0.13)
			bob.tween_property(robot_visual, "position:y", 0.0, 0.13)
			await tw.finished
			if my_token != run_token:
				return
			_animate_collect(int(ev["collected_id"]))

		"jump":
			sound_mgr.play("jump")
			var target_pos := _grid_to_world(ev["to_pos"])
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(robot_node, "position", target_pos, 0.42).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
			var arc := create_tween()
			arc.tween_property(robot_visual, "position:y", 0.92, 0.21).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			arc.tween_property(robot_visual, "position:y", 0.0, 0.21).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			await tw.finished
			if my_token != run_token:
				return
			_animate_collect(int(ev["collected_id"]))

		"push_crate":
			sound_mgr.play("push")
			var crate_id := int(ev["crate_id"])
			if crate_nodes.has(crate_id):
				var cnode: Node3D = crate_nodes[crate_id]
				var dest := _grid_to_world(ev["crate_to"])
				var tw := create_tween()
				tw.tween_property(cnode, "position", dest, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
				var nudge := create_tween()
				var fwd := (_grid_to_world(ev["crate_from"]) - robot_node.position) * 0.22
				var orig := robot_node.position
				nudge.tween_property(robot_node, "position", orig + fwd, 0.12)
				nudge.tween_property(robot_node, "position", orig, 0.14)
				await tw.finished
				if my_token != run_token:
					return
			_apply_switch_and_gates(ev)

		"fill_pit":
			sound_mgr.play("fill_pit")
			var crate_id := int(ev["crate_id"])
			var pit_pos: Vector2i = ev["crate_to"]
			if crate_nodes.has(crate_id):
				var cnode: Node3D = crate_nodes[crate_id]
				var dest := _grid_to_world(pit_pos) + Vector3(0, -0.4, 0)
				var tw := create_tween()
				tw.tween_property(cnode, "position", dest, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				await tw.finished
				if my_token != run_token:
					return
				cnode.queue_free()
				crate_nodes.erase(crate_id)
			# Replace pit tile with bridge tile visually
			if tile_nodes.has(pit_pos):
				tile_nodes[pit_pos].queue_free()
				tile_nodes.erase(pit_pos)
			_spawn_tile(pit_pos, LogicEngine.TILE_BRIDGE, _grid_to_world(pit_pos))

		"toggle_switch":
			_apply_switch_and_gates(ev)
			var tw := create_tween()
			tw.tween_property(robot_visual, "position:y", 0.18, 0.1)
			tw.tween_property(robot_visual, "position:y", 0.0, 0.12)
			await tw.finished

		"bump":
			sound_mgr.play("bump")
			var dir_vec := (_grid_to_world(ev["to_pos"]) - robot_node.position).normalized()
			var orig := robot_node.position
			var tw := create_tween()
			tw.tween_property(robot_node, "position", orig + dir_vec * 0.24, 0.1)
			tw.tween_property(robot_node, "position", orig, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
			await tw.finished
			if my_token != run_token:
				return
			# Dizzy head-shake
			var sh := create_tween()
			sh.tween_property(robot_visual, "rotation:z", 0.22, 0.07)
			sh.tween_property(robot_visual, "rotation:z", -0.22, 0.09)
			sh.tween_property(robot_visual, "rotation:z", 0.14, 0.07)
			sh.tween_property(robot_visual, "rotation:z", 0.0, 0.08)
			await sh.finished

		"fall_pit":
			sound_mgr.play("splash")
			var target_pos := _grid_to_world(ev["to_pos"])
			var tw := create_tween()
			tw.tween_property(robot_node, "position", target_pos, 0.2)
			tw.tween_property(robot_visual, "position:y", -0.65, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			await tw.finished


func _animate_collect(col_id: int) -> void:
	if col_id < 0 or not collectible_nodes.has(col_id):
		return
	var node: Node3D = collectible_nodes[col_id]
	sound_mgr.play("collect")
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(1.5, 1.5, 1.5), 0.12)
	tw.tween_property(node, "scale", Vector3.ZERO, 0.14)
	tw.tween_callback(func():
		if is_instance_valid(node):
			node.visible = false
	)


func _apply_switch_and_gates(ev: Dictionary) -> void:
	var sw_id := str(ev.get("switch_id", ""))
	if sw_id != "" and switch_nodes.has(sw_id):
		sound_mgr.play("switch")
		var active := bool(ev.get("switch_active", false))
		var snode: Node3D = switch_nodes[sw_id]
		var top: MeshInstance3D = snode.get_node_or_null("ButtonTop")
		if top != null:
			top.position.y = 0.08 if active else 0.14
			top.material_override = _make_mat(Color(0.2, 0.88, 0.42, 1) if active else Color(0.95, 0.36, 0.2, 1), 0.4, 0.45)

	var changed: Array = ev.get("changed_gates", [])
	for g in changed:
		var gpos: Vector2i = g["pos"]
		var is_open := bool(g["open"])
		if gate_nodes.has(gpos):
			var barrier: MeshInstance3D = gate_nodes[gpos].get_node_or_null("Barrier")
			if barrier != null:
				barrier.visible = not is_open
