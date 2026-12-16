extends Control
## Engraved portrait mount. Small mounts omit the branches for legibility.
const U = preload("res://game/ui.gd")
const MV = preload("res://game/monster_view.gd")
const D = preload("res://game/data.gd")
var portrait: Texture2D
var victorious := true
var tint := Color.WHITE
var edge := 0.0

static func great_beast(path: String) -> Control:
	if path.begins_with("res://art/combat/"):
		for boss in D.bosses.values():
			if path == U.family_portrait(boss.body):
				return MV.new().setup_portrait(boss)
	return null

func setup(art: Texture2D, diameter: float, won := true, color := Color.WHITE) -> Control:
	portrait = art
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if art and U.uses_sheet(art.resource_path):
		material = U.part_material()
	edge = diameter
	victorious = won
	tint = color
	custom_minimum_size = Vector2(edge * (1.34 if edge >= 100 else 1.0), edge)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	size_flags_vertical = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	return self

func _ready() -> void:
	if edge >= 100:
		pivot_offset = custom_minimum_size / 2
		scale = Vector2.ONE * 0.88
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(self,"scale",Vector2.ONE,0.34)

func _draw() -> void:
	var atlas := preload("res://art/ui/hunt_mounts.png")
	var tile := Vector2(atlas.get_width()/2.0,atlas.get_height())
	var source := Rect2(Vector2(0 if victorious else tile.x,0),tile)
	var center := size/2
	var dst := Rect2(center-Vector2.ONE*edge*0.5,Vector2.ONE*edge)
	draw_texture_rect_region(atlas,dst,source)
	if portrait and (portrait.resource_path.begins_with("res://art/combat/") or portrait.resource_path.begins_with("res://art/hunters/")):
		var mount := center - Vector2(0,edge*0.05)
		U.draw_medallion(self,portrait,mount,edge*0.34,tint)
		draw_arc(mount,edge*0.34,0,TAU,80,Color("c49a58") if victorious else Color("4d4239"),1.4,true)
	elif portrait:
		var art := portrait.get_size()
		var extent := art*((0.72 if edge<100 else 0.78)*edge/maxf(art.x,art.y))
		var pos := center-extent/2-Vector2(0,edge*0.045)
		draw_texture_rect(portrait,Rect2(pos+Vector2(1,edge*0.025),extent),false,Color("1b0e0990"))
		draw_texture_rect(portrait,Rect2(pos,extent),false,tint)
