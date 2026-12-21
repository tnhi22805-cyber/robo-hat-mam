class_name UIIcons
extends Control

var kind: String = "FORWARD"
var icon_color: Color = Color.WHITE
var star_filled: int = 0
var star_total: int = 3


static func make_card_icon(p_kind: String, p_color: Color, p_size: Vector2) -> Control:
	var c := UIIcons.new()
	c.kind = p_kind
	c.icon_color = p_color
	c.custom_minimum_size = p_size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func make_star_row(filled: int, total: int, star_size: float, gap: float = 4.0) -> Control:
	var c := UIIcons.new()
	c.kind = "STARS"
	c.star_filled = filled
	c.star_total = total
	c.custom_minimum_size = Vector2(total * star_size + (total - 1) * gap, star_size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	var s := size
	var center := s * 0.5
	var r := minf(s.x, s.y) * 0.42
	var w := maxf(2.2, minf(s.x, s.y) * 0.11)

	match kind:
		"FORWARD":
			# Crisp upward arrow
			var shaft_bot := center + Vector2(0, r * 0.85)
			var shaft_top := center + Vector2(0, -r * 0.55)
			draw_line(shaft_bot, shaft_top, icon_color, w, true)
			var head := PackedVector2Array([
				center + Vector2(0, -r * 0.95),
				center + Vector2(-r * 0.68, -r * 0.18),
				center + Vector2(r * 0.68, -r * 0.18)
			])
			draw_colored_polygon(head, icon_color)

		"LEFT":
			_draw_turn_arrow(center, r, w, true)

		"RIGHT":
			_draw_turn_arrow(center, r, w, false)

		"JUMP":
			# Parabolic jump arc + arrowhead
			var pts := PackedVector2Array()
			var segs := 14
			for i in range(segs + 1):
				var t := float(i) / float(segs)
				var px := lerpf(-r * 0.82, r * 0.62, t)
				var py := r * 0.52 - sin(t * PI) * r * 1.15
				pts.append(center + Vector2(px, py))
			draw_polyline(pts, icon_color, w, true)
			var tip := center + Vector2(r * 0.86, r * 0.66)
			var p1 := center + Vector2(r * 0.25, r * 0.62)
			var p2 := center + Vector2(r * 0.78, r * 0.05)
			draw_colored_polygon(PackedVector2Array([tip, p1, p2]), icon_color)
			# Small dashed ground indicator
			draw_line(center + Vector2(-r * 0.88, r * 0.82), center + Vector2(-r * 0.3, r * 0.82), icon_color * Color(1, 1, 1, 0.55), w * 0.6, true)

		"INTERACT":
			# Crisp push/press button symbol: rounded palm + target ring
			var palm_r := r * 0.44
			draw_circle(center + Vector2(0, r * 0.25), palm_r, icon_color)
			var fx: Array[float] = [-0.36, -0.12, 0.12, 0.36]
			var fh: Array[float] = [0.68, 0.9, 0.85, 0.62]
			for i in range(4):
				var bx: float = center.x + fx[i] * r
				var by_bot: float = center.y + r * 0.18
				var by_top: float = center.y - fh[i] * r * 0.75
				draw_line(Vector2(bx, by_bot), Vector2(bx, by_top), icon_color, maxf(2.0, w * 0.82), true)
				draw_circle(Vector2(bx, by_top), maxf(1.2, w * 0.42), icon_color)
			# Thumb
			draw_line(center + Vector2(-r * 0.4, r * 0.25), center + Vector2(-r * 0.72, -r * 0.05), icon_color, maxf(2.0, w * 0.82), true)
			draw_circle(center + Vector2(-r * 0.72, -r * 0.05), maxf(1.2, w * 0.42), icon_color)

		"LOOP_2", "LOOP_3", "LOOP_4":
			var label_txt := "x2"
			if kind == "LOOP_3":
				label_txt = "x3"
			elif kind == "LOOP_4":
				label_txt = "x4"
			draw_arc(center, r * 0.82, -PI * 0.82, PI * 0.15, 16, icon_color, w * 0.9, true)
			draw_arc(center, r * 0.82, PI * 0.18, PI * 1.15, 16, icon_color, w * 0.9, true)
			var a_tip := center + Vector2(cos(PI * 0.15), sin(PI * 0.15)) * r * 0.82
			draw_colored_polygon(PackedVector2Array([
				a_tip + Vector2(-r * 0.18, -r * 0.3),
				a_tip + Vector2(r * 0.28, -r * 0.16),
				a_tip + Vector2(r * 0.02, r * 0.22)
			]), icon_color)
			var font := ThemeDB.fallback_font
			var fsize := int(clampf(minf(s.x, s.y) * 0.34, 10.0, 22.0))
			var tsize := font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
			draw_string(font, center + Vector2(-tsize.x * 0.5, tsize.y * 0.32), label_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, icon_color)

		"LOOP_END":
			var x1 := center.x - r * 0.22
			var x2 := center.x + r * 0.32
			var yt := center.y - r * 0.78
			var yb := center.y + r * 0.78
			draw_polyline(PackedVector2Array([
				Vector2(x1, yt), Vector2(x2, yt), Vector2(x2, yb), Vector2(x1, yb)
			]), icon_color, w, true)

		"STARS":
			var st_s := minf(s.y, s.x / maxf(1.0, float(star_total)))
			var gap := (s.x - st_s * float(star_total)) / maxf(1.0, float(star_total - 1)) if star_total > 1 else 0.0
			for i in range(star_total):
				var cx := st_s * 0.5 + float(i) * (st_s + gap)
				var col := Color(1.0, 0.78, 0.1, 1.0) if i < star_filled else Color(0.72, 0.76, 0.82, 0.65)
				_draw_star(Vector2(cx, s.y * 0.5), st_s * 0.46, col)


func _draw_turn_arrow(center: Vector2, r: float, w: float, is_left: bool) -> void:
	var dir_s := -1.0 if is_left else 1.0
	if is_left:
		draw_arc(center + Vector2(0, r * 0.06), r * 0.68, -PI * 0.82, PI * 0.62, 18, icon_color, w, true)
		var tip := center + Vector2(dir_s * r * 0.76, -r * 0.12)
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(0, r * 0.28),
			tip + Vector2(-r * 0.34, -r * 0.34),
			tip + Vector2(r * 0.36, -r * 0.28)
		]), icon_color)
	else:
		draw_arc(center + Vector2(0, r * 0.06), r * 0.68, PI * 0.38, PI * 1.82, 18, icon_color, w, true)
		var tip := center + Vector2(dir_s * r * 0.76, -r * 0.12)
		draw_colored_polygon(PackedVector2Array([
			tip + Vector2(0, r * 0.28),
			tip + Vector2(-r * 0.36, -r * 0.28),
			tip + Vector2(r * 0.34, -r * 0.34)
		]), icon_color)


func _draw_star(center: Vector2, outer_r: float, col: Color) -> void:
	var inner_r := outer_r * 0.45
	var pts := PackedVector2Array()
	for i in range(10):
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var rr := outer_r if i % 2 == 0 else inner_r
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
