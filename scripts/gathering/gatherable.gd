class_name Gatherable
extends Node3D

## 单株资源点：记录采集次数与每次产出，采空后从 gatherable 组移除并自我释放。
## 位置 / 朝向 / 缩放由 GatheringSystem 摆放；本脚本只负责状态、产出与占位模型。

signal depleted(node: Gatherable)

var resource_type: String = ""
var display_name: String = ""
var total_hits: int = 1
var hits_remaining: int = 1
var item_id: String = ""
var hit_yield: int = 0
var final_yield: int = 0
var bonus_item_id: String = ""
var bonus_amount: int = 0
var is_depleted: bool = false

var _visual: MeshInstance3D


func setup(type_id: String) -> void:
	resource_type = type_id
	var data: Dictionary = ResourceTypes.get_type(type_id)
	display_name = String(data.get("display_name", type_id))
	total_hits = maxi(int(data.get("hits", 1)), 1)
	hits_remaining = total_hits
	item_id = String(data.get("item_id", ""))
	hit_yield = int(data.get("hit_yield", 0))
	final_yield = int(data.get("final_yield", hit_yield))
	bonus_item_id = String(data.get("bonus_item_id", ""))
	bonus_amount = int(data.get("bonus_amount", 0))


func _ready() -> void:
	add_to_group("gatherable")
	_visual = MeshInstance3D.new()
	_visual.name = "Visual"
	_visual.mesh = ResourceVisuals.get_mesh(resource_type)
	_visual.material_override = ResourceVisuals.get_material_for(resource_type)
	if resource_type == "gui_tree" or resource_type == "stone" or resource_type == "copper":
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	if resource_type == "copper":
		# 铜矿露头：青蓝发光矿脉 + 点光（自发光 + glow，参照风格验证版 ref1）
		var glow := MeshInstance3D.new()
		glow.name = "GlowVeins"
		glow.mesh = ResourceVisuals.get_copper_glow_mesh()
		glow.material_override = GlowMaterial.get_cyan()
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		var light := OmniLight3D.new()
		light.name = "GlowLight"
		light.position = Vector3(0.0, 1.15, 0.0)
		light.light_color = Color(0.30, 0.86, 1.0)
		light.light_energy = 0.55
		light.omni_range = 5.0
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		add_child(light)


func get_prompt_text() -> String:
	return "按 E 采集 %s" % display_name


## 本次采集的产出列表：[{"id": String, "amount": int}, ...]。
## 最后一击用 final_yield，并追加额外产出（桂树为桂果 ×1）。
func get_next_yields() -> Array:
	var yields: Array = []
	if is_depleted:
		return yields
	var is_final := hits_remaining <= 1
	var amount := final_yield if is_final else hit_yield
	if item_id != "" and amount > 0:
		yields.append({"id": item_id, "amount": amount})
	if is_final and bonus_item_id != "" and bonus_amount > 0:
		yields.append({"id": bonus_item_id, "amount": bonus_amount})
	return yields


## 采集动作开始时的简单受击反馈（缩放回弹）。
func play_hit_feedback() -> void:
	if _visual == null or is_depleted:
		return
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3(0.88, 0.82, 0.88), 0.12)
	tween.tween_property(_visual, "scale", Vector3.ONE, 0.18)


## 消耗一次采集次数；返回 true 表示本次采空。
func consume_hit() -> bool:
	if is_depleted:
		return false
	hits_remaining = maxi(hits_remaining - 1, 0)
	if hits_remaining > 0:
		return false
	is_depleted = true
	remove_from_group("gatherable")
	visible = false
	depleted.emit(self)
	queue_free()
	return true
