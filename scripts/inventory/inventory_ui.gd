class_name InventoryUI
extends CanvasLayer

## 采集 / 背包 HUD：底部居中 6 格快捷栏、右下角 12 格背包、交互提示与入包飘字。
## 全部由脚本创建，使用系统 CJK 字体与占位色块，不引入外部美术资源。

const SLOT_SIZE := Vector2(64.0, 64.0)
const SLOT_GAP := 6
const HOTBAR_BOTTOM_MARGIN := 18.0
const SCREEN_MARGIN := 16.0

var _inventory: Inventory
var _font: SystemFont
var _root: Control
var _hotbar_slots: Array[Dictionary] = []
var _backpack_slots: Array[Dictionary] = []
var _prompt_label: Label
var _toast_label: Label
var _toast_tween: Tween
var _prompt_text: String = ""
var _built: bool = false


func _ready() -> void:
	_build_ui()
	if _inventory != null:
		_bind_signals()
		_refresh()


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


func _build_ui() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Noto Sans CJK SC",
		"Noto Sans SC",
		"Microsoft YaHei",
		"PingFang SC",
		"WenQuanYi Micro Hei",
		"sans-serif",
	])

	_root = Control.new()
	_root.name = "Root"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_hotbar()
	_build_backpack()
	_build_prompt_and_toast()
	_built = true


func _build_hotbar() -> void:
	var hotbar := HBoxContainer.new()
	hotbar.name = "Hotbar"
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotbar.add_theme_constant_override("separation", SLOT_GAP)
	_root.add_child(hotbar)

	var total_width := SLOT_SIZE.x * Inventory.HOTBAR_SIZE + float(SLOT_GAP) * float(Inventory.HOTBAR_SIZE - 1)
	hotbar.anchor_left = 0.5
	hotbar.anchor_right = 0.5
	hotbar.anchor_top = 1.0
	hotbar.anchor_bottom = 1.0
	hotbar.offset_left = -total_width * 0.5
	hotbar.offset_right = total_width * 0.5
	hotbar.offset_top = -HOTBAR_BOTTOM_MARGIN - SLOT_SIZE.y
	hotbar.offset_bottom = -HOTBAR_BOTTOM_MARGIN

	for i in Inventory.HOTBAR_SIZE:
		var slot := _create_slot("HotbarSlot%d" % (i + 1), i, true)
		hotbar.add_child(slot["panel"])
		_hotbar_slots.append(slot)


func _build_backpack() -> void:
	var backpack := VBoxContainer.new()
	backpack.name = "Backpack"
	backpack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backpack.add_theme_constant_override("separation", 4)
	_root.add_child(backpack)

	var columns := 4
	var rows := 3
	var width := SLOT_SIZE.x * columns + float(SLOT_GAP) * float(columns - 1)
	var grid_height := SLOT_SIZE.y * rows + float(SLOT_GAP) * float(rows - 1)
	var title_height := 20.0
	var height := title_height + 4.0 + grid_height
	backpack.anchor_left = 1.0
	backpack.anchor_right = 1.0
	backpack.anchor_top = 1.0
	backpack.anchor_bottom = 1.0
	backpack.offset_left = -SCREEN_MARGIN - width
	backpack.offset_right = -SCREEN_MARGIN
	backpack.offset_top = -SCREEN_MARGIN - height
	backpack.offset_bottom = -SCREEN_MARGIN

	var title := Label.new()
	title.name = "Title"
	title.text = "背包"
	title.custom_minimum_size = Vector2(0.0, title_height)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	title.add_theme_constant_override("outline_size", 3)
	backpack.add_child(title)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = columns
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", SLOT_GAP)
	grid.add_theme_constant_override("v_separation", SLOT_GAP)
	backpack.add_child(grid)

	for i in Inventory.BACKPACK_SIZE:
		var slot := _create_slot("BackpackSlot%d" % (i + 1), Inventory.HOTBAR_SIZE + i, false)
		grid.add_child(slot["panel"])
		_backpack_slots.append(slot)


func _build_prompt_and_toast() -> void:
	_prompt_label = Label.new()
	_prompt_label.name = "Prompt"
	_prompt_label.text = ""
	_prompt_label.visible = false
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_label.add_theme_font_override("font", _font)
	_prompt_label.add_theme_font_size_override("font_size", 22)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_prompt_label.add_theme_constant_override("outline_size", 5)
	_root.add_child(_prompt_label)
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -360.0
	_prompt_label.offset_right = 360.0
	_prompt_label.offset_top = -152.0
	_prompt_label.offset_bottom = -110.0

	_toast_label = Label.new()
	_toast_label.name = "Toast"
	_toast_label.text = ""
	_toast_label.visible = false
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.add_theme_font_override("font", _font)
	_toast_label.add_theme_font_size_override("font_size", 20)
	_toast_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_toast_label.add_theme_constant_override("outline_size", 4)
	_root.add_child(_toast_label)
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.anchor_top = 1.0
	_toast_label.anchor_bottom = 1.0
	_toast_label.offset_left = -360.0
	_toast_label.offset_right = 360.0
	_toast_label.offset_top = -200.0
	_toast_label.offset_bottom = -162.0


func _create_slot(slot_name: String, index: int, is_hotbar: bool) -> Dictionary:
	var panel := Panel.new()
	panel.name = slot_name
	panel.custom_minimum_size = SLOT_SIZE
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.09, 0.78)
	style.border_color = Color(0.62, 0.68, 0.62, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", style)

	var swatch := ColorRect.new()
	swatch.name = "Swatch"
	swatch.position = Vector2(16.0, 4.0)
	swatch.size = Vector2(32.0, 28.0)
	swatch.color = Color(1.0, 1.0, 1.0, 1.0)
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.visible = false
	panel.add_child(swatch)

	var short_label := Label.new()
	short_label.name = "ShortName"
	short_label.position = Vector2(0.0, 31.0)
	short_label.size = Vector2(SLOT_SIZE.x, 17.0)
	short_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	short_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	short_label.add_theme_font_override("font", _font)
	short_label.add_theme_font_size_override("font_size", 12)
	short_label.add_theme_color_override("font_color", Color(0.98, 0.98, 0.94, 1.0))
	short_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	short_label.add_theme_constant_override("outline_size", 3)
	panel.add_child(short_label)

	var count_label := Label.new()
	count_label.name = "Count"
	count_label.position = Vector2(0.0, 46.0)
	count_label.size = Vector2(SLOT_SIZE.x, 16.0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_label.add_theme_font_override("font", _font)
	count_label.add_theme_font_size_override("font_size", 11)
	count_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55, 1.0))
	count_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	count_label.add_theme_constant_override("outline_size", 3)
	panel.add_child(count_label)

	var key_label: Label = null
	if is_hotbar:
		key_label = Label.new()
		key_label.name = "Key"
		key_label.position = Vector2(4.0, 1.0)
		key_label.size = Vector2(14.0, 14.0)
		key_label.text = str(index + 1)
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_label.add_theme_font_override("font", _font)
		key_label.add_theme_font_size_override("font_size", 10)
		key_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.6))
		panel.add_child(key_label)

	return {
		"panel": panel,
		"style": style,
		"swatch": swatch,
		"short_label": short_label,
		"count_label": count_label,
		"index": index,
		"is_hotbar": is_hotbar,
	}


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
	var swatch: ColorRect = slot["swatch"]
	var short_label: Label = slot["short_label"]
	var count_label: Label = slot["count_label"]

	if has_item:
		swatch.visible = true
		swatch.color = ItemDatabase.get_color(item_id)
		short_label.text = ItemDatabase.get_short_name(item_id)
		count_label.text = "×%d" % count
	else:
		swatch.visible = false
		short_label.text = ""
		count_label.text = ""

	var is_selected := bool(slot["is_hotbar"]) and index == _inventory.get_selected_hotbar()
	if is_selected:
		style.bg_color = Color(0.16, 0.16, 0.10, 0.9)
		style.border_color = Color(1.0, 0.84, 0.32, 1.0)
		style.set_border_width_all(3)
	else:
		style.bg_color = Color(0.06, 0.08, 0.09, 0.78)
		style.border_color = Color(0.62, 0.68, 0.62, 0.55)
		style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
