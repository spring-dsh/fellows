class_name HudBars
extends Control

## 左下角四条生存条：生命（接 Player.health）/ 体力 / 饥饿 / 水分。
## 圆形徽章图标 + 名称 + 圆角渐变槽 + 竖直渐变填充 + 细金描边 + 右对齐数值。
## 全部用 _draw() 程序化绘制；只有 set_values() 数值真正变化时才重绘。

const TRACK_TOP := Color(0.020, 0.028, 0.024, 0.92)
const TRACK_BOTTOM := Color(0.075, 0.092, 0.074, 0.90)
const TRACK_BORDER := Color(0.63, 0.55, 0.37, 0.70)
const LABEL_COLOR := Color(0.92, 0.90, 0.80, 0.97)
const VALUE_COLOR := Color(0.97, 0.94, 0.82, 0.97)
const VALUE_LOW := Color(1.0, 0.58, 0.42, 0.98)

var health: float = 120.0
var health_max: float = 120.0
var stamina: float = 95.0
var stamina_max: float = 100.0
var hunger: float = 80.0
var hunger_max: float = 100.0
var thirst: float = 70.0
var thirst_max: float = 100.0

var _font: SystemFont


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray([
		"Noto Sans CJK SC", "Noto Sans SC", "Microsoft YaHei", "PingFang SC", "WenQuanYi Micro Hei", "sans-serif",
	])
	_font.font_weight = 400


func set_values(p_health: float, p_health_max: float, p_stamina: float, p_stamina_max: float, p_hunger: float, p_hunger_max: float, p_thirst: float, p_thirst_max: float) -> void:
	if absf(health - p_health) < 0.01 and absf(health_max - p_health_max) < 0.01 \
		and absf(stamina - p_stamina) < 0.01 and absf(stamina_max - p_stamina_max) < 0.01 \
		and absf(hunger - p_hunger) < 0.01 and absf(hunger_max - p_hunger_max) < 0.01 \
		and absf(thirst - p_thirst) < 0.01 and absf(thirst_max - p_thirst_max) < 0.01:
		return
	health = p_health
	health_max = p_health_max
	stamina = p_stamina
	stamina_max = p_stamina_max
	hunger = p_hunger
	hunger_max = p_hunger_max
	thirst = p_thirst
	thirst_max = p_thirst_max
	queue_redraw()


func _draw() -> void:
	var rows := [
		{"name": "生命", "v": health, "max": health_max, "color": Color(0.86, 0.26, 0.20), "icon": 0},
		{"name": "体力", "v": stamina, "max": stamina_max, "color": Color(0.78, 0.76, 0.25), "icon": 1},
		{"name": "饥饿", "v": hunger, "max": hunger_max, "color": Color(0.88, 0.52, 0.18), "icon": 2},
		{"name": "水分", "v": thirst, "max": thirst_max, "color": Color(0.22, 0.52, 0.82), "icon": 3},
	]
	var row_h := size.y / float(rows.size())
	var font := _font if _font != null else ThemeDB.fallback_font
	var badge_r := 11.5
	var value_w := 50.0
	var bar_x := 62.0
	var bar_w := size.x - bar_x - value_w - 6.0
	var bar_h := 12.0
	for i in rows.size():
		var row: Dictionary = rows[i]
		var cy := row_h * (float(i) + 0.5)
		var icol: Color = row["color"]
		# 圆形徽章 + 图标
		var badge := Rect2(1.0, cy - badge_r, badge_r * 2.0, badge_r * 2.0)
		_draw_badge(badge, icol)
		_draw_icon(int(row["icon"]), badge.position + badge.size * 0.5, icol, 0.80)
		# 名称（带 1px 投影）
		var name := String(row["name"])
		var name_pos := Vector2(30.0, cy + 4.5)
		draw_string(font, name_pos + Vector2(0.0, 1.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.0, 0.0, 0.0, 0.55))
		draw_string(font, name_pos, name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, LABEL_COLOR)
		# 槽与填充
		var bar_rect := Rect2(bar_x, cy - bar_h * 0.5, bar_w, bar_h)
		var ratio := clampf(float(row["v"]) / maxf(float(row["max"]), 1.0), 0.0, 1.0)
		_draw_bar(bar_rect, ratio, icol)
		# 数值（右对齐；过低时暖红提醒）
		var txt := "%d/%d" % [int(round(float(row["v"]))), int(round(float(row["max"])))]
		var vcol := VALUE_LOW if ratio < 0.25 else VALUE_COLOR
		var vpos := Vector2(size.x - 4.0 - value_w, cy + 4.5)
		draw_string(font, vpos + Vector2(0.0, 1.0), txt, HORIZONTAL_ALIGNMENT_RIGHT, value_w, 12, Color(0.0, 0.0, 0.0, 0.55))
		draw_string(font, vpos, txt, HORIZONTAL_ALIGNMENT_RIGHT, value_w, 12, vcol)


# ============================================================================
# 条与徽章
# ============================================================================

func _draw_badge(rect: Rect2, col: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.030, 0.026, 0.94)
	style.border_color = col.lightened(0.24).lerp(Color(1.0, 0.92, 0.72), 0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(rect.size.x * 0.5))
	style.anti_aliasing = true
	draw_style_box(style, rect)
	# 左上内高光，让徽章像一枚小铜扣
	draw_arc(rect.position + rect.size * 0.5, rect.size.x * 0.5 - 2.6, PI * 1.06, PI * 1.58, 9, Color(1.0, 0.96, 0.80, 0.32), 1.0, true)


func _draw_bar(rect: Rect2, ratio: float, col: Color) -> void:
	_draw_round_rect(rect, 4.5, TRACK_TOP, TRACK_BOTTOM)
	# 槽内顶部内阴影
	draw_line(Vector2(rect.position.x + 4.0, rect.position.y + 1.6), Vector2(rect.position.x + rect.size.x - 4.0, rect.position.y + 1.6),
		Color(0.0, 0.0, 0.0, 0.42), 1.0, true)
	if ratio > 0.002:
		var inset := 1.6
		var fill_rect := Rect2(
			rect.position.x + inset,
			rect.position.y + inset,
			maxf((rect.size.x - inset * 2.0) * ratio, 3.4),
			rect.size.y - inset * 2.0)
		var top := col.lightened(0.36)
		var bottom := col.darkened(0.12)
		_draw_round_rect(fill_rect, 3.0, top, bottom)
		# 上缘高光
		if fill_rect.size.x > 7.0:
			draw_line(
				Vector2(fill_rect.position.x + 3.0, fill_rect.position.y + 1.3),
				Vector2(fill_rect.end.x - 3.0, fill_rect.position.y + 1.3),
				Color(1.0, 1.0, 1.0, 0.34), 1.0, true)
		# 下缘暗边
		draw_line(
			Vector2(fill_rect.position.x + 2.5, fill_rect.end.y - 1.4),
			Vector2(fill_rect.end.x - 2.5, fill_rect.end.y - 1.4),
			Color(0.0, 0.0, 0.0, 0.24), 1.0, true)
		# 末端高光条与亮点
		if fill_rect.size.x > 9.0:
			draw_line(
				Vector2(fill_rect.end.x - 2.6, fill_rect.position.y + 2.4),
				Vector2(fill_rect.end.x - 2.6, fill_rect.end.y - 2.4),
				Color(1.0, 1.0, 1.0, 0.22), 1.2, true)
			draw_circle(Vector2(fill_rect.end.x - 3.4, fill_rect.position.y + 3.0), 1.0, Color(1.0, 1.0, 1.0, 0.55))
	# 25% 刻度
	for i in range(1, 4):
		var tx := rect.position.x + rect.size.x * float(i) * 0.25
		draw_line(Vector2(tx, rect.position.y + 2.2), Vector2(tx, rect.end.y - 2.2), Color(0.0, 0.0, 0.0, 0.42), 1.0, true)
		draw_line(Vector2(tx + 1.0, rect.position.y + 2.4), Vector2(tx + 1.0, rect.end.y - 2.4), Color(1.0, 0.95, 0.80, 0.10), 1.0, true)
	# 外描边（覆盖在填充之上）
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	border.border_color = TRACK_BORDER
	border.set_border_width_all(1)
	border.set_corner_radius_all(4)
	border.anti_aliasing = true
	draw_style_box(border, rect)
	# 上方一条极细的暖色高光，呼应面板金边
	draw_line(Vector2(rect.position.x + 5.0, rect.position.y + 0.6), Vector2(rect.end.x - 5.0, rect.position.y + 0.6),
		Color(1.0, 0.92, 0.70, 0.18), 1.0, true)


func _draw_round_rect(rect: Rect2, radius: float, top: Color, bottom: Color) -> void:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	if r <= 0.01:
		pts = PackedVector2Array([
			rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
		])
		cols = PackedColorArray([top, top, bottom, bottom])
		draw_polygon(pts, cols)
		return
	var seg := 5
	var corners := [
		[Vector2(rect.end.x - r, rect.position.y + r), -PI * 0.5, 0.0],
		[Vector2(rect.end.x - r, rect.end.y - r), 0.0, PI * 0.5],
		[Vector2(rect.position.x + r, rect.end.y - r), PI * 0.5, PI],
		[Vector2(rect.position.x + r, rect.position.y + r), PI, PI * 1.5],
	]
	for corner in corners:
		var center: Vector2 = corner[0]
		var a0: float = corner[1]
		var a1: float = corner[2]
		for i in seg + 1:
			var a := lerpf(a0, a1, float(i) / float(seg))
			var p := center + Vector2(cos(a), sin(a)) * r
			pts.append(p)
			var t := clampf((p.y - rect.position.y) / maxf(rect.size.y, 0.001), 0.0, 1.0)
			cols.append(top.lerp(bottom, t))
	draw_polygon(pts, cols)


# ============================================================================
# 徽章内图标（在原 40×40 坐标设计基础上缩放）
# ============================================================================

func _draw_icon(kind: int, c: Vector2, col: Color, s: float) -> void:
	var main := col.lightened(0.30)
	var ink := Color(0.030, 0.032, 0.028, 0.92)
	match kind:
		0:
			# 心形：暗色外轮廓 + 渐变般的亮面
			draw_circle(c + Vector2(-3.7, -2.7) * s, 4.8 * s, ink)
			draw_circle(c + Vector2(3.7, -2.7) * s, 4.8 * s, ink)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-8.3, -0.2) * s, c + Vector2(8.3, -0.2) * s, c + Vector2(0.0, 8.7) * s,
			]), ink)
			draw_circle(c + Vector2(-3.6, -2.6) * s, 3.9 * s, main)
			draw_circle(c + Vector2(3.6, -2.6) * s, 3.9 * s, main)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-7.2, -0.3) * s, c + Vector2(7.2, -0.3) * s, c + Vector2(0.0, 7.6) * s,
			]), main)
			draw_circle(c + Vector2(-4.1, -3.7) * s, 1.45 * s, Color(1.0, 0.92, 0.88, 0.55))
			draw_circle(c + Vector2(2.8, -2.9) * s, 0.9 * s, Color(0.55, 0.10, 0.08, 0.35))
		1:
			# 闪电
			var bolt := PackedVector2Array([
				Vector2(1.6, -8.7), Vector2(-5.8, 0.9), Vector2(-0.6, 0.9),
				Vector2(-2.1, 8.7), Vector2(5.8, -1.6), Vector2(0.4, -1.6),
			])
			var bolt_outline := PackedVector2Array()
			for p in bolt:
				bolt_outline.append(c + p * 1.15 * s)
			draw_colored_polygon(bolt_outline, ink)
			var bolt_pts := PackedVector2Array()
			for p in bolt:
				bolt_pts.append(c + p * s)
			draw_colored_polygon(bolt_pts, main)
			draw_line(c + Vector2(-4.2, -0.2) * s, c + Vector2(-0.8, -0.2) * s, Color(1.0, 1.0, 0.86, 0.55), 1.2 * s, true)
			draw_line(c + Vector2(0.4, 1.2) * s, c + Vector2(-1.2, 5.2) * s, Color(0.38, 0.34, 0.05, 0.35), 1.0 * s, true)
		2:
			# 肉腿（饥饿）
			draw_line(c + Vector2(2.2, 2.2) * s, c + Vector2(7.6, 7.6) * s, ink, 4.8 * s, true)
			draw_line(c + Vector2(2.2, 2.0) * s, c + Vector2(7.2, 7.2) * s, Color(0.90, 0.84, 0.70), 2.8 * s, true)
			draw_circle(c + Vector2(9.0, 8.6) * s, 3.4 * s, ink)
			draw_circle(c + Vector2(8.6, 8.2) * s, 2.4 * s, Color(0.94, 0.90, 0.80))
			draw_circle(c + Vector2(-2.2, -1.6) * s, 7.4 * s, ink)
			draw_circle(c + Vector2(-2.2, -1.6) * s, 6.0 * s, main)
			draw_circle(c + Vector2(-4.2, -3.6) * s, 2.2 * s, Color(1.0, 0.97, 0.86, 0.45))
			draw_arc(c + Vector2(-2.2, -1.6) * s, 4.4 * s, 0.25, 1.2, 8, Color(0.48, 0.22, 0.05, 0.42), 1.3 * s, true)
		3:
			# 水滴
			draw_circle(c + Vector2(0.0, 2.4) * s, 5.9 * s, ink)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -9.8) * s, c + Vector2(6.0, 1.0) * s, c + Vector2(-6.0, 1.0) * s,
			]), ink)
			draw_circle(c + Vector2(0.0, 2.2) * s, 4.8 * s, main)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -7.8) * s, c + Vector2(4.7, 0.6) * s, c + Vector2(-4.7, 0.6) * s,
			]), main)
			draw_circle(c + Vector2(-2.1, 1.2) * s, 1.7 * s, Color(1.0, 1.0, 1.0, 0.55))
			draw_circle(c + Vector2(-2.4, 0.7) * s, 0.8 * s, Color(1.0, 1.0, 1.0, 0.85))
			draw_arc(c + Vector2(0.0, 2.2) * s, 3.7 * s, 0.35, 1.35, 8, Color(0.10, 0.26, 0.46, 0.45), 1.2 * s, true)
