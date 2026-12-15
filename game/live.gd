extends Control
## The one living thing on a still story sheet: a flame that flickers, breath or fog that drifts, a drop that falls.
## Positions are in fractions of the source picture; the picture is shown "cover"-cropped, so they are mapped the same way.

const LIVE := {
	"cover": ["flame", Vector2(0.602,0.64)],
	"village": ["smoke",Vector2(0.58,0.32)],
	"sc_road": ["flame", Vector2(0.615, 0.30)],
	"sc_swamp": ["fog", Vector2(0.5, 0.62)],
	"sc_buyer": ["flame", Vector2(0.70, 0.30)],
	"sc_brand": ["fog", Vector2(0.5, 0.5)],
	"sc_lair_miller": ["drop", Vector2(0.43, 0.48)],
	"sc_night": ["flame", Vector2(0.735, 0.615)],
	"sc_death": ["drop", Vector2(0.36, 0.84)],
	"prikaz": ["flame", Vector2(0.365, 0.535)],
}

var kind := ""
var at := Vector2(0.5, 0.5)
var src_aspect := 1.5
var t := 0.0
var puffs: Array = []

func setup(sheet: String) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sheet == "cover":
		src_aspect = 911.0 / 1728.0
	if LIVE.has(sheet):
		kind = LIVE[sheet][0]
		at = LIVE[sheet][1]
	else:
		kind = "fog"
	for i in 6:
		puffs.append([randf(), randf_range(0.3, 0.8), randf_range(0.6, 1.4)])

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

## Where a point of the picture lands on screen under "keep aspect covered".
func _map(p: Vector2) -> Vector2:
	var w := size.x
	var h := size.y
	var pw: float
	var ph: float
	if w / h > src_aspect:
		pw = w
		ph = w / src_aspect
	else:
		ph = h
		pw = h * src_aspect
	return Vector2((w - pw) / 2 + p.x * pw, (h - ph) / 2 + p.y * ph)

func _draw() -> void:
	var c := _map(at)
	var s := minf(size.x, size.y) / 720.0
	match kind:
		"smoke":
			for i in 12:
				var age := fposmod(t*0.19 + i/12.0,1.0)
				var drift := Vector2(sin(t+age*7)*9+age*34,-age*165)
				draw_circle(c+drift*s,(9+age*28)*s,Color(0.87,0.8,0.69,0.065*sin(age*PI)))
		"flame":
			if src_aspect < 1:
				for spot in [Vector2(0.6033,0.3457),Vector2(0.6538,0.3474)]:
					var eye := _map(spot)
					draw_circle(eye, 6*s, Color(1,0.38,0.05,0.13+0.1*sin(t*2)))
					draw_circle(eye, 1.7*s, Color(1,0.78,0.27,0.62+0.35*sin(t*2)))
			var f := 0.75 + 0.25 * sin(t * 9.0) * sin(t * 3.7 + 1.0)
			for k in range(6, 0, -1):
				draw_circle(c, (8.0 + k * 9.0) * s * f, Color(1.0, 0.72, 0.38, 0.035 * (7 - k)))
			draw_circle(c, 4.0 * s * f, Color(1.0, 0.9, 0.7, 0.55))
		"drop":
			var cycle := fmod(t, 2.4) / 2.4
			var y := c.y + cycle * 80.0 * s
			if cycle < 0.85:
				draw_circle(Vector2(c.x, y), 3.0 * s, Color(0.75, 0.82, 0.85, 0.75))
			else:
				var r := (cycle - 0.85) / 0.15 * 22.0 * s
				draw_arc(Vector2(c.x, c.y + 80.0 * s), r, 0, TAU, 24, Color(0.75, 0.82, 0.85, 0.5 * (1.0 - (cycle - 0.85) / 0.15)), 1.5)
		_:
			for p in puffs:
				var x := fposmod(p[0] + t * 0.012 * p[2], 1.2) - 0.1
				var pos := Vector2(x * size.x, c.y + sin(t * 0.3 + p[1] * 6.0) * 30.0 * s)
				for k in 5:
					draw_circle(pos + Vector2(k * 30.0 * s, sin(k + t * 0.2) * 8.0 * s), (60.0 + k * 10.0) * s * p[1], Color(0.72, 0.78, 0.76, 0.025))
