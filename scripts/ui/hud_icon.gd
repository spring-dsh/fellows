class_name HudIcon
extends Control

## 物资 / HUD 图标：全部用程序化 _draw() 绘制，不引入额外贴图资源。
## 图标本体按 40×40 逻辑坐标设计（原点居中，-20..20），按控件尺寸等比缩放；
## 外轮廓统一使用深色墨线，保证在深色槽位 / 场景亮暗背景上都清晰可辨。
##
## 快捷栏 1–8 是背包物品槽（桂木 / 桂果 / 石头 / 葛麻 / 祝余 / 燧石 / 铜矿），
## 这里只绘制物品本身。另预留工具字形（斧 / 镐 / 矛 / 剑）供后续系统通过
## set_tool() 使用，当前不会作为“已拥有物品”显示。

const TOOL_IDS: Array[String] = ["axe", "pickaxe", "spear", "sword"]

## 当前物品 id（空字符串 = 不绘制）。由 InventoryUI 的槽位刷新写入。
var item_id: String = ""
## 可选工具字形（空字符串 = 不绘制）。与 item_id 互斥，set_item() 会清空它。
var tool_id: String = ""

var _ink: Color = Color(0.055, 0.045, 0.035, 0.94)
var _c: Vector2 = Vector2.ZERO
var _s: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_item(id: String) -> void:
	if id == item_id and tool_id == "":
		return
	item_id = id
	tool_id = ""
	queue_redraw()


## 绘制可选工具字形：axe / pickaxe / spear / sword（也接受 斧 / 镐 / 矛 / 剑）。
## 仅作为工具预设 / 制作界面等后续功能的字形储备；物品槽不会自动调用。
func set_tool(id: String) -> void:
	var normalized := id
	match id:
		"斧":
			normalized = "axe"
		"镐":
			normalized = "pickaxe"
		"矛":
			normalized = "spear"
		"剑":
			normalized = "sword"
	if not TOOL_IDS.has(normalized):
		normalized = ""
	if normalized == tool_id and item_id == "":
		return
	tool_id = normalized
	item_id = ""
	queue_redraw()


func has_tool() -> bool:
	return tool_id != ""


func _draw() -> void:
	_c = size * 0.5
	_s = minf(size.x, size.y) / 40.0
	if _s <= 0.0:
		return
	if tool_id == "" and item_id == "":
		return
	# 图标背后的柔和暗晕，让亮色图标压在深色槽位上也不刺眼（空槽位不绘制任何字形）。
	draw_circle(_c + Vector2(0.0, 0.6) * _s, 18.6 * _s, Color(0.0, 0.0, 0.0, 0.16))
	draw_circle(_c + Vector2(0.0, 0.6) * _s, 15.8 * _s, Color(0.0, 0.0, 0.0, 0.10))
	if tool_id != "":
		match tool_id:
			"axe":
				_draw_axe()
			"pickaxe":
				_draw_pickaxe()
			"spear":
				_draw_spear()
			"sword":
				_draw_sword()
		return
	match item_id:
		"gui_mu":
			_draw_log()
		"gui_guo":
			_draw_berry()
		"shi_tou":
			_draw_stone()
		"ge_ma":
			_draw_fiber()
		"zhu_yu":
			_draw_herb()
		"sui_shi":
			_draw_flint()
		"tong_kuang":
			_draw_copper()
		_:
			draw_circle(_c, 8.0 * _s, Color(0.8, 0.8, 0.8))


# ============================================================================
# 绘图辅助
# ============================================================================

func _pt(x: float, y: float) -> Vector2:
	return _c + Vector2(x, y) * _s


func _pts(coords: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in coords:
		var v: Vector2 = p
		out.append(_pt(v.x, v.y))
	return out


func _shape(points: PackedVector2Array, color: Color, outline_w: float = 1.4) -> void:
	if outline_w > 0.0:
		var loop := points.duplicate()
		loop.append(points[0])
		draw_polyline(loop, _ink, outline_w * _s, true)
	draw_colored_polygon(points, color)


func _ink_line(a: Vector2, b: Vector2, color: Color, width: float, outline_w: float = 1.3) -> void:
	draw_line(a, b, _ink, (width + outline_w) * _s, true)
	draw_line(a, b, color, width * _s, true)


func _ink_polyline(points: PackedVector2Array, color: Color, width: float, outline_w: float = 1.3) -> void:
	draw_polyline(points, _ink, (width + outline_w) * _s, true)
	draw_polyline(points, color, width * _s, true)


func _disc(p: Vector2, r: float, color: Color, outline_w: float = 1.4) -> void:
	if outline_w > 0.0:
		draw_circle(p, (r + outline_w) * _s, _ink)
	draw_circle(p, r * _s, color)


func _ellipse(p: Vector2, rx: float, ry: float, color: Color, outline_w: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 18:
		var a := TAU * float(i) / 18.0
		pts.append(p + Vector2(cos(a) * rx, sin(a) * ry) * _s)
	if outline_w > 0.0:
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, _ink, outline_w * _s, true)
	draw_colored_polygon(pts, color)


func _arc(p: Vector2, r: float, a0: float, a1: float, color: Color, width: float, outline_w: float = 0.0) -> void:
	if outline_w > 0.0:
		draw_arc(p, r * _s, a0, a1, 14, _ink, (width + outline_w) * _s, true)
	draw_arc(p, r * _s, a0, a1, 14, color, width * _s, true)


func _blade(base: Vector2, ctrl: Vector2, tip: Vector2, width: float, color: Color, vein: Color) -> void:
	# 二次贝塞尔中轴，两侧按宽度收尖，生成一片弯曲草叶。
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var steps := 6
	for i in steps + 1:
		var t := float(i) / float(steps)
		var p := base.lerp(ctrl, t).lerp(ctrl.lerp(tip, t), t)
		var tangent := (ctrl.lerp(tip, t) - base.lerp(ctrl, t)).normalized()
		var nrm := Vector2(-tangent.y, tangent.x)
		var w := width * (1.0 - t * 0.88) * 0.5
		left.append(p - nrm * w)
		right.append(p + nrm * w)
	var poly := PackedVector2Array()
	for p in left:
		poly.append(_c + p * _s)
	for i in range(right.size() - 1, -1, -1):
		poly.append(_c + right[i] * _s)
	_shape(poly, color)
	# 中脉高光
	var v0 := _c + base.lerp(ctrl, 0.25) * _s
	var v1 := _c + ctrl.lerp(tip, 0.55) * _s
	draw_line(v0, v1, vein, maxf(0.55 * _s, 0.8), true)


func _flower(p: Vector2, radius: float) -> void:
	draw_circle(p, (radius + 3.4) * _s, Color(1.0, 0.92, 0.62, 0.12))
	for i in 5:
		var a := -PI * 0.5 + float(i) * TAU / 5.0
		var petal := p + Vector2(cos(a), sin(a)) * radius * 0.72 * _s
		draw_circle(petal, (radius * 0.56 + 0.8) * _s, Color(0.36, 0.26, 0.08, 0.85))
		draw_circle(petal, radius * 0.56 * _s, Color(1.0, 0.93, 0.64))
	draw_circle(p, radius * 0.34 * _s, Color(0.87, 0.64, 0.20))
	draw_circle(p + Vector2(-0.3, -0.35) * radius * _s, radius * 0.16 * _s, Color(1.0, 0.98, 0.86))


# ============================================================================
# 物品图标
# ============================================================================

func _draw_log() -> void:
	# 两根交叠的桂木：下桩带树皮纹与截面年轮，上桩亮面朝左上。
	_draw_log_piece(Vector2(-14.0, 12.0), Vector2(11.0, 6.0), 4.6, Color(0.50, 0.33, 0.15), Color(0.64, 0.43, 0.20))
	_draw_log_piece(Vector2(-15.0, 5.0), Vector2(6.5, -11.0), 5.4, Color(0.58, 0.38, 0.17), Color(0.74, 0.51, 0.26))
	# 一片桂叶，点出“桂木”而非普通木料。
	var leaf := _pts([Vector2(7.5, -12.5), Vector2(14.5, -16.5), Vector2(16.5, -10.5), Vector2(11.5, -8.0)])
	_shape(leaf, Color(0.34, 0.52, 0.24))
	draw_line(_pt(9.0, -11.2), _pt(15.0, -13.8), Color(0.60, 0.74, 0.36), 0.9 * _s, true)


func _draw_log_piece(a_units: Vector2, b_units: Vector2, radius: float, body: Color, light: Color) -> void:
	var a := _pt(a_units.x, a_units.y)
	var b := _pt(b_units.x, b_units.y)
	var r := radius * _s
	var dir := (b - a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	# 树皮主体（圆头）
	draw_line(a, b, _ink, r * 2.0 + 2.6 * _s, true)
	draw_circle(a, r + 1.3 * _s, _ink)
	draw_line(a, b, body.darkened(0.16), r * 2.0, true)
	draw_circle(a, r, body.darkened(0.16))
	# 受光面 / 背光面
	draw_line(a - nrm * r * 0.35, b - nrm * r * 0.35, light, r * 0.72, true)
	draw_line(a + nrm * r * 0.55, b + nrm * r * 0.55, body.darkened(0.38), r * 0.62, true)
	# 树皮纹
	var length := (b - a).length()
	for i in 3:
		var t := 0.24 + float(i) * 0.2
		var mid := a + dir * length * t
		var half := r * (0.55 + 0.08 * float(i % 2))
		var jitter := nrm * (0.5 - float(i % 2) * 1.0) * r * 0.35
		draw_line(mid - nrm * half + jitter, mid + nrm * half + jitter, Color(0.25, 0.15, 0.06, 0.55), 1.0 * _s, true)
		draw_line(mid + dir * 1.4 * _s - nrm * (half - 1.0 * _s), mid + dir * 1.4 * _s + nrm * (half - 2.2 * _s), Color(0.86, 0.64, 0.36, 0.34), 0.8 * _s, true)
	# 截面：旋转 + 压扁成椭圆，画出年轮与裂纹
	var cut := b + dir * 0.6 * _s
	draw_set_transform(cut, dir.angle(), Vector2(0.62, 1.0))
	draw_circle(Vector2.ZERO, (radius + 1.4) * _s, _ink)
	draw_circle(Vector2.ZERO, radius * _s, Color(0.90, 0.72, 0.44))
	draw_circle(Vector2.ZERO, radius * 0.78 * _s, Color(0.79, 0.58, 0.31))
	draw_circle(Vector2.ZERO, radius * 0.55 * _s, Color(0.88, 0.69, 0.41))
	draw_circle(Vector2.ZERO, radius * 0.34 * _s, Color(0.71, 0.49, 0.23))
	draw_circle(Vector2.ZERO, radius * 0.16 * _s, Color(0.56, 0.36, 0.15))
	draw_line(Vector2.ZERO, Vector2(radius * 0.86, radius * 0.2) * _s, Color(0.45, 0.28, 0.11, 0.85), 0.8 * _s, true)
	draw_arc(Vector2.ZERO, radius * 0.88 * _s, -2.4, -1.1, 6, Color(1.0, 0.90, 0.62, 0.6), 0.8 * _s, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_berry() -> void:
	# 枝条与叶片
	_ink_line(_pt(-4.0, -2.5), _pt(-1.0, -11.0), Color(0.42, 0.45, 0.20), 1.6)
	_ink_line(_pt(2.0, -3.0), _pt(3.0, -11.5), Color(0.42, 0.45, 0.20), 1.6)
	_ink_line(_pt(0.0, -8.0), _pt(8.0, -13.0), Color(0.42, 0.45, 0.20), 1.4)
	# 左叶
	var leaf_l := _pts([Vector2(-2.0, -8.5), Vector2(-12.5, -12.0), Vector2(-10.5, -5.0), Vector2(-5.0, -4.5)])
	_shape(leaf_l, Color(0.30, 0.48, 0.22))
	draw_line(_pt(-4.0, -7.5), _pt(-10.5, -9.5), Color(0.60, 0.75, 0.36), 0.9 * _s, true)
	# 右叶
	var leaf_r := _pts([Vector2(3.0, -10.5), Vector2(12.0, -15.5), Vector2(14.5, -9.5), Vector2(8.0, -6.0)])
	_shape(leaf_r, Color(0.36, 0.56, 0.26))
	draw_line(_pt(5.0, -9.8), _pt(12.0, -12.4), Color(0.68, 0.82, 0.42), 0.9 * _s, true)
	# 四颗桂果：后两颗、前两颗，每颗带暗部弧与高光。
	_berry(Vector2(-7.0, 3.0), 6.1, Color(0.92, 0.58, 0.12))
	_berry(Vector2(4.5, -1.5), 5.5, Color(0.98, 0.68, 0.18))
	_berry(Vector2(8.0, 7.0), 5.0, Color(0.88, 0.52, 0.10))
	_berry(Vector2(-0.8, 8.2), 6.4, Color(1.0, 0.73, 0.22))


func _berry(p: Vector2, radius: float, base: Color) -> void:
	var center := _pt(p.x, p.y)
	_disc(center, radius, base, 1.5)
	# 暗部（下缘弧线 + 右侧压暗）
	_arc(center, radius * 0.74, 0.28, 1.25, base.darkened(0.42), 1.9)
	draw_circle(center + Vector2(radius * 0.30, radius * 0.24) * _s, radius * 0.28 * _s, base.darkened(0.36))
	# 受光
	draw_circle(center + Vector2(-radius * 0.32, -radius * 0.36) * _s, radius * 0.52 * _s, base.lightened(0.26))
	draw_circle(center + Vector2(-radius * 0.42, -radius * 0.46) * _s, radius * 0.22 * _s, Color(1.0, 0.96, 0.80, 0.92))
	# 果蒂小点
	draw_circle(center + Vector2(0.0, -radius * 0.72) * _s, radius * 0.17 * _s, Color(0.35, 0.22, 0.08, 0.85))


func _draw_stone() -> void:
	_ellipse(_pt(0.0, 15.5), 13.5, 2.4, Color(0.0, 0.0, 0.0, 0.28))
	# 主岩体
	var body := _pts([
		Vector2(-12.0, -5.5), Vector2(-5.0, -12.0), Vector2(5.0, -11.0), Vector2(12.5, -4.0),
		Vector2(14.0, 5.0), Vector2(7.0, 12.5), Vector2(-3.0, 14.0), Vector2(-11.0, 10.0), Vector2(-15.0, 2.0),
	])
	_shape(body, Color(0.46, 0.50, 0.51))
	# 顶面亮面
	_shape(_pts([
		Vector2(-12.0, -5.5), Vector2(-5.0, -12.0), Vector2(5.0, -11.0), Vector2(10.0, -5.5),
		Vector2(2.0, -2.0), Vector2(-7.0, -2.5),
	]), Color(0.66, 0.70, 0.70))
	# 右侧暗面
	_shape(_pts([
		Vector2(10.0, -5.5), Vector2(12.5, -4.0), Vector2(14.0, 5.0), Vector2(7.0, 12.5), Vector2(2.0, 4.0), Vector2(3.0, -2.0),
	]), Color(0.36, 0.40, 0.42))
	# 左下岩面
	_shape(_pts([
		Vector2(-15.0, 2.0), Vector2(-11.0, 10.0), Vector2(-3.0, 14.0), Vector2(2.0, 4.0), Vector2(-7.0, -2.5),
	]), Color(0.38, 0.42, 0.43))
	# 棱线高光
	draw_polyline(_pts([Vector2(-10.5, -5.0), Vector2(-5.0, -10.8), Vector2(4.5, -9.9), Vector2(9.4, -5.2)]), Color(0.90, 0.93, 0.92, 0.72), 1.0 * _s, true)
	draw_line(_pt(-6.0, -2.0), _pt(1.5, -1.0), Color(0.86, 0.89, 0.88, 0.5), 0.8 * _s, true)
	# 裂纹
	draw_polyline(_pts([Vector2(1.0, -3.0), Vector2(0.0, 2.0), Vector2(2.5, 5.0), Vector2(1.0, 8.0)]), Color(0.20, 0.24, 0.26, 0.8), 1.15 * _s, true)
	draw_polyline(_pts([Vector2(7.5, -1.5), Vector2(9.0, 2.5), Vector2(7.0, 5.5)]), Color(0.20, 0.24, 0.26, 0.7), 1.0 * _s, true)
	draw_line(_pt(-5.5, 3.5), _pt(-2.5, 6.0), Color(0.20, 0.24, 0.26, 0.6), 0.9 * _s, true)
	# 青苔
	_ellipse(_pt(-8.8, 8.2), 4.2, 3.0, Color(0.40, 0.52, 0.26), 0.8)
	_ellipse(_pt(-4.6, 10.8), 2.8, 2.0, Color(0.50, 0.62, 0.30), 0.0)
	_ellipse(_pt(-9.8, 5.8), 1.6, 1.2, Color(0.62, 0.72, 0.36), 0.0)
	_ellipse(_pt(5.2, 11.4), 2.2, 1.4, Color(0.42, 0.54, 0.28), 0.0)
	# 崩落的小石片
	_shape(_pts([Vector2(11.0, 12.5), Vector2(15.5, 10.5), Vector2(16.0, 14.5), Vector2(12.5, 16.0)]), Color(0.56, 0.60, 0.60))


func _draw_fiber() -> void:
	# 一束拧成股的葛麻：多股草茎在腰部扎紧，腰下散开。
	var tops := [-12.0, -7.5, -2.5, 2.5, 7.5, 12.0]
	var bottoms := [-10.5, -6.5, -2.0, 2.5, 7.0, 11.0]
	var cols := [
		Color(0.30, 0.46, 0.20), Color(0.42, 0.60, 0.26), Color(0.36, 0.53, 0.22),
		Color(0.48, 0.66, 0.30), Color(0.34, 0.50, 0.22), Color(0.44, 0.61, 0.27),
	]
	for i in tops.size():
		var top_x: float = tops[i]
		var bottom_x: float = bottoms[i]
		var waist := Vector2(lerpf(top_x, bottom_x, 0.55) * 0.52, 1.0)
		var p_top := _pt(top_x, -15.0 - float(i % 2) * 1.2)
		var p_waist := _pt(waist.x, waist.y)
		var p_bottom := _pt(bottom_x, 15.0 + float(i % 3) * 0.8)
		var col: Color = cols[i]
		# 拧股：分两段，上段略亮下段略暗，接缝处加一点亮色表示螺旋。
		draw_line(p_top, p_waist, _ink, 4.2 * _s, true)
		draw_line(p_waist, p_bottom, _ink, 4.2 * _s, true)
		draw_line(p_top, p_waist, col.lightened(0.12), 2.3 * _s, true)
		draw_line(p_waist, p_bottom, col.darkened(0.10), 2.3 * _s, true)
		draw_circle(p_waist, 1.5 * _s, col.lightened(0.18))
		draw_line(p_top.lerp(p_waist, 0.35), p_top.lerp(p_waist, 0.62), Color(0.86, 0.90, 0.58, 0.55), 0.8 * _s, true)
		draw_line(p_waist.lerp(p_bottom, 0.28), p_waist.lerp(p_bottom, 0.52), Color(0.12, 0.20, 0.08, 0.42), 0.8 * _s, true)
	# 顶部两根散开的叶尖
	_ink_polyline(_pts([Vector2(-12.0, -15.0), Vector2(-15.5, -17.0), Vector2(-16.0, -13.0)]), Color(0.52, 0.68, 0.30), 1.5)
	_ink_polyline(_pts([Vector2(12.0, -15.5), Vector2(15.5, -17.5), Vector2(16.0, -13.5)]), Color(0.56, 0.70, 0.32), 1.5)
	# 扎带
	_ink_line(_pt(-8.0, 0.2), _pt(8.0, 2.4), Color(0.70, 0.52, 0.26), 3.2)
	draw_line(_pt(-7.0, 2.0), _pt(7.4, 4.0), Color(0.50, 0.35, 0.15), 1.0 * _s, true)
	# 绳结与两条垂下的带尾
	_disc(_pt(6.6, 2.6), 2.3, Color(0.78, 0.60, 0.32), 1.2)
	_ink_polyline(_pts([Vector2(7.4, 3.6), Vector2(10.6, 7.6), Vector2(9.4, 10.2)]), Color(0.66, 0.48, 0.22), 1.5)
	_ink_polyline(_pts([Vector2(6.0, 4.2), Vector2(6.4, 8.0), Vector2(4.8, 10.0)]), Color(0.60, 0.44, 0.20), 1.3)


func _draw_herb() -> void:
	# 祝余：韭状丛生草叶 + 淡金花穗。
	_blade(Vector2(0.0, 15.0), Vector2(-7.0, 3.0), Vector2(-14.0, -2.0), 5.6, Color(0.30, 0.46, 0.20), Color(0.62, 0.76, 0.38))
	_blade(Vector2(0.0, 15.0), Vector2(7.0, 4.0), Vector2(14.0, 0.0), 5.6, Color(0.36, 0.54, 0.24), Color(0.66, 0.80, 0.40))
	_blade(Vector2(0.0, 15.0), Vector2(-3.0, 0.0), Vector2(-8.5, -12.0), 5.0, Color(0.34, 0.52, 0.23), Color(0.64, 0.78, 0.38))
	_blade(Vector2(0.0, 15.0), Vector2(3.0, 0.0), Vector2(8.5, -12.0), 5.0, Color(0.40, 0.58, 0.27), Color(0.70, 0.84, 0.42))
	_blade(Vector2(0.0, 15.0), Vector2(0.0, 0.0), Vector2(0.0, -14.0), 4.8, Color(0.44, 0.62, 0.29), Color(0.74, 0.86, 0.46))
	# 花茎
	_ink_line(_pt(0.0, 2.0), _pt(-4.0, -8.5), Color(0.38, 0.55, 0.25), 1.8)
	_ink_line(_pt(0.0, 2.0), _pt(4.5, -10.0), Color(0.40, 0.58, 0.27), 1.8)
	_ink_line(_pt(0.0, 2.0), _pt(0.0, -6.0), Color(0.42, 0.60, 0.28), 1.8)
	# 三朵淡金花
	_flower(_pt(-5.2, -11.6), 3.6)
	_flower(_pt(5.2, -13.2), 3.9)
	_flower(_pt(0.4, -7.2), 3.1)
	# 花苞
	_disc(_pt(0.0, -17.0), 1.7, Color(1.0, 0.90, 0.58), 1.0)
	draw_circle(_pt(-0.4, -17.4), 0.7 * _s, Color(1.0, 0.98, 0.86))


func _draw_flint() -> void:
	# 后方小燧石片
	_shape(_pts([Vector2(-13.0, 3.0), Vector2(-9.0, -7.0), Vector2(-2.0, -3.0), Vector2(-4.0, 8.0), Vector2(-11.0, 9.5)]), Color(0.25, 0.29, 0.37))
	_shape(_pts([Vector2(-13.0, 3.0), Vector2(-9.0, -7.0), Vector2(-2.0, -3.0), Vector2(-7.0, -0.5)]), Color(0.40, 0.46, 0.57))
	# 主燧石
	var body := _pts([
		Vector2(-3.0, -16.0), Vector2(6.5, -11.5), Vector2(13.0, -3.0), Vector2(12.0, 8.0),
		Vector2(2.5, 14.0), Vector2(-8.0, 10.0), Vector2(-12.0, 1.0), Vector2(-9.0, -8.0),
	])
	_shape(body, Color(0.22, 0.26, 0.34))
	# 受光面（左上）
	_shape(_pts([
		Vector2(-9.0, -8.0), Vector2(-3.0, -16.0), Vector2(6.5, -11.5), Vector2(1.0, -3.0), Vector2(-7.0, -1.5),
	]), Color(0.46, 0.54, 0.66))
	# 中面
	_shape(_pts([
		Vector2(6.5, -11.5), Vector2(13.0, -3.0), Vector2(12.0, 8.0), Vector2(3.0, 3.5), Vector2(1.0, -3.0),
	]), Color(0.31, 0.37, 0.47))
	# 暗面
	_shape(_pts([
		Vector2(3.0, 3.5), Vector2(12.0, 8.0), Vector2(2.5, 14.0), Vector2(-8.0, 10.0), Vector2(-3.0, 4.5),
	]), Color(0.17, 0.21, 0.28))
	# 贝壳状断口纹与刃口高光
	draw_polyline(_pts([Vector2(-9.0, -8.0), Vector2(-3.0, -16.0), Vector2(6.5, -11.5)]), Color(0.92, 0.96, 1.0, 0.80), 1.15 * _s, true)
	draw_polyline(_pts([Vector2(-7.0, -1.5), Vector2(-2.5, -6.0), Vector2(1.0, -3.0)]), Color(0.80, 0.87, 0.96, 0.55), 0.9 * _s, true)
	draw_polyline(_pts([Vector2(-6.5, 1.5), Vector2(-4.0, 5.0), Vector2(-1.0, 4.0)]), Color(0.10, 0.13, 0.20, 0.75), 1.0 * _s, true)
	draw_line(_pt(4.5, -4.0), _pt(8.0, 1.0), Color(0.10, 0.13, 0.20, 0.65), 0.9 * _s, true)
	# 火星（四角星）与光晕
	draw_circle(_pt(9.5, -10.5), 6.4 * _s, Color(1.0, 0.86, 0.45, 0.16))
	var star := PackedVector2Array()
	var center := _pt(9.5, -10.5)
	for i in 8:
		var a := float(i) * TAU / 8.0 - PI * 0.5
		var r := (5.2 if i % 2 == 0 else 1.35) * _s
		star.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(star, Color(1.0, 0.90, 0.56))
	draw_circle(center, 1.5 * _s, Color(1.0, 0.98, 0.86))
	draw_circle(_pt(-13.5, -12.0), 1.15 * _s, Color(1.0, 0.88, 0.50, 0.9))


func _draw_copper() -> void:
	# 岩石基体
	var body := _pts([
		Vector2(-14.0, 3.0), Vector2(-10.0, -7.0), Vector2(-1.0, -12.0), Vector2(8.0, -10.0),
		Vector2(14.0, -2.0), Vector2(13.0, 8.0), Vector2(4.0, 14.0), Vector2(-7.0, 13.0),
	])
	_shape(body, Color(0.29, 0.30, 0.32))
	_shape(_pts([
		Vector2(-10.0, -7.0), Vector2(-1.0, -12.0), Vector2(8.0, -10.0), Vector2(4.0, -3.0), Vector2(-6.0, -1.5),
	]), Color(0.44, 0.45, 0.47))
	_shape(_pts([
		Vector2(8.0, -10.0), Vector2(14.0, -2.0), Vector2(13.0, 8.0), Vector2(4.0, 14.0), Vector2(5.0, 4.0), Vector2(4.0, -3.0),
	]), Color(0.24, 0.25, 0.27))
	_shape(_pts([
		Vector2(-14.0, 3.0), Vector2(-7.0, 13.0), Vector2(4.0, 14.0), Vector2(5.0, 4.0), Vector2(-6.0, -1.5),
	]), Color(0.34, 0.35, 0.36))
	# 岩面高光棱
	draw_polyline(_pts([Vector2(-9.0, -6.5), Vector2(-1.0, -10.9), Vector2(7.0, -9.0)]), Color(0.70, 0.72, 0.74, 0.62), 0.9 * _s, true)
	# 铜矿脉：三块橙铜矿体
	_shape(_pts([
		Vector2(-9.5, 1.5), Vector2(-4.5, -4.5), Vector2(1.5, -1.0), Vector2(1.0, 5.0), Vector2(-4.0, 7.0), Vector2(-8.5, 5.0),
	]), Color(0.86, 0.46, 0.15))
	_shape(_pts([
		Vector2(-4.5, -4.5), Vector2(1.5, -1.0), Vector2(-0.5, 1.5), Vector2(-5.5, 0.2),
	]), Color(1.0, 0.68, 0.30))
	_shape(_pts([
		Vector2(-0.5, 1.5), Vector2(1.0, 5.0), Vector2(-4.0, 7.0), Vector2(-8.5, 5.0), Vector2(-5.5, 0.2),
	]), Color(0.62, 0.29, 0.08))
	var nugget := _pts([Vector2(6.5, -6.5), Vector2(11.0, -3.0), Vector2(10.2, 2.0), Vector2(5.6, 3.0), Vector2(4.0, -1.5)])
	_shape(nugget, Color(0.92, 0.53, 0.19))
	_shape(_pts([Vector2(6.5, -6.5), Vector2(11.0, -3.0), Vector2(7.0, -1.0), Vector2(4.0, -1.5)]), Color(1.0, 0.73, 0.36))
	_shape(_pts([Vector2(-11.5, 8.0), Vector2(-7.5, 6.0), Vector2(-5.0, 9.0), Vector2(-8.0, 11.5)]), Color(0.84, 0.44, 0.13))
	# 铜面高光点
	draw_circle(_pt(-3.0, -1.5), 1.3 * _s, Color(1.0, 0.88, 0.60, 0.95))
	draw_circle(_pt(8.2, -3.8), 1.05 * _s, Color(1.0, 0.90, 0.66, 0.9))
	draw_circle(_pt(-8.0, 8.0), 0.9 * _s, Color(1.0, 0.84, 0.52, 0.85))
	# 青蓝矿脉（带辉光的三层线）
	var veins := [
		[Vector2(-7.0, -8.5), Vector2(-3.2, -6.0), Vector2(-5.0, -2.6), Vector2(-1.5, 0.4)],
		[Vector2(8.5, 4.2), Vector2(10.4, 7.0), Vector2(7.4, 10.2)],
		[Vector2(-11.0, -1.0), Vector2(-8.0, -1.5), Vector2(-6.0, -3.0)],
	]
	for vein in veins:
		var coords: Array = vein
		var pts := PackedVector2Array()
		for rp in coords:
			var v: Vector2 = rp
			pts.append(_pt(v.x, v.y))
		draw_polyline(pts, Color(0.24, 0.78, 1.0, 0.28), 5.0 * _s, true)
		draw_polyline(pts, Color(0.40, 0.90, 1.0, 0.80), 2.4 * _s, true)
		draw_polyline(pts, Color(0.86, 1.0, 1.0, 0.98), 0.95 * _s, true)
	# 青色晶点
	for cpos in [Vector2(-6.6, -8.4), Vector2(8.8, 4.4), Vector2(-11.0, -1.0)]:
		var cv: Vector2 = cpos
		draw_circle(_pt(cv.x, cv.y), 3.4 * _s, Color(0.35, 0.9, 1.0, 0.28))
		draw_circle(_pt(cv.x, cv.y), 1.4 * _s, Color(0.90, 1.0, 1.0, 0.95))


# ============================================================================
# 工具字形（预留，不显示在物品槽）
# ============================================================================

func _draw_axe() -> void:
	# 木柄
	_ink_line(_pt(-13.0, 16.0), _pt(6.0, -13.0), Color(0.56, 0.37, 0.17), 3.6)
	draw_line(_pt(-12.0, 14.0), _pt(4.0, -10.5), Color(0.80, 0.58, 0.30), 0.9 * _s, true)
	# 握把皮绳
	for i in 3:
		var t := 0.08 + float(i) * 0.07
		var p := _pt(-13.0, 16.0).lerp(_pt(6.0, -13.0), t)
		draw_line(p + Vector2(-2.0, -2.4) * _s, p + Vector2(2.0, 2.4) * _s, Color(0.24, 0.15, 0.07), 1.3 * _s, true)
	# 斧头
	_shape(_pts([
		Vector2(1.5, -13.0), Vector2(7.5, -17.5), Vector2(15.0, -14.5), Vector2(18.0, -7.0),
		Vector2(14.5, -2.0), Vector2(8.5, -3.5), Vector2(4.0, -8.5),
	]), Color(0.56, 0.62, 0.68))
	_shape(_pts([
		Vector2(15.0, -14.5), Vector2(18.0, -7.0), Vector2(14.5, -2.0), Vector2(12.0, -7.0),
	]), Color(0.82, 0.87, 0.92))
	draw_polyline(_pts([Vector2(7.5, -17.5), Vector2(15.0, -14.5), Vector2(18.0, -7.0)]), Color(0.95, 0.98, 1.0, 0.85), 1.0 * _s, true)
	draw_line(_pt(3.5, -11.0), _pt(7.0, -13.5), Color(0.28, 0.32, 0.38), 1.6 * _s, true)


func _draw_pickaxe() -> void:
	_ink_line(_pt(-13.0, 16.0), _pt(6.0, -12.0), Color(0.56, 0.37, 0.17), 3.6)
	draw_line(_pt(-12.0, 14.0), _pt(4.5, -10.0), Color(0.80, 0.58, 0.30), 0.9 * _s, true)
	for i in 3:
		var t := 0.08 + float(i) * 0.07
		var p := _pt(-13.0, 16.0).lerp(_pt(6.0, -12.0), t)
		draw_line(p + Vector2(-2.0, -2.4) * _s, p + Vector2(2.0, 2.4) * _s, Color(0.24, 0.15, 0.07), 1.3 * _s, true)
	# 双头镐
	_shape(_pts([
		Vector2(-2.0, -18.0), Vector2(4.0, -17.5), Vector2(12.0, -12.0), Vector2(19.0, -5.0),
		Vector2(12.5, -6.0), Vector2(6.0, -10.0), Vector2(1.0, -13.0),
	]), Color(0.58, 0.64, 0.70))
	_shape(_pts([
		Vector2(-2.0, -18.0), Vector2(4.0, -17.5), Vector2(8.0, -14.5), Vector2(2.0, -15.5),
	]), Color(0.82, 0.87, 0.92))
	draw_polyline(_pts([Vector2(-2.0, -18.0), Vector2(4.0, -17.5), Vector2(12.0, -12.0), Vector2(19.0, -5.0)]), Color(0.95, 0.98, 1.0, 0.85), 1.0 * _s, true)
	# 镐头木楔
	_shape(_pts([Vector2(2.5, -15.5), Vector2(8.0, -12.5), Vector2(6.5, -9.0), Vector2(2.0, -10.5)]), Color(0.50, 0.34, 0.16))


func _draw_spear() -> void:
	# 长矛杆
	_ink_line(_pt(-14.0, 16.0), _pt(5.0, -10.0), Color(0.56, 0.37, 0.17), 2.9)
	draw_line(_pt(-13.0, 14.0), _pt(3.0, -7.5), Color(0.80, 0.58, 0.30), 0.8 * _s, true)
	# 矛头（叶形）
	_shape(_pts([
		Vector2(4.0, -8.0), Vector2(5.5, -13.5), Vector2(10.0, -16.0), Vector2(15.5, -19.0),
		Vector2(13.0, -12.5), Vector2(10.5, -7.5), Vector2(7.5, -6.5),
	]), Color(0.57, 0.63, 0.69))
	_shape(_pts([
		Vector2(5.5, -13.5), Vector2(15.5, -19.0), Vector2(13.0, -12.5), Vector2(9.0, -11.0),
	]), Color(0.82, 0.87, 0.93))
	draw_line(_pt(7.0, -9.0), _pt(14.0, -17.2), Color(0.96, 0.98, 1.0, 0.8), 0.9 * _s, true)
	# 矛头绑绳
	for i in 3:
		var p := _pt(4.5, -8.8).lerp(_pt(7.0, -6.5), float(i) * 0.4)
		draw_line(p + Vector2(-2.2, 1.8) * _s, p + Vector2(2.4, 0.2) * _s, Color(0.58, 0.28, 0.16), 1.5 * _s, true)
	draw_line(_pt(5.0, -9.2), _pt(0.0, -5.0), Color(0.74, 0.28, 0.20), 2.0 * _s, true)
	draw_line(_pt(0.0, -5.0), _pt(-2.5, -1.5), Color(0.64, 0.22, 0.16), 1.2 * _s, true)


func _draw_sword() -> void:
	# 剑柄与配重
	_ink_line(_pt(-9.0, 9.5), _pt(-2.0, 2.5), Color(0.34, 0.22, 0.12), 3.2)
	for i in 3:
		var p := _pt(-8.0, 8.5).lerp(_pt(-3.0, 3.5), float(i) * 0.34)
		draw_line(p + Vector2(-1.6, 1.9) * _s, p + Vector2(1.5, -1.2) * _s, Color(0.62, 0.42, 0.20), 0.9 * _s, true)
	var guard := _pts([Vector2(-5.6, 1.6), Vector2(-1.0, 6.2), Vector2(6.6, -1.8), Vector2(2.2, -6.2)])
	_shape(guard, Color(0.80, 0.64, 0.30))
	_shape(_pts([Vector2(0.2, -1.4), Vector2(2.2, -6.2), Vector2(5.2, -3.2), Vector2(2.6, 0.2)]), Color(1.0, 0.86, 0.48))
	_disc(_pt(-9.6, 10.0), 2.3, Color(0.82, 0.66, 0.32), 1.2)
	# 剑身
	_shape(_pts([
		Vector2(1.0, -0.6), Vector2(4.2, -1.8), Vector2(15.0, -13.8), Vector2(18.5, -19.0),
		Vector2(12.6, -15.4), Vector2(0.2, -3.2),
	]), Color(0.60, 0.66, 0.72))
	_shape(_pts([
		Vector2(1.0, -0.6), Vector2(4.2, -1.8), Vector2(15.0, -13.8), Vector2(18.5, -19.0), Vector2(9.0, -9.4),
	]), Color(0.84, 0.89, 0.94))
	draw_line(_pt(2.2, -1.6), _pt(16.9, -17.0), Color(0.98, 1.0, 1.0, 0.8), 0.9 * _s, true)
	draw_line(_pt(-0.2, -2.2), _pt(12.4, -16.0), Color(0.30, 0.36, 0.43, 0.7), 0.9 * _s, true)
