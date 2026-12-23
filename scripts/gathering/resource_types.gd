class_name ResourceTypes
extends RefCounted

## 六类资源点定义：显示名、采集次数、每次产出与最后一击产出（直接进背包）。
## 桂树第 1–2 次各得桂木 ×1，第 3 次砍倒得桂木 ×3 + 桂果 ×1；
## 其余资源每次采集都产出对应数量，采满 hits 次后消失且不重生。

const TYPES: Dictionary = {
	"gui_tree": {
		"display_name": "桂树",
		"hits": 3,
		"item_id": "gui_mu",
		"hit_yield": 1,
		"final_yield": 3,
		"bonus_item_id": "gui_guo",
		"bonus_amount": 1,
		"min_spacing": 5.0,
	},
	"stone": {
		"display_name": "石块",
		"hits": 3,
		"item_id": "shi_tou",
		"hit_yield": 3,
		"final_yield": 3,
		"bonus_item_id": "",
		"bonus_amount": 0,
		"min_spacing": 4.0,
	},
	"ramie": {
		"display_name": "葛麻草丛",
		"hits": 2,
		"item_id": "ge_ma",
		"hit_yield": 2,
		"final_yield": 2,
		"bonus_item_id": "",
		"bonus_amount": 0,
		"min_spacing": 3.0,
	},
	"zhuyu": {
		"display_name": "祝余",
		"hits": 1,
		"item_id": "zhu_yu",
		"hit_yield": 1,
		"final_yield": 1,
		"bonus_item_id": "",
		"bonus_amount": 0,
		"min_spacing": 2.5,
	},
	"flint": {
		"display_name": "燧石",
		"hits": 1,
		"item_id": "sui_shi",
		"hit_yield": 1,
		"final_yield": 1,
		"bonus_item_id": "",
		"bonus_amount": 0,
		"min_spacing": 2.5,
	},
	"copper": {
		"display_name": "铜矿露头",
		"hits": 4,
		"item_id": "tong_kuang",
		"hit_yield": 4,
		"final_yield": 4,
		"bonus_item_id": "",
		"bonus_amount": 0,
		"min_spacing": 5.0,
	},
}

const TYPE_ORDER: Array[String] = [
	"gui_tree",
	"stone",
	"ramie",
	"zhuyu",
	"flint",
	"copper",
]


static func has_type(type_id: String) -> bool:
	return TYPES.has(type_id)


static func get_type(type_id: String) -> Dictionary:
	if not TYPES.has(type_id):
		return {}
	return TYPES[type_id]


static func get_order() -> Array[String]:
	var ids: Array[String] = []
	for type_id in TYPE_ORDER:
		ids.append(type_id)
	return ids
