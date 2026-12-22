extends SceneTree
## Exercise the real screens and the Snd autoload with Godot's dummy audio driver.

const M = preload("res://game/meta.gd")
const R = preload("res://game/run.gd")
var main
var snd
var failed := false

func _initialize() -> void:
	OS.set_environment("TROPHY_NOSAVE", "1")
	verify.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func expect(track: String) -> void:
	check(snd._music_name == track, "Expected music '%s', got '%s'" % [track, snd._music_name])
	var active := 0
	for player in snd._music:
		if player.playing:
			active += 1
			check(player.bus == "Music" and player.stream.resource_path == "res://audio/music/%s.ogg" % track, "Unexpected player")
			check(player.stream.loop == (track != "ending"), "Loop flag for " + track)
	var present := track != "" and ResourceLoader.exists("res://audio/music/%s.ogg" % track)
	check(active == int(present), "Player count for " + track)

func settle(track: String) -> void:
	if snd._fade and snd._fade.is_valid():
		snd._fade.custom_step(3.0)
	expect(track)
	await process_frame

func heard() -> bool:
	var any: bool = snd._pool.any(func(p): return p.playing)
	for p in snd._pool:
		p.stop()
	return any

## A press is heard on touch down, but in a draggable list only once it is a real press.
func check_press() -> void:
	const U = preload("res://game/ui.gd")
	var b: Button = U.button("x", func(): pass)
	root.add_child(b)
	heard()
	b.button_down.emit()
	check(heard(), "Silent touch down")
	b.pressed.emit()
	check(not heard(), "Press heard twice")
	b.free()
	var list := ScrollContainer.new()
	b = U.button("x", func(): pass)
	list.add_child(b)
	root.add_child(list)
	list.get_v_scroll_bar().max_value = 900
	list.get_v_scroll_bar().page = 100
	b.button_down.emit()
	check(not heard(), "Scrolling a list clicks")
	b.pressed.emit()
	check(heard(), "Silent press in a list")
	list.free()

func verify() -> void:
	snd = root.get_node("Snd")
	main = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await settle("title")
	check(snd._cache.size() >= 17 and not snd._cache.values().has(null), "Short sounds are preloaded")
	check_press()
	var bus := AudioServer.get_bus_index("Music")
	check(snd._music.size() == 2 and is_equal_approx(M.d.vol_music, 0.6), "Music defaults")
	M.d.erase("vol_music")
	snd.apply_volumes()
	check(is_equal_approx(AudioServer.get_bus_volume_linear(bus), 0.6), "Legacy profile")
	main._show(main._settings)
	var sliders = main.screen.find_children("*", "HSlider", true, false)
	check(sliders.size() == 3, "Volume controls")
	sliders[2].value = 0
	check(AudioServer.is_bus_mute(bus), "Mute music")
	sliders[2].value = 0.6
	expect("title")
	main._tut = {"trophy": ["drowned", "arms"], "full": false, "turns": 2, "practice": true}
	main._pro_buyer()
	for i in 20:
		snd._fade.custom_step(0.1)
		check(minf(snd._music[0].volume_linear, snd._music[1].volume_linear) < 0.02, "Two themes sound at once")
	await settle("buyer")
	main._pro_choice(false)
	await settle("title")
	main.hub()
	await settle("village")
	main.run = R.new()
	main.run.start("execut", 5)
	main._show(main._board)
	expect("village")
	main._show(main._village)
	# Closing the Buyer mid-fade should keep the original village playback.
	await create_timer(0.2).timeout
	main._open = "buyer"
	main._village()
	snd._fade.custom_step(0.5)
	main._dismiss_modal()
	await settle("village")
	for player in snd._music:
		if player.playing:
			check(player.get_playback_position() > 0.05, "Interrupted fade restarted the village")
	main._open = "buyer"
	main._village()
	await settle("buyer")
	main._dismiss_modal()
	await settle("village")
	for player in snd._music:
		if player.playing:
			check(player.get_playback_position() > 0.05, "Leaving the Buyer restarted the village")
	main.run.take_order(0)
	main.run.advance()
	main._show(main._trail)
	await settle("marsh")
	await create_timer(0.2).timeout
	main._show(main._pack)
	expect("marsh")
	for player in snd._music:
		if player.playing:
			var pos: float = player.get_playback_position()
			check(pos > 0.05, "Packing restarted the trail")
			snd.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			await create_timer(0.2).timeout
			check(player.stream_paused and absf(player.get_playback_position() - pos) < 0.1, "Background pause")
			snd.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
			await create_timer(0.2).timeout
			check(not player.stream_paused and player.get_playback_position() > pos, "Resume")
	main._fight()
	var fight = main.bview
	fight.gear.pressed.emit()
	var in_fight = main._modal_root.find_children("*", "HSlider", true, false)
	check(in_fight.size() == 3, "Settings in a fight")
	in_fight[2].value = 0
	check(AudioServer.is_bus_mute(bus), "Mute music in a fight")
	in_fight[2].value = 0.6
	main._dismiss_modal()
	check(main.bview == fight and main.battle.result == "", "Settings disturbed the fight")
	check(snd._amb_name == "fight", "No wind in a fight")
	snd._fade.custom_step(0.75)
	for player in snd._music:
		if player.playing:
			check(is_equal_approx(player.volume_linear, 1.0 - (1.0 - snd.FIGHT_LEVEL) * sqrt(0.5)), "Midpoint of combat fade")
	snd._fade.custom_step(0.76)
	expect("marsh")
	for player in snd._music:
		if player.playing:
			check(is_equal_approx(player.volume_linear, snd.FIGHT_LEVEL), "Fight keeps the theme quieter")
			check(player.get_playback_position() > 0.05, "Fight restarted the theme")
	main.battle.result = "win"
	main.bview.finished.emit("win")
	await settle("marsh")
	for player in snd._music:
		if player.playing:
			check(is_equal_approx(player.volume_linear, 1.0), "Full level after combat")
	check(snd._amb_name == "wind", "Wind after combat")
	main.run.first_run = false
	main.run.step = 7
	main._show(main._pack)
	await settle("forest")
	main.run.step = 19
	main.run.boss_order()
	main._show(main._pack)
	await settle("manor")
	main._fight()
	await settle("boss")
	main.battle.result = "win"
	main.bview.finished.emit("win")
	await settle("ending")
	for player in snd._music:
		if player.playing:
			player.seek(player.stream.get_length() - 0.1)
	await create_timer(0.45).timeout
	main._ending()
	main._end_with("take")
	main._show(main._wall)
	check(snd._music_name == "ending" and not snd._music.any(func(p): return p.playing), "Ending replayed")
	main.title()
	snd.music("missing_track")
	await settle("missing_track")
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	await create_timer(0.25).timeout
	print("FAILED" if failed else "OK")
	quit(1 if failed else 0)
