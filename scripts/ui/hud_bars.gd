class_name HudBars
extends Control

## 左下角四条生存条：生命（接 Player.health）/ 体力 / 饥饿 / 水分。
## 程序化图标 + 半透明底槽 + 细描边 + 数值文本，全部用 _draw() 绘制。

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
		{"name": "生命", "v": health, "max": health_max, "color": Color(0.82, 0.28, 0.22), "icon": 0},
		{"name": "体力", "v": stamina, "max": stamina_max, "color": Color(0.76, 0.74, 0.28), "icon": 1},
		{"name": "饥饿", "v": hunger, "max": hunger_max, "color": Color(0.84, 0.52, 0.22), "icon": 2},
		{"name": "水分", "v": thirst, "max": thirst_max, "color": Color(0.28, 0.56, 0.82), "icon": 3},
	]
	var row_h := size.y / float(rows.size())
	var font := _font if _font != null else ThemeDB.fallback_font
	for i in rows.size():
		var row: Dictionary = rows[i]
		var cy := row_h * (float(i) + 0.5)
		var icol := row["color"] as Color
		# 图标
		_draw_icon(int(row["icon"]), Vector2(9.0, cy), icol, font)
		# 名称
		draw_string(font, Vector2(24.0, cy + 5.0), String(row["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.90, 0.92, 0.86, 0.95))
		# 条槽
		var bar_x := 58.0
		var bar_w := size.x - bar_x - 58.0
		var bar_h := 10.0
		var bar_rect := Rect2(bar_x, cy - bar_h * 0.5, bar_w, bar_h)
		var bg_style := StyleBoxFlat.new()
		bg_style.bg_color = Color(0.03, 0.05, 0.05, 0.78)
		bg_style.border_color = Color(0.62, 0.60, 0.48, 0.50)
		bg_style.set_border_width_all(1)
		bg_style.set_corner_radius_all(3)
		draw_style_box(bg_style, bar_rect)
		var ratio := clampf(float(row["v"]) / maxf(float(row["max"]), 1.0), 0.0, 1.0)
		if ratio > 0.001:
			var fill_style := StyleBoxFlat.new()
			fill_style.bg_color = icol
			fill_style.set_corner_radius_all(2)
			var fill_rect := Rect2(bar_x + 1.5, cy - bar_h * 0.5 + 1.5, maxf((bar_w - 3.0) * ratio, 2.0), bar_h - 3.0)
			draw_style_box(fill_style, fill_rect)
			# 高光细线
			draw_line(Vector2(fill_rect.position.x + 2.0, fill_rect.position.y + 1.0),
				Vector2(fill_rect.position.x + fill_rect.size.x - 2.0, fill_rect.position.y + 1.0),
				Color(1.0, 1.0, 1.0, 0.22), 1.0, true)
		# 数值
		var txt := "%d/%d" % [int(round(float(row["v"]))), int(round(float(row["max"])))]
		draw_string(font, Vector2(size.x - 54.0, cy + 5.0), txt, HORIZONTAL_ALIGNMENT_RIGHT, 52.0, 12, Color(0.94, 0.94, 0.88, 0.95))


func _draw_icon(kind: int, c: Vector2, col: Color, _font: Font) -> void:
	match kind:
		0:
			# 心形
			draw_circle(c + Vector2(-3.6, -2.6), 4.2, col)
			draw_circle(c + Vector2(3.6, -2.6), 4.2, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-7.4, -0.4), c + Vector2(7.4, -0.4), c + Vector2(0.0, 7.8),
			]), col)
			draw_circle(c + Vector2(-4.0, -3.4), 1.3, Color(1.0, 1.0, 1.0, 0.35))
		1:
			# 闪电
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(1.5, -8.5), c + Vector2(-5.5, 1.0), c + Vector2(-0.5, 1.0),
				c + Vector2(-2.0, 8.5), c + Vector2(5.5, -1.5), c + Vector2(0.4, -1.5),
			]), col)
		2:
			# 肉 / 麦穗（饥饿）
			draw_circle(c + Vector2(-2.2, -1.6), 6.2, col)
			draw_circle(c + Vector2(-4.4, -3.6), 2.0, Color(1.0, 1.0, 1.0, 0.30))
			draw_line(c + Vector2(2.4, 2.4), c + Vector2(8.0, 7.6), Color(0.88, 0.82, 0.68), 3.0, true)
			draw_circle(c + Vector2(8.2, 7.8), 2.2, Color(0.88, 0.82, 0.68))
		3:
			# 水滴
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -8.8), c + Vector2(5.4, 1.2), c + Vector2(0.0, 8.0), c + Vector2(-5.4, 1.2),
			]), col)
			draw_circle(c + Vector2(0.0, 2.2), 5.4, col)
			draw_circle(c + Vector2(-2.0, 1.2), 1.6, Color(1.0, 1.0, 1.0, 0.38))
