extends RefCounted

enum Mode { PATROL, SEARCH, CHASE, PEEK, PLUG }
# 箱でふさぐ秒数
const PLUG_TIME := 2.5
# のぞき直す確率と、立ち去るふりで歩く距離
const FEINT_CHANCE := 1.0/3
const FEINT_WALK := 3.0
# 先回りする確率と、猫が使うとみなす出入口までの距離
const AMBUSH_CHANCE := 0.5
const AMBUSH_REACH := 2.0
# Each room has inspection sites. Nonnegative values refer to furniture entrances.
const SITES := [
	[Vector2(-8.625,-5),Vector2(-5,-5.75)],
	[1,7], [3,5], [0,4,9],
	[Vector2(-1.875,0.5),Vector2(1.5,0.5)],
	[2,8], [Vector2(-8.5,5.75),Vector2(-6.5,6.875)],
	[Vector2(-2,7.125),Vector2(1,5)], [6,Vector2(9.25,5)]
]
# 経過秒ごとの巡回・追跡の速さ、発見までの秒数、走る音に気づく距離、歩きながら見回す左右の角度
# 追跡は猫の走り（毎秒3.6m）未満
# pauseは巡回先で見回す秒数、patienceは箱でふさぐまでに突き止める回数、tricksはのぞき直しと先回りの有無
const LEVELS := [
	{at=0.0,walk=1.2,chase=2.6,notice=0.8,hearing=4.0,look=0.0,pause=2.0,patience=3,tricks=false},
	{at=30.0,walk=1.4,chase=2.8,notice=0.7,hearing=4.5,look=30.0,pause=2.0,patience=3,tricks=false},
	{at=75.0,walk=1.6,chase=3.0,notice=0.6,hearing=5.0,look=45.0,pause=2.0,patience=3,tricks=false},
	{at=120.0,walk=1.8,chase=3.3,notice=0.5,hearing=6.0,look=60.0,pause=2.0,patience=3,tricks=false},
	{at=210.0,walk=2.6,chase=3.3,notice=0.5,hearing=8.0,look=60.0,pause=1.2,patience=2,tricks=true},
	{at=300.0,walk=2.6,chase=3.3,notice=0.5,hearing=8.0,look=60.0,pause=1.2,patience=1,tricks=true},
]
var room
var level := 0
var mode := Mode.PATROL
var position := Vector2(-4.5,-0.5)
var forward := Vector2.LEFT
# 体の向きに対する顔の角度
var look := 0.0
var glance := 0.0
var target := Vector2.ZERO
var last_seen := Vector2.ZERO
var timer := 0.0
var alert := 0.0
var reach_time := 0.0
var crouch := 0.0
var stride := 0.0
var moving := false
var visible := false
var path := PackedVector2Array()
var inspect_id := -1
var search_heading := Vector2.ZERO
var visits := [0,0,0,0,0,0,0,0,0]
# 位置・家具・入口ごとの、巡回で調べた回数
var checks := {}
# 前回突き止めた後に猫が使った場所、突き止めた回数、今ののぞき込みで数えたか
var used := {}
var findings := {}
var counted := false
var checked_behind := false
var patrol_room := -1
var following_clue := false
var circling := false
# 立ち去るふりの後にのぞき直す家具、前にのぞいた位置、引き返す歩数、のぞき直しの最中か
var doubt := -1
var peeked_from := Vector2.ZERO
var turn_at := 0.0
var again := false
# 最後に見た猫の速度
var flee := Vector2.ZERO
# 先回りの予想に使った位置。先回り中だけ有限
var guess_from := Vector2.INF

func _init(house):
	room = house
	# 最初は、猫のいるソファ裏が道中で見えない部屋へ
	visit([0,1,4].pick_random())

func adapt(elapsed: float):
	while level+1<LEVELS.size() and elapsed>=LEVELS[level+1].at:
		level += 1

func order(next: Mode, point: Vector2, site := -1):
	mode = next
	target = point
	path = room.route(position,point)
	timer = 0
	search_heading = forward
	inspect_id = site
	doubt = -1
	again = false
	guess_from = Vector2.INF

# 出入口のある部屋で、その場所のすぐそば
func beside(id: int, at: Vector2) -> bool:
	return room.HIDES[id].grow(1.0).has_point(at) and room.ENTRIES[id].any(func(e): return room.room_index(e)==room.room_index(at))

func hear(at: Vector2, radius: float):
	if mode in [Mode.CHASE, Mode.PEEK, Mode.PLUG] or at.distance_to(position)>radius:
		return
	# 先回り中は、足音の進む向きから予想し直して続行
	if guess_from.is_finite() and (at==guess_from or head_off(at,guess_from.direction_to(at))):
		return
	for id in room.BOXED:
		if id in room.plugged or not beside(id,at):
			continue
		# のぞきに行く途中なら続行
		if following_clue and inspect_id==id:
			return
		# 両側で続けて手がかりがあれば、通り抜けたとみて直行
		if mode==Mode.SEARCH and not guess_from.is_finite() and beside(id,target) and room.box_body(id).grow(0.2).intersects_segment(point3(target,0.2),point3(at,0.2))!=null:
			inspect_nearest(id,at)
			return
	if mode==Mode.SEARCH and target.distance_to(at)<0.35:
		return
	following_clue = true
	order(Mode.SEARCH,at)

func patrol():
	# 訪れた回数が少ない部屋のうち、近い3部屋から無作為
	var rooms := range(visits.size()).filter(func(r): return visits[r]==visits.min() and r!=patrol_room)
	if not rooms.is_empty():
		rooms.sort_custom(func(a,b): return position.distance_squared_to(room.center(a))<position.distance_squared_to(room.center(b)))
		visit(rooms.slice(0,3).pick_random())
	else:
		visit(patrol_room)

# 立ち去るふりをして、ときどき反対側からのぞき直し
func leave():
	var site := inspect_id
	var here: int = room.room_index(position)
	var feint: bool = LEVELS[level].tricks and not again and not visible and site in room.BOXED and randf()<FEINT_CHANCE
	if feint:
		# 今いる部屋を行き先から除外
		patrol_room = here
	patrol()
	if feint and patrol_room!=here:
		doubt = site
		peeked_from = position
		turn_at = stride+FEINT_WALK*PI/0.56

func come_back():
	var site := doubt
	var center: Vector2 = room.HIDES[site].get_center()
	var opposite: Vector2 = room.ENTRIES[site][0]
	for entry in room.ENTRIES[site]:
		if absf((peeked_from-center).angle_to(entry-center))>absf((peeked_from-center).angle_to(opposite-center)):
			opposite = entry
	order(Mode.PATROL,opposite,site)
	patrol_room = room.room_index(opposite)
	again = true

# 見聞きした位置と向きから逃げ込む部屋を予想し、その奥の出口側へ
func head_off(from: Vector2, heading: Vector2) -> bool:
	var here: int = room.room_index(from)
	var doors: Array = room.openings(here)
	var next := -1
	var used_door := Vector2.ZERO
	if here!=room.room_index(position):
		# すでに隣の部屋へ入った猫。使った出入口は、飼い主からの道のりが最短のもの
		used_door = nearest_to(doors,func(d): return position.distance_to(d)+d.distance_to(from))
		if used_door.distance_to(from)<AMBUSH_REACH:
			next = here
		doors.erase(used_door)
	# 猫が向かっていた、すぐ近くの出入口
	doors = doors.filter(func(d):
		var outward: Vector2 = room.center(here).direction_to(room.center(room.beyond(here,d)))
		return absf(heading.angle_to(outward))<=PI/3 and d.distance_to(from)<AMBUSH_REACH)
	if not doors.is_empty():
		used_door = nearest_to(doors,func(d): return d.distance_to(from))
		next = room.beyond(here,used_door)
	if next<0:
		return false
	var exits: Array = room.openings(next).filter(func(d): return d!=used_door)
	var ahead: Vector2 = nearest_to(exits,func(d): return absf(heading.angle_to(d-used_door)))
	following_clue = true
	order(Mode.SEARCH,Vector2(room.standing_cell(room.center(next).lerp(ahead,0.6)))*room.STEP)
	guess_from = from
	return true

func nearest_to(points: Array, cost: Callable) -> Vector2:
	return points.reduce(func(a,b): return b if cost.call(b)<cost.call(a) else a)

func visit(index: int):
	following_clue = false
	circling = false
	patrol_room = index
	var site = least_checked(SITES[index])
	if site is Vector2:
		order(Mode.PATROL,site)
	else:
		var entries: Array = room.ENTRIES[site]
		order(Mode.PATROL,least_checked(entries.filter(func(e): return room.room_index(e)==index)),site)

# 調べた回数が最も少ない中から無作為
func least_checked(options: Array):
	var fewest: int = options.map(func(o): return checks.get(o,0)).min()
	return options.filter(func(o): return checks.get(o,0)==fewest).pick_random()

func point3(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x,height,p.y)

func gaze() -> Vector2:
	return forward.rotated(look)

func look_around(dt: float, degrees := 0.0):
	glance = glance+dt if degrees>0 else 0.0
	look = move_toward(look,deg_to_rad(degrees)*sin(glance*TAU/2.5),dt*4)

func sees(p: Vector2, facing: Vector2, hide: int) -> bool:
	var diff := p-position
	# 見回している間も体の正面は視野に残る
	var ahead := maxf(forward.dot(diff.normalized()),gaze().dot(diff.normalized()))
	if diff.length()>7 or (diff.length()>0.42 and ahead < cos(deg_to_rad(50))):
		return false
	# Walls, tabletops, cloth, legs and boxes all participate, even while peeking.
	var eye := point3(position,lerpf(1.58,0.214,crouch))
	var low: bool = hide in room.LOW
	var head := point3(p+facing*0.14,0.188 if low else 0.35)
	return room.clear(eye,head) or room.clear(eye,point3(p,0.163 if low else 0.224))

func advance(dt: float, speed: float):
	var budget := speed*dt
	while not path.is_empty() and budget>0:
		var delta := path[0]-position
		if delta.length()>0.001:
			var distance := minf(budget,delta.length())
			forward = forward.rotated(clampf(forward.angle_to(delta),-distance*6,distance*6))
			position += delta.normalized()*distance
			stride += distance*PI/0.56
			budget -= distance
			moving = true
		if position.distance_to(path[0]) < 0.001:
			path.remove_at(0)

func inspect_nearest(site: int, clue: Vector2, after_peek := false):
	var closest := Vector2.ZERO
	var distance := INF
	var rect: Rect2 = room.HIDES[site]
	for entry in room.ENTRIES[site]:
		var approach: Vector2 = entry
		if site<4:
			# Line up with the last sighting, leaving space for the corner legs.
			var edge := 0 if absf(entry.x-rect.get_center().x)>rect.size.x/2 else 1
			var along := 1-edge
			approach[along] = clampf(clue[along],rect.position[along]+0.46,rect.end[along]-0.46)
			var side := signf(entry[edge]-rect.get_center()[edge])
			approach[edge] = rect.get_center()[edge]+side*(rect.size[edge]/2+0.24)
			var cell: Vector2i = room.cell_for(approach)
			if room.grid.is_point_solid(cell):
				cell[edge] += int(side)
			approach = entry if room.grid.is_point_solid(cell) else Vector2(cell)*room.STEP
		var d: float = approach.distance_to(clue)
		if d<distance:
			closest = approach
			distance = d
	following_clue = true
	circling = after_peek
	order(Mode.PATROL,closest,site)

func investigate():
	var site := -1
	var distance := INF
	for i in room.ENTRIES.size():
		for entry in room.ENTRIES[i]:
			var d: float = target.distance_to(entry)
			if room.room_index(entry)==room.room_index(target) and d<distance:
				site = i
				distance = d
	# ソファ裏を調べても捕まえられなければ、次はソファの下
	if site==4 and checked_behind and 0 not in room.plugged:
		site = 0
	checked_behind = site==4 and 0 not in room.plugged
	if site>=0:
		inspect_nearest(site,target)
	else:
		patrol()

func arrived():
	if not following_clue and not again:
		visits[patrol_room] += 1
		for key in [target,inspect_id]:
			checks[key] = checks.get(key,0)+1
	if inspect_id>=0:
		search_heading = position.direction_to(room.HIDES[inspect_id].get_center())
		if inspect_id in room.LOW and inspect_id not in room.plugged:
			mode = Mode.PEEK
			counted = false
	else:
		search_heading = forward
	forward = search_heading

func search_step(dt: float):
	if doubt>=0 and not visible and (stride>=turn_at or path.is_empty()):
		come_back()
	if visible:
		# 顔と体の両方を猫の方へ
		var toward := position.direction_to(last_seen)
		var face := gaze().slerp(toward,minf(1.0,dt*7))
		forward = forward.slerp(toward,minf(1.0,dt*7))
		look = clampf(forward.angle_to(face),-PI/3,PI/3)
	elif not path.is_empty():
		# 本気になると、見失った場所や物音の場所へも急行
		var rushing := following_clue and (inspect_id>=0 or level>0)
		advance(dt,LEVELS[level].chase if rushing else LEVELS[level].walk)
		look_around(dt,0.0 if rushing else LEVELS[level].look)
	else:
		look_around(dt)
		if timer==0:
			if mode==Mode.PATROL:
				arrived()
			else:
				search_heading = forward
		timer += dt
		if mode==Mode.PEEK:
			return
		var duration: float = 3.0 if mode==Mode.SEARCH else LEVELS[level].pause
		forward = search_heading.rotated(sin(timer*TAU/duration)*1.65)
		if timer>=duration:
			if mode==Mode.SEARCH or (following_clue and inspect_id==4 and checked_behind):
				investigate()
			else:
				patrol()

func find_out():
	counted = true
	used.erase(inspect_id)
	findings[inspect_id] = findings.get(inspect_id,0)+1
	if findings[inspect_id]>=LEVELS[level].patience and inspect_id in room.BOXED:
		mode = Mode.PLUG
		timer = 0

func tick(dt: float, p: Vector2, facing: Vector2, hide: int, previous: int) -> bool:
	moving = false
	var witnessed: bool = visible and mode==Mode.CHASE and hide!=previous and hide in room.LOW
	var watching := visible
	visible = sees(p,facing,hide)
	alert = move_toward(alert,1.0 if visible else 0.0,dt/(LEVELS[level].notice if visible else 0.4))
	if hide in room.BOXED:
		used[hide] = true
	if mode==Mode.PEEK and not counted and used.has(inspect_id) and (following_clue or (hide==inspect_id and visible and alert>=0.9999)):
		find_out()
	if visible:
		flee = flee.lerp((p-last_seen)/dt,minf(1.0,dt*8)) if watching else Vector2.ZERO
		last_seen = p
		if alert>=0.9999:
			# 見つけた猫を優先
			doubt = -1
		if alert>=0.9999 and mode!=Mode.PLUG and (mode!=Mode.PEEK or hide!=inspect_id):
			if hide in room.LOW:
				if inspect_id!=hide or mode!=Mode.PATROL:
					inspect_nearest(hide,p)
			elif mode!=Mode.CHASE or target.distance_to(p)>0.135:
				order(Mode.CHASE,p)
	elif mode==Mode.CHASE:
		if witnessed:
			inspect_nearest(hide,last_seen)
		elif not (LEVELS[level].tricks and randf()<AMBUSH_CHANCE and flee.length()>=0.5 and head_off(last_seen,flee)):
			following_clue = true
			order(Mode.SEARCH,last_seen)

	match mode:
		Mode.PATROL, Mode.SEARCH:
			if visible and alert>=0.9999 and inspect_id>=0:
				# A head at the opening may already be visible from above.
				look_around(dt)
				if not path.is_empty():
					advance(dt,LEVELS[level].chase)
				else:
					arrived()
					timer = dt
			else:
				search_step(dt)
		Mode.CHASE:
			look = 0.0
			if position.distance_to(last_seen)>0.49 and not path.is_empty():
				advance(dt,LEVELS[level].chase)
			if position.distance_to(last_seen)>0.01:
				forward = position.direction_to(last_seen)
		Mode.PEEK:
			look_around(dt)
			timer += dt
			if timer>=3.5 and reach_time<=0:
				leave()
			elif visible and alert>=0.9999:
				forward = position.direction_to(last_seen)
				if position.distance_to(last_seen)>1.29 and not circling and crouch>=0.98:
					inspect_nearest(inspect_id,last_seen,true)
			elif timer>=1.5 and not visible:
				forward = search_heading.rotated(0.48*sin((timer-1.5)*PI))
		Mode.PLUG:
			look_around(dt)
			timer += dt
			forward = position.direction_to(room.HIDES[inspect_id].get_center())
			if timer>=PLUG_TIME:
				var trapped: bool = room.HIDES[inspect_id].has_point(p)
				room.plug(inspect_id)
				patrol()
				if trapped:
					return true
	var kneeling := mode in [Mode.PEEK,Mode.PLUG]
	crouch = move_toward(crouch,1.0 if kneeling else 0.0,dt/(1.5 if kneeling else 0.35))
	var attempting := visible and (mode==Mode.CHASE or (kneeling and alert>=0.9999 and crouch>=0.98))
	# 足元の猫を手が通り越さない距離
	var hand := point3(position+forward*minf(0.65 if kneeling else 0.35,position.distance_to(p)),0.23)
	var body := point3(p,0.20)
	if attempting and hand.distance_to(body)<=0.65 and room.clear(point3(position,0.23),hand) and room.clear(hand,body):
		reach_time += dt
	else:
		reach_time = 0.0
	return reach_time>=0.5
