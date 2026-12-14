extends SceneTree
## Split the five source sheets in art/raw/bestiary at the gutters between illustrations.
const SHEETS := [
	["drowned", "wolf", "witch", "upyr"],
	["spirit", "leshy", "dead", "swarm"],
	["changeling", "imp", "rusalka", "vodyanoy"],
	["bolotnik", "kikimora", "shishiga", "moroznik"],
	["bannik", "poludnitsa", "mora", "domovoy"],
]
# Horizontal cut, then the vertical cuts for the top and bottom rows.
const CUTS := [[622, 617, 617], [627, 626, 627], [627, 627, 621], [626, 627, 627], [620, 604, 634]]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://art/bestiary"))
	for i in SHEETS.size():
		var sheet := Image.load_from_file("res://art/raw/bestiary/plate-%d.png" % (i+1))
		var ys := [0, CUTS[i][0], sheet.get_height()]
		for y in 2:
			var xs := [0, CUTS[i][y+1], sheet.get_width()]
			for x in 2:
				var pos := Vector2i(xs[x], ys[y])
				var end := Vector2i(xs[x+1], ys[y+1])
				var cell := sheet.get_region(Rect2i(pos, end-pos))
				var path := "res://art/bestiary/%s.png" % SHEETS[i][y*2+x]
				if cell.save_png(path) != OK:
					push_error(path)
					quit(1)
					return
	quit()
