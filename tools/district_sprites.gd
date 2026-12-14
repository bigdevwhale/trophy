extends SceneTree
## Split the generated atlases along their transparent gutters. The raw images are not exported.
const FAMILIES := [
	"rusalka crown comb braid shell sash net",
	"vodyanoy fin gills coin scales anchor trap",
	"bolotnik reeds toad jug peat lamp roots",
	"kikimora spindle shuttle wing tow keys doll",
	"shishiga skull eye mane cone claw bur",
	"moroznik crown flake ice fur lock bell",
	"bannik hat whisk ladle rock bucket towel",
	"poludnitsa wreath sun veil poppy sheaf glass",
	"mora band moth braid mask moon knot",
	"domovoy cap ring broom pouch shoe bast",
]
const ROWS := [[0,242,471,697,920,1145],[0,235,461,688,912,1145]]
const COLS := [
	[0,236,461,677,916,1147,1374],
	[0,225,465,682,922,1140,1374],
	[0,222,462,678,918,1127,1374],
	[0,209,431,686,922,1146,1374],
	[0,224,459,686,922,1148,1374],
	[0,256,500,680,926,1140,1374],
	[0,252,472,684,923,1136,1374],
	[0,252,465,681,922,1148,1374],
	[0,231,498,689,922,1135,1374],
	[0,244,457,678,914,1147,1374]
]
const BODY_X := [[0,345,710,1050,1390,1774],[0,346,703,1059,1387,1774]]

func _initialize():
	for page in 2:
		var suffix := "a.png" if page == 0 else "b.png"
		var bodies := Image.load_from_file("res://art/raw/districts/bodies-" + suffix)
		var parts := Image.load_from_file("res://art/raw/districts/parts-" + suffix)
		for y in 5:
			var n := page*5+y
			var ids: PackedStringArray = FAMILIES[n].split(" ")
			var left: int = BODY_X[page][y]
			var body := bodies.get_region(Rect2i(left,0,BODY_X[page][y+1]-left,bodies.get_height()))
			write(body, "bodies/" + ids[0])
			for x in 6:
				var pos := Vector2i(COLS[n][x], ROWS[page][y])
				var end := Vector2i(COLS[n][x+1], ROWS[page][y+1])
				var cell := parts.get_region(Rect2i(pos,end-pos))
				write(cell,"parts/" + ids[0] + "_" + ids[x+1])
	quit()

func write(sprite: Image, id: String):
	var result := sprite.save_png("res://art/" + id + ".png")
	if result != OK:
		push_error(id)
		quit(1)
