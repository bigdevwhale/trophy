extends Control
## Laid over every screen: a dark vignette, the warm light of a candle that breathes, fog drifting low,
## and a few motes of dust turning in the light. Never takes input.

var t := 0.0
var candle := Vector2(0.12, 0.92)   # where the light comes from, in fractions of the screen
var warmth := 1.0
var fog := 1.0
var _vig: Texture2D
var _glow: Texture2D
var _motes: Array = []
var _puffs: Array = []

func setup(light := Vector2(0.12, 0.92), warm := 1.0, fog_amount := 1.0) -> Control:
	candle = light
	warmth = warm
	fog = fog_amount
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vig = _radial([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.01, 0.01, 0.01, 0.39)], [0.0, 0.55, 1.0])
	_glow = _radial([Color(1.0, 0.70, 0.38, 0.22), Color(1.0, 0.62, 0.30, 0.07), Color(1, 0.6, 0.3, 0)], [0.0, 0.4, 1.0])
	for i in 18:
		_motes.append([randf(), randf(), randf_range(0.2, 1.0), randf() * TAU])
	for i in 7:
		_puffs.append([randf(), randf_range(0.78, 1.0), randf_range(0.5, 1.2), randf_range(0.6, 1.4)])
	return self

func _radial(cols: Array, offs: Array) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(offs)
	g.colors = PackedColorArray(cols)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	return gt

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x < 2:
		return
	# fog low over the ground
	if fog > 0:
		for p in _puffs:
			var x := (fposmod(p[0] + t * 0.006 * p[3], 1.4) - 0.2) * s.x
			var y: float = p[1] * s.y + sin(t * 0.2 + p[2] * 5.0) * 10.0
			var r: float = s.x * 0.22 * p[2]
			draw_texture_rect(_glow_fog(), Rect2(x - r, y - r * 0.45, r * 2, r * 0.9), false, Color(0.62, 0.70, 0.68, 0.12 * fog))
	# candle light, breathing
	if warmth > 0:
		var f := 0.88 + 0.08 * sin(t * 7.3) * sin(t * 2.9 + 0.7) + 0.04 * sin(t * 13.0)
		var c := Vector2(candle.x * s.x, candle.y * s.y)
		var r := maxf(s.x, s.y) * 0.75 * f
		draw_texture_rect(_glow, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false, Color(1, 1, 1, warmth))
		for m in _motes:
			var mp := c + Vector2(cos(m[3] + t * 0.05 * m[2]) * r * 0.5 * m[0], sin(m[3] * 1.7 + t * 0.04 * m[2]) * r * 0.4 * m[1])
			draw_circle(mp, 1.3, Color(1.0, 0.85, 0.6, 0.22 * m[2] * warmth))
	draw_texture_rect(_vig, Rect2(-s.x * 0.15, -s.y * 0.15, s.x * 1.3, s.y * 1.3), false)

var _fogtex: Texture2D
func _glow_fog() -> Texture2D:
	if _fogtex == null:
		_fogtex = _radial([Color(1, 1, 1, 1), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
	return _fogtex
