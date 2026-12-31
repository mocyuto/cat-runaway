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
	seed(26)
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
	check_touch()
	check_scoring()
	check_snack()
	check_prank()
	check_share()
	check_routes()
	check_openings()
	check_patrol(0)
	check_patrol(4)
	check_patrol(game.Owner.LEVELS.size()-1)
	check_levels()
	check_look()
	check_stamina()
	check_hurry()
	check_boxes()
	check_hopping()
	check_feint()
	check_ambush()
	check_sight()
	check_gameplay(file)
	check_narrow_gaps()
	game.sound.stop_all()
	await create_timer(0.4).timeout
	print("CHECKS ",count," FAILURES ",failures)
	quit(failures)

func check_web():
	for weight in ["Medium","Black"]:
		var font: Font = load("res://fonts/ZenMaruGothic-%s.ttf" % weight)
		var missing := ""
		for name in ["hud","house","prank"]:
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

func finger(index: int, at: Vector2, pressed := true):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at+game.hud.position
	event.pressed = pressed
	game._input(event)

func slide(index: int, at: Vector2):
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at+game.hud.position
	# ブラウザ版では別の指との差が入る値
	event.relative = Vector2(900,-900)
	game._input(event)

func check_touch():
	var hud = game.hud
	var fingers = game.fingers
	game.show_title()
	finger(0,hud.START.get_center())
	check(game.touch and game.phase==game.Phase.TITLE,"touch waits for the finger to lift")
	finger(0,hud.START.get_center(),false)
	check(game.phase==game.Phase.PLAY,"touch start")
	var from: Vector2 = game.pos
	var angle: float = game.yaw
	finger(0,Vector2(200,500))
	slide(0,Vector2(200,490))
	check(fingers.direction()==Vector2.ZERO,"touch stick ignores a tiny slide")
	slide(0,Vector2(200,300))
	check(fingers.direction()==Vector2.UP and fingers.stick.length()<=1,"touch stick forward")
	for i in 60:
		game._physics_process(STEP)
	var moved: Vector2 = game.pos-from
	check(moved.length()>0.5 and moved.normalized().dot(Vector2.UP.rotated(-angle))>0.9,"touch walks where the camera looks")
	finger(1,hud.run_center())
	check(fingers.running() and fingers.mover==0,"touch run while moving")
	slide(1,hud.run_center()+Vector2(50,0))
	check(game.yaw<angle and fingers.running(),"touch look with the running finger")
	finger(1,hud.run_center(),false)
	check(not fingers.running() and fingers.direction()==Vector2.UP,"touch stop running")
	finger(2,Vector2(900,400))
	angle = game.yaw
	slide(2,Vector2(850,400))
	check(game.yaw>angle,"touch look")
	finger(4,Vector2(300,600))
	slide(4,Vector2(300,650))
	finger(4,Vector2(300,650),false)
	slide(0,Vector2(200,290))
	check(fingers.direction()==Vector2.UP,"touch extra finger keeps moving")
	finger(0,Vector2(200,290),false)
	check(fingers.direction()==Vector2.ZERO,"touch stop")
	finger(3,hud.PAUSE_TOUCH.get_center())
	finger(3,hud.PAUSE_TOUCH.get_center(),false)
	check(game.phase==game.Phase.PAUSE,"touch pause")
	var track: Rect2 = hud.TRACKS[0]
	var level: float = game.sound.music_level
	finger(0,track.position)
	slide(0,track.get_center())
	check(is_equal_approx(game.sound.music_level,0.5),"touch volume")
	finger(0,hud.AGAIN.get_center(),false)
	check(hud.dragging<0 and game.phase==game.Phase.PAUSE,"touch volume release presses nothing")
	game.sound.set_level(true,level)
	finger(0,hud.CONTINUE.get_center())
	finger(0,hud.CONTINUE.get_center(),false)
	check(game.phase==game.Phase.PLAY,"touch resume")
	finger(0,hud.START.get_center())
	game.set_phase(game.Phase.LOST)
	game.result_time = 0
	finger(0,hud.START.get_center(),false)
	finger(1,hud.START.get_center())
	finger(1,hud.START.get_center(),false)
	check(game.phase==game.Phase.LOST,"touch result survives a moving finger")
	game.result_time = 2
	finger(1,hud.START.get_center())
	finger(1,hud.START.get_center(),false)
	check(game.phase==game.Phase.PLAY,"touch retry")
	finger(0,Vector2(200,500))
	slide(0,Vector2(200,300))
	game._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(game.phase==game.Phase.PAUSE and fingers.direction()==Vector2.ZERO,"touch pause drops held fingers")
	game._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	game.set_phase(game.Phase.PLAY)
	var size: Vector2i = root.size
	root.size = Vector2i(390,844)
	check(hud.upright and game.phase==game.Phase.PAUSE,"touch upright phone pauses")
	finger(0,hud.CONTINUE.get_center())
	finger(0,hud.CONTINUE.get_center(),false)
	check(game.phase==game.Phase.PAUSE,"touch upright phone ignores buttons")
	root.size = Vector2i(844,390)
	finger(0,hud.CONTINUE.get_center())
	root.size = Vector2i(390,844)
	finger(0,hud.CONTINUE.get_center(),false)
	check(game.phase==game.Phase.PAUSE,"touch turning the phone drops a held button")
	root.size = Vector2i(844,390)
	check(not hud.upright and hud.screen.size.x>1280 and is_equal_approx(hud.screen.get_center().x,640),"touch wide phone centres the HUD")
	game.set_touch(false)
	var shift := InputEventScreenTouch.new()
	shift.pressed = true
	# 画面のピクセルで表した位置
	shift.position = Vector2(100,300)
	game.set_phase(game.Phase.PLAY)
	root.push_input(shift)
	var there: Vector2 = root.get_final_transform()*(fingers.origin+hud.position)
	check(game.touch and there.distance_to(shift.position)<2,"first touch lands under the finger %s" % there)
	game.show_title()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = root.get_final_transform()*(hud.START.get_center()+Vector2(150,0)+hud.position)
	game.set_touch(true)
	root.push_input(mouse)
	check(not game.touch and game.phase==game.Phase.PLAY,"first mouse click lands under the pointer")
	root.size = size
	key(KEY_R)
	check(not game.touch and hud.position==Vector2.ZERO and hud.screen.size==Vector2(1280,720),"keyboard returns to the desktop layout")

func check_scoring():
	game.start()
	game.keeper.mode = game.keeper.Mode.SEARCH
	game.keeper.path.clear()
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
	check(game.Record.PATH not in ["user://best-time.dat","user://best-score.dat"],"records from older rules kept separate")

func check_snack():
	var house = game.room
	var snack = game.snack
	for r in snack.SPOTS.size():
		for p in snack.SPOTS[r]:
			var path: PackedVector2Array = house.route(game.House.START,p)
			var open: bool = not house.solid.any(func(rect): return rect.grow(0.3).has_point(p))
			check(house.room_index(p)==r and house.hiding(p)<0 and open and not path.is_empty()
				and path[-1].distance_to(p)<0.1,"snack spot is open and reachable %s" % p)
	game.start()
	check(not snack.out and game.score()==0,"no snack at the start")
	# 飼い主の影響を除いて、おやつだけを進行
	var here: int = house.room_index(game.pos)
	var last := -1
	var apart := true
	var found := {}
	for i in 200:
		snack.tick(snack.timer,game.pos,here)
		apart = apart and snack.out and snack.room not in [here,last]
		last = snack.room
		found[snack.spot] = true
		snack.tick(snack.LIFE-0.1,game.pos,here)
		apart = apart and snack.out
		snack.tick(0.2,game.pos,here)
		apart = apart and not snack.out
	check(apart and snack.eaten==0,"snacks expire and move to another room away from the cat")
	check(found.size()==16,"every other spot is used %d" % found.size())
	game.start()
	game.keeper.mode = game.keeper.Mode.SEARCH
	game.keeper.path.clear()
	snack.appear(here)
	snack.spot = game.pos+Vector2(snack.REACH+0.05,0)
	game.simulate(STEP,Vector2.ZERO,false)
	check(snack.out and snack.eaten==0,"snack stays out of reach")
	key(KEY_ESCAPE)
	var left: float = snack.timer
	for i in 60:
		game._physics_process(STEP)
	check(snack.timer==left,"pause freezes the snack")
	key(KEY_ESCAPE)
	snack.spot = game.pos
	game.simulate(STEP,Vector2.ZERO,false)
	game.display_play(0)
	check(not snack.out and not snack.visible and snack.eaten==1 and game.score()==snack.POINTS,"eating a snack adds points once")
	game.simulate(STEP,Vector2.ZERO,false)
	check(snack.eaten==1 and is_equal_approx(snack.timer,snack.GAP-STEP),"next snack comes after a gap")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(snack.eaten==0 and not snack.out and game.score()==0,"retry clears snacks")
	snack.tick(5.9,game.pos,here)
	var early: bool = snack.out
	snack.tick(0.2,game.pos,here)
	check(not early and snack.out,"first snack after six seconds")
	game.display_play(0)
	game.show_title()
	check(not snack.out and not snack.visible,"title clears the snack")
	# 捕まる直前の飼い主と、出たままのおやつ
	var saved = game.record
	var file := "res://.tools/snack-%s.dat" % Time.get_ticks_usec()
	game.record = game.Record.new(file)
	game.start()
	snack.appear(here)
	snack.eaten = 2
	game.pos = Vector2(0,-1)
	game.hiding = -1
	game.keeper.position = Vector2(0,-0.5)
	game.keeper.forward = Vector2.UP
	game.keeper.alert = 1
	game.keeper.order(game.keeper.Mode.CHASE,game.pos)
	wait_seconds(3)
	game._physics_process(STEP)
	check(game.phase==game.Phase.LOST and not snack.visible,"capture hides the snack")
	check(game.score()>=30 and game.Record.new(file).best==game.score(),"capture saves snack points")
	DirAccess.remove_absolute(file)
	game.record = saved
	game.start()

func check_prank():
	var house = game.room
	var prank = game.prank
	game.start()
	for i in prank.SPOTS.size():
		var p: Vector2 = prank.SPOTS[i]
		var path: PackedVector2Array = house.route(game.House.START,p)
		var apart: bool = not game.snack.SPOTS.any(func(room): return room.any(func(s): return s.distance_to(p)<prank.REACH+game.snack.REACH))
		var open: bool = not game.House.BOXED.any(func(id): return game.keeper.beside(id,p))
		apart = apart and not prank.SPOTS.any(func(s): return s!=p and s.distance_to(p)<3)
		check(house.hiding(p)<0 and apart and open and not path.is_empty() and path[-1].distance_to(p)<0.2,"prank spot is open and reachable %s" % p)
	game.start()
	game.pos = prank.SPOTS[3]
	game.hiding = -1
	game.keeper.position = Vector2(9,6)
	game.keeper.path.clear()
	game.keeper.timer = -9
	wait_seconds(0.9)
	check(prank.done.is_empty() and prank.near==3 and game.keeper.mode==game.Owner.Mode.PATROL,"nothing falls before one second")
	wait_seconds(0.2)
	check(prank.done==[3] and prank.points()==20 and game.score()==21,"standing still pulls one prank")
	check(game.keeper.mode==game.Owner.Mode.SEARCH and game.keeper.target==prank.SPOTS[3],"crash carries across the house")
	wait_seconds(2)
	check(prank.done==[3],"each prank works once")
	key(KEY_ESCAPE)
	key(KEY_R)
	check(prank.done.is_empty() and game.score()==0 and prank.marks[3].visible and prank.falls[3]==0,"retry restores pranks")
	game.pos = prank.SPOTS[3]
	game.hiding = -1
	wait_seconds(0.8)
	game.simulate(STEP,Vector2.RIGHT,false)
	check(prank.held==0 and prank.near==3,"moving starts the wait over")
	game.pos = prank.SPOTS[3]
	wait_seconds(0.8)
	key(KEY_ESCAPE)
	for i in 60:
		game._physics_process(STEP)
	check(prank.done.is_empty(),"pause stops the prank")
	key(KEY_R)
	game.pos = prank.SPOTS[3]
	game.hiding = -1
	for i in 120:
		game.simulate(STEP,Vector2.LEFT,true)
	check(prank.done.is_empty(),"pushing against a wall is not standing still")
	for mode in [game.Owner.Mode.CHASE,game.Owner.Mode.PEEK,game.Owner.Mode.PLUG,game.Owner.Mode.SEARCH]:
		game.start()
		game.pos = prank.SPOTS[0]
		game.hiding = -1
		game.keeper.position = Vector2(1.5,0.5)
		game.keeper.forward = Vector2.DOWN
		game.keeper.order(mode,Vector2(1.5,0.5),1 if mode in [game.Owner.Mode.PEEK,game.Owner.Mode.PLUG] else -1)
		if mode==game.Owner.Mode.SEARCH:
			game.keeper.guess_from = Vector2(-2,-5)
		prank.near = 0
		prank.held = prank.HOLD
		game.keeper.last_seen = game.keeper.target
		if mode==game.Owner.Mode.CHASE:
			# 猫が見えている追跡
			game.keeper.position = Vector2(-4.2,-4.6)
			game.keeper.forward = game.keeper.position.direction_to(game.pos)
			game.keeper.alert = 1
		game.simulate(STEP,Vector2.ZERO,false)
		var came: bool = game.keeper.mode==game.Owner.Mode.SEARCH and game.keeper.target==prank.SPOTS[0]
		check(prank.done==[0] and came==(mode==game.Owner.Mode.SEARCH),"crash calls an owner in mode %d only when free, even heading off" % mode)
	game.display_play(1)
	game.show_title()
	check(prank.done.is_empty() and prank.marks[0].visible,"title restores pranks")
	game.start()

func check_share():
	var hud = game.hud
	check(hud.rank(0)==hud.RANKS[0][1] and hud.rank(49)=="見習いにゃんこ" and hud.rank(50)=="かくれんぼ好き","rank changes exactly at its score")
	check(hud.next_rank(42)=="次の称号まであと8点" and hud.next_rank(50)=="次の称号まであと50点","points to the next rank")
	check(hud.rank(99999)=="伝説のにゃんこ" and hud.next_rank(800)=="いちばん上の称号！","top rank has nothing beyond")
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
	check(parts.size()==2 and parts[0].uri_decode()=="text=「おふろはイヤ！」で 42 点とって、称号「見習いにゃんこ」をもらったよ！"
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

func check_openings():
	var openings := {}
	var found := false
	for i in 30:
		game.start()
		openings[game.keeper.target] = true
		wait_seconds(6)
		found = found or game.keeper.alert>0
	check(openings.size()>=5,"first destination changes between plays")
	check(not found,"opening patrol does not run into a cat at the start")
	game.start()
	# 訪問回数と現在地を変えて、次の部屋の選び方を確認
	var house = game.room
	var npc = game.Owner.new(house)
	var near := true
	var fresh := true
	for i in 300:
		var last := randi()%9
		npc.position = house.center(randi()%9)
		npc.patrol_room = last
		for r in 9:
			npc.visits[r] = randi()%2
		var waiting := range(9).filter(func(r): return npc.visits[r]==npc.visits.min() and r!=last)
		if waiting.is_empty():
			continue
		npc.patrol()
		var chosen: float = npc.position.distance_to(house.center(npc.patrol_room))
		near = near and waiting.filter(func(r): return npc.position.distance_to(house.center(r))<chosen-0.01).size()<3
		fresh = fresh and npc.patrol_room in waiting
	check(near,"next room is one of the three nearest")
	check(fresh,"next room is unvisited and not the last one")
	npc.checks = {0:2,4:1}
	check(range(50).all(func(_i): return npc.least_checked([0,4,9])==9),"least checked place comes first")

func check_patrol(level: int):
	var npc = game.Owner.new(game.room)
	npc.level = level
	var still := 0
	var longest := 0
	var peeks := {}
	var last_mode = npc.mode
	var even := true
	for i in 72000:
		npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		still = 0 if npc.moving else still+1
		longest = maxi(still,longest)
		if npc.mode==npc.Mode.PEEK and last_mode!=npc.mode:
			if not peeks.has(npc.inspect_id):
				peeks[npc.inspect_id] = {}
			peeks[npc.inspect_id][npc.position] = true
		last_mode = npc.mode
		even = even and npc.visits.max()-npc.visits.min()<=1
	print("1200 seconds visits ",npc.visits," longest stop ",longest*STEP)
	check(even,"visit every room before returning at level %d" % level)
	var balanced := true
	for options in npc.SITES+game.room.ENTRIES.slice(0,4):
		var counts: Array = options.map(func(o): return npc.checks.get(o,0))
		balanced = balanced and counts.max()>=1 and counts.max()-counts.min()<=1
	check(balanced,"check every place and entrance evenly at level %d" % level)
	check(npc.visits.min()>=4 and longest<5*60,"patrol all rooms without stalling at level %d" % level)
	for i in [0,1,2,3]:
		check(peeks.get(i,{}).size()>=2,"peek from alternate sides %d at level %d" % [i,level])
	var guard = game.Owner.new(game.room)
	guard.level = level
	var center: Vector2 = game.room.HIDES[2].get_center()
	guard.position = Vector2(6.25,0.25)
	guard.order(guard.Mode.PATROL,guard.position,2)
	var caught := false
	for i in 900:
		if guard.tick(STEP,center,Vector2.UP,2,2):
			caught = true
			break
	# 1回で箱が出る段階では、その場で捕獲
	check(caught and (guard.position.x>center.x or guard.LEVELS[level].patience==1),"reach the bed centre after going around at level %d" % level)

func check_levels():
	var levels: Array = game.Owner.LEVELS
	check(levels.map(func(l): return l.patience)==[3,3,3,3,2,1] and levels.map(func(l): return l.tricks)==[false,false,false,false,true,true]
		and levels[4].at==210 and levels[5].at==300,"tricks start at 3:30 and boxes come sooner")
	check(game.hud.LEVEL_UP.size()==4,"no message at 3:30 and 5:00")
	for i in range(1,levels.size()):
		var a: Dictionary = levels[i-1]
		var b: Dictionary = levels[i]
		if i<4:
			check(b.at>a.at and b.walk>a.walk and b.chase>a.chase and b.notice<a.notice and b.hearing>a.hearing and b.look>a.look,"level %d is harder" % i)
		else:
			check(b.at>a.at and b.walk>=a.walk and b.hearing>=a.hearing and b.pause<=a.pause and b.patience<a.patience
				and ["chase","notice","look"].all(func(k): return b[k]==a[k]),"level %d is harder without a faster chase" % i)
		game.start()
		game.pos = Vector2(-7.6,-7.0)
		game.elapsed = b.at-STEP*1.5
		game.simulate(STEP,Vector2.ZERO,false)
		check(game.keeper.level==i-1,"level %d waits for its time" % i)
		game.simulate(STEP,Vector2.ZERO,false)
		check(game.keeper.level==i,"level %d starts on time" % i)
	check(levels[4].walk>levels[3].walk and levels[4].walk<levels[4].chase and levels[4].hearing>levels[3].hearing and levels[4].pause<levels[3].pause,"brisk patrol starts at 3:30")
	# 部屋に着いてから次へ向かうまで
	for i in [3,4]:
		var npc = game.Owner.new(game.room)
		npc.level = i
		npc.position = Vector2(1.5,0.5)
		npc.order(npc.Mode.PATROL,npc.position)
		var time := 0.0
		while npc.target==Vector2(1.5,0.5) and time<5:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
			time += STEP
		check(absf(time-levels[i].pause)<STEP*2,"looks around for %.1f seconds at level %d" % [time,i])
	check(levels[-1].chase<3.6,"cat can outrun the owner at the last level")
	game.start()
	check(game.keeper.level==0,"retry resets the level")
	# 足音の届く距離と追跡の速さへの反映
	for i in [0,levels.size()-1]:
		game.start()
		game.elapsed = levels[i].at
		game.pos = Vector2(0,-6.4)
		game.hiding = -1
		game.keeper.position = Vector2(5.2,-6.4)
		game.keeper.forward = Vector2.RIGHT
		for j in 5:
			game.simulate(STEP,Vector2.LEFT,true)
		check((game.keeper.mode==game.Owner.Mode.SEARCH)==(i>0),"footsteps five metres away at level %d" % i)
		var npc = game.Owner.new(game.room)
		npc.level = i
		npc.position = Vector2(-2.5,0)
		npc.forward = Vector2.RIGHT
		var time := 0.0
		while npc.mode!=npc.Mode.CHASE and time<2:
			npc.tick(STEP,Vector2(2.5,0),Vector2.UP,-1,-1)
			time += STEP
		check(absf(time-levels[i].notice)<STEP*2,"detection time at level %d" % i)
		var from: Vector2 = npc.position
		for j in 30:
			npc.tick(STEP,Vector2(2.5,0),Vector2.UP,-1,-1)
		check(absf(npc.position.distance_to(from)-levels[i].chase*0.5)<0.1,"chase speed at level %d" % i)
		# 巡回、手がかりのある家具、発見済みの猫がいる家具へ向かう速さ
		for part in ["patrol","clue","sighting"]:
			npc = game.Owner.new(game.room)
			npc.level = i
			npc.position = Vector2(-2.5,0)
			npc.forward = Vector2.RIGHT
			npc.order(npc.Mode.PATROL,Vector2(2.5,0),-1 if part=="patrol" else 0)
			npc.following_clue = part!="patrol"
			var cat := Vector2(30,30)
			if part=="sighting":
				npc.alert = 1.0
				cat = Vector2(2.5,0)
			var before: float = npc.stride
			for j in 30:
				npc.path = game.room.route(npc.position,npc.target)
				if part=="sighting":
					npc.mode = npc.Mode.PATROL
					npc.inspect_id = 0
				npc.tick(STEP,cat,Vector2.UP,0 if part=="sighting" else -1,0)
			var speed: float = levels[i].walk if part=="patrol" else levels[i].chase
			check(absf((npc.stride-before)*0.56/PI-speed*0.5)<0.05,"%s speed at level %d" % [part,i])
	game.start()

func check_stamina():
	# 廊下を往復する猫
	var run := func(seconds: float, sprint: bool) -> float:
		var distance := 0.0
		for i in roundi(seconds/STEP):
			var from: Vector2 = game.pos
			var way := Vector2.RIGHT if game.facing.x>=0 else Vector2.LEFT
			if absf(from.x)>2:
				way = Vector2.LEFT if from.x>0 else Vector2.RIGHT
				game.facing = way
			game.keeper.position = Vector2(8,-6.4)
			game.keeper.order(game.Owner.Mode.PATROL,game.keeper.position)
			game.simulate(STEP,way,sprint)
			distance += from.distance_to(game.pos)
		return distance
	game.start()
	game.pos = Vector2.ZERO
	game.hiding = -1
	var distance: float = run.call(game.RUN_TIME-0.1,true)
	check(not game.tired and absf(distance-3.6*(game.RUN_TIME-0.1))<0.1,"runs at full speed until out of breath")
	run.call(0.2,true)
	check(game.tired,"gets tired after running")
	distance = run.call(1.0,true)
	check(game.tired and not game.running and absf(distance-1.4)<0.05,"a tired cat only walks")
	run.call(game.REST_TIME*game.RECOVERED-1.3,true)
	check(game.tired,"stays tired until rested")
	run.call(0.4,true)
	check(not game.tired and game.running,"runs again after walking it off")
	game.start()
	game.stamina = 0.0
	game.tired = true
	wait_seconds(game.HIDDEN_REST_TIME*game.RECOVERED-0.1)
	check(game.hiding==4 and game.tired,"hidden cat still catching its breath")
	wait_seconds(0.2)
	check(not game.tired,"recovers twice as fast while hidden")
	game.start()
	game.pos = Vector2(0,-7.36)
	game.hiding = -1
	game.keeper.position = Vector2(8,6.4)
	for i in 60:
		game.simulate(STEP,Vector2.UP,true)
	check(game.stamina==1,"pushing against a wall costs nothing")
	game.stamina = 0.2
	game.tired = true
	key(KEY_ESCAPE)
	for i in 60:
		game._physics_process(STEP)
	check(is_equal_approx(game.stamina,0.2),"pause freezes stamina")
	key(KEY_R)
	check(game.stamina==1 and not game.tired,"retry restores stamina")

func check_hurry():
	var levels: Array = game.Owner.LEVELS
	for i in levels.size():
		var npc = game.Owner.new(game.room)
		npc.level = i
		npc.position = Vector2(-2.5,0)
		npc.forward = Vector2.RIGHT
		npc.hear(Vector2(2.5,0),6)
		for j in 30:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		var speed: float = levels[i].chase if i>0 else levels[i].walk
		check(absf(npc.position.distance_to(Vector2(-2.5,0))-speed*0.5)<0.05 and npc.look==0,"speed towards a noise at level %d" % i)
		# 見失った場所への移動
		npc = game.Owner.new(game.room)
		npc.level = i
		npc.position = Vector2(-2.5,0)
		npc.forward = Vector2.RIGHT
		npc.mode = npc.Mode.CHASE
		npc.last_seen = Vector2(2.5,0)
		for j in 30:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		check(npc.mode==npc.Mode.SEARCH and absf(npc.position.distance_to(Vector2(-2.5,0))-speed*0.5)<0.05,"speed towards the last sighting at level %d" % i)

func check_boxes():
	var house = game.room
	var solids: int = house.solid.size()
	var bodies: int = house.occluders.size()
	game.start()
	for id in house.BOXED:
		house.plug(id)
		var rect: Rect2 = house.HIDES[id]
		for entry in house.ENTRIES[id]:
			var p: Vector2 = entry
			for i in 200:
				p = house.walk(p,p.direction_to(rect.get_center())*0.02)
			check(not rect.grow(0.13).has_point(p),"box keeps the cat out of %d" % id)
		var a: Vector2 = house.ENTRIES[id][0]
		var b: Vector2 = house.ENTRIES[id][1]
		check(not house.clear(Vector3(a.x,0.2,a.y),Vector3(b.x,0.2,b.y)),"box blocks the view through %d" % id)
	check(house.plugged==house.BOXED and house.solid.size()==solids+6 and house.occluders.size()==bodies+6,"boxes stay for the whole run")
	for side in [Vector2(-3.35,-2.5),Vector2(-2.65,-2.5)]:
		var p: Vector2 = house.push_out(side)
		check(house.walk(p,Vector2(signf(side.x+3)*0.1,0))!=p,"cat beside a new box can walk away")
	game.start()
	check(house.plugged.is_empty() and house.solid.size()==solids and house.occluders.size()==bodies,"retry removes the boxes")
	# 3回目の発見で箱、中に残った猫は捕獲
	for stays in [true,false]:
		game.start()
		var npc = game.keeper
		npc.findings[1] = npc.LEVELS[0].patience-1
		game.pos = Vector2(0.7,-5.2)
		game.hiding = 1
		npc.position = Vector2(-1.625,-4.75)
		npc.inspect_nearest(1,npc.position)
		var time := 0.0
		while npc.mode!=npc.Mode.PLUG and time<5:
			game.simulate(STEP,Vector2.ZERO,false)
			time += STEP
		check(npc.mode==npc.Mode.PLUG and game.phase==game.Phase.PLAY,"box comes out when the cat is tracked down again")
		if stays:
			wait_seconds(npc.PLUG_TIME-0.1)
			check(game.phase==game.Phase.PLAY and not house.plugged.has(1),"warning before the box closes")
			wait_seconds(0.2)
			check(game.phase==game.Phase.LOST,"cat left inside is caught")
		else:
			for i in roundi((npc.PLUG_TIME+0.1)/STEP):
				game.simulate(STEP,Vector2.UP,false)
			check(game.phase==game.Phase.PLAY and house.plugged==[1],"cat escapes before the box closes")
			npc.order(npc.Mode.PATROL,npc.position,1)
			for i in 10:
				npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
			check(npc.mode==npc.Mode.PATROL,"owner does not peek into a box")
	# ソファ裏の次はソファの下。ふさがれていれば巡回に復帰
	for boxed in [false,true]:
		game.start()
		if boxed:
			house.plug(0)
		var searcher = game.Owner.new(house)
		searcher.position = Vector2(-9.5,2.125)
		searcher.hear(Vector2(-9.5,2.25),3)
		var seen := []
		for i in 900:
			searcher.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
			if searcher.following_clue and searcher.inspect_id>=0 and not searcher.inspect_id in seen:
				seen.append(searcher.inspect_id)
		check(seen==([4] if boxed else [4,0]) and not searcher.following_clue,"checks behind the sofa, then under it, box %s" % boxed)
	# 数える条件。猫が使った場所だけ、のぞき込み1回につき1回
	game.start()
	for case in [[true,true,1],[true,false,0],[false,true,0]]:
		var npc = game.Owner.new(house)
		npc.position = Vector2(0,-6)
		if case[0]:
			npc.used[1] = true
		npc.order(npc.Mode.PATROL,npc.position,1)
		npc.following_clue = case[1]
		for i in 120:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		check(npc.findings.get(1,0)==case[2],"used %s clue %s counts %d" % case)
		npc.order(npc.Mode.PATROL,Vector2(0,-6),1)
		npc.following_clue = true
		for i in 120:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		check(npc.findings.get(1,0)==(1 if case[0] else 0),"a place is not counted again until used, case %s %s" % [case[0],case[1]])
	# 巡回ののぞき込みでは、その場所にいる猫だけ
	for case in [[Vector2(0,-4.75),1],[Vector2(0,-3.3),0]]:
		var npc = game.Owner.new(house)
		npc.used[1] = true
		npc.position = Vector2(0,-6)
		npc.order(npc.Mode.PATROL,npc.position,1)
		var hide: int = house.hiding(case[0])
		var found := false
		for i in 240:
			npc.tick(STEP,case[0],Vector2.UP,hide,hide)
			found = found or (npc.visible and npc.alert>=0.9999)
			if i>5 and npc.mode!=npc.Mode.PEEK:
				break
		check(found and npc.findings.get(1,0)==case[1],"peek finds a cat at %s, counts %d" % case)
	# 両側の足音に振り回されず、のぞき込みまで到達
	var chaser = game.Owner.new(house)
	chaser.position = Vector2(-4.5,-1)
	for i in 240:
		if i%20==0:
			chaser.hear(Vector2(-3.6 if i%40 else -2.4,-2.5),5)
		chaser.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		if chaser.mode==chaser.Mode.PEEK:
			break
	check(chaser.mode==chaser.Mode.PEEK and chaser.inspect_id==7,"footsteps on both sides do not stop the peek")
	# 壁の向こうや、片側だけの足音は、発生地点へ
	for steps in [[Vector2(1.95,1.25),Vector2(2.45,1.25)],[Vector2(-3.6,-2.5),Vector2(-3.6,-2.0)],[Vector2(-3.6,-2.5),Vector2(-3.6,-3.3)]]:
		var listener = game.Owner.new(house)
		listener.position = steps[0]+Vector2(0,1)
		for at in steps:
			listener.hear(at,5)
		check(listener.mode==listener.Mode.SEARCH and listener.target==steps[1],"goes to the footsteps at %s" % steps[1])
	var walled = game.Owner.new(house)
	walled.position = Vector2(1,3)
	walled.inspect_nearest(8,Vector2(2.2,2.5))
	walled.hear(Vector2(2.45,1.25),5)
	check(walled.mode==walled.Mode.SEARCH,"footsteps behind a wall change the destination")
	check(house.hiding(Vector2(-7.6,1.72),4)==0,"front edge of the sofa counts as under it")
	# 箱を押し込む間も、手の届く猫は捕獲
	game.start()
	game.pos = Vector2(0,-3.8)
	game.hiding = -1
	game.keeper.position = Vector2(0,-3.3)
	game.keeper.inspect_id = 1
	game.keeper.mode = game.keeper.Mode.PLUG
	game.keeper.crouch = 1
	game.keeper.alert = 1
	wait_seconds(1)
	check(game.phase==game.Phase.LOST and house.plugged.is_empty(),"cat within reach is caught while boxing")
	# 箱に押し出されて飼い主の足元にいる猫
	game.start()
	house.plug(1)
	game.pos = Vector2(-0.29,-5.691)
	game.hiding = -1
	game.keeper.position = Vector2(-0.25,-5.875)
	game.keeper.forward = Vector2.DOWN
	wait_seconds(3)
	check(game.phase==game.Phase.LOST,"cat at the feet beside a closed box is caught")
	game.start()
	var npc = game.keeper
	for i in 3:
		npc.used[1] = true
		npc.position = Vector2(0,-3.5)
		npc.order(npc.Mode.PATROL,npc.position,1)
		npc.following_clue = true
		for j in 5:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		check((npc.mode==npc.Mode.PLUG)==(i==2),"visit %d to the same table" % (i+1))
	npc.hear(npc.position,5)
	check(npc.mode==npc.Mode.PLUG,"noise does not interrupt the box")
	for case in [[4,2],[5,1]]:
		var late = game.Owner.new(house)
		late.level = case[0]
		var visits := 0
		while late.mode!=late.Mode.PLUG and visits<5:
			visits += 1
			late.used[3] = true
			late.position = house.ENTRIES[3][0]
			late.order(late.Mode.PATROL,late.position,3)
			late.following_clue = true
			for j in 5:
				late.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
		check(visits==case[1],"level %d boxes a place after %d visits" % case)
	# 出口のすぐ外にいた猫は、箱が閉じた後も歩ける
	game.pos = Vector2(0,-5.6)
	game.hiding = -1
	for i in roundi((npc.PLUG_TIME+0.1)/STEP):
		game.simulate(STEP,Vector2.ZERO,false)
	var beside: Vector2 = game.pos
	for i in 30:
		game.simulate(STEP,Vector2.UP,false)
	check(house.plugged==[1] and game.phase==game.Phase.PLAY and game.pos.y<beside.y-0.5,"cat beside the closed box is not stuck")
	game.show_title()
	check(house.plugged.is_empty(),"title removes the boxes")

func check_hopping():
	# 飼い主が近づくたびに反対側へ抜ける猫。場所、休む位置、出入口の順
	for run in [false,true]: for spot in [
			[7,Vector2(-3.7,-2.5),Vector2(-3.7,-2.5),Vector2(-2.3,-2.5),Vector2(-2.3,-2.5)],
			[7,Vector2(-3.4,-1.8),Vector2(-3.4,-2.5),Vector2(-2.6,-2.5),Vector2(-2.6,-3.2)],
			[8,Vector2(2.6,3.2),Vector2(2.6,2.5),Vector2(3.4,2.5),Vector2(3.4,1.8)],
			[0,Vector2(-7.6,0.3),Vector2(-7.6,0.3),Vector2(-7.6,2.1),Vector2(-7.6,2.1)],
			[0,Vector2(-9.53,1.93),Vector2(-9.4,1.21),Vector2(-5.8,1.21),Vector2(-5.65,1.75)],
			[1,Vector2(0,-5.9),Vector2(0,-5.9),Vector2(0,-3.6),Vector2(0,-3.6)],
			[2,Vector2(7.65,-1.4),Vector2(7.65,-1.4),Vector2(7.65,1.9),Vector2(7.65,1.9)],
			[3,Vector2(7,-6),Vector2(7,-6),Vector2(7,-4),Vector2(7,-4)]]:
		game.start()
		game.pos = spot[1]
		game.hiding = game.room.hiding(game.pos)
		var at := 1
		var goal := 1
		while game.phase==game.Phase.PLAY and not spot[0] in game.room.plugged and game.elapsed<300:
			if game.pos.distance_to(spot[at])<0.06:
				var near: float = game.keeper.position.distance_to(game.pos)
				if at!=goal:
					at += signi(goal-at)
				elif near<2.5 and near<game.keeper.position.distance_to(spot[5-goal])+0.5:
					goal = 5-goal
			var delta: Vector2 = spot[at]-game.pos
			game.simulate(STEP,delta.normalized() if delta.length()>0.05 else Vector2.ZERO,run)
		check(game.elapsed<300,"cannot hop through %d forever from %s, running %s" % [spot[0],spot[1],run])
	game.start()

func check_feint():
	var house = game.room
	var away := Vector2(30,30)
	for level in [3,4]:
		var feints := 0
		var opposite := true
		var left := true
		var quiet := true
		var once := true
		for i in 120:
			var npc = game.Owner.new(house)
			npc.level = level
			var site: int = house.BOXED[i%6]
			npc.position = house.ENTRIES[site][0]
			npc.order(npc.Mode.PATROL,npc.position,site)
			npc.following_clue = true
			while npc.mode!=npc.Mode.PEEK:
				npc.tick(STEP,away,Vector2.UP,-1,-1)
			while npc.mode==npc.Mode.PEEK:
				npc.tick(STEP,away,Vector2.UP,-1,-1)
			if npc.doubt<0:
				continue
			feints += 1
			var visits: Array = npc.visits.duplicate()
			var checks: Dictionary = npc.checks.duplicate()
			var from: float = npc.stride
			while npc.doubt>=0:
				npc.tick(STEP,away,Vector2.UP,-1,-1)
			left = left and (npc.stride-from)*0.56/PI>2.9
			while npc.mode!=npc.Mode.PEEK:
				npc.tick(STEP,away,Vector2.UP,-1,-1)
			opposite = opposite and npc.inspect_id==site and npc.position.distance_to(house.ENTRIES[site][1])<0.01
			quiet = quiet and npc.visits==visits and npc.checks==checks
			while npc.mode==npc.Mode.PEEK:
				npc.tick(STEP,away,Vector2.UP,-1,-1)
			once = once and npc.doubt<0
		if level==3:
			check(feints==0,"no feint before 3:30")
		else:
			check(feints>20 and feints<65,"feints about once in three peeks: %d of 120" % feints)
			check(left,"walks away before coming back")
			check(opposite,"peeks again from the opposite side")
			check(quiet and once,"second peek is not counted as patrol and never repeats")
	# テーブルから書斎の机へ向かうふりの途中
	var pretend := func():
		var npc = game.Owner.new(house)
		npc.level = 4
		while npc.doubt<0 or npc.patrol_room!=2 or npc.inspect_id!=3:
			npc.position = Vector2(0,-3.5)
			npc.inspect_id = 1
			npc.again = false
			npc.visits = [1,1,0,1,1,1,1,1,1]
			npc.leave()
		return npc
	var npc = pretend.call()
	npc.hear(npc.position+Vector2(1.5,0.5),5)
	check(npc.doubt<0 and npc.mode==npc.Mode.SEARCH,"noise cancels the feint")
	npc = pretend.call()
	npc.position = Vector2(5.0,-5)
	npc.forward = Vector2.RIGHT
	npc.crouch = 1.0
	npc.alert = 1.0
	npc.tick(STEP,Vector2(6.4,-5),Vector2.UP,3,3)
	check(npc.visible and npc.doubt<0 and npc.inspect_id==3,"a cat found on the way cancels the feint")
	# 行き先が今いる部屋しか残っていなければ、ふりをしない
	var stayed := true
	for i in 60:
		npc = game.Owner.new(house)
		npc.level = 4
		npc.position = Vector2(0,-3.5)
		npc.inspect_id = 1
		npc.visits = [1,0,1,1,1,1,1,1,1]
		npc.leave()
		stayed = stayed and npc.doubt<0
	check(stayed,"no feint when only this room is left")

func check_ambush():
	var house = game.room
	var away := Vector2(30,30)
	for r in 9:
		for door in house.openings(r):
			var next: int = house.beyond(r,door)
			if next<0 or not door in house.openings(next):
				check(false,"door %s joins two rooms" % door)
	# 廊下から逃げた猫。敷居の手前と奥
	for case in [[Vector2(-2.6,0),Vector2(-3.6,0),3],[Vector2(-3.3,0.2),Vector2(-3.6,0),3],[Vector2(-0.1,-1.6),Vector2(0,-3.6),1],[Vector2(-0.1,1.7),Vector2(0.5,3.5),7]]:
		var npc = game.Owner.new(house)
		npc.level = 4
		npc.position = Vector2(1,0.5)
		check(npc.head_off(case[0],case[1]) and npc.mode==npc.Mode.SEARCH and house.room_index(npc.target)==case[2],"heads off the cat last seen at %s" % case[0])
		check(npc.target.distance_to(case[0])>2.5,"goes deep into the room, not to the last sighting")
		var time := 0.0
		while not npc.path.is_empty() and time<10:
			npc.tick(STEP,away,Vector2.UP,-1,-1)
			time += STEP
		check(time<4 and house.room_index(npc.position)==case[2],"arrives in %.1f seconds" % time)
		for i in 1800:
			npc.tick(STEP,away,Vector2.UP,-1,-1)
		check(not npc.following_clue,"returns to patrol after the ambush")
	# 先回り中の足音。逃げ続ければ予想を続け、引き返すか部屋の奥へ進めばそちらへ
	for case in [[Vector2(-2.9,0),true],[Vector2(-4.5,0),true],[Vector2(-1.5,0),false],[Vector2(-5.5,-0.5),false]]:
		var listener = game.Owner.new(house)
		listener.position = Vector2(1,0.5)
		listener.head_off(Vector2(-2.6,0),Vector2(-3.6,0))
		listener.hear(case[0],8)
		check(listener.guess_from.is_finite()==case[1] and (listener.target==case[0])!=case[1] and (not case[1] or house.room_index(listener.target)==3),"footsteps at %s keep the ambush: %s" % case)
	# 予想地点はテーブルの脇でも手がかりとして扱わない
	var guesser = game.Owner.new(house)
	guesser.position = Vector2(-1.87,-1.03)
	guesser.target = Vector2(0,-3.125)
	guesser.mode = guesser.Mode.SEARCH
	guesser.guess_from = Vector2(0.72,-3.06)
	guesser.hear(Vector2(0.73,-6.2),8)
	check(guesser.inspect_id<0,"a guess beside the table is not a clue")
	# 走り続ける猫の足音で、先回りがすぐに消えないこと
	var reached := 0
	for i in 60:
		game.start()
		game.elapsed = 210.0
		game.pos = Vector2(-1.5,0)
		game.hiding = -1
		game.keeper.position = Vector2(1.5,0.5)
		game.keeper.forward = Vector2.LEFT
		game.keeper.order(game.keeper.Mode.CHASE,game.pos)
		game.keeper.alert = 1.0
		var goals := [Vector2(-3.9,0),Vector2(-4.4,-1.5),Vector2(-4.85,-3.1),Vector2(-4.85,-4.5)]
		var steps := 0
		for j in 240:
			if not goals.is_empty() and game.pos.distance_to(goals[0])<0.1:
				goals.pop_front()
			game.simulate(STEP,Vector2.ZERO if goals.is_empty() else game.pos.direction_to(goals[0]),true)
			steps += int(game.keeper.guess_from.is_finite())
		reached += int(steps*STEP>0.5)
	print("ambush kept against a running cat ",reached," of 60")
	check(reached>10,"an ambush survives the footsteps of a running cat")
	# 予想できない見失い方
	for case in [[Vector2(-2.6,0),Vector2(3.6,0)],[Vector2(0.5,0),Vector2(-3.6,0)],[Vector2(-5.95,-0.38),Vector2(-3.6,0)],[Vector2(7.78,-6.16),Vector2(3.6,0)]]:
		var npc = game.Owner.new(house)
		npc.position = Vector2(1,0.5)
		check(not npc.head_off(case[0],case[1]),"no guess from %s moving %s" % case)
	# 実際に廊下からリビングへ走る猫
	for start in [120.0,210.0]:
		var ambushes := 0
		var chases := 0
		for i in 40:
			game.start()
			game.elapsed = start
			game.pos = Vector2(-1.5,0)
			game.hiding = -1
			game.keeper.position = Vector2(1.5,0.5)
			game.keeper.forward = Vector2.LEFT
			game.keeper.order(game.keeper.Mode.CHASE,game.pos)
			game.keeper.alert = 1.0
			for j in 90:
				var goal := Vector2(-3.6,0) if game.pos.x>-3.4 else Vector2(-3.6,-2)
				game.simulate(STEP,game.pos.direction_to(goal),true)
				if game.keeper.mode==game.keeper.Mode.SEARCH:
					break
			chases += int(game.keeper.mode==game.keeper.Mode.SEARCH)
			ambushes += int(game.keeper.target.distance_to(game.keeper.last_seen)>0.5)
		check(chases==40 and (ambushes==0 if start<210 else (ambushes>8 and ambushes<32)),"from %d seconds, ambushes %d of %d" % [start,ambushes,chases])
	game.start()

func check_look():
	var levels: Array = game.Owner.LEVELS
	for i in levels.size():
		var npc = game.Owner.new(game.room)
		npc.level = i
		npc.position = Vector2(-4.5,0)
		npc.forward = Vector2.RIGHT
		npc.order(npc.Mode.PATROL,Vector2(4.5,0))
		var low := 0.0
		var high := 0.0
		for j in 150:
			npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
			low = minf(low,npc.look)
			high = maxf(high,npc.look)
		var wide := deg_to_rad(levels[i].look)
		check(absf(high-wide)<0.03 and absf(low+wide)<0.03,"looks both ways while walking at level %d" % i)
		check(npc.forward.is_equal_approx(Vector2.RIGHT) and absf(npc.position.y)<0.001,"keeps walking straight at level %d" % i)
	var npc = game.Owner.new(game.room)
	npc.level = levels.size()-1
	npc.position = Vector2.ZERO
	npc.forward = Vector2.RIGHT
	npc.order(npc.Mode.PATROL,Vector2(2.5,0),0)
	npc.following_clue = true
	for j in 30:
		npc.tick(STEP,Vector2(30,30),Vector2.UP,-1,-1)
	check(npc.look==0,"looks ahead while hurrying to a clue")
	# 体の正面から75度横の猫
	npc = game.Owner.new(game.room)
	npc.level = levels.size()-1
	npc.position = Vector2.ZERO
	npc.forward = Vector2.RIGHT
	npc.order(npc.Mode.PATROL,Vector2(2.5,0))
	var cat := Vector2.RIGHT.rotated(deg_to_rad(75))*1.5
	check(not npc.sees(cat,Vector2.UP,-1),"cat beside a walking owner is out of view")
	npc.look = deg_to_rad(levels[-1].look)
	var kept := true
	var time := 0.0
	while npc.mode!=npc.Mode.CHASE and time<2:
		npc.tick(STEP,cat,Vector2.UP,-1,-1)
		kept = kept and npc.visible
		time += STEP
	check(kept and absf(time-levels[-1].notice)<STEP*2 and npc.look==0,"a glance finds the cat and turns into a chase")
	npc = game.Owner.new(game.room)
	npc.position = Vector2.ZERO
	npc.forward = Vector2.RIGHT
	npc.look = deg_to_rad(levels[-1].look)
	check(npc.sees(Vector2.RIGHT.rotated(deg_to_rad(-45))*1.6,Vector2.UP,-1),"still sees ahead while glancing away")
	npc.level = levels.size()-1
	npc.look *= -1
	npc.order(npc.Mode.PATROL,Vector2(2.5,0))
	var turned := 0.0
	for j in 30:
		npc.tick(STEP,Vector2.RIGHT.rotated(deg_to_rad(150))*0.4,Vector2.UP,-1,-1)
		turned = maxf(turned,absf(npc.look))
	check(turned<=PI/3+0.001,"head never turns past the shoulder")
	game.start()
	game.keeper.look = deg_to_rad(40)
	game.display_play(0)
	var front: Vector3 = -game.actors.face.global_basis.z
	check(Vector2(front.x,front.z).normalized().dot(game.keeper.gaze())>0.999,"drawn face matches the gaze")
	game.start()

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

func check_narrow_gaps():
	# 静止した猫が捕まるまで
	for p in [Vector2(-2.73,6.5),Vector2(-9.06,-2.76),Vector2(9.54,3.44),Vector2(-8.59,-2.58),Vector2(-7.81,-2.58)]:
		for facing in [Vector2.UP,Vector2.DOWN]:
			game.start()
			game.pos = p
			game.facing = facing
			game.hiding = game.room.hiding(p)
			wait_seconds(600)
			check(game.phase==game.Phase.LOST,"cannot stay at %s facing %s forever" % [p,facing])
	# 壁沿いに歩いても入れない家具の裏
	for pair in [[Vector2(-1.9,-7.3),Vector2(-2.735,-7.36)],[Vector2(-2.7,0.6),Vector2(-2.75,1.4)],[Vector2(4.2,-7.3),Vector2(3.4,-7.36)],[Vector2(-9.1,-2.8),Vector2(-9.5,-2.859)],[Vector2(-7.81,-2.3),Vector2(-7.81,-2.66)],[Vector2(9.55,-1.4),Vector2(9.55,-2.1)]]:
		var p: Vector2 = pair[0]
		for i in 2000:
			p = game.room.walk(p,p.direction_to(pair[1])*0.002)
		check(p.distance_to(pair[1])>0.05,"cat cannot squeeze into "+str(pair[1]))
	game.start()

func check_gameplay(file: String):
	# これまでのテストの記録を破棄
	DirAccess.remove_absolute(file)
	game.record = game.Record.new(file)
	game.start()
	wait_seconds(300)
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
	wait_seconds(300)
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
