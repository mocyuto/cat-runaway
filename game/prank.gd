extends Node3D
## 物を落とすいたずら。得点が入り、大きな音で飼い主を呼ぶ

const POINTS := 20
const REACH := 0.6
# じっとしている秒数
const HOLD := 1.0
const CHEER := 1.5
const FALL := 0.45
const STOOL := 0.3
# 隠れ場所や抜け穴から離れた壁際
const SPOTS := [
	Vector2(-3.45,-6.3), Vector2(2.5,-2.5), Vector2(5.4,-7.1),
	Vector2(-9.5,-0.9), Vector2(7.2,2.75), Vector2(-9.5,5.2)
]
const NAMES := [
	["ゴミ箱を倒す","ゴミ箱を倒した"], ["花瓶を落とす","花瓶を落とした"],
	["本の山をくずす","本の山をくずした"], ["積み木をくずす","積み木をくずした"],
	["目覚まし時計を落とす","目覚まし時計を落とした"], ["洗面器を落とす","洗面器を落とした"]
]

var done: Array[int] = []
var near := -1
var held := 0.0
var cheer := 0.0
var last := -1
# 物ごとの、落ちる部品 [node,落ちた後の位置,落ちた後の角度,元の位置]
var parts := []
var marks: Array[Node3D] = []
var falls := []
var art

func build(shapes, room):
	art = shapes
	for i in SPOTS.size():
		var root: Node3D = art.group(self,Vector3(SPOTS[i].x,0,SPOTS[i].y))
		# +Xが部屋の中央向き
		var inward: Vector2 = SPOTS[i].direction_to(room.center(room.room_index(SPOTS[i])))
		root.rotation.y = -inward.angle()
		parts.append([])
		falls.append(0.0)
		if i in [1,3,4,5]:
			art.box(root,Vector3(0,STOOL-0.02,0),Vector3(0.34,0.04,0.34),"a65e40",0.015)
			for x in [-0.13,0.13]:
				for z in [-0.13,0.13]:
					art.box(root,Vector3(x,(STOOL-0.04)/2,z),Vector3(0.04,STOOL-0.04,0.04),"a65e40")
		match i:
			0: bin(root)
			1: vase(root)
			2: books(root)
			3: blocks(root)
			4: alarm(root)
			5: bowl(root)
		var mark: Node3D = art.group(root)
		art.pot(mark,Vector3(0,0.07,0),0.035,0.018,0.13,"ca482d")
		art.ball(mark,Vector3(0,-0.045,0),Vector3.ONE*0.05,"ca482d")
		marks.append(mark)

func piece(root: Node3D, from: Vector3, to: Vector3, turn: Vector3) -> Node3D:
	var node: Node3D = art.group(root,from)
	parts.back().append([node,to,turn,from])
	return node

func bin(root: Node3D):
	var can := piece(root,Vector3(0,0.2,0),Vector3(0.16,0.14,0),Vector3(0,0,-PI/2))
	art.pot(can,Vector3.ZERO,0.15,0.12,0.4,"349e99")
	art.pot(can,Vector3(0,0.19,0),0.16,0.16,0.04,"374e66")
	for i in 4:
		var paper := piece(root,Vector3(0,0.3,0),Vector3(0.45+0.13*(i%2),0.05,-0.27+i*0.18),Vector3(i,i,0))
		art.ball(paper,Vector3.ZERO,Vector3(0.1,0.085,0.1),["fff2d2","ffbb38"][i%2])

func vase(root: Node3D):
	var pot := piece(root,Vector3(0,STOOL+0.13,0),Vector3(0.36,0.08,0),Vector3(0,0,-PI/2))
	art.pot(pot,Vector3.ZERO,0.055,0.085,0.26,"ed7761")
	for i in 3:
		var stem: MeshInstance3D = art.pot(pot,Vector3((i-1)*0.04,0.2,0),0.008,0.008,0.2,"4b8f5a")
		stem.rotation.z = (1-i)*0.3
		art.ball(pot,Vector3((i-1)*0.075,0.31,0),Vector3.ONE*0.085,["ffbb38","fff2d2","ffbb38"][i])

func books(root: Node3D):
	for i in 5:
		var book := piece(root,Vector3(0.01*(i%2),0.03+i*0.06,0),Vector3(0.14+i*0.1,0.03+0.03*(i%2),(i%3-1)*0.2),Vector3(0,i*1.1,0.15*(i%2)))
		art.box(book,Vector3.ZERO,Vector3(0.24,0.055,0.32),["349e99","ed7761","416073","ffbb38","adcad1"][i],0.01)

func blocks(root: Node3D):
	for i in 5:
		var block := piece(root,Vector3(0,STOOL+0.05+i*0.1,0),Vector3(0.2+0.1*i,0.05,(i%3-1)*0.21),Vector3(0,i*0.8,0))
		art.box(block,Vector3.ZERO,Vector3.ONE*0.098,["ed7761","ffbb38","349e99","fff2d2","416073"][i],0.012)

func alarm(root: Node3D):
	var clock := piece(root,Vector3(0,STOOL+0.1,0),Vector3(0.38,0.05,0.06),Vector3(0.3,0,-PI/2))
	art.pot(clock,Vector3.ZERO,0.09,0.09,0.07,"ed7761").rotation.z = PI/2
	art.pot(clock,Vector3(0.037,0,0),0.074,0.074,0.006,"fff2d2").rotation.z = PI/2
	art.box(clock,Vector3(0.042,0.02,0),Vector3(0.004,0.05,0.008),"374e66")
	art.box(clock,Vector3(0.042,0,0.018),Vector3(0.004,0.008,0.04),"374e66")
	for z in [-0.05,0.05]:
		art.ball(clock,Vector3(0,0.095,z),Vector3(0.06,0.05,0.06),"ffbb38")

func bowl(root: Node3D):
	var tub := piece(root,Vector3(0,STOOL+0.05,0),Vector3(0.38,0.18,0),Vector3(0,0,-PI/2-0.25))
	art.pot(tub,Vector3.ZERO,0.17,0.12,0.1,"ffbb38")
	art.pot(tub,Vector3(0,0.047,0),0.15,0.15,0.01,"fff2d2")

func reset():
	done.clear()
	near = -1
	held = 0
	cheer = 0
	last = -1
	falls.fill(0.0)
	display(0,0)

func points() -> int:
	return done.size()*POINTS

# 落とした物の番号。なければ-1
func tick(dt: float, cat: Vector2, still: bool) -> int:
	cheer = maxf(0,cheer-dt)
	var before := near
	near = -1
	for i in SPOTS.size():
		if i not in done and cat.distance_to(SPOTS[i])<=REACH:
			near = i
	held = held+dt if near>=0 and near==before and still else 0.0
	if held<HOLD:
		return -1
	last = near
	done.append(near)
	near = -1
	held = 0
	cheer = CHEER
	return last

func display(dt: float, clock: float):
	for i in SPOTS.size():
		if i in done:
			falls[i] = minf(1,falls[i]+dt/FALL)
		var t: float = falls[i]
		for part in parts[i]:
			var at: Vector3 = part[3].lerp(part[1],t)
			# 横へは一定、下へは加速
			at.y = lerpf(part[3].y,part[1].y,t*t)
			part[0].position = at
			part[0].rotation = part[2]*t
		marks[i].visible = i not in done
		marks[i].position.y = 0.95+0.04*sin(clock*3+i)
