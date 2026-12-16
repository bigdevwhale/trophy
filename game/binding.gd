extends StyleBox
## Painted surfaces share the same touch geometry in every button state.
var kind: String
var state: String

func _init(face := "paper", mode := "normal", margins := Vector4(16, 8, 16, 8)) -> void:
	kind = face
	state = mode
	content_margin_left = margins.x
	content_margin_top = margins.y
	content_margin_right = margins.z
	content_margin_bottom = margins.w

const FOLIO = preload("res://art/ui/folio.png")
const FACES = {
	"paper": preload("res://art/ui/sheet.png"),
	"note": preload("res://art/ui/note.png"),
	"card": preload("res://art/ui/card.png"),
	"tag": preload("res://art/amber/wood.svg"),
	"primary": preload("res://art/amber/ribbon.svg"),
	"button": preload("res://art/amber/wood.svg"),
}
const REGIONS = {
	"book": Rect2(0,0,1024,935),
	"primary": Rect2(0,0,720,144),
	"button": Rect2(0,0,540,144),
	"scroll": Rect2(0,1334,1024,202)
}

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 1 or rect.size.y < 1:
		return
	var face := kind
	if kind in ["enemy","plaque","target"]:
		face = "paper"
	# only the smallest captions (page arrows, chips) fall back to a smear; a card-wide button keeps its plank
	if kind == "button" and rect.size.x < 96:
		face = "tag"
	var tex: Texture2D = FACES.get(face, FOLIO)
	var src: Rect2 = REGIONS.get(face, Rect2(Vector2.ZERO, tex.get_size()))
	var tint := Color.WHITE
	match kind:
		"note": tint = Color(1.13,1.14,1.15)
		"enemy": tint = Color(1.12,0.72,0.63)
		"target": tint = Color(1.28,1.22,0.91)
		"book","scroll","plaque": tint = Color(1.09,1.12,1.14)
		"tag": tint = Color(0.94,0.89,0.86)
	match state:
		"hover": tint *= Color(1.29,1.21,1.12)
		"pressed":
			rect.position.y += 2
			tint *= Color(0.84,0.81,0.75)
		"disabled": tint *= Color(0.62,0.60,0.59,0.96)
	if face == "tag":
		rect = rect.grow_individual(2,2,2,2)
	if face in ["primary","button","tag","scroll"]:
		# Leave the end motifs outside the text area.
		var edge := 128.0 if face == "primary" else (144.0 if face == "scroll" else 80.0)
		var cap := minf(rect.size.x * edge / src.size.x, rect.size.y * edge / src.size.y)
		# Keep carved tips out of the label and icon margins, even on tall panels.
		if face in ["tag","button"]:
			cap = minf(cap,20.0)
		elif face == "primary":
			cap = minf(cap,37.0)
		for side in [0,1,2]:
			var dst := rect
			var part := src
			if side == 1:
				dst = rect.grow_individual(-cap,0,-cap,0)
				part = src.grow_individual(-edge,0,-edge,0)
			else:
				dst.size.x = cap
				part.size.x = edge
				if side == 2:
					dst.position.x = rect.end.x - cap
					part.position.x = src.end.x - edge
			_paint(canvas,tex,dst,part,tint)
	else:
		_paint(canvas,tex,rect,src,tint)

func _paint(canvas: RID, tex: Texture2D, dst: Rect2, src: Rect2, tint: Color) -> void:
	var shadow := Rect2(dst.position + Vector2(0,3), dst.size)
	RenderingServer.canvas_item_add_texture_rect_region(canvas,shadow,tex.get_rid(),src,Color(0,0,0,0.54))
	RenderingServer.canvas_item_add_texture_rect_region(canvas,dst,tex.get_rid(),src,tint)
