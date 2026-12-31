extends Node3D
## 家の中に1つずつ出るおやつ。取ると得点

const POINTS := 15
# 最初に出るまで、出ている間、次が出るまでの秒数
const FIRST := 6.0
const LIFE := 25.0
const GAP := 4.0
# 消えそうなことを知らせる残り秒数
const HURRY := 5.0
const REACH := 0.4
const CHEER := 1.5
# 部屋ごとの置き場所。隠れ場所の外で、飼い主からも見える床
const SPOTS := [
	[Vector2(-4.3,-5.0),Vector2(-8.7,-4.9)], [Vector2(2.3,-4.8),Vector2(-2.1,-5.9)],
	[Vector2(4.5,-5.8),Vector2(8.2,-3.3)], [Vector2(-5.5,-0.9),Vector2(-4.3,1.6)],
	[Vector2(1.9,0.9),Vector2(-0.6,-1.2)], [Vector2(4.9,0.9),Vector2(9.2,1.9)],
	[Vector2(-4.4,5.6),Vector2(-8.9,6.7)], [Vector2(1.9,5.8),Vector2(-1.6,4.3)],
	[Vector2(4.9,5.6),Vector2(9.2,5.1)]
]
# 飼い主の動きの乱数と分離
var rng := RandomNumberGenerator.new()
var out := false
var room := -1
var spot := Vector2.ZERO
# 出ている間は消えるまで、それ以外は次が出るまでの秒数
var timer := FIRST
var eaten := 0
var seen := 0
var cheer := 0.0
var fish: Node3D

func build(art):
	rng.randomize()
	art.shadow(self,Vector3(0,0.012,0),0.3,0.3)
	# 猫や家具に隠れても見つかる光の柱
	for i in 2:
		art.pot(self,Vector3(0,0.95,0),0.07+i*0.06,0.07+i*0.06,1.9,"3f9fd880").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fish = art.group(self)
	art.ball(fish,Vector3.ZERO,Vector3(0.3,0.17,0.1),"4fa3d1")
	art.ball(fish,Vector3(0.01,-0.03,0),Vector3(0.24,0.1,0.104),"fff3da")
	for side in [-1,1]:
		art.ball(fish,Vector3(-0.18,0.045*side,0),Vector3(0.13,0.06,0.04),"4fa3d1").rotation.z = -0.7*side
		art.ball(fish,Vector3(0.09,0.025,0.042*side),Vector3(0.03,0.03,0.02),"373133")
	hide()

func reset():
	out = false
	room = -1
	timer = FIRST
	eaten = 0
	seen = 0
	cheer = 0
	hide()

func points() -> int:
	return eaten*POINTS

func appear(cat_room: int):
	# 猫のいる部屋と、前に出た部屋を除外
	var rooms := range(SPOTS.size()).filter(func(r): return r!=cat_room and r!=room)
	room = rooms[rng.randi_range(0,rooms.size()-1)]
	spot = SPOTS[room][rng.randi_range(0,SPOTS[room].size()-1)]
	out = true
	seen += 1
	timer = LIFE

func leave():
	out = false
	timer = GAP

func tick(dt: float, cat: Vector2, cat_room: int) -> bool:
	cheer = maxf(0,cheer-dt)
	timer -= dt
	if out and cat.distance_to(spot)<=REACH:
		eaten += 1
		cheer = CHEER
		leave()
		return true
	if timer<=0:
		if out:
			leave()
		else:
			appear(cat_room)
	return false

func display(clock: float):
	# 消える直前は点滅
	visible = out and (timer>HURRY or fmod(timer,0.4)>0.13)
	position = Vector3(spot.x,0,spot.y)
	fish.position.y = 0.2+0.03*sin(clock*3)
	fish.rotation.y = clock*1.8
