extends SceneTree
## Read only the game's stereo mix, without recording the microphone or other apps.
var capture := AudioEffectCapture.new()
var game
var sound
var failures := 0

func _initialize():
	run.call_deferred()

func check(condition: bool, name: String):
	if not condition:
		failures += 1
		printerr("FAIL ",name)
	else:
		print("PASS ",name)

func mixed() -> int:
	return capture.get_pushed_frames()+capture.get_discarded_frames()

func listen(seconds: float):
	# 実時間ではなく処理済みの音声の長さで待機。負荷の高いCIでの遅れ対策
	var target := mixed()+ceili(seconds*AudioServer.get_mix_rate())
	var deadline := Time.get_ticks_msec()+30000
	while mixed()<target and Time.get_ticks_msec()<deadline:
		await process_frame

func peak() -> Vector2:
	await listen(0.34)
	var value := Vector2.ZERO
	var frames := capture.get_frames_available()
	for frame in capture.get_buffer(frames):
		value.x = maxf(value.x,absf(frame.x))
		value.y = maxf(value.y,absf(frame.y))
	print("Stereo ",value," / ",frames)
	return value

func step_at(x: float, angle: float) -> Vector2:
	sound.place_listener(Vector2.ZERO,angle,Vector2(x,0))
	capture.clear_buffer()
	sound.play_step(1)
	return await peak()

func check_near():
	game.start()
	var owner = game.keeper
	check(not sound.chasing,"normal music at the start")
	for step in [[4.1,false],[4.0,true],[4.9,true],[5.1,false],[4.9,false],[3.9,true]]:
		owner.position = game.pos+Vector2(step[0],0)
		sound.update_chase(game)
		check(sound.chasing==step[1],"owner %.1f m away, chase music %s" % step)
	owner.position = game.pos+Vector2(4.5,0)
	game.set_phase(game.Phase.PAUSE)
	check(not sound.chasing,"normal music while paused nearby")
	game.set_phase(game.Phase.PLAY)
	check(sound.chasing,"resume nearby")
	owner.position = game.pos+Vector2(6.5,0)
	owner.mode = owner.Mode.CHASE
	sound.update_chase(game)
	check(sound.chasing,"distant chase keeps chase music")

func check_chase():
	# Stand still behind the sofa. First the owner looks down the gap, then
	# the sofa blocks the view. Use the real detection and loss of sight logic.
	game.start()
	sound.set_level(true,0.6)
	sound.set_level(false,0)
	var owner = game.keeper
	owner.position = Vector2(-5.55,2.125)
	owner.forward = Vector2.LEFT
	for i in 42:
		game.simulate(1.0/60,Vector2.ZERO,false)
	check(owner.alert>0 and owner.mode!=owner.Mode.CHASE and sound.chasing,"nearby owner starts chase music before detection")
	for i in 8:
		game.simulate(1.0/60,Vector2.ZERO,false)
	await listen(0.35)
	capture.clear_buffer()
	var level := await peak()
	check(owner.mode==owner.Mode.CHASE and sound.music.stream_paused and
		sound.chase_music.stream.loop and sound.chase_music.playing and level.length()>0.001,"detection switches to audible chase loop")
	sound.toggle_mute()
	await listen(0.15)
	capture.clear_buffer()
	level = await peak()
	check(level.length()<0.0001,"mute during chase")
	sound.toggle_mute()
	sound.set_level(true,0.0)
	check(sound.chase_music.stream_paused,"BGM slider silences chase")
	sound.set_level(true,0.6)
	game.set_phase(game.Phase.PAUSE)
	await create_timer(0.3).timeout
	check(not sound.chase_music.playing and not sound.music.stream_paused,"pause returns to normal music")
	game.set_phase(game.Phase.PLAY)
	await create_timer(0.3).timeout
	check(sound.chase_music.playing and sound.music.stream_paused,"resume an ongoing chase")
	owner.position = Vector2(-7.6,-1)
	owner.forward = Vector2.DOWN
	game.simulate(1.0/60,Vector2.ZERO,false)
	check(owner.mode==owner.Mode.SEARCH and sound.chasing,"nearby search keeps chase music")
	owner.position = Vector2(-8.625,-5)
	owner.forward = Vector2.UP
	game.simulate(1.0/60,Vector2.ZERO,false)
	check(owner.mode==owner.Mode.SEARCH and not sound.chasing,"chase music ends once the owner is far")
	sound._process(0.25)
	var fading: float = sound.chase_mix
	owner.position = Vector2(-5.55,2.125)
	owner.forward = Vector2.LEFT
	for i in 4:
		game.simulate(1.0/60,Vector2.ZERO,false)
	sound._process(0.02)
	check(fading>0 and fading<1 and sound.chase_mix>fading,"spotting the cat again reverses the fade")
	owner.position = Vector2(-8.625,-5)
	owner.forward = Vector2.UP
	game.simulate(1.0/60,Vector2.ZERO,false)
	await listen(0.95)
	capture.clear_buffer()
	level = await peak()
	check(not sound.chase_music.playing and not sound.music.stream_paused and level.length()>0.001,"normal music returns during search")
	owner.position = Vector2(-5.55,2.125)
	owner.forward = Vector2.LEFT
	for i in 4:
		game.simulate(1.0/60,Vector2.ZERO,false)
	sound._process(0.2)
	check(sound.chase_music.playing,"new chase after escape")
	game.set_phase(game.Phase.LOST)
	sound._process(0.2)
	check(not sound.chase_music.playing and not sound.music.stream_paused,"capture clears chase music")
	game.set_phase(game.Phase.PLAY)
	sound._process(0.2)
	game.set_phase(game.Phase.PAUSE)
	sound._process(0.05)
	game.start()
	check(not sound.chase_music.playing and not sound.music.stream_paused and sound.chase_mix==0,"immediate retry clears the previous chase")

# 飼い主を、猫が見える場所か見えない場所に固定
func watch(seconds: float, seen: bool):
	for i in roundi(seconds*60):
		game.keeper.position = Vector2(-5.55,2.125) if seen else Vector2(-7.6,-1)
		game.keeper.forward = Vector2.LEFT if seen else Vector2.UP
		game.simulate(1.0/60,Vector2.ZERO,false)

# 見失ったまま、セリフが終わるまで待機
func watch_line():
	var deadline := Time.get_ticks_msec()+30000
	while sound.voice.playing and Time.get_ticks_msec()<deadline:
		watch(1.0/60,false)
		await process_frame

func check_voice():
	game.start()
	sound.set_level(true,0)
	sound.set_level(false,0.85)
	var owner = game.keeper
	owner.position = Vector2(-5.55,2.125)
	owner.forward = Vector2.LEFT
	owner.hear(game.pos,4)
	for i in 42:
		game.simulate(1.0/60,Vector2.ZERO,false)
	check(not sound.voice.playing and not sound.spotted,"hearing and suspicion alone do not trigger dialogue")
	capture.clear_buffer()
	for i in 8:
		game.simulate(1.0/60,Vector2.ZERO,false)
	var level := await peak()
	check(level.length()>0.01 and sound.voice.playing and sound.voice.stream==sound.FOUND,"audible found line on detection")
	await listen(0.95)
	watch(2.1,true)
	check(not sound.voice.playing and sound.spotted,"found line plays once")
	watch(0.2,false)
	check(not sound.voice.playing and sound.spotted,"brief occlusion does not trigger a question")
	capture.clear_buffer()
	watch(0.25,false)
	level = await peak()
	check(level.length()>0.01 and sound.voice.playing and sound.voice.stream==sound.LOST_CAT,"audible question soon after a long chase")
	# 「見つけた！」の最中に見失う場面
	game.start()
	watch(0.9,true)
	check(sound.voice.playing and sound.voice.stream==sound.FOUND,"found line on a new attempt")
	await watch_line()
	watch(1.8,false)
	check(not sound.voice.playing and sound.spotted and game.keeper.alert==0,"silence after the found line ends")
	watch(0.3,false)
	check(sound.voice.playing and sound.voice.stream==sound.LOST_CAT,"question after the silence")
	# 「どこ行ったの？」の最中に見つけて、また見失う場面。stop()で、終わってから次のセリフに移る直前の1コマを再現
	watch(0.9,true)
	watch(0.5,false)
	sound.voice.stop()
	watch(1.0/60,false)
	check(not sound.voice.playing and sound.found_pending and sound.spotted,"question is not repeated before the found line")
	sound.play_next_line()
	check(sound.voice.playing and sound.voice.stream==sound.FOUND,"found line follows the question")
	await watch_line()
	watch(2.1,false)
	check(sound.voice.playing and sound.voice.stream==sound.LOST_CAT,"question again after losing the cat")
	owner = game.keeper
	owner.position = Vector2(-5.55,2.125)
	owner.forward = Vector2.LEFT
	for i in 50:
		game.simulate(1.0/60,Vector2.ZERO,false)
	check(sound.found_pending and sound.voice.stream==sound.LOST_CAT,"rediscovery waits until the question finishes")
	game.set_phase(game.Phase.LOST)
	await listen(1.5)
	check(sound.voice.playing and sound.voice.stream==sound.FOUND and sound.meow_pending,"rapid rediscovery still speaks before capture reply")
	sound.toggle_mute()
	check(not sound.voice.playing and not sound.found_pending and not sound.meow_pending,"mute clears dialogue queue")
	sound.toggle_mute()
	game.start()
	game.pos = Vector2(0,-4.75)
	game.hiding = 1
	owner = game.keeper
	owner.position = Vector2(0,-3.5)
	owner.mode = owner.Mode.PEEK
	owner.inspect_id = 1
	owner.forward = Vector2.UP
	owner.crouch = 1.0
	for i in 50:
		game.simulate(1.0/60,Vector2.ZERO,false)
	await listen(0.1)
	check(sound.voice.playing and sound.voice.stream==sound.FOUND,"owner speaks when spotting cat under table")
	game.set_phase(game.Phase.LOST)
	check(sound.meow_pending and not sound.meow.playing,"quick catch waits for last syllable")
	await listen(1.2)
	check(sound.meow.playing and not sound.voice.playing,"cat replies after found line")
	game.start()
	check(not sound.spotted and not sound.meow_pending and not sound.meow.playing,"retry clears dialogue state")

func run():
	capture.buffer_length = 1.0
	AudioServer.add_bus_effect(0,capture)
	game = load("res://main.tscn").instantiate()
	game.record = game.Record.new("res://.tools/sound-test.dat")
	root.add_child(game)
	game.set_physics_process(false)
	sound = game.sound
	sound.set_focus(true)
	var level := await peak()
	check(sound.music.stream.loop and level.length()>0.001,"looping music on title")
	game.start()
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(sound.music.stream_paused and game.phase==game.Phase.PAUSE,"silent background")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	check(not sound.music.stream_paused,"music resumes on focus")
	game.hud.click(Vector2(1070,280))
	game.hud.drag(Vector2(870,280))
	game.hud.end_drag(true)
	await listen(0.15)
	capture.clear_buffer()
	level = await peak()
	check(level.length()<0.0001,"music off")
	game.hud.click(Vector2(940,373))
	game.hud.end_drag(true)
	level = await step_at(1,0)
	check(level.length()<0.0001,"effects off")
	game.hud.click(Vector2(1161,373))
	game.hud.end_drag(true)
	level = await peak()
	check(level.length()>0.01,"preview cat step at chosen volume")
	game.set_phase(game.Phase.PLAY)
	var right := await step_at(1,0)
	var left := await step_at(1,PI)
	var far := await step_at(9,0)
	check(right.y>right.x*1.2 and left.x>left.y*1.2,"slippers follow view direction")
	check(right.y>far.y*3 and far.y>0,"slippers recede with distance")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_M
	game._input(event)
	level = await step_at(1,0)
	check(level.length()<0.0001,"mute footsteps")
	game._input(event)
	game.pos = Vector2(0,-6.4)
	game.hiding = -1
	game.keeper.position = Vector2(2,-6.4)
	for i in 5:
		game.simulate(1.0/60,Vector2.LEFT,true)
	level = await peak()
	check(level.length()>0.01 and game.noise>0 and game.stride<2*PI,"short sprint makes a sound on first step")
	game.start()
	game.pos = Vector2(7.3,5.94)
	game.hiding = -1
	game.keeper.position = Vector2(5.5,5.5)
	for i in 6:
		game.simulate(1.0/60,Vector2.DOWN,false)
	level = await peak()
	check(level.length()>0.01 and game.swish>0,"curtain on crossing")
	game.start()
	await listen(0.25)
	capture.clear_buffer()
	game.snack.appear(3)
	game.snack.spot = game.pos
	game.simulate(1.0/60,Vector2.ZERO,false)
	level = await peak()
	check(level.length()>0.01 and game.snack.eaten==1,"chime on eating a snack")
	game.start()
	await listen(0.25)
	capture.clear_buffer()
	game.pos = game.prank.SPOTS[1]
	game.hiding = -1
	game.prank.near = 1
	game.prank.held = 0.99
	game.simulate(1.0/60,Vector2.ZERO,false)
	level = await peak()
	check(level.length()>0.01 and game.prank.done==[1],"crash on a prank")
	game.start()
	game.pos = Vector2(0,-4.75)
	game.hiding = 1
	game.keeper.position = Vector2(0,-3.5)
	game.keeper.inspect_nearest(1,game.keeper.position)
	for i in 10:
		game.simulate(1.0/60,Vector2.ZERO,false)
	level = await peak()
	check(level.length()>0.01 and sound.rustle.playing and sound.target_db< -10,"nearby peek and quieter music")
	game.set_phase(game.Phase.LOST)
	capture.clear_buffer()
	level = await peak()
	check(level.length()>0.01,"meow on capture")
	game.start()
	await listen(0.25)
	capture.clear_buffer()
	level = await peak()
	check(level.length()<0.0001,"no lingering sounds on retry")
	check_near()
	await check_chase()
	await check_voice()
	AudioServer.remove_bus_effect(0,0)
	print("SOUND FAILURES ",failures)
	if failures:
		quit(failures)
	else:
		game.show_title()
		sound.set_level(true,0.6)
		game.hud.click(game.hud.EXIT.get_center())
		await create_timer(1.0).timeout
		printerr("FAIL exit from title")
		quit(1)
