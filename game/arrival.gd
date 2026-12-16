extends Control
## Draw the cover before loading the title screen and its dependencies.
const ART := preload("res://art/amber/arrival.png")
const MAIN := "res://game/main.tscn"

func _draw() -> void:
	# Keep the beak in frame on tall phones and the moon in frame in landscape.
	var scale_to_cover := maxf(size.x / ART.get_width(), size.y / ART.get_height())
	var extent := ART.get_size() * scale_to_cover
	draw_texture_rect(ART, Rect2((size - extent) * Vector2(0.54, 0.38), extent), false)

func _ready() -> void:
	resized.connect(queue_redraw)
	await get_tree().process_frame
	await get_tree().process_frame
	var started := Time.get_ticks_msec()
	var main := (load(MAIN) as PackedScene).instantiate()
	get_tree().root.add_child(main)
	get_tree().root.move_child(self, -1)
	get_tree().current_scene = main
	# Load time counts towards the short hold. Block taps until the menu is visible.
	var remaining := 0.85 - (Time.get_ticks_msec() - started) / 1000.0
	if remaining > 0.0:
		await get_tree().create_timer(remaining).timeout
	await create_tween().tween_property(self, "modulate:a", 0.0, 0.32).set_trans(Tween.TRANS_SINE).finished
	queue_free()
