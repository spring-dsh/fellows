class_name InventoryUI
extends CanvasLayer

## 风格验证版完整 HUD（与背包 / 快捷栏合并为同一层 CanvasLayer，不再叠第二套 UI）：
## - 左上：行者 Lv.1 + 实时坐标
## - 右上：圆形小地图（地形俯视烘焙底图 + 朝向指针 + N）
## - 左下：生命 / 体力 / 饥饿 / 水分四条（生命读取 Player.health，其余静态占位）
## - 底部居中：8 格快捷栏（程序化图标 + 数量 + 数字键，1–8 切换选中格）
## - 右下：目标文字（静态占位）
## - Tab 开关 12 格背包；交互提示与采集飘字保留
## 全部由脚本创建，系统 CJK 字体 + 程序化绘制图标，不引入额外 UI 贴图。

const SLOT_SIZE := Vector2(52.0, 52.0)
const SLOT_GAP := 6
const HOTBAR_PADDING := 8.0
const SCREEN_MARGIN := 18.0
const MINIMAP_SIZE := 168.0

var _inventory: Inventory
var _font: SystemFont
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


func _process(_delta: float) -> void:
	_update_hud_dynamic()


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
# UI 构建
# ============================================================================

func _make_font() -> SystemFont:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Noto Sans CJK SC",
		"Noto Sans SC",
		"Microsoft YaHei",
		"PingFang SC",
		"WenQuanYi Micro Hei",
		"sans-serif",
	])
	return font


func _panel_style(bg: Color, border: Color, radius: int = 6, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _make_label(node_name: String, text: String, font_size: int, color: Color, outline: int = 0) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		label.add_theme_constant_override("outline_size", outline)
	return label


func _build_ui() -> void:
	_font = _make_font()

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
	var panel := Panel.new()
	panel.name = "PlayerPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.62), Color(0.72, 0.66, 0.48, 0.55), 7, 1))
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = SCREEN_MARGIN
	panel.offset_top = SCREEN_MARGIN
	panel.offset_right = SCREEN_MARGIN + 238.0
	panel.offset_bottom = SCREEN_MARGIN + 68.0
	_root.add_child(panel)

	var name_label := _make_label("Name", "行者", 20, Color(0.97, 0.96, 0.90), 3)
	name_label.position = Vector2(14.0, 7.0)
	name_label.size = Vector2(80.0, 28.0)
	panel.add_child(name_label)

	var lv_label := _make_label("Level", "Lv.1", 15, Color(1.0, 0.84, 0.46), 3)
	lv_label.position = Vector2(78.0, 11.0)
	lv_label.size = Vector2(80.0, 22.0)
	panel.add_child(lv_label)

	# 细装饰线
	var line := ColorRect.new()
	line.name = "Divider"
	line.color = Color(0.72, 0.66, 0.48, 0.35)
	line.position = Vector2(14.0, 36.0)
	line.size = Vector2(210.0, 1.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(line)

	_coords_label = _make_label("Coords", "坐标: 100, 110", 13, Color(0.86, 0.90, 0.84, 0.95), 2)
	_coords_label.position = Vector2(14.0, 41.0)
	_coords_label.size = Vector2(210.0, 20.0)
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
	wrap.offset_bottom = SCREEN_MARGIN + MINIMAP_SIZE
	_root.add_child(wrap)

	_minimap_rect = ColorRect.new()
	_minimap_rect.name = "Minimap"
	_minimap_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_minimap_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_mat = ShaderMaterial.new()
	_minimap_mat.shader = load("res://scripts/ui/minimap.gdshader")
	_minimap_mat.set_shader_parameter("zoom", 0.20)
	_minimap_rect.material = _minimap_mat
	wrap.add_child(_minimap_rect)
	_minimap_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var north := _make_label("North", "N", 12, Color(1.0, 0.86, 0.52), 3)
	north.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	north.anchor_left = 0.5
	north.anchor_right = 0.5
	north.anchor_top = 0.0
	north.anchor_bottom = 0.0
	north.offset_left = -12.0
	north.offset_right = 12.0
	north.offset_top = -2.0
	north.offset_bottom = 16.0
	wrap.add_child(north)


func _build_status_panel() -> void:
	var panel := Panel.new()
	panel.name = "StatusPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.62), Color(0.72, 0.66, 0.48, 0.55), 7, 1))
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = SCREEN_MARGIN
	panel.offset_right = SCREEN_MARGIN + 256.0
	panel.offset_top = -SCREEN_MARGIN - 128.0
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	_bars = HudBars.new()
	_bars.name = "Bars"
	_bars.position = Vector2(10.0, 8.0)
	_bars.size = Vector2(236.0, 112.0)
	panel.add_child(_bars)


func _build_hotbar() -> void:
	var panel := Panel.new()
	panel.name = "HotbarPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.60), Color(0.72, 0.66, 0.48, 0.50), 7, 1))
	var total_width := SLOT_SIZE.x * float(Inventory.HOTBAR_SIZE) + float(SLOT_GAP) * float(Inventory.HOTBAR_SIZE - 1) + HOTBAR_PADDING * 2.0
	var total_height := SLOT_SIZE.y + HOTBAR_PADDING * 2.0
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -total_width * 0.5
	panel.offset_right = total_width * 0.5
	panel.offset_top = -SCREEN_MARGIN - total_height
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar.add_theme_constant_override("separation", SLOT_GAP)
	hotbar.position = Vector2(HOTBAR_PADDING, HOTBAR_PADDING)
	panel.add_child(hotbar)

	for i in Inventory.HOTBAR_SIZE:
		var slot := _create_slot("HotbarSlot%d" % (i + 1), i, true)
		hotbar.add_child(slot["panel"])
		_hotbar_slots.append(slot)


func _build_objectives_panel() -> void:
	var panel := Panel.new()
	panel.name = "ObjectivesPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.58), Color(0.72, 0.66, 0.48, 0.45), 7, 1))
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -SCREEN_MARGIN - 252.0
	panel.offset_right = -SCREEN_MARGIN
	panel.offset_top = -SCREEN_MARGIN - 92.0
	panel.offset_bottom = -SCREEN_MARGIN
	_root.add_child(panel)

	var title := _make_label("Title", "目标", 12, Color(1.0, 0.84, 0.46, 0.95), 2)
	title.position = Vector2(13.0, 6.0)
	title.size = Vector2(120.0, 18.0)
	panel.add_child(title)

	var obj1 := _make_label("Objective1", "◆ 探索 招摇林", 14, Color(0.94, 0.95, 0.88), 2)
	obj1.position = Vector2(13.0, 25.0)
	obj1.size = Vector2(230.0, 20.0)
	panel.add_child(obj1)

	var obj2 := _make_label("Objective2", "◆ 收集 桂木 ×5", 14, Color(0.94, 0.95, 0.88), 2)
	obj2.position = Vector2(13.0, 46.0)
	obj2.size = Vector2(230.0, 20.0)
	panel.add_child(obj2)

	var hint := _make_label("KeyHint", "Tab 背包 · 1–8 切换", 10, Color(0.82, 0.84, 0.76, 0.62))
	hint.position = Vector2(13.0, 69.0)
	hint.size = Vector2(230.0, 16.0)
	panel.add_child(hint)


func _build_backpack() -> void:
	_backpack_panel = Panel.new()
	_backpack_panel.name = "BackpackPanel"
	_backpack_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backpack_panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.78), Color(0.72, 0.66, 0.48, 0.62), 7, 1))
	var columns := 4
	var rows := 3
	var grid_w := SLOT_SIZE.x * float(columns) + float(SLOT_GAP) * float(columns - 1)
	var grid_h := SLOT_SIZE.y * float(rows) + float(SLOT_GAP) * float(rows - 1)
	var pad := 10.0
	var title_h := 26.0
	_backpack_panel.anchor_left = 1.0
	_backpack_panel.anchor_right = 1.0
	_backpack_panel.anchor_top = 0.5
	_backpack_panel.anchor_bottom = 0.5
	_backpack_panel.offset_left = -SCREEN_MARGIN - grid_w - pad * 2.0
	_backpack_panel.offset_right = -SCREEN_MARGIN
	_backpack_panel.offset_top = -(title_h + grid_h + pad * 2.0) * 0.5
	_backpack_panel.offset_bottom = (title_h + grid_h + pad * 2.0) * 0.5
	_root.add_child(_backpack_panel)
	_backpack_panel.visible = false

	var title := _make_label("Title", "背包  (Tab 关闭)", 14, Color(0.96, 0.94, 0.86), 2)
	title.position = Vector2(pad + 2.0, 4.0)
	title.size = Vector2(grid_w, 20.0)
	_backpack_panel.add_child(title)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", SLOT_GAP)
	grid.add_theme_constant_override("v_separation", SLOT_GAP)
	grid.position = Vector2(pad, title_h + 2.0)
	_backpack_panel.add_child(grid)

	for i in Inventory.BACKPACK_SIZE:
		var slot := _create_slot("BackpackSlot%d" % (i + 1), Inventory.HOTBAR_SIZE + i, false)
		grid.add_child(slot["panel"])
		_backpack_slots.append(slot)


func _build_prompt_and_toast() -> void:
	_prompt_panel = Panel.new()
	_prompt_panel.name = "PromptPanel"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel.add_theme_stylebox_override("panel", _panel_style(
		Color(0.035, 0.05, 0.045, 0.76), Color(0.78, 0.72, 0.52, 0.60), 8, 1))
	_prompt_panel.anchor_left = 0.5
	_prompt_panel.anchor_right = 0.5
	_prompt_panel.anchor_top = 1.0
	_prompt_panel.anchor_bottom = 1.0
	_prompt_panel.offset_left = -160.0
	_prompt_panel.offset_right = 160.0
	_prompt_panel.offset_top = -148.0
	_prompt_panel.offset_bottom = -108.0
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
	_toast_label.offset_top = -196.0
	_toast_label.offset_bottom = -160.0
	_toast_label.visible = false
	_root.add_child(_toast_label)


func _create_slot(slot_name: String, index: int, is_hotbar: bool) -> Dictionary:
	var panel := Panel.new()
	panel.name = slot_name
	panel.custom_minimum_size = SLOT_SIZE
	panel.size = SLOT_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _panel_style(Color(0.04, 0.06, 0.06, 0.68), Color(0.58, 0.56, 0.45, 0.52), 5, 1)
	panel.add_theme_stylebox_override("panel", style)

	var icon := HudIcon.new()
	icon.name = "Icon"
	icon.position = Vector2(9.0, 9.0)
	icon.size = Vector2(34.0, 34.0)
	panel.add_child(icon)

	var short_label := _make_label("ShortName", "", 9, Color(0.94, 0.95, 0.88, 0.92), 2)
	short_label.position = Vector2(0.0, 36.0)
	short_label.size = Vector2(SLOT_SIZE.x, 14.0)
	short_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(short_label)

	var count_label := _make_label("Count", "", 11, Color(1.0, 0.90, 0.58), 2)
	count_label.position = Vector2(20.0, 30.0)
	count_label.size = Vector2(29.0, 16.0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(count_label)

	var key_label: Label = null
	if is_hotbar:
		key_label = _make_label("Key", str(index + 1), 10, Color(1.0, 0.96, 0.82, 0.80), 2)
		key_label.position = Vector2(4.0, 1.0)
		key_label.size = Vector2(16.0, 14.0)
		panel.add_child(key_label)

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
		count_label.text = "×%d" % count
	else:
		short_label.text = ""
		count_label.text = ""

	var is_selected := bool(slot["is_hotbar"]) and index == _inventory.get_selected_hotbar()
	if is_selected:
		style.bg_color = Color(0.13, 0.14, 0.10, 0.90)
		style.border_color = Color(1.0, 0.84, 0.38, 1.0)
		style.set_border_width_all(2)
	else:
		style.bg_color = Color(0.04, 0.06, 0.06, 0.68)
		style.border_color = Color(0.58, 0.56, 0.45, 0.52)
		style.set_border_width_all(1)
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
		_coords_label.text = "坐标: %d, %d" % [int(round(px)), int(round(pz))]
	if _minimap_mat != null:
		_minimap_mat.set_shader_parameter("player_uv", Vector2((px + 256.0) / 512.0, (pz + 256.0) / 512.0))
		_minimap_mat.set_shader_parameter("heading", yaw)
	if _bars != null:
		# 生命读取玩家当前生命；体力 / 饥饿 / 水分先静态占位
		_bars.set_values(hp, hp_max, 95.0, 100.0, 80.0, 100.0, 70.0, 100.0)
