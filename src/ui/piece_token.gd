class_name PieceToken
extends Node2D
## 3D-skyggebelagt Partners-keglebrik med realistisk kegleskygge (som i videoen 00:15-00:26)
## samt farvet spotlight-glød under Byt plads-animationen (videoen 00:17).

var piece_id: int = 0
var owner_id: int = 0
var radius: float = 15.0
var is_selectable: bool = false
var is_selected: bool = false
var is_preview_ghost: bool = false
var is_swap_target: bool = false
var spotlight_glow: float = 0.0 ## 0..1 bruges under dramatisk Byt-plads i midten!
var radial_offset: Vector2 = Vector2(-0.4, 0.4) ## Perspektiv-retning væk fra hjulets centrum!

var _pulse_time: float = 0.0


func setup(p_id: int, p_owner: int) -> void:
	piece_id = p_id
	owner_id = p_owner
	queue_redraw()


func set_visual_flags(
	p_selectable: bool,
	p_selected: bool,
	p_preview: bool = false,
	p_swap_target: bool = false
) -> void:
	var changed: bool = (
		is_selectable != p_selectable
		or is_selected != p_selected
		or is_preview_ghost != p_preview
		or is_swap_target != p_swap_target
	)
	is_selectable = p_selectable
	is_selected = p_selected
	is_preview_ghost = p_preview
	is_swap_target = p_swap_target
	set_process(is_selectable or is_selected or is_swap_target or spotlight_glow > 0.01)
	if changed:
		queue_redraw()


func set_spotlight_glow(val: float) -> void:
	spotlight_glow = clampf(val, 0.0, 1.0)
	queue_redraw()


func set_token_radius(new_radius: float) -> void:
	if not is_equal_approx(radius, new_radius):
		radius = new_radius
		queue_redraw()


func set_perspective_from_center(wheel_center: Vector2, outer_r: float) -> void:
	var diff: Vector2 = position - wheel_center
	var scale_d: float = maxf(80.0, outer_r)
	var next_off: Vector2 = (diff / scale_d).limit_length(1.15)
	if not next_off.is_equal_approx(radial_offset):
		radial_offset = next_off
		queue_redraw()


func _process(delta: float) -> void:
	_pulse_time += delta * 4.8
	queue_redraw()


func _draw() -> void:
	var col_main: Color = ThemePalette.primary(owner_id)
	var col_dark: Color = ThemePalette.dark(owner_id)
	var col_light: Color = ThemePalette.light(owner_id)

	# Kraftig farvet spotlight-glød (nøjagtig som på Byt-plads i videoen 00:17!)
	if spotlight_glow > 0.01:
		for g in range(5, 0, -1):
			var gt: float = float(g) / 5.0
			draw_circle(Vector2.ZERO, radius * (1.2 + gt * 1.45), Color(col_main.r, col_main.g, col_main.b, 0.17 * spotlight_glow * (1.1 - gt * 0.6)))
		draw_circle(Vector2.ZERO, radius * 1.35, Color(1, 1, 1, 0.32 * spotlight_glow))

	if is_selected:
		var p_s: float = 1.0 + 0.12 * sin(_pulse_time)
		draw_circle(Vector2.ZERO, radius * 1.55 * p_s, Color(ThemePalette.CYAN_GLOW, 0.35))
		draw_arc(Vector2.ZERO, radius * 1.35 * p_s, 0.0, TAU, 32, ThemePalette.CYAN_GLOW, 2.8, true)
	elif is_selectable:
		var p_sel: float = 1.0 + 0.10 * sin(_pulse_time)
		draw_circle(Vector2.ZERO, radius * 1.45 * p_sel, Color(1, 1, 1, 0.25))
		draw_arc(Vector2.ZERO, radius * 1.25 * p_sel, 0.0, TAU, 28, Color.WHITE, 2.2, true)
	elif is_swap_target:
		var p_sw: float = 1.0 + 0.10 * sin(_pulse_time)
		draw_circle(Vector2.ZERO, radius * 1.48 * p_sw, Color(ThemePalette.YELLOW_TRAY, 0.34))
		draw_arc(Vector2.ZERO, radius * 1.28 * p_sw, 0.0, TAU, 28, ThemePalette.YELLOW_TRAY, 2.6, true)

	# 3D perspektiv-skygge (peger radialt udad fra hjulets midte + lidt ned-venstre fra top-højre lyskilde, præcis som i original-appen!)
	var sh_vec: Vector2 = radial_offset * (radius * 0.78) + Vector2(-radius * 0.28, radius * 0.32)
	var sh_len: float = sh_vec.length()
	if sh_len > 0.5:
		var sh_dir: Vector2 = sh_vec / sh_len
		var sh_perp: Vector2 = sh_dir.orthogonal()
		var sh_poly := PackedVector2Array([
			sh_perp * radius * 0.68,
			-sh_perp * radius * 0.68,
			sh_vec - sh_perp * radius * 0.36,
			sh_vec + sh_perp * radius * 0.36,
		])
		draw_colored_polygon(sh_poly, Color(0, 0, 0, 0.38))
		draw_circle(sh_vec, radius * 0.48, Color(0, 0, 0, 0.38))
	draw_circle(Vector2(-radius * 0.14, radius * 0.18), radius * 0.94, Color(0, 0, 0, 0.30))

	# Lakeret 3D-kuglebrik med dyb skyggekant nederst tv. og skarpt hvidt glanspunkt øverst th. (jf. Billede 2!)
	var base_shift: Vector2 = -radial_offset * (radius * 0.10)
	draw_circle(base_shift, radius * 0.96, col_dark)
	draw_circle(Vector2.ZERO, radius * 0.92, col_dark.lerp(col_main, 0.62))
	draw_circle(Vector2(radius * 0.06, -radius * 0.06), radius * 0.80, col_main)
	draw_circle(Vector2(radius * 0.14, -radius * 0.15), radius * 0.52, col_main.lerp(col_light, 0.45))

	# Skarpt hvidt glanspunkt øverst til højre (præcis som på alle brikker i original-appen!)
	draw_circle(Vector2(radius * 0.26, -radius * 0.27), radius * 0.20, Color(1, 1, 1, 0.92))
	draw_circle(Vector2(radius * 0.20, -radius * 0.21), radius * 0.31, Color(1, 1, 1, 0.26))

	if is_preview_ghost:
		draw_arc(Vector2.ZERO, radius * 1.18, 0.0, TAU, 28, Color.WHITE, 2.4, true)
