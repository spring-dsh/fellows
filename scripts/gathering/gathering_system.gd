class_name GatheringSystem
extends Node

## 青丘原采集系统：
## - 在青丘原地形上按固定种子生成 6 类资源点（共 240 个），不重生；
## - 监听 E 键在 2.5m 内采集最近的资源点（0.6 秒简单动作，徒手可采全部 7 种物资）；
## - 采集产出直接进入 12 格背包 + 8 格快捷栏，并驱动 HUD 提示与飘字。

const INTERACT_RADIUS: float = 2.5
const ACTION_DURATION: float = 0.6
const HOTBAR_ACTIONS: int = 8

## 出生点附近（石滩西北缘 / 草甸方向）固定资源，保证开局步行即可看到并采集
## 石块、葛麻与祝余；坐标 (X, Z) 与默认种子 20261223 对应。
const NEAR_SPAWN_RESOURCES: Array[Dictionary] = [
	{"type": "stone", "point": Vector2(86.0, 98.0), "yaw": 0.4, "scale": 1.15},
	{"type": "stone", "point": Vector2(76.0, 102.0), "yaw": 1.2, "scale": 1.05},
	{"type": "ramie", "point": Vector2(91.0, 94.0), "yaw": 0.3, "scale": 1.05},
	{"type": "ramie", "point": Vector2(80.0, 90.0), "yaw": 0.8, "scale": 1.0},
	{"type": "ramie", "point": Vector2(95.0, 85.0), "yaw": 1.4, "scale": 1.1},
	{"type": "zhuyu", "point": Vector2(89.0, 102.0), "yaw": 0.2, "scale": 1.15},
	{"type": "zhuyu", "point": Vector2(84.0, 92.0), "yaw": 0.9, "scale": 1.1},
	{"type": "zhuyu", "point": Vector2(97.0, 93.0), "yaw": 1.6, "scale": 1.1},
]

const PILLAR_POINT := Vector2(113.0, 101.0)
const CRATE_POINT := Vector2(88.0, 118.0)

@export var interact_radius: float = INTERACT_RADIUS
@export var gather_duration: float = ACTION_DURATION

@onready var _terrain: Node3D = get_node("../Terrain")
@onready var _player: CharacterBody3D = get_node("../Player")
@onready var _ui: InventoryUI = get_node("../InventoryUI")

var inventory: Inventory = Inventory.new()

var _generator: QingqiuTerrainGenerator
var _gatherables_root: Node3D
var _visual_tree_points: Array[Vector2] = []
var _placed_points: Array[Vector2] = []
var _resource_count_by_type: Dictionary = {}
var _nearest: Gatherable
var _action_target: Gatherable
var _action_elapsed: float = 0.0
var _action_active: bool = false


func _ready() -> void:
	_ensure_input_actions()
	_generator = _terrain.generator
	if _generator == null:
		_terrain.build()
		_generator = _terrain.generator
	if _terrain.has_method("get_visual_tree_points"):
		_visual_tree_points = _terrain.get_visual_tree_points()
	_ui.bind_inventory(inventory)
	_spawn_resources()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		try_interact()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		return
	for i in HOTBAR_ACTIONS:
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			inventory.select_hotbar(i)
			var viewport := get_viewport()
			if viewport != null:
				viewport.set_input_as_handled()
			return


func _physics_process(delta: float) -> void:
	if _action_active:
		_process_action(delta)
		return
	_update_nearest()


## 尝试采集当前 2.5m 内最近的资源点（供 E 键与测试调用）。
func try_interact() -> void:
	if _action_active:
		return
	_update_nearest()
	if _nearest == null:
		return
	_action_active = true
	_action_target = _nearest
	_action_elapsed = 0.0
	_ui.set_interaction_prompt("采集中… %s" % _action_target.display_name)
	_action_target.play_hit_feedback()


func get_nearest_resource() -> Gatherable:
	return _nearest


func is_action_active() -> bool:
	return _action_active


func get_resource_count_by_type() -> Dictionary:
	return _resource_count_by_type.duplicate()


func _process_action(delta: float) -> void:
	if _action_target == null or not is_instance_valid(_action_target) or _action_target.is_depleted:
		_cancel_action()
		return
	if _horizontal_distance(_player.global_position, _action_target.global_position) > interact_radius + 0.35:
		_cancel_action()
		return
	_action_elapsed += delta
	if _action_elapsed >= gather_duration:
		_finish_action()


func _cancel_action() -> void:
	_action_active = false
	_action_target = null
	_action_elapsed = 0.0
	_update_nearest()


func _finish_action() -> void:
	var target: Gatherable = _action_target
	_action_active = false
	_action_target = null
	_action_elapsed = 0.0
	if target == null or not is_instance_valid(target) or target.is_depleted:
		_update_nearest()
		return
	var yields: Array = target.get_next_yields()
	if yields.is_empty():
		_update_nearest()
		return
	if not inventory.can_add_many(yields):
		inventory.report_full()
		_nearest = target
		_ui.set_interaction_prompt(target.get_prompt_text())
		return
	var added: Array = []
	for entry in yields:
		var item_id: String = String(entry.get("id", ""))
		var amount: int = int(entry.get("amount", 0))
		if amount <= 0:
			continue
		var leftover: int = inventory.add_item(item_id, amount)
		var added_amount: int = amount - leftover
		if added_amount > 0:
			added.append({"id": item_id, "amount": added_amount})
	_ui.show_gains(added)
	target.consume_hit()
	_update_nearest()


func _update_nearest() -> void:
	var best: Gatherable = null
	if _player != null and is_instance_valid(_player):
		var best_dist: float = interact_radius
		var player_pos := _player.global_position
		for node in get_tree().get_nodes_in_group("gatherable"):
			if not (node is Gatherable):
				continue
			var gatherable: Gatherable = node as Gatherable
			if gatherable.is_depleted:
				continue
			var gp := gatherable.global_position
			if absf(gp.y - player_pos.y) > 3.5:
				continue
			var dx := gp.x - player_pos.x
			var dz := gp.z - player_pos.z
			var dist := sqrt(dx * dx + dz * dz)
			if dist <= best_dist:
				best_dist = dist
				best = gatherable
	_set_nearest(best)


func _set_nearest(gatherable: Gatherable) -> void:
	_nearest = gatherable
	if _nearest == null:
		_ui.set_interaction_prompt("")
	else:
		_ui.set_interaction_prompt(_nearest.get_prompt_text())


func _spawn_resources() -> void:
	_gatherables_root = Node3D.new()
	_gatherables_root.name = "Gatherables"
	_terrain.add_child(_gatherables_root)

	for spec in NEAR_SPAWN_RESOURCES:
		var point: Vector2 = spec["point"]
		if not _is_land_and_gentle(point, 0.5):
			continue
		_add_resource(String(spec["type"]), point, float(spec["yaw"]), float(spec["scale"]))

	# 招摇林：约 50 棵可砍桂树 + 约 10 处铜矿露头
	_scatter_region("gui_tree", 50, "forest", QingqiuTerrainGenerator.FOREST_CENTER, QingqiuTerrainGenerator.FOREST_RADIUS - 10.0, 0.40, 0.60, 1101, 9000, true, 38.0)
	_scatter_region("copper", 10, "forest", QingqiuTerrainGenerator.FOREST_CENTER, QingqiuTerrainGenerator.FOREST_RADIUS - 10.0, 0.40, 0.70, 1202, 6000, true, 38.0)
	# 石滩：石块约 19 个 + 燧石约 20 处；草甸：石块约 19 个
	_scatter_region("stone", 19, "beach", QingqiuTerrainGenerator.BEACH_CENTER, QingqiuTerrainGenerator.BEACH_RADIUS - 6.0, 0.35, 0.50, 1303, 6000, false, 20.0)
	_scatter_region("stone", 19, "meadow", QingqiuTerrainGenerator.MEADOW_CENTER, QingqiuTerrainGenerator.MEADOW_RADIUS - 8.0, 0.30, 0.45, 1304, 6000, false, 28.0)
	_scatter_region("flint", 20, "beach", QingqiuTerrainGenerator.BEACH_CENTER, QingqiuTerrainGenerator.BEACH_RADIUS - 6.0, 0.35, 0.50, 1405, 6000, false, 20.0)
	# 草甸：葛麻草丛约 77 丛 + 祝余约 37 株（另加出生点附近的 3 + 3）
	_scatter_region("ramie", 77, "meadow", QingqiuTerrainGenerator.MEADOW_CENTER, QingqiuTerrainGenerator.MEADOW_RADIUS - 8.0, 0.30, 0.42, 1506, 15000, false, 28.0)
	_scatter_region("zhuyu", 37, "meadow", QingqiuTerrainGenerator.MEADOW_CENTER, QingqiuTerrainGenerator.MEADOW_RADIUS - 8.0, 0.30, 0.45, 1607, 12000, false, 28.0)


func _scatter_region(type_id: String, target_count: int, region: String, center: Vector2, max_dist: float, min_weight: float, max_slope: float, rng_salt: int, max_attempts: int, avoid_visual_trees: bool, max_height: float) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = _generator.get_seed() + rng_salt
	var spacing: float = float(ResourceTypes.get_type(type_id).get("min_spacing", 3.0))
	var placed: int = 0
	var attempts: int = 0
	while placed < target_count and attempts < max_attempts:
		attempts += 1
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * max_dist
		var point := center + Vector2(cos(angle), sin(angle)) * dist
		if absf(point.x) > QingqiuTerrainGenerator.HALF_SIZE - 12.0 or absf(point.y) > QingqiuTerrainGenerator.HALF_SIZE - 12.0:
			continue
		if not _is_land_and_gentle(point, max_slope):
			continue
		if _generator.ground_height(point.x, point.y) > max_height:
			continue
		if not _matches_region(point, region, min_weight):
			continue
		if not _point_free(point, spacing, avoid_visual_trees):
			continue
		var yaw := rng.randf() * TAU
		var visual_scale := rng.randf_range(0.92, 1.30)
		_add_resource(type_id, point, yaw, visual_scale)
		placed += 1
	return placed


func _matches_region(point: Vector2, region: String, min_weight: float) -> bool:
	match region:
		"beach":
			return _generator.region_weight(point, "beach") >= min_weight
		"meadow":
			if _generator.region_weight(point, "meadow") < min_weight:
				return false
			if _generator.region_weight(point, "forest") > 0.30:
				return false
			if _generator.region_weight(point, "mountain") > 0.30:
				return false
			return true
		"forest":
			if _generator.region_weight(point, "forest") < min_weight:
				return false
			if _generator.region_weight(point, "mountain") > 0.50:
				return false
			if point.distance_to(QingqiuTerrainGenerator.POND_CENTER) < 58.0:
				return false
			return true
	return false


func _is_land_and_gentle(point: Vector2, max_slope: float) -> bool:
	if absf(point.x) > QingqiuTerrainGenerator.HALF_SIZE - 12.0 or absf(point.y) > QingqiuTerrainGenerator.HALF_SIZE - 12.0:
		return false
	var height := _generator.ground_height(point.x, point.y)
	if height <= QingqiuTerrainGenerator.WATER_LEVEL + 0.9:
		return false
	var dhx := _generator.ground_height(point.x + 2.0, point.y) - _generator.ground_height(point.x - 2.0, point.y)
	var dhz := _generator.ground_height(point.x, point.y + 2.0) - _generator.ground_height(point.x, point.y - 2.0)
	return Vector2(dhx, dhz).length() / 4.0 <= max_slope


func _point_free(point: Vector2, spacing: float, avoid_visual_trees: bool) -> bool:
	if point.distance_to(QingqiuTerrainGenerator.SPAWN_POINT) < 3.5:
		return false
	if point.distance_to(PILLAR_POINT) < 3.5:
		return false
	if point.distance_to(CRATE_POINT) < 3.5:
		return false
	for other in _placed_points:
		if point.distance_to(other) < spacing:
			return false
	if avoid_visual_trees:
		for tree_point in _visual_tree_points:
			if point.distance_to(tree_point) < 3.0:
				return false
	return true


func _add_resource(type_id: String, point: Vector2, yaw: float, visual_scale: float) -> void:
	var next_index: int = int(_resource_count_by_type.get(type_id, 0)) + 1
	var node := Gatherable.new()
	node.name = "%s_%02d" % [type_id, next_index]
	node.setup(type_id)
	var height: float = _generator.ground_height(point.x, point.y)
	if _generator.has_method("surface_height"):
		height = _generator.surface_height(point.x, point.y)
	node.position = Vector3(point.x, height - 0.05, point.y)
	node.rotation.y = yaw
	node.scale = Vector3(visual_scale, visual_scale, visual_scale)
	_gatherables_root.add_child(node)
	_placed_points.append(point)
	_resource_count_by_type[type_id] = next_index


func _ensure_input_actions() -> void:
	if not InputMap.has_action("interact"):
		InputMap.add_action("interact")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		InputMap.action_add_event("interact", key)
	for i in HOTBAR_ACTIONS:
		var action := "hotbar_%d" % (i + 1)
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key := InputEventKey.new()
			key.physical_keycode = KEY_1 + i
			InputMap.action_add_event(action, key)


func _horizontal_distance(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)
