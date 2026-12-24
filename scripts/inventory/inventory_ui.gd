class_name InventoryUI
extends CanvasLayer

## 风格验证版完整 HUD（与背包 / 快捷栏合并为同一层 CanvasLayer，不再叠第二套 UI）：
## - 左上：行者 Lv.1 + 实时坐标（金边双线面板、菱形徽记、衬线标题）
## - 右上：圆形小地图（地形俯视烘焙底图 + 朝向指针 + 罗盘刻度 + 青丘原 / 时间药丸条）
## - 左下：生命 / 体力 / 饥饿 / 水分四条（HudBars：圆形徽章 + 渐变条）
## - 底部居中：8 格快捷栏（物品槽，1–8 切换选中格；渐变槽底 + 选中金光 + 数字键徽章 + 数量胶囊）
## - 右下：目标文字（静态占位）
## - Tab 开关 12 格背包；交互提示与采集飘字保留
## 全部由脚本创建，系统 CJK 字体 + 程序化绘制图标，不引入额外 UI 贴图。

const SLOT_SIZE := Vector2(56.0, 56.0)
const SLOT_GAP := 6
const HOTBAR_PADDING := 8.0
const HOTBAR_HEADER_H := 28.0
const SCREEN_MARGIN := 18.0
const MINIMAP_SIZE := 168.0
const MINIMAP_HEADER_H := 26.0

const PANEL_BG := Color(0.033, 0.044, 0.039, 0.78)
const PANEL_BG_HOTBAR := Color(0.030, 0.041, 0.036, 0.80)
const PANEL_BG_BACKPACK := Color(0.027, 0.037, 0.032, 0.92)
const PANEL_BG_OBJECTIVES := Color(0.033, 0.044, 0.039, 0.72)
const PANEL_BORDER := Color(0.84, 0.72, 0.46, 0.62)
const PANEL_INNER_ACCENT := Color(0.96, 0.82, 0.48, 0.30)
const TITLE_GOLD := Color(0.97, 0.90, 0.72)
const TEXT_WARM := Color(0.95, 0.93, 0.85)
const TEXT_DIM := Color(0.82, 0.80, 0.68, 0.68)
const SLOT_BG := Color(0.030, 0.042, 0.038, 0.72)
const SLOT_BORDER := Color(0.60, 0.56, 0.43, 0.52)
const SLOT_SELECTED_BG := Color(0.150, 0.135, 0.085, 0.94)
const SLOT_SELECTED_BORDER := Color(1.0, 0.84, 0.38, 1.0)


## 面板 / 槽位外框：底层仍使用 StyleBoxFlat（负责圆角底色、金边、投影），
## 这里再叠画顶部暖色微光、内缩细金线与四角短金线，形成“羊皮纸 + 细双线”的质感。
class HudFrame:
	extends Panel

	var accent: Color = Color(0.96, 0.82, 0.48, 0.30)
	var radius: int = 8
	var top_glow: float = 1.0
	var inner_line: bool = true
	var corner_marks: bool = true
	var inset_line: float = 3.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= inset_line * 2.0 + 2.0 or h <= inset_line * 2.0 + 2.0:
			return
		if top_glow > 0.0:
			var glow_h := minf(h * 0.55, 30.0)
			var glow_alpha := 0.070 * top_glow
			var pts := PackedVector2Array([
				Vector2(2.5, 2.5), Vector2(w - 2.5, 2.5),
				Vector2(w - 2.5, glow_h), Vector2(2.5, glow_h),
			])
			draw_polygon(pts, PackedColorArray([
				Color(1.0, 0.87, 0.56, glow_alpha), Color(1.0, 0.87, 0.56, glow_alpha),
				Color(1.0, 0.87, 0.56, 0.0), Color(1.0, 0.87, 0.56, 0.0),
			]))
		if inner_line:
			var line := StyleBoxFlat.new()
			line.bg_color = Color(0.0, 0.0, 0.0, 0.0)
			line.border_color = accent
			line.set_border_width_all(1)
			line.set_corner_radius_all(maxi(radius - 2, 1))
			line.anti_aliasing = true
			draw_style_box(line, Rect2(Vector2(inset_line, inset_line), size - Vector2(inset_line * 2.0, inset_line * 2.0)))
		if corner_marks:
			var c := accent
			c.a *= 0.85
			var m := 7.0
			var span := 6.0
			draw_line(Vector2(m, m), Vector2(m + span, m), c, 1.0, true)
			draw_line(Vector2(m, m), Vector2(m, m + span), c, 1.0, true)
			draw_line(Vector2(w - m, m), Vector2(w - m - span, m), c, 1.0, true)
			draw_line(Vector2(w - m, m), Vector2(w - m, m + span), c, 1.0, true)
			draw_line(Vector2(m, h - m), Vector2(m + span, h - m), c, 1.0, true)
			draw_line(Vector2(m, h - m), Vector2(m, h - m - span), c, 1.0, true)
			draw_line(Vector2(w - m, h - m), Vector2(w - m - span, h - m), c, 1.0, true)
			draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - span), c, 1.0, true)


var _inventory: Inventory
var _font: SystemFont
var _font_bold: SystemFont
var _title_font: SystemFont
var _root: Control
var _hotbar_slots: Array[Dictionary] = []
var _backpack_slots: Array[Dictionary] = []
var _prompt_panel: Panel
var _prompt_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _prompt_text: String = ""
var _built: bool = false
var _backpack_panel: Panel

var _player: Node3D
var _coords_label: Label
var _map_header_label: Label
var _map_clock_text: String = ""
var _map_clock_accum: float = 1.0
var _minimap_mat: ShaderMaterial
var _minimap_rect: ColorRect
var _minimap_tex: Texture2D
var _bars: HudBars
var _minimap_baked: bool = false


func _ready() -> void:
	_build_ui()
	_ensure_input_actions()
	_player = get_node_or_null("../Player")
	if _inventory != null:
		_bind_signals()
		_refresh()
	_try_bake_minimap()
	_update_hud_dynamic()
	_update_map_clock(1.0)


func _process(delta: float) -> void:
	_update_hud_dynamic()
	_update_map_clock(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_backpack"):
		toggle_backpack()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _ensure_input_actions() -> void:
	if not InputMap.has_action("toggle_backpack"):
		InputMap.add_action("toggle_backpack")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_TAB
		InputMap.action_add_event("toggle_backpack", key)


func bind_inventory(inventory: Inventory) -> void:
	if _inventory != null and _built:
		if _inventory.changed.is_connected(_on_inventory_changed):
			_inventory.changed.disconnect(_on_inventory_changed)
		if _inventory.selection_changed.is_connected(_on_selection_changed):
			_inventory.selection_changed.disconnect(_on_selection_changed)
		if _inventory.inventory_full.is_connected(_on_inventory_full):
			_inventory.inventory_full.disconnect(_on_inventory_full)
	_inventory = inventory
	if _built:
		_bind_signals()
		_refresh()


## 屏幕交互提示（如「按 E 采集 桂树」）；传入空字符串隐藏。
func set_interaction_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	if _prompt_label == null:
		return
	_prompt_label.text = text
	_prompt_label.visible = text != ""
	if _prompt_panel != null:
		_prompt_panel.visible = text != ""


## 采集入包飘字，如「+桂木 ×1」；多个产出用两空格分隔。
func show_gains(yields: Array) -> void:
	var text: String = ""
	for entry in yields:
		var item_id: String = String(entry.get("id", ""))
		var amount: int = int(entry.get("amount", 0))
		if amount <= 0:
			continue
		if text != "":
			text += "  "
		text += "+%s ×%d" % [ItemDatabase.get_display_name(item_id), amount]
	if text == "":
		return
	show_toast(text, Color(1.0, 0.94, 0.68, 1.0), 1.6)


func show_toast(text: String, color: Color = Color(1.0, 1.0, 1.0, 1.0), duration: float = 1.6) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_label.visible = true
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	if _toast_label != null:
		_toast_label.visible = false


func toggle_backpack() -> void:
	if _backpack_panel == null:
		return
	_backpack_panel.visible = not _backpack_panel.visible


func is_backpack_open() -> bool:
	return _backpack_panel != null and _backpack_panel.visible


func is_minimap_baked() -> bool:
	return _minimap_baked


func _bind_signals() -> void:
	if _inventory == null:
		return
	if not _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.connect(_on_inventory_changed)
	if not _inventory.selection_changed.is_connected(_on_selection_changed):
		_inventory.selection_changed.connect(_on_selection_changed)
	if not _inventory.inventory_full.is_connected(_on_inventory_full):
		_inventory.inventory_full.connect(_on_inventory_full)


func _on_inventory_changed() -> void:
	_refresh()


func _on_selection_changed(_index: int) -> void:
	_refresh()


func _on_inventory_full() -> void:
	show_toast("背包已满", Color(1.0, 0.45, 0.40, 1.0), 1.8)


# ============================================================================
# 字体 / 面板 / 标签
# ============================================================================

func _make_font(serif: bool = false, weight: int = 400) -> SystemFont:
	var font := SystemFont.new()
	if serif:
		font.font_names = PackedStringArray([
			"Noto Serif CJK SC",
			"Source Han Serif SC",
			"Songti SC",
			"STSong",
			"SimSun",
			"serif",
		])
	else:
		font.font_names = PackedStringArray([
			"Noto Sans CJK SC",
			"Noto Sans SC",
			"Microsoft YaHei",
			"PingFang SC",
			"WenQuanYi Micro Hei",
			"sans-serif",
		])
	font.font_weight = weight
	return font


func _panel_style(bg: Color, border: Color, radius: int = 8, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0.0, 2.0)
	return style


func _tag_style(bg: Color, border: Color, radius: int, pad_x: float = 4.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = 0.0
	style.content_margin_bottom = 1.0
	return style


func _make_frame(node_name: String, bg: Color, border: Color, radius: int = 8, accent: Color = PANEL_INNER_ACCENT) -> HudFrame:
	var panel := HudFrame.new()
	panel.name = node_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.radius = radius
	panel.accent = accent
	panel.top_glow = 1.0
	panel.inner_line = true
	panel.corner_marks = true
	panel.add_theme_stylebox_override("panel", _panel_style(bg, border, radius, 1))
	return panel


func _make_label(node_name: String, text: String, font_size: int, color: Color, outline: int = 0, font: Font = null) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font if font != null else _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.60))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 1)
	if outline > 0:
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.82))
		label.add_theme_constant_override("outline_size", outline)
	return label


# ============================================================================
# UI 构建
# ============================================================================

func _build_ui() -> void:
	_font = _make_font(false, 400)
	_font_bold = _make_font(false, 700)
	_title_font = _make_font(true, 700)

	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_player_panel()
	_build_minimap()
	_build_status_panel()
	_build_hotbar()
	_build_objectives_panel()
	_build_backpack()
	_build_prompt_and_toast()
	_built = true


func _build_player_panel() -> void:
	var panel := _make_frame("PlayerPanel", PANEL_BG, PANEL_BORDER, 9, Color(0.96, 0.82, 0.48, 0.34))
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = SCREEN_MARGIN
	panel.offset_top = SCREEN_MARGIN
	panel.offset_right = SCREEN_MARGIN + 238.0
	panel.offset_bottom = SCREEN_MARGIN + 74.0
	_root.add_child(panel)

	var emblem := _make_label("Emblem", "◆", 13, Color(1.0, 0.84, 0.46), 2, _font_bold)
	emblem.position = Vector2(11.0, 8.0)
	emblem.size = Vector2(18.0, 20.0)
	panel.add_child(emblem)

	var name_label := _make_label("Name", "行者", 20, Color(0.98, 0.95, 0.86), 3, _title_font)
	name_label.position = Vector2(30.0, 6.0)
	name_label.size = Vector2(70.0, 28.0)
	panel.add_child(name_label)

	var lv_label := _make_label("Level", "Lv.1", 13, Color(1.0, 0.84, 0.46), 2, _font_bold)
	lv_label.position = Vector2(86.0, 13.0)
	lv_label.size = Vector2(80.0, 20.0)
	panel.add_child(lv_label)

	# 细装饰线：金线 + 下方暗线，形成内刻感
	var line := ColorRect.new()
	line.name = "Divider"
	line.color = Color(0.84, 0.72, 0.46, 0.30)
	line.position = Vector2(14.0, 38.0)
	line.size = Vector2(210.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)

	var line_dark := ColorRect.new()
	line_dark.name = "DividerShadow"
	line_dark.color = Color(0.0, 0.0, 0.0, 0.34)
	line_dark.position = Vector2(14.0, 39.0)
	line_dark.size = Vector2(210.0, 1.0)
	line_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line_dark)

	_coords_label = _make_label("Coords", "坐标: 100, 110", 13, Color(0.90, 0.88, 0.79), 2)
	_coords_label.position = Vector2(14.0, 43.0)
	_coords_label.size = Vector2(212.0, 20.0)
	panel.add_child(_coords_label)


func _build_minimap() -> void:
	var wrap := Control.new()
	wrap.name = "MinimapWrap"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.anchor_left = 1.0
	wrap.anchor_right = 1.0
	wrap.anchor_top = 0.0
	wrap.anchor_bottom = 0.0
	wrap.offset_left = -SCREEN_MARGIN - MINIMAP_SIZE
	wrap.offset_right = -SCREEN_MARGIN
	wrap.offset_top = SCREEN_MARGIN
	wrap.offset_bottom = SCREEN_MARGIN + MINIMAP_HEADER_H + MINIMAP_SIZE
	_root.add_child(wrap)

	# 顶部药丸条：区域名 + 时间（世界氛围时间，实时刷新）
	_map_header_label = _make_label("MapHeader", "青丘原 · 08:12", 11, Color(0.97, 0.92, 0.78, 0.97), 2, _font_bold)
	_map_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_map_header_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_map_header_label.position = Vector2.ZERO
	_map_header_label.size = Vector2(MINIMAP_SIZE, MINIMAP_HEADER_H - 4.0)
	_map_header_label.add_theme_stylebox_override("normal", _tag_style(
		Color(0.030, 0.040, 0.034, 0.82), Color(0.84, 0.72, 0.46, 0.52), 6, 8.0))
	wrap.add_child(_map_header_label)

	_minimap_rect = ColorRect.new()
	_minimap_rect.name = "Minimap"
	_minimap_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_minimap_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_mat = ShaderMaterial.new()
	_minimap_mat.shader = load("res://scripts/ui/minimap.gdshader")
	_minimap_mat.set_shader_parameter("zoom", 0.20)
	_minimap_rect.material = _minimap_mat
	wrap.add_child(_minimap_rect)
	_minimap_rect.anchor_left = 0.0
	_minimap_rect.anchor_right = 1.0
	_minimap_rect.anchor_top = 0.0
	_minimap_rect.anchor_bottom = 1.0
	_minimap_rect.offset_left = 0.0
	_minimap_rect.offset_right = 0.0
	_minimap_rect.offset_top = MINIMAP_HEADER_H
	_minimap_rect.offset_bottom = 0.0

	# 罗盘四向字母：N 用金色衬线，E/S/W 用更小的淡金。
	var n_label := _make_label("North", "N", 11, Color(1.0, 0.86, 0.52), 3, _title_font)
	n_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n_label.position = Vector2(76.0, 42.0)
	n_label.size = Vector2(16.0, 16.0)
	wrap.add_child(n_label)

	_add_cardinal(wrap, "East", "E", Vector2(136.0, 102.0))
	_add_cardinal(wrap, "South", "S", Vector2(76.0, 162.0))
	_add_cardinal(wrap, "West", "W", Vector2(16.0, 102.0))


func _add_cardinal(wrap: Control, node_name: String, text: String, pos: Vector2) -> void:
	var label := _make_label(node_name, text, 8, Color(0.93, 0.88, 0.74, 0.66), 2, _font_bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = pos
	label.size = Vector2(16.0, 16.0)
	wrap.add_child(label)


func _build_status_panel() -> void:
	var panel := _make_frame("StatusPanel", PANEL_BG, PANEL_BORDER, 9, Color(0.96, 0.82, 0.48, 0.34))
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = SCREEN_MARGIN
	panel.offset_right = SCREEN_MARGIN + 256.0
	panel.offset_top = -SCREEN_MARGIN - 136.0
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	_bars = HudBars.new()
	_bars.name = "Bars"
	_bars.position = Vector2(10.0, 8.0)
	_bars.size = Vector2(236.0, 120.0)
	panel.add_child(_bars)


func _build_hotbar() -> void:
	var panel := _make_frame("HotbarPanel", PANEL_BG_HOTBAR, Color(0.84, 0.72, 0.46, 0.60), 10, Color(0.96, 0.82, 0.48, 0.40))
	var total_width := SLOT_SIZE.x * float(Inventory.HOTBAR_SIZE) + float(SLOT_GAP) * float(Inventory.HOTBAR_SIZE - 1) + HOTBAR_PADDING * 2.0
	var total_height := HOTBAR_HEADER_H + SLOT_SIZE.y + HOTBAR_PADDING
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -total_width * 0.5
	panel.offset_right = total_width * 0.5
	panel.offset_top = -SCREEN_MARGIN - total_height
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	var title := _make_label("Title", "◆ 快捷栏", 12, TITLE_GOLD, 2, _title_font)
	title.position = Vector2(12.0, 3.0)
	title.size = Vector2(120.0, 18.0)
	title.z_index = 2
	panel.add_child(title)

	var hint := _make_label("Hint", "1–8 切换", 10, TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.position = Vector2(total_width - 12.0 - 96.0, 4.0)
	hint.size = Vector2(96.0, 16.0)
	hint.z_index = 2
	panel.add_child(hint)

	var line := ColorRect.new()
	line.name = "HeaderDivider"
	line.color = Color(0.84, 0.72, 0.46, 0.20)
	line.position = Vector2(10.0, HOTBAR_HEADER_H - 1.0)
	line.size = Vector2(total_width - 20.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.z_index = 2
	panel.add_child(line)

	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar.add_theme_constant_override("separation", SLOT_GAP)
	hotbar.position = Vector2(HOTBAR_PADDING, HOTBAR_HEADER_H)
	panel.add_child(hotbar)

	for i in Inventory.HOTBAR_SIZE:
		var slot := _create_slot("HotbarSlot%d" % (i + 1), i, true)
		hotbar.add_child(slot["panel"])
		_hotbar_slots.append(slot)


func _build_objectives_panel() -> void:
	var panel := _make_frame("ObjectivesPanel", PANEL_BG_OBJECTIVES, Color(0.84, 0.72, 0.46, 0.55), 9, Color(0.96, 0.82, 0.48, 0.28))
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -SCREEN_MARGIN - 252.0
	panel.offset_right = -SCREEN_MARGIN
	panel.offset_top = -SCREEN_MARGIN - 92.0
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	var title := _make_label("Title", "◆ 目标", 12, TITLE_GOLD, 2, _title_font)
	title.position = Vector2(14.0, 6.0)
	title.size = Vector2(160.0, 18.0)
	panel.add_child(title)

	var line := ColorRect.new()
	line.name = "Divider"
	line.color = Color(0.84, 0.72, 0.46, 0.20)
	line.position = Vector2(14.0, 25.0)
	line.size = Vector2(224.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)

	var obj1 := _make_label("Objective1", "◆ 探索 招摇林", 14, TEXT_WARM, 2)
	obj1.position = Vector2(14.0, 28.0)
	obj1.size = Vector2(224.0, 20.0)
	panel.add_child(obj1)

	var obj2 := _make_label("Objective2", "◆ 收集 桂木 ×5", 14, TEXT_WARM, 2)
	obj2.position = Vector2(14.0, 49.0)
	obj2.size = Vector2(224.0, 20.0)
	panel.add_child(obj2)

	var hint := _make_label("KeyHint", "Tab 背包 · 1–8 切换", 10, Color(0.82, 0.80, 0.68, 0.64))
	hint.position = Vector2(14.0, 70.0)
	hint.size = Vector2(224.0, 16.0)
	panel.add_child(hint)


func _build_backpack() -> void:
	_backpack_panel = _make_frame("BackpackPanel", PANEL_BG_BACKPACK, Color(0.84, 0.72, 0.46, 0.68), 10, Color(0.96, 0.82, 0.48, 0.34))
	var columns := 4
	var rows := 3
	var grid_w := SLOT_SIZE.x * float(columns) + float(SLOT_GAP) * float(columns - 1)
	var grid_h := SLOT_SIZE.y * float(rows) + float(SLOT_GAP) * float(rows - 1)
	var pad := 10.0
	var title_area := 30.0
	_backpack_panel.anchor_left = 1.0
	_backpack_panel.anchor_right = 1.0
	_backpack_panel.anchor_top = 0.5
	_backpack_panel.anchor_bottom = 0.5
	_backpack_panel.offset_left = -SCREEN_MARGIN - grid_w - pad * 2.0
	_backpack_panel.offset_right = -SCREEN_MARGIN
	_backpack_panel.offset_top = -(grid_h + title_area + pad) * 0.5
	_backpack_panel.offset_bottom = (grid_h + title_area + pad) * 0.5
	_root.add_child(_backpack_panel)
	_backpack_panel.visible = false

	var title := _make_label("Title", "◆ 背包", 15, Color(0.97, 0.93, 0.82), 2, _title_font)
	title.position = Vector2(pad, 2.0)
	title.size = Vector2(grid_w - 90.0, 22.0)
	title.z_index = 2
	_backpack_panel.add_child(title)

	var hint := _make_label("Hint", "Tab 关闭", 10, TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.position = Vector2(pad + grid_w - 90.0, 5.0)
	hint.size = Vector2(90.0, 16.0)
	hint.z_index = 2
	_backpack_panel.add_child(hint)

	var line := ColorRect.new()
	line.name = "HeaderDivider"
	line.color = Color(0.84, 0.72, 0.46, 0.20)
	line.position = Vector2(pad, title_area - 3.0)
	line.size = Vector2(grid_w, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.z_index = 2
	_backpack_panel.add_child(line)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", SLOT_GAP)
	grid.add_theme_constant_override("v_separation", SLOT_GAP)
	grid.position = Vector2(pad, title_area)
	_backpack_panel.add_child(grid)

	for i in Inventory.BACKPACK_SIZE:
		var slot := _create_slot("BackpackSlot%d" % (i + 1), Inventory.HOTBAR_SIZE + i, false)
		grid.add_child(slot["panel"])
		_backpack_slots.append(slot)


func _build_prompt_and_toast() -> void:
	var hotbar_total_h := HOTBAR_HEADER_H + SLOT_SIZE.y + HOTBAR_PADDING
	var prompt_h := 40.0
	_prompt_panel = _make_frame("PromptPanel", Color(0.030, 0.040, 0.035, 0.88), Color(0.86, 0.73, 0.45, 0.68), 10, Color(0.96, 0.82, 0.48, 0.34))
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -160.0
	_prompt_panel.offset_right = 160.0
	_prompt_panel.offset_bottom = -SCREEN_MARGIN - hotbar_total_h - 12.0
	_prompt_panel.offset_top = _prompt_panel.offset_bottom - prompt_h
	_prompt_panel.visible = false
	_root.add_child(_prompt_panel)

	_prompt_label = _make_label("Prompt", "", 18, Color(0.98, 0.96, 0.88), 3)
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.visible = false
	_prompt_panel.add_child(_prompt_label)
	_prompt_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_toast_label = _make_label("Toast", "", 20, Color(1.0, 0.94, 0.68), 4)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.anchor_top = 1.0
	_toast_label.anchor_bottom = 1.0
	_toast_label.offset_left = -360.0
	_toast_label.offset_right = 360.0
	_toast_label.offset_bottom = _prompt_panel.offset_top - 8.0
	_toast_label.offset_top = _toast_label.offset_bottom - 34.0
	_toast_label.visible = false
	_root.add_child(_toast_label)


func _create_slot(slot_name: String, index: int, is_hotbar: bool) -> Dictionary:
	var panel := HudFrame.new()
	panel.name = slot_name
	panel.custom_minimum_size = SLOT_SIZE
	panel.size = SLOT_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.radius = 6
	panel.inner_line = false
	panel.corner_marks = false
	panel.top_glow = 0.65
	panel.accent = Color(0.96, 0.82, 0.48, 0.30)
	# 硬裁剪：任何图标 / 数量胶囊 / 键位徽章都不会溢出槽位矩形，更不会盖住标题行。
	panel.clip_contents = true
	var style := _panel_style(SLOT_BG, SLOT_BORDER, 6, 1)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	style.shadow_size = 2
	style.shadow_offset = Vector2(0.0, 1.0)
	panel.add_theme_stylebox_override("panel", style)

	# 快捷栏图标更大；背包槽位底部要给名称留位置。
	var icon_size := 38.0 if is_hotbar else 34.0
	var icon := HudIcon.new()
	icon.name = "Icon"
	icon.position = Vector2((SLOT_SIZE.x - icon_size) * 0.5, 2.0 if is_hotbar else 3.0)
	icon.size = Vector2(icon_size, icon_size)
	panel.add_child(icon)

	var short_label := _make_label("ShortName", "", 10, Color(0.95, 0.93, 0.83, 0.95), 2)
	short_label.position = Vector2(0.0, 40.0)
	short_label.size = Vector2(SLOT_SIZE.x, 14.0)
	short_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	short_label.visible = false
	panel.add_child(short_label)
	# 进入场景树后主题字体的最小高度才会生效；延迟一次把标签收回设计尺寸，
	# 避免默认 16px 行高把数量胶囊 / 键位徽章撑大后被槽位裁剪。
	short_label.set_deferred("size", Vector2(SLOT_SIZE.x, 14.0))

	var count_label := _make_label("Count", "", 10, Color(1.0, 0.90, 0.58), 0, _font_bold)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var count_size := Vector2(25.0, 17.0)
	if is_hotbar:
		count_label.position = Vector2(27.0, 34.0)
	else:
		count_label.position = Vector2(31.0, 1.0)
		count_size = Vector2(23.0, 15.0)
	count_label.size = count_size
	count_label.add_theme_stylebox_override("normal", _tag_style(
		Color(0.020, 0.028, 0.022, 0.88), Color(0.76, 0.65, 0.42, 0.40), 4, 3.0))
	count_label.visible = false
	panel.add_child(count_label)
	count_label.set_deferred("size", count_size)

	if is_hotbar:
		var key_label := _make_label("Key", str(index + 1), 9, Color(0.98, 0.93, 0.80, 0.94), 0, _font_bold)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_label.position = Vector2(4.0, 2.0)
		key_label.size = Vector2(16.0, 15.0)
		key_label.add_theme_stylebox_override("normal", _tag_style(
			Color(0.020, 0.028, 0.022, 0.84), Color(0.82, 0.70, 0.44, 0.50), 3, 1.0))
		panel.add_child(key_label)
		key_label.set_deferred("size", Vector2(16.0, 15.0))

	return {
		"panel": panel,
		"style": style,
		"icon": icon,
		"short_label": short_label,
		"count_label": count_label,
		"index": index,
		"is_hotbar": is_hotbar,
	}


# ============================================================================
# 刷新与动态数据
# ============================================================================

func _refresh() -> void:
	if _inventory == null:
		return
	for slot in _hotbar_slots:
		_refresh_slot(slot)
	for slot in _backpack_slots:
		_refresh_slot(slot)


func _refresh_slot(slot: Dictionary) -> void:
	var index: int = int(slot["index"])
	var item_id: String = _inventory.get_slot_id(index)
	var count: int = _inventory.get_slot_count(index)
	var has_item := item_id != "" and count > 0
	var panel: Panel = slot["panel"]
	var style: StyleBoxFlat = slot["style"]
	var icon: HudIcon = slot["icon"]
	var short_label: Label = slot["short_label"]
	var count_label: Label = slot["count_label"]

	icon.set_item(item_id if has_item else "")
	if has_item:
		short_label.text = ItemDatabase.get_short_name(item_id) if not bool(slot["is_hotbar"]) else ""
		short_label.visible = not bool(slot["is_hotbar"])
		count_label.text = "×%d" % count
		count_label.visible = true
	else:
		short_label.text = ""
		short_label.visible = false
		count_label.text = ""
		count_label.visible = false

	var is_selected := bool(slot["is_hotbar"]) and index == _inventory.get_selected_hotbar()
	if is_selected:
		style.bg_color = SLOT_SELECTED_BG
		style.border_color = SLOT_SELECTED_BORDER
		style.set_border_width_all(2)
		style.shadow_color = Color(1.0, 0.80, 0.34, 0.34)
		style.shadow_size = 7
		style.shadow_offset = Vector2.ZERO
	else:
		style.bg_color = SLOT_BG
		style.border_color = SLOT_BORDER
		style.set_border_width_all(1)
		style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
		style.shadow_size = 2
		style.shadow_offset = Vector2(0.0, 1.0)
	panel.add_theme_stylebox_override("panel", style)


func _try_bake_minimap() -> void:
	if _minimap_baked:
		return
	var terrain := get_node_or_null("../Terrain")
	if terrain == null or terrain.get("generator") == null:
		return
	var gen: QingqiuTerrainGenerator = terrain.get("generator") as QingqiuTerrainGenerator
	if gen == null:
		return
	var tree_points: Array = []
	if terrain.has_method("get_visual_tree_points"):
		tree_points = terrain.get_visual_tree_points()
	_minimap_tex = MinimapBaker.get_map(gen, tree_points)
	if _minimap_mat != null and _minimap_tex != null:
		_minimap_mat.set_shader_parameter("map_tex", _minimap_tex)
	_minimap_baked = true


func _update_map_clock(delta: float) -> void:
	if _map_header_label == null:
		return
	_map_clock_accum += delta
	if _map_clock_accum < 0.5 and _map_clock_text != "":
		return
	_map_clock_accum = 0.0
	var t: Dictionary = Time.get_time_dict_from_system()
	var text := "青丘原 · %02d:%02d" % [int(t.get("hour", 8)), int(t.get("minute", 12))]
	if text != _map_clock_text:
		_map_clock_text = text
		_map_header_label.text = text


func _update_hud_dynamic() -> void:
	if not _built:
		return
	if _player == null:
		_player = get_node_or_null("../Player")
	_try_bake_minimap()
	var px := 0.0
	var pz := 0.0
	var yaw := 0.0
	var hp := 120.0
	var hp_max := 120.0
	if _player != null:
		var pos: Vector3 = _player.global_position
		px = pos.x
		pz = pos.z
		yaw = _player.rotation.y
		var h_val = _player.get("health")
		if h_val != null:
			hp = float(h_val)
		var h_max = _player.get("max_health")
		if h_max != null:
			hp_max = float(h_max)
	if _coords_label != null:
		var coords_text := "坐标: %d, %d" % [int(round(px)), int(round(pz))]
		if _coords_label.text != coords_text:
			_coords_label.text = coords_text
	if _minimap_mat != null:
		_minimap_mat.set_shader_parameter("player_uv", Vector2((px + 256.0) / 512.0, (pz + 256.0) / 512.0))
		_minimap_mat.set_shader_parameter("heading", yaw)
	if _bars != null:
		# 生命读取玩家当前生命；体力 / 饥饿 / 水分先静态占位
		_bars.set_values(hp, hp_max, 95.0, 100.0, 80.0, 100.0, 70.0, 100.0)
