class_name Inventory
extends RefCounted

## 背包数据：0–5 为快捷栏（1–6 键切换高亮），6–17 为背包（12 格）。
## 同种物品自动堆叠；仓库满时发出 inventory_full 提示，并保留未放入的数量。

signal changed
signal selection_changed(selected_index: int)
signal inventory_full

const HOTBAR_SIZE: int = 6
const BACKPACK_SIZE: int = 12
const TOTAL_SIZE: int = HOTBAR_SIZE + BACKPACK_SIZE

var _ids: Array[String] = []
var _counts: Array[int] = []
var _selected_hotbar: int = 0


func _init() -> void:
	_ids.resize(TOTAL_SIZE)
	_counts.resize(TOTAL_SIZE)
	for i in TOTAL_SIZE:
		_ids[i] = ""
		_counts[i] = 0


func get_selected_hotbar() -> int:
	return _selected_hotbar


## 切换快捷栏选中格（0–5）。
func select_hotbar(index: int) -> void:
	if index < 0 or index >= HOTBAR_SIZE:
		return
	if index == _selected_hotbar:
		return
	_selected_hotbar = index
	selection_changed.emit(_selected_hotbar)


func get_selected_item_id() -> String:
	return _ids[_selected_hotbar]


func get_slot_id(index: int) -> String:
	if index < 0 or index >= TOTAL_SIZE:
		return ""
	return _ids[index]


func get_slot_count(index: int) -> int:
	if index < 0 or index >= TOTAL_SIZE:
		return 0
	return _counts[index]


func get_item_count(item_id: String) -> int:
	var total: int = 0
	for i in TOTAL_SIZE:
		if _ids[i] == item_id:
			total += _counts[i]
	return total


func get_used_slot_count() -> int:
	var used: int = 0
	for i in TOTAL_SIZE:
		if _counts[i] > 0:
			used += 1
	return used


## 预估一组产出能否全部放入，不改变背包状态。
## entries 为 [{"id": String, "amount": int}, ...]。
func can_add_many(entries: Array) -> bool:
	var ids: Array = []
	var counts: Array = []
	_copy_slots(ids, counts)
	return _apply_entries(ids, counts, entries) == 0


## 放入物品，返回未能放入的数量（0 表示全部放入）。
func add_item(item_id: String, amount: int) -> int:
	if amount <= 0:
		return 0
	if not ItemDatabase.has_item(item_id):
		return amount
	return add_many([{"id": item_id, "amount": amount}])


## 一次性放入多组物品，返回未能放入的总数量。
func add_many(entries: Array) -> int:
	if entries.is_empty():
		return 0
	var ids: Array = []
	var counts: Array = []
	_copy_slots(ids, counts)
	var requested: int = 0
	for entry in entries:
		requested += maxi(int(entry.get("amount", 0)), 0)
	var leftover: int = _apply_entries(ids, counts, entries)
	var added: int = requested - leftover
	if added > 0:
		for i in TOTAL_SIZE:
			_ids[i] = String(ids[i])
			_counts[i] = int(counts[i])
		changed.emit()
	if leftover > 0:
		inventory_full.emit()
	return leftover


## 由采集等交互在无法放入时主动触发「背包已满」提示。
func report_full() -> void:
	inventory_full.emit()


func clear() -> void:
	for i in TOTAL_SIZE:
		_ids[i] = ""
		_counts[i] = 0
	changed.emit()


func _copy_slots(ids: Array, counts: Array) -> void:
	for i in TOTAL_SIZE:
		ids.append(_ids[i])
		counts.append(_counts[i])


## 在 ids / counts 副本上模拟放入：先补已有堆叠，再占用空格；返回未放入数量。
func _apply_entries(ids: Array, counts: Array, entries: Array) -> int:
	var leftover: int = 0
	for entry in entries:
		var item_id: String = String(entry.get("id", ""))
		var amount: int = int(entry.get("amount", 0))
		if amount <= 0:
			continue
		var stack_max: int = ItemDatabase.get_stack_max(item_id)
		if stack_max <= 0:
			leftover += amount
			continue
		# 先补满已有的同种堆叠
		for i in TOTAL_SIZE:
			if amount <= 0:
				break
			if String(ids[i]) == item_id and int(counts[i]) < stack_max:
				var space: int = stack_max - int(counts[i])
				var moved: int = mini(amount, space)
				counts[i] = int(counts[i]) + moved
				amount -= moved
		# 再占用空格
		for i in TOTAL_SIZE:
			if amount <= 0:
				break
			if int(counts[i]) == 0:
				var moved: int = mini(amount, stack_max)
				ids[i] = item_id
				counts[i] = moved
				amount -= moved
		if amount > 0:
			leftover += amount
	return leftover
