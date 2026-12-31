extends Node3D

const Owner := preload("res://game/owner.gd")
const House := preload("res://game/house.gd")
const Record := preload("res://game/record.gd")
const BONUS_RADIUS := 5.0
# 走り続けられる秒数、空から満タンまでの回復秒数、再び走れる体力の割合
const RUN_TIME := 8.0
const REST_TIME := 6.0
const HIDDEN_REST_TIME := 3.0
const RECOVERED := 0.6
enum Phase { TITLE, PLAY, PAUSE, LOST }
var record := Record.new()

func tenths() -> int:
	return floori(elapsed*10+0.00001)

func in_bonus_range() -> bool:
	return pos.distance_squared_to(keeper.position)<=BONUS_RADIUS*BONUS_RADIUS

func score() -> int:
	# Keep fractional seconds across changes of multiplier. Round only the total.
	return floori(elapsed+bonus_time+0.00001)+snack.points()+prank.points()

var room := House.new()
var actors := preload("res://game/actors.gd").new()
var hud := preload("res://game/hud.gd").new()
var sound := preload("res://game/sound.gd").new()
var fingers := preload("res://game/touch.gd").new()
var snack := preload("res://game/snack.gd").new()
var prank := preload("res://game/prank.gd").new()
var keeper: Owner
var camera := Camera3D.new()
var front: Array[Node3D] = []
var phase := Phase.TITLE
var elapsed := 0.0
var bonus_time := 0.0
var clock := 0.0
var result_time := 0.0
var pos := House.START
var facing := Vector2.UP
var hiding := -1
var yaw := 0.0
var pitch := 0.0
var sensitivity := 1.0:
	set(value):
		sensitivity = clampf(value,0.3,2.0)
		hud.queue_redraw()
var stride := 0.0
var walking := false
var running := false
var stamina := 1.0
var tired := false
var swish := 0.0
var arm_length := 0.0
var noise := 0.0
var closing := false
var web := OS.has_feature("web")
var mouse_locked := false
var mouse_free := 0.0
var touch := false

func _ready():
	get_tree().auto_accept_quit = false
	add_child(room)
	room.build()
	actors.build(self,room.art)
	add_child(snack)
	snack.build(room.art)
	add_child(prank)
	prank.build(room.art,room)
	add_child(camera)
	camera.near = 0.025
	camera.far = 42
	for side in [-1,1]:
		var paw := room.art.group(camera,Vector3(0.108*side,-0.129,-0.183))
		front.append(paw)
		room.art.ball(paw,Vector3(0,0,0.056),Vector3(0.066,0.064,0.129),"f59038")
		room.art.ball(paw,Vector3.ZERO,Vector3(0.069,0.058,0.079),"fff3da")
		for k in [-1,1]:
			room.art.ball(paw,Vector3(k*0.014,0.004,-0.013),Vector3(0.024,0.048,0.049),"fff3da")
	hud.game = self
	fingers.game = self
	add_child(hud)
	add_child(sound)
	if web:
		set_touch(bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches",true)))
	show_title()

func set_phase(next: Phase):
	phase = next
	mouse_locked = false
	mouse_free = 0
	hud.end_drag(false)
	fingers.reset()
	sound.change_phase(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if phase==Phase.PLAY and not touch else Input.MOUSE_MODE_VISIBLE
	hud.queue_redraw()

# 最後に使った操作方法への切り替え
func set_touch(on: bool):
	if touch==on:
		return
	touch = on
	mouse_locked = false
	mouse_free = 0
	fingers.reset()
	if touch:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.layout()

# 切り替えで画面配置が変わっても、押した場所を保つHUD座標
func switch_input(on: bool, at: Vector2) -> Vector2:
	if touch==on:
		return at-hud.position
	var before := get_viewport().get_final_transform()
	set_touch(on)
	return get_viewport().get_final_transform().affine_inverse()*(before*at)-hud.position

func look(relative: Vector2):
	yaw -= relative.x*0.003*sensitivity
	pitch = clampf(pitch-relative.y*0.0027*sensitivity,-0.9,0.73)

func show_title():
	set_phase(Phase.TITLE)
	room.clear_boxes()
	snack.reset()
	prank.reset()
	keeper = Owner.new(room)
	draw_boxes()
	actors.person.visible = false
	actors.cat.visible = true
	actors.cat.position = Vector3(-1.83,0.013,-5.63)
	actors.cat.rotation.y = PI+0.22
	actors.cat.scale = Vector3.ONE
	room.curtain.rotation.x = 0
	camera.fov = 42
	camera.position = Vector3(-1.78,0.55,-4.30)
	camera.look_at(Vector3(-2.17,0.29,-5.63))
	for paw in front:
		paw.hide()
	actors.animate_cat(clock,0,false)

func start():
	sound.reset_chase()
	room.clear_boxes()
	snack.reset()
	prank.reset()
	keeper = Owner.new(room)
	pos = House.START
	facing = Vector2.RIGHT
	hiding = room.hiding(pos)
	record.updated = false
	stride = 0
	yaw = -PI/2
	pitch = 0
	swish = 0
	noise = 0
	arm_length = 0
	elapsed = 0
	bonus_time = 0
	result_time = 0
	walking = false
	running = false
	stamina = 1.0
	tired = false
	actors.towel.rotation.x = 0
	actors.person.visible = true
	set_phase(Phase.PLAY)
	display_play(0)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		request_exit()
	# ブラウザから届くのはウィンドウ側の通知のみ
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT or (web and what==NOTIFICATION_WM_WINDOW_FOCUS_OUT):
		sound.set_focus(false)
		hud.end_drag(false)
		if phase==Phase.PLAY:
			set_phase(Phase.PAUSE)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN or (web and what==NOTIFICATION_WM_WINDOW_FOCUS_IN):
		sound.set_focus(true)

func request_exit():
	if closing:
		return
	closing = true
	set_physics_process(false)
	set_process_input(false)
	sound.stop_all()
	# Allow pending playbacks to drain on the audio thread.
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()

func _input(event):
	if event is InputEventScreenTouch:
		var at := switch_input(true,event.position)
		if event.pressed:
			fingers.press(event.index,at)
		else:
			fingers.release(event.index,at,event.canceled)
	elif event is InputEventScreenDrag:
		fingers.drag(event.index,event.position-hud.position)
	elif event is InputEventMouseMotion and phase==Phase.PLAY:
		if not touch:
			look(event.screen_relative)
	elif event is InputEventMouseMotion and phase==Phase.PAUSE:
		hud.drag(event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			var at := switch_input(false,event.position)
			if web and phase==Phase.PLAY:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			hud.click(at)
		else:
			hud.end_drag(true)
	elif event is InputEventKey and event.pressed and not event.echo:
		set_touch(false)
		match event.keycode:
			KEY_M:
				hud.toggle_sound()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if phase==Phase.PAUSE:
					set_phase(Phase.PLAY)
				elif phase!=Phase.PLAY:
					start()
			KEY_ESCAPE:
				if phase==Phase.PLAY:
					set_phase(Phase.PAUSE)
				elif phase==Phase.PAUSE:
					# ブラウザのEscはマウス固定の解除専用
					if not web:
						set_phase(Phase.PLAY)
				else:
					show_title()
			KEY_R:
				if phase==Phase.PAUSE:
					start()
			KEY_LEFT,KEY_RIGHT:
				if phase==Phase.PAUSE:
					sensitivity += 0.1 if event.keycode==KEY_RIGHT else -0.1

# マウス固定中のEscはゲームに届かないため、固定の解除を休憩の合図に使用
func watch_mouse(dt: float):
	var locked := Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	if phase!=Phase.PLAY:
		# 休憩後に遅れて届いた固定の解除
		if locked:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif mouse_locked and not locked:
		set_phase(Phase.PAUSE)
	else:
		mouse_locked = locked
		mouse_free = 0.0 if locked else mouse_free+dt

func _physics_process(dt):
	if web and not touch:
		watch_mouse(dt)
	if phase==Phase.PLAY:
		var keys := Vector2(
			int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
		var turn := int(Input.is_key_pressed(KEY_LEFT))-int(Input.is_key_pressed(KEY_RIGHT))
		yaw += turn*dt*2.3
		var direction := fingers.direction() if touch else keys.normalized()
		simulate(dt,direction.rotated(-yaw),fingers.running() or Input.is_key_pressed(KEY_SHIFT))
		if phase==Phase.PLAY:
			display_play(dt)
	if phase!=Phase.PAUSE:
		clock += dt
		if phase==Phase.TITLE:
			actors.animate_cat(clock,0,false)
		elif phase==Phase.LOST:
			result_time += dt
			display_result()
		hud.queue_redraw()

func simulate(dt: float, direction: Vector2, sprint: bool):
	elapsed += dt
	keeper.adapt(elapsed)
	swish = maxf(0,swish-dt)
	noise = maxf(0,noise-dt)
	var old := pos
	var previous := hiding
	running = sprint and not tired and hiding not in House.LOW and direction.length()>0
	var speed := 1.0 if hiding in House.LOW else (3.6 if running else 1.4)
	pos = room.walk(pos,direction*dt*speed)
	# The player can turn away from a close encounter, but cannot run through feet.
	if hiding not in House.LOW and pos.distance_to(keeper.position)<0.39 and pos.distance_to(keeper.position)<old.distance_to(keeper.position):
		pos = old
	walking = pos.distance_squared_to(old)>0.000001
	hiding = room.hiding(pos,previous)
	if running and walking:
		stamina = maxf(0,stamina-dt/RUN_TIME)
	else:
		stamina = minf(1,stamina+dt/(HIDDEN_REST_TIME if hiding>=0 else REST_TIME))
	tired = stamina<=0 or (tired and stamina<RECOVERED)
	if walking:
		facing = facing.slerp(direction,minf(1.0,dt*14))
		var last := floori(stride/PI)
		stride += old.distance_to(pos)*PI/0.26
		var step := floori(stride/PI)
		if step!=last:
			sound.play_paw(step,running,hiding in House.LOW)
			if running and hiding not in House.LOW:
				keeper.hear(pos,Owner.LEVELS[keeper.level].hearing)
				noise = 0.23
	if House.CURTAIN.has_point(pos) and not House.CURTAIN.has_point(old):
		swish = 1.3
		sound.play_curtain()
		noise = 0.7
		keeper.hear(pos,3)
	var before := keeper.position
	var old_step := floori(keeper.stride/PI)
	var last_mode := keeper.mode
	var caught := keeper.tick(dt,pos,facing,hiding,previous)
	pos = room.push_out(pos)
	if hiding not in House.LOW and keeper.position.distance_to(pos)<0.39 and keeper.position.distance_to(pos)<before.distance_to(pos):
		keeper.position = before
		keeper.moving = false
	if in_bonus_range():
		bonus_time += dt
	if snack.tick(dt,pos,room.room_index(pos)):
		sound.play_snack()
	var fallen := prank.tick(dt,pos,direction==Vector2.ZERO and hiding<0)
	if fallen>=0:
		sound.play_crash()
		noise = 0.7
		# 先回りをやめて、家のどこからでも音の場所へ
		keeper.guess_from = Vector2.INF
		keeper.hear(prank.SPOTS[fallen],INF)
	if caught:
		set_phase(Phase.LOST)
		record.finish(score())
	if phase==Phase.PLAY:
		sound.chasing = keeper.mode==Owner.Mode.CHASE
		sound.place_listener(pos,yaw,keeper.position)
		sound.update_sighting(keeper)
		var step := floori(keeper.stride/PI)
		if keeper.moving and old_step!=step:
			sound.play_step(step)
		if keeper.mode!=last_mode and keeper.mode in [Owner.Mode.PEEK,Owner.Mode.PLUG]:
			sound.play_peek()

func draw_boxes():
	for id in room.boxes:
		room.boxes[id].visible = id in room.plugged
	# ふさぎ終わるまでは、飼い主が手前の箱を1つ押し込む動き
	var parcel: Node3D = room.parcel
	parcel.visible = keeper.mode==Owner.Mode.PLUG
	if parcel.visible:
		var at := keeper.position+keeper.forward*lerpf(0.45,0.75,smoothstep(0.0,1.0,keeper.timer/Owner.PLUG_TIME))
		parcel.position = Vector3(at.x,0,at.y)
		parcel.rotation.y = -Vector2.UP.angle_to(keeper.forward)

func display_play(dt: float):
	draw_boxes()
	snack.display(clock)
	prank.display(dt,clock)
	actors.cat.position = Vector3(pos.x,0,pos.y)
	actors.cat.rotation.y = -Vector2.UP.angle_to(facing)
	actors.animate_cat(clock,stride,walking)
	actors.person.position = Vector3(keeper.position.x,0,keeper.position.y)
	actors.person.rotation.y = -Vector2.UP.angle_to(keeper.forward)
	actors.animate_owner(keeper.stride,keeper.moving,keeper.crouch,clampf(keeper.reach_time*2,0,1),keeper.look)
	var cloth_distance := House.CURTAIN.grow(0.4).has_point(keeper.position)
	room.curtain.rotation.x = sin(swish*12)*0.055*swish + (0.13 if cloth_distance else 0.0)
	var low := hiding>=0 and hiding!=6
	camera.fov = 74 if low else 67
	var height := 0.166 if low else 0.37
	var pivot := Vector3(pos.x,height,pos.y)
	var down := clampf(pitch,-0.36,0.36) if low else pitch-0.21
	camera.rotation = Vector3(down,yaw,0)
	var back := camera.basis.z
	var limit := 0.0
	if not low:
		var hit := room.ray(pivot,pivot+back*1.6)
		limit = maxf(0,hit.distance_to(pivot)-0.1)
		if back.y < 0:
			limit = minf(limit,(height-0.10)/-back.y)
	arm_length = minf(limit,arm_length+dt*4.6)
	camera.position = pivot+back*arm_length
	actors.cat.visible = arm_length>0.81
	for i in front.size():
		front[i].visible = low
		front[i].position.y = -0.132+(sin(stride+i*PI)*0.012 if walking else 0.0)

func display_result():
	snack.hide()
	for paw in front:
		paw.hide()
	actors.cat.show()
	camera.fov = 45
	var t := smoothstep(0.0,0.85,result_time)
	# Use a clear patch of floor for the pickup shot, even after a corner catch.
	actors.person.position = Vector3(-1.95,0,-5.73)
	actors.person.rotation.y = PI
	actors.animate_owner(0,false,1-t,0)
	for i in 2:
		var hand = actors.hands[i]
		hand.position = hand.position.lerp(Vector3((i*2-1)*0.13,1.09,-0.43),t)
		actors.segment(actors.arms[i*2+1],Vector3((i*2-1)*0.33,0.99,-0.13),hand.position)
	actors.towel.position = actors.hands[0].position+Vector3(-0.07,0,0.05)
	actors.cat.position = Vector3(-1.95,0.03+t*0.93,-5.34)
	actors.cat.rotation.y = PI
	actors.animate_cat(clock,0,false)
	camera.position = Vector3(-1.95,1.1,-3.16)
	camera.look_at(Vector3(-2.52,1.02,-5.73))
