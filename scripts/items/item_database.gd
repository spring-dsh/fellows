class_name ItemDatabase
extends RefCounted

## M1 基础物资定义：id、中文名、名称缩写、堆叠上限与占位色块颜色。
## 采集 / 背包系统通过这里统一取物品数据，后续合成与工具直接复用。

const ITEMS: Dictionary = {
	"gui_mu": {
		"name": "桂木",
		"short_name": "桂木",
		"stack_max": 50,
		"color": Color(0.72, 0.47, 0.22, 1.0),
	},
	"gui_guo": {
		"name": "桂果",
		"short_name": "桂果",
		"stack_max": 50,
		"color": Color(0.96, 0.68, 0.16, 1.0),
	},
	"shi_tou": {
		"name": "石头",
		"short_name": "石头",
		"stack_max": 50,
		"color": Color(0.63, 0.65, 0.67, 1.0),
	},
	"ge_ma": {
		"name": "葛麻",
		"short_name": "葛麻",
		"stack_max": 50,
		"color": Color(0.60, 0.76, 0.34, 1.0),
	},
	"zhu_yu": {
		"name": "祝余",
		"short_name": "祝余",
		"stack_max": 50,
		"color": Color(0.28, 0.78, 0.42, 1.0),
	},
	"sui_shi": {
		"name": "燧石",
		"short_name": "燧石",
		"stack_max": 50,
		"color": Color(0.28, 0.32, 0.38, 1.0),
	},
	"tong_kuang": {
		"name": "铜矿石",
		"short_name": "铜矿",
		"stack_max": 50,
		"color": Color(0.80, 0.44, 0.20, 1.0),
	},
}

const ITEM_ORDER: Array[String] = [
	"gui_mu",
	"gui_guo",
	"shi_tou",
	"ge_ma",
	"zhu_yu",
	"sui_shi",
	"tong_kuang",
]


static func has_item(item_id: String) -> bool:
	return ITEMS.has(item_id)


static func get_item(item_id: String) -> Dictionary:
	if not ITEMS.has(item_id):
		return {}
	return ITEMS[item_id]


static func get_display_name(item_id: String) -> String:
	var item: Dictionary = get_item(item_id)
	return String(item.get("name", item_id))


static func get_short_name(item_id: String) -> String:
	var item: Dictionary = get_item(item_id)
	return String(item.get("short_name", item_id))


static func get_stack_max(item_id: String) -> int:
	var item: Dictionary = get_item(item_id)
	return int(item.get("stack_max", 0))


static func get_color(item_id: String) -> Color:
	var item: Dictionary = get_item(item_id)
	var color: Color = item.get("color", Color(0.6, 0.6, 0.6, 1.0))
	return color


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for item_id in ITEM_ORDER:
		ids.append(item_id)
	return ids
