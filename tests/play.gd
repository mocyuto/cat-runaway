extends SceneTree

const STEP := 1.0/60.0
var game
var failures := 0
var count := 0

func _initialize():
	test.call_deferred()

func check(condition: bool, what: String):
	count += 1
	if not condition:
		failures += 1
		printerr("FAIL ",what)
	else:
		print("PASS ",what)

func wait_seconds(seconds: float):
	for i in roundi(seconds/STEP):
		if game.phase!=game.Phase.PLAY:
			break
		game.simulate(STEP,Vector2.ZERO,false)

func key(code: Key):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	game._input(event)

func test():
	DirAccess.make_dir_recursive_absolute("res://.tools")
	game = load("res://main.tscn").instantiate()
	var file := "res://.tools/test-%s.dat" % Time.get_ticks_usec()
	game.record = game.Record.new(file)
	root.add_child(game)
	game.set_physics_process(false)
	key(KEY_ENTER)
	check(game.phase==game.Phase.PLAY and game.hiding==4,"start behind sofa")
	wait_seconds(0.6)
	key(KEY_ESCAPE)
	var last: Vector2 = game.keeper.position
	game._physics_process(STEP)
	check(game.phase==game.Phase.PAUSE and game.tenths()==6 and last==game.keeper.position,"freeze")
	key(KEY_RIGHT)
	key(KEY_ESCAPE)
	check(game.phase==game.Phase.PLAY and game.sensitivity>1,"resume")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.phase==game.Phase.PAUSE,"pause on focus loss")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	key(KEY_R)
	check(game.elapsed==0 and not FileAccess.file_exists(file),"discard attempt")
	check(game.Record.format(2074)=="03:27.4","time format")
	check_web()
	check_scoring()
	check_share()
	check_routes()
	check_patrol()
	check_sight()
	check_gameplay(file)
	game.sound.stop_all()
	await create_timer(0.4).timeout
	print("CHECKS ",count," FAILURES ",failures)
	quit(failures)

func check_web():
	for weight in ["Medium","Black"]:
		var font: Font = load("res://fonts/ZenMaruGothic-%s.ttf" % weight)
		var missing := ""
		for name in ["hud","house"]:
			for c in FileAccess.get_file_as_string("res://game/%s.gd" % name):
				# The web build spells out this key.
				if c.unicode_at(0)>32 and c!="↵" and not font.has_char(c.unicode_at(0)):
					missing += c
		check(missing=="","web font %s has every character %s" % [weight,missing])
	game.web = true
	game.start()
	game._physics_process(STEP)
	check(game.phase==game.Phase.PLAY and game.mouse_free>0,"web play without a mouse lock")
	game.mouse_locked = true
	game._physics_process(STEP)
	check(game.phase==game.Phase.PAUSE,"web pause when the browser releases the mouse")
	key(KEY_ESCAPE)
	check(game.phase==game.Phase.PAUSE,"web Esc never resumes")
	key(KEY_ENTER)
	check(game.phase==game.Phase.PLAY and not game.mouse_locked and game.mouse_free==0,"web resume")
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(game.phase==game.Phase.PAUSE and not game.sound.focused,"web pause and mute on focus loss")
	game._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	check(game.sound.focused,"web sound returns with focus")
	game.web = false
	key(KEY_R)

func check_scoring():
	game.start()
	wait_seconds(1.0)
	check(game.hiding==4 and game.score()==2,"hidden in range earns two points per second")
	game.start()
	game.pos = Vector2(-7.5,2.0)
	# Keep the owner stationary during a search, behind the walls.
	var owner = game.keeper
	owner.mode = owner.Mode.SEARCH
	owner.path.clear()
	owner.position = Vector2(-7.5,-3.01)
	wait_seconds(1.0)
	check(not game.in_bonus_range() and game.score()==1 and game.bonus_time==0,"5.01 metres earns one point per second")
	wait_seconds(0.6)
	owner.position = Vector2(-4.5,-2.0)
	wait_seconds(0.7)
	check(game.in_bonus_range() and is_equal_approx(game.bonus_time,0.7),"exactly five metres on a diagonal earns double points")
	check(game.score()==3 and game.tenths()==23,"fractional seconds survive multiplier changes")
	key(KEY_ESCAPE)
	for i in 60:
		game._physics_process(STEP)
	check(game.score()==3 and game.tenths()==23,"pause freezes points and time")
	key(KEY_R)
	check(game.score()==0 and game.bonus_time==0 and game.record.best==0,"discarding a run clears bonus without saving")
	check(game.Record.PATH!="user://best-time.dat","time records kept separate from points")

func check_share():
	var hud = game.hud
	var opened: Array[String] = []
	hud.open_url = func(url: String): opened.append(url)
	var at: Vector2 = hud.SHARE.get_center()
	game.start()
	game.elapsed = 30.0
	game.bonus_time = 12.0
	hud.click(at)
	game.set_phase(game.Phase.PAUSE)
	hud.click(at)
	game.show_title()
	hud.click(at)
	check(opened.is_empty(),"share works only on the result screen")
	game.set_phase(game.Phase.LOST)
	hud.click(at)
	check(opened.size()==1 and game.phase==game.Phase.LOST and game.score()==42,"share keeps the result")
	var url: String = "" if opened.is_empty() else opened[0]
	check(url.begins_with("https://x.com/intent/post?text=") and url.to_utf8_buffer().size()==url.length()
		and not " " in url,"share address is encoded")
	var parts := url.get_slice("?",1).split("&")
	check(parts.size()==2 and parts[0].uri_decode()=="text=「おふろはイヤ！」で 42 点とったよ！"
		and parts[1].uri_decode()=="url=https://yutosuzuki.com/games/cat-runaway/","share text and game address")
	hud.click(hud.TITLE.get_center())
	check(game.phase==game.Phase.TITLE,"result returns to title")
	game.set_phase(game.Phase.LOST)
	key(KEY_ENTER)
	check(game.phase==game.Phase.PLAY and opened.size()==1,"Return replays without sharing")
	hud.open_url = OS.shell_open

func check_routes():
	var house = game.room
	var start := Vector2(-4.5,-0.5)
	for i in house.ENTRIES.size():
		for p in house.ENTRIES[i]:
			var path: PackedVector2Array = house.route(start,p)
			check(not path.is_empty() and path[-1].distance_to(p)<0.001,"approach %d %s" % [i,p])
	for id in [7,8]:
		var endpoints: Array = house.ENTRIES[id]
		for side in 2:
			var p: Vector2 = endpoints[side]
			var end: Vector2 = endpoints[1-side]
			var delta := p.direction_to(end)*0.025
			for i in 60:
				p = house.walk(p,delta)
			check(p.distance_to(end)<0.001,"cat crosses passage %d" % id)
		var detour: PackedVector2Array = house.route(endpoints[0],endpoints[1])
		check(detour.size()>30 and detour[-1]==endpoints[1],"human goes around passage %d" % id)
	for pair in [[Vector2(-7.6,2.1),Vector2(-7.6,0.2)],[Vector2(0,-6),Vector2(0,-3.5)],[Vector2(9,0.25),Vector2(6.25,0.25)],[Vector2(7,-6),Vector2(7,-4)]]:
		var p: Vector2 = pair[0]
		var delta := p.direction_to(pair[1])*0.025
		for i in roundi(p.distance_to(pair[1])/0.025):
			p = house.walk(p,delta)
		check(p.distance_to(pair[1])<0.001,"crawl through "+str(pair[0]))

func check_patrol():
	var npc = game.Owner.new(game.room)
	var still := 0
	var longest := 0
	var peeks := {}
	var last_mode = npc.mode
	for i in 36000:
		npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		still = 0 if npc.moving else still+1
		longest = maxi(still,longest)
		if npc.mode==npc.Mode.PEEK and last_mode!=npc.mode:
			if not peeks.has(npc.inspect_id):
				peeks[npc.inspect_id] = {}
			peeks[npc.inspect_id][npc.position] = true
		last_mode = npc.mode
	print("600 seconds visits ",npc.visits," sites ",npc.inspections," longest stop ",longest*STEP)
	check(npc.visits.min()>=2 and longest<5*60,"patrol all rooms without stalling")
	for i in [0,1,2,3]:
		check(peeks.get(i,{}).size()>=2,"peek from alternate sides %d" % i)
	var guard = game.Owner.new(game.room)
	var center: Vector2 = game.room.HIDES[2].get_center()
	guard.position = Vector2(6.25,0.25)
	guard.order(guard.Mode.PATROL,guard.position,2)
	var caught := false
	for i in 900:
		if guard.tick(STEP,center,Vector2.UP,2,2):
			caught = true
			break
	check(caught and guard.position.x>center.x,"reach the bed centre after going around")

func check_sight():
	var npc = game.Owner.new(game.room)
	npc.position = Vector2(-7.6,-1)
	npc.forward = Vector2.DOWN
	check(not npc.sees(game.pos,game.facing,game.hiding),"sofa blocks view")
	npc.position = Vector2(-5.55,2.125)
	npc.forward = Vector2.LEFT
	check(npc.sees(game.pos,game.facing,game.hiding),"visible along wall")
	npc.position = Vector2(-2.6,1.6)
	npc.forward = Vector2.LEFT
	check(not npc.sees(Vector2(-3.5,1.6),Vector2.UP,-1),"wall occlusion")
	npc.position = Vector2(0,-3.5)
	npc.forward = Vector2.UP
	check(not npc.sees(Vector2(0,-4.75),Vector2.UP,1),"cloth blocks standing view")
	npc.crouch = 1
	check(npc.sees(Vector2(0,-4.75),Vector2.UP,1),"head low enough to see under cloth")
	npc.hear(Vector2(0,-7),3)
	check(npc.mode==npc.Mode.PATROL,"quiet outside hearing radius")
	npc.hear(Vector2(0,-7),4)
	check(npc.mode==npc.Mode.SEARCH,"investigate footfalls")

func check_gameplay(file: String):
	game.start()
	wait_seconds(100)
	print("stationary behind sofa ",game.elapsed, " ", game.keeper.mode)
	check(game.phase==game.Phase.LOST,"cannot stay behind sofa forever")
	var score := int(game.score())
	for i in 60:
		game._physics_process(STEP)
	check(game.score()==score,"capture freezes the score")
	check(score>0 and game.record.updated and game.Record.new(file).best==score,"saved score reload")
	key(KEY_ENTER)
	check(game.elapsed==0 and game.keeper.visits.max()==0 and not game.record.updated,"retry resets patrol")
	game.pos = Vector2(0,-4.75)
	game.hiding = 1
	wait_seconds(80)
	check(game.phase==game.Phase.LOST,"unwitnessed table discovery and capture")
	check(game.Record.new(file).best==maxi(score,game.score()),"best score retained")
	game.start()
	game.pos = Vector2(0,-4.75)
	game.hiding = 1
	game.keeper.position = Vector2(0,-3.5)
	game.keeper.inspect_nearest(1,game.keeper.position)
	wait_seconds(0.45)
	check(game.keeper.mode==game.Owner.Mode.PEEK and game.keeper.crouch<0.5,"warning before peek")
	for i in 110:
		game.simulate(STEP,Vector2.UP,false)
	check(game.phase==game.Phase.PLAY and game.pos.y< -5.6 and game.keeper.reach_time==0,"opposite exit")
	game.start()
	game.pos = Vector2(-8.2,-2.36)
	game.hiding = 9
	wait_seconds(0.5)
	check(game.phase==game.Phase.PLAY and game.tenths()==5,"cat house is not a goal")
	game.start()
	game.pos = Vector2(7.3,5.94)
	game.hiding = -1
	game.keeper.position = Vector2(5.5,5.5)
	for i in 6:
		game.simulate(STEP,Vector2.DOWN,false)
	check(game.swish>0 and game.keeper.mode==game.Owner.Mode.SEARCH,"curtain triggers investigation")
	for z in [6.25,6.10]:
		game.start()
		game.pos = Vector2(7.3,z)
		game.facing = Vector2.RIGHT
		game.hiding = game.room.hiding(game.pos)
		game.keeper.position = Vector2(7.3,5.0)
		game.keeper.forward = Vector2.DOWN
		check(not game.keeper.sees(game.pos,game.facing,game.hiding),"cloth obscures at a distance")
		game.keeper.hear(Vector2(7.3,5.99),3)
		wait_seconds(6)
		check(game.phase==game.Phase.LOST,"can part and search the curtain at %.2f" % z)
