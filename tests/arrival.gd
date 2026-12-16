extends SceneTree
## Verify the real entry scene, including the handoff to the title menu.

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	verify.call_deferred()

func snapshot(label: String) -> void:
	if OS.has_environment("TROPHY_ARRIVAL_SHOTS"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/%s-%dx%d.png" % [label, root.size.x, root.size.y])

func verify() -> void:
	if ProjectSettings.get_setting("application/boot_splash/show_image", true):
		push_error("Default boot logo enabled")
		quit(1)
		return
	var cover := (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(cover)
	current_scene = cover
	await process_frame
	await snapshot("arrival")
	await create_timer(2.0).timeout
	if is_instance_valid(cover) or current_scene == null or current_scene.name != "Main" or not current_scene.screen.is_visible_in_tree():
		push_error("Title menu did not replace the cover")
		quit(1)
		return
	await snapshot("menu")
	root.get_node("Snd").ambience("")
	await create_timer(0.15).timeout
	print("OK")
	quit()
