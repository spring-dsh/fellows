extends CharacterBody3D

## 占位角色控制器：WASD 移动（相对相机朝向），鼠标控制第三人称视角。

@export var move_speed: float = 6.0
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_degrees: float = -70.0
@export var max_pitch_degrees: float = 25.0
## 生命值（HUD 生命条读取；当前版本没有伤害来源，保持满值，沿用原有逻辑即可）。
@export var max_health: float = 120.0
var health: float = 120.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var _visual: Node3D = get_node_or_null("Visual")

var _pitch: float = 0.0


func _ready() -> void:
	_pitch = camera_pivot.rotation.x
	capture_mouse()


## 仅驱动行者形象的程序化动画（待机 / 行走摆臂迈腿 / 采集伸手），不参与移动与相机逻辑。
func _process(delta: float) -> void:
	if _visual == null or not _visual.has_method("animate"):
		return
	var speed := Vector2(velocity.x, velocity.z).length()
	var gathering := false
	var gathering_node := get_node_or_null("../Gathering")
	if gathering_node != null and gathering_node.has_method("is_action_active"):
		gathering = bool(gathering_node.is_action_active())
	_visual.animate(delta, speed, gathering)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			apply_look(event.relative)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		capture_mouse()


## 按鼠标相对位移转动视角：水平转动整个角色（相机随之转动），垂直只转动相机支点并限制俯仰角。
func apply_look(relative: Vector2) -> void:
	rotate_y(-relative.x * mouse_sensitivity)
	_pitch = clampf(
		_pitch - relative.y * mouse_sensitivity,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)
	camera_pivot.rotation.x = _pitch


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	if direction.length_squared() > 0.0:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		velocity.z = move_toward(velocity.z, 0.0, move_speed)

	move_and_slide()


func capture_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
