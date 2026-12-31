extends SceneTree
## Mac rendering smoke test with a private score, independent of the player's save.
var game

func _initialize():
	run.call_deferred()

func snap(label):
	game.hud.queue_redraw()
	for i in 6:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	print(label," ",image.get_size())
	image.save_png("res://.tools/"+label+".png")

func view(p: Vector2, angle: float, npc: Vector2):
	game.pos = p
	game.hiding = game.room.hiding(p)
	game.keeper.position = npc
	game.yaw = angle
	game.facing = Vector2.UP.rotated(-angle)
	game.display_play(1)

func run():
	DirAccess.make_dir_recursive_absolute("res://.tools")
	game = load("res://main.tscn").instantiate()
	game.record = game.Record.new("res://.tools/view-test.dat")
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process_input(false)
	game.clock = 1.3
	game.show_title()
	await snap("title")
	game.record.best = 12345
	await snap("title-best")
	game.start()
	await snap("start")
	game.set_phase(game.Phase.PAUSE)
	await snap("map")
	game.set_phase(game.Phase.PLAY)
	game.elapsed = 72.4
	game.bonus_time = 50.2
	view(Vector2(-5.35,-0.54),0.83,Vector2(-7.5,-0.41))
	await snap("living")
	game.snack.appear(3)
	game.snack.spot = Vector2(-4.3,-1.7)
	game.snack.timer = 18
	view(Vector2(-5.35,-0.54),-0.7,Vector2(-7.5,-0.41))
	await snap("snack")
	view(Vector2(-5.35,-0.54),-0.25,Vector2(-7.5,-0.41))
	await snap("snack-side")
	game.snack.timer = 4.3
	game.display_play(0)
	await snap("snack-hurry")
	game.snack.cheer = 1
	game.snack.leave()
	game.display_play(0)
	await snap("snack-eaten")
	game.snack.cheer = 0
	await prank_views()
	game.snack.appear(3)
	view(Vector2(-5.35,-0.54),0.83,Vector2(-7.5,-0.41))
	game.elapsed = 121.0
	game.keeper.adapt(game.elapsed)
	game.keeper.look = deg_to_rad(60)
	game.display_play(0)
	game.stamina = 0.55
	await snap("level-up")
	game.stamina = 0.3
	game.tired = true
	await snap("tired")
	game.stamina = 1
	game.tired = false
	game.keeper.look = 0
	game.elapsed = 72.4
	game.keeper.level = 1
	view(Vector2(-4.94,-2.54),-PI/2,Vector2(-6,-4))
	await snap("passage")
	view(Vector2(0,-4.75),0,Vector2(0,-6))
	game.keeper.forward = Vector2.DOWN
	game.keeper.mode = game.Owner.Mode.PEEK
	game.keeper.inspect_id = 1
	game.keeper.crouch = 1
	game.keeper.timer = 1.8
	game.display_play(0)
	await snap("under")
	game.keeper.mode = game.Owner.Mode.PLUG
	game.keeper.forward = Vector2.DOWN
	game.display_play(0)
	await snap("plugging")
	game.start()
	for id in game.House.BOXED:
		game.room.plug(id)
	view(Vector2(-1.4,-2.75),0.75,Vector2(0.4,-2.6))
	await snap("boxes")
	view(Vector2(-5.2,0.1),0.95,Vector2(-7.5,-0.41))
	await snap("boxes-sofa")
	view(Vector2(5.6,0.58),-1.21,Vector2(4.15,0))
	await snap("boxes-bed")
	game.set_phase(game.Phase.PAUSE)
	await snap("map-boxes")
	game.set_phase(game.Phase.PLAY)
	game.start()
	view(Vector2(5.6,0.58),-1.21,Vector2(4.15,0))
	await snap("bed")
	view(Vector2(-5,-3.86),0.92,Vector2(-8,-4))
	await snap("kitchen")
	# Measure rendered frames without synchronous PNG readback or user input.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for sample in 5:
		var started := Time.get_ticks_msec()
		var frames := 0
		while Time.get_ticks_msec()-started<1100:
			game.clock += 1.0/60
			game.phase = game.Phase.PLAY
			game.yaw = 0.92+0.55*sin(game.clock)
			game.display_play(1.0/60)
			game.hud.queue_redraw()
			await RenderingServer.frame_post_draw
			frames += 1
		print("fps ",frames*1000.0/(Time.get_ticks_msec()-started)," focused ",root.has_focus())
	game.snack.eaten = 7
	game.elapsed = 207.4
	game.bonus_time = 125.8
	game.record.best = game.score()
	game.record.updated = true
	game.result_time = 2
	game.set_phase(game.Phase.LOST)
	game.display_result()
	await snap("lost")
	# 一番長い称号と、保存に失敗した表示
	game.snack.eaten = 2
	game.record.updated = false
	game.record.write_failed = true
	await snap("lost-rank")
	game.record.write_failed = false
	await touch_views()
	quit()

func prank_views():
	for i in game.prank.SPOTS.size():
		# 部屋の中央側から見た、落とす前と後
		var at: Vector2 = game.prank.SPOTS[i]
		var away: Vector2 = at.direction_to(game.room.center(game.room.room_index(at)))
		view(at+away.rotated(0.45)*1.1,Vector2.UP.angle_to(-away)*-1,at+away*3)
		await snap("prank-%d" % i)
		game.prank.near = i
		game.prank.held = 0.6
		await snap("prank-%d-near" % i)
		game.prank.tick(1,at,true)
		game.display_play(1)
		await snap("prank-%d-done" % i)
	game.prank.reset()

func touch_views():
	root.size = Vector2i(1558,720)
	game.set_touch(true)
	await snap("touch-lost")
	game.show_title()
	await snap("touch-title")
	game.start()
	await snap("touch-start")
	view(Vector2(-5,-3.86),0.92,Vector2(-8,-4))
	game.elapsed = 72.4
	game.stamina = 0.3
	game.tired = true
	await snap("touch-tired")
	game.tired = false
	game.snack.appear(0)
	game.fingers.mover = 0
	game.fingers.runner = 1
	game.fingers.origin = Vector2(90,500)
	game.fingers.stick = Vector2(0.4,-0.8)
	await snap("touch-run")
	game.set_phase(game.Phase.PAUSE)
	await snap("touch-map")
	root.size = Vector2i(960,720)
	game.set_phase(game.Phase.PLAY)
	await snap("touch-tablet")
	root.size = Vector2i(390,844)
	await snap("touch-upright")
