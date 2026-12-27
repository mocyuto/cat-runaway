extends Node3D

const START := Vector2(-7.6,2.1)
const LIMIT := Rect2(-10,-7.5,20,15)
const CURTAIN := Rect2(6.4,5.98,3.6,0.24)
const CLOTH := AABB(Vector3(6.4,0.18,6.01),Vector3(3.6,3,0.18))
const ROOMS := ["キッチン","ダイニング","書斎","リビング","中央廊下","寝室","洗面所","玄関ホール","衣装部屋"]
# Staggered cross walls give the diagonal rooms a short common wall.
const NORTH := [-3.1,-1.9,-2.5]
const SOUTH := [2.5,1.9,3.1]
const DOORS := [-4.85,0.0,5.1]
const HIDES := [
	Rect2(-9.15,0.62,3.1,1.18), Rect2(-1.16,-5.55,2.32,1.6),
	Rect2(6.68,-1.06,1.94,2.62), Rect2(5.92,-5.65,2.16,1.3),
	Rect2(-9.15,1.8,3.1,0.6), Rect2(9.38,-6.45,0.62,2.9),
	Rect2(6.4,6.22,3.6,1.28), Rect2(-3.28,-2.95,0.56,0.9),
	Rect2(2.72,2.05,0.56,0.9), Rect2(-8.82,-2.93,1.24,1.16)
]
const HIDE_NAMES := ["ソファの下","テーブルの下","ベッドの下","机の下","ソファ裏","本棚の裏","カーテン裏","抜け穴","抜け穴","猫ハウス"]
const LOW := [0,1,2,3,7,8,9]
# 飼い主が箱でふさげる場所と、箱の高さ
const BOXED := [0,1,2,3,7,8]
const BOX_HEIGHT := 0.4
# The owner has a clear approach from either side of each piece of furniture.
const ENTRIES := [
	[Vector2(-7.625,0.25),Vector2(-7.625,2.125),Vector2(-5.625,1.25),Vector2(-9.5,1.25)],
	[Vector2(0,-3.5),Vector2(0,-6),Vector2(-1.625,-4.75),Vector2(1.625,-4.75)],
	[Vector2(6.25,0.25),Vector2(9,0.25),Vector2(7.625,-1.5),Vector2(7.625,2)],
	[Vector2(7,-4),Vector2(7,-6.125),Vector2(5.5,-5),Vector2(8.5,-5)],
	[Vector2(-5.625,2.125),Vector2(-9.5,2.125)],
	[Vector2(9.625,-3.125),Vector2(9.625,-6.875)],
	[Vector2(7,6.625),Vector2(9.125,6.625)],
	[Vector2(-3.75,-2.5),Vector2(-2.25,-2.5)],
	[Vector2(3.75,2.5),Vector2(2.25,2.5)],
	[Vector2(-8.25,-1.375)]
]
const STEP := 0.125
var walls: Array[Rect2] = []
var solid: Array[Rect2] = []
var occluders: Array[AABB] = []
var grid := AStarGrid2D.new()
var curtain: Node3D
var boxes := {}
var parcel: Node3D
var plugged: Array[int] = []
var art := preload("res://game/shapes.gd").new()


func room_index(p: Vector2) -> int:
	var column := 0 if p.x < -3 else (2 if p.x > 3 else 1)
	return column + (0 if p.y<NORTH[column] else (6 if p.y>SOUTH[column] else 3))

func center(index: int) -> Vector2:
	return Vector2(index%3-1,floori(index/3.0)-1)*Vector2(6.5,5)

# 部屋の出入口の中心。隣り合う部屋の間に必ず1つ
func openings(index: int) -> Array[Vector2]:
	var column := index%3
	var row := floori(index/3.0)
	var found: Array[Vector2] = []
	if row>0:
		found.append(Vector2(DOORS[column],NORTH[column] if row==1 else SOUTH[column]))
	if row<2:
		found.append(Vector2(DOORS[column],NORTH[column] if row==0 else SOUTH[column]))
	if column>0:
		found.append(Vector2(column*6-9,(row-1)*5))
	if column<2:
		found.append(Vector2(column*6-3,(row-1)*5))
	return found

func beyond(index: int, door: Vector2) -> int:
	for i in ROOMS.size():
		if i!=index and door in openings(i):
			return i
	return -1

func build():
	preload("res://game/interior.gd").new().build(self, art)
	grid.region = Rect2i(-80,-60,161,121)
	grid.cell_size = Vector2.ONE * STEP
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var obstacles := solid.duplicate()
	for id in LOW:
		obstacles.append(HIDES[id])
	for rect in obstacles:
		var padded: Rect2 = rect.grow(0.24)
		var start := Vector2i((padded.position/STEP).ceil())
		var end := Vector2i((padded.end/STEP).ceil())
		grid.fill_solid_region(Rect2i(start,end-start).intersection(grid.region))

func obstacle(center: Vector3, size: Vector3, blocks_floor := true):
	occluders.append(AABB(center-size/2,size))
	if blocks_floor:
		solid.append(Rect2(Vector2(center.x-size.x/2,center.z-size.z/2),Vector2(size.x,size.z)))

func box_body(id: int) -> AABB:
	var rect: Rect2 = HIDES[id]
	return AABB(Vector3(rect.position.x,0,rect.position.y),Vector3(rect.size.x,BOX_HEIGHT,rect.size.y))

func plug(id: int):
	plugged.append(id)
	solid.append(HIDES[id])
	occluders.append(box_body(id))

func clear_boxes():
	for id in plugged:
		solid.erase(HIDES[id])
		occluders.erase(box_body(id))
	plugged.clear()

# 箱のすぐ脇にいた猫を、歩ける位置まで移動
func push_out(p: Vector2) -> Vector2:
	for id in plugged:
		var rect: Rect2 = HIDES[id].grow(0.141)
		if rect.has_point(p):
			var gaps := [p.x-rect.position.x,p.y-rect.position.y,rect.end.x-p.x,rect.end.y-p.y]
			var side := gaps.find(gaps.min())
			p[side%2] = rect.position[side%2] if side<2 else rect.end[side%2]
	return p

func walk(from: Vector2, motion: Vector2) -> Vector2:
	# Slide along walls. Each fixed step is smaller than the cat's radius.
	for axis in 2:
		var next := from
		next[axis] += motion[axis]
		if not LIMIT.grow(-0.14).has_point(next):
			continue
		var blocked := false
		for rect in solid:
			if rect.grow(0.14).has_point(next):
				blocked = true
				break
		if not blocked:
			from = next
	return from

func hiding(p: Vector2, previous := -1) -> int:
	for i in HIDES.size():
		if HIDES[i].has_point(p):
			return i
	if previous >= 0 and HIDES[previous].grow(0.10).has_point(p):
		return previous
	return -1

func ray(origin: Vector3, end: Vector3, check_cloth := true) -> Vector3:
	var nearest := end
	if check_cloth and not CLOTH.has_point(origin):
		var curtain_hit = CLOTH.intersects_segment(origin,end)
		if curtain_hit!=null:
			nearest = curtain_hit
	for body in occluders:
		var hit = body.intersects_segment(origin,nearest)
		if hit != null and origin.distance_squared_to(hit) < origin.distance_squared_to(nearest):
			nearest = hit
	return nearest

func clear(origin: Vector3, end: Vector3) -> bool:
	# The owner can part fabric within arm's reach. Solid walls still block reach.
	var distance := Vector2(origin.x-end.x,origin.z-end.z).length()
	return ray(origin,end,distance>0.8).is_equal_approx(end)

func cell_for(p: Vector2) -> Vector2i:
	return Vector2i((p/STEP).round())

# 壁の反対側を除いた、同じ部屋で一番近い歩けるマス
func standing_cell(to: Vector2) -> Vector2i:
	var around := cell_for(to)
	var best := around
	var nearest := INF
	for x in range(around.x-12,around.x+13):
		for y in range(around.y-12,around.y+13):
			var cell := Vector2i(x,y)
			var p := Vector2(cell)*STEP
			var distance := p.distance_squared_to(to)
			if distance<nearest and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and room_index(p)==room_index(to):
				best = cell
				nearest = distance
	return best

func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	# Targets such as a cat under a table may lie outside the walking grid.
	var goal := cell_for(to)
	if grid.is_point_solid(goal):
		goal = standing_cell(to)
	var path := grid.get_point_path(cell_for(from),goal,true)
	if path.size() > 1:
		path.remove_at(0)
	return path
