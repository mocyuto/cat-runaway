extends RefCounted

const INK := "374e66"
const WOOD := "a65e40"
const OAK := "d7995d"
const WHITE := "fff2d2"
const TEAL := "349e99"
const ROSE := "ed7761"
const GOLD := "ffbb38"
const BOOKS := [TEAL,ROSE,WHITE,"416073",GOLD,"adcad1"]
var room
var art
var rng := RandomNumberGenerator.new()

func build(house, shapes):
	room = house
	art = shapes
	rng.seed = 26
	lighting()
	shell()
	sofa()
	table()
	bedroom()
	window_seat()
	furnish()
	for id in room.BOXED:
		var rect: Rect2 = room.HIDES[id].grow(-0.05 if id in [7,8] else -0.2)
		room.boxes[id] = cartons(rect)
	room.parcel = cartons(Rect2(-0.25,-0.2,0.5,0.4))
	room.parcel.scale = Vector3.ONE*0.75

func box(at: Vector3, size: Vector3, paint: String, edge := 0.0, solid := false):
	if solid:
		room.obstacle(at,size)
	return art.box(room,at,size,paint,edge)

func lighting():
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("9addef")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff3ea")
	environment.ambient_light_energy = 0.68
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var world := WorldEnvironment.new()
	world.environment = environment
	room.add_child(world)
	var sun := DirectionalLight3D.new()
	room.add_child(sun)
	sun.rotation_degrees = Vector3(-49,147,0)
	sun.light_color = Color("fff0cf")
	# Compatibilityは影付きの光をsRGBで加算するため、弱めて他の描画方式と同じ明るさに調整
	sun.light_energy = 0.24 if RenderingServer.get_current_rendering_method()=="gl_compatibility" else 1.65
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 28
	sun.shadow_normal_bias = 0.7
	sun.shadow_blur = 1.8
	var fill := DirectionalLight3D.new()
	room.add_child(fill)
	fill.rotation_degrees = Vector3(-35,-32,0)
	fill.light_color = Color("ffefe3")
	fill.light_energy = 0.55

func shell():
	for z in 40:
		var x := -10.0
		while x < 9.95:
			var length := minf(rng.randf_range(1.8,3.6),10-x)
			var wood: String = ["d99861","e6ac72","dfa269","e8af77","e0a072"][rng.randi_range(0,4)]
			box(Vector3(x+length/2,-0.042,z*0.375-7.3125),Vector3(length-0.003,0.084,0.372),wood).cast_shadow = 0
			x += length
	box(Vector3(0,-0.09,0),Vector3(20,0.1,15),WOOD)
	for side in [-1,1]:
		box(Vector3(10.08*side,1.8,0),Vector3(0.16,3.6,15),"ffdfb8",0,true)
		box(Vector3(9.97*side,0.1,0),Vector3(0.07,0.2,15),WHITE,0.02)
		box(Vector3(0,1.8,7.58*side),Vector3(20,3.6,0.16),"ffe6b6",0,true).cast_shadow = 0
		box(Vector3(0,0.09,7.46*side),Vector3(20,0.18,0.09),WHITE,0.02)
	box(Vector3(0,3.62,0),Vector3(20,0.08,15),WHITE).cast_shadow = 0
	for x in [-7.5,-1.45,6.6]:
		window(x)
	var bounds := [-10.0,-3.0,3.0,10.0]
	for i in 3:
		for row in [room.NORTH,room.SOUTH]:
			var door: float = room.DOORS[i]
			wall(false,row[i],bounds[i],door-0.91,["e7b580","a9d3bf","aac8dd"][i])
			wall(false,row[i],door+0.91,bounds[i+1],["e7b580","a9d3bf","aac8dd"][i])
			lintel(false,row[i],door,1.82,2.48)
	for side in [-1,1]:
		var x: float = side*3
		var passage: float = side*2.5
		var z := -7.5
		for opening in [-5.0,0.0,5.0]:
			var end: float = opening-0.92
			if passage>z and passage<end:
				wall(true,x,z,passage-0.45,"ffddaa")
				lintel(true,x,passage,0.9,0.47)
				z = passage+0.45
			wall(true,x,z,end,"ffddaa")
			lintel(true,x,opening,1.84,2.48)
			z = opening+0.92
		wall(true,x,z,7.5,"ffddaa")

func wall(vertical: bool, fixed: float, a: float, b: float, paint: String):
	var p := Vector3(fixed,1.8,(a+b)/2) if vertical else Vector3((a+b)/2,1.8,fixed)
	var size := Vector3(0.2,3.6,b-a) if vertical else Vector3(b-a,3.6,0.2)
	box(p,size,paint,0,true)
	room.walls.append(room.solid.back())
	box(Vector3(p.x,0.08,p.z),Vector3(size.x+0.04,0.16,size.z+0.04),WHITE,0.012)

func lintel(vertical: bool, fixed: float, middle: float, width: float, height: float):
	var low := height<1
	var center := Vector3(fixed,0,middle) if vertical else Vector3(middle,0,fixed)
	var group = art.group(room,center)
	if vertical:
		group.rotation.y = PI/2
	var block := Vector3(width,3.6-height,0.2)
	var up := Vector3.UP*(height+block.y/2)
	art.box(group,up,block,"ffddaa")
	room.obstacle(center+up,Vector3(block.z,block.y,block.x) if vertical else block,false)
	var trim := GOLD if low else OAK
	for side in [-1,1]:
		art.box(group,Vector3(side*width/2,height/2,0),Vector3(0.07,height,0.25),trim,0.018)
	art.box(group,Vector3(0,height,0),Vector3(width+0.1,0.09,0.26),trim,0.02)
	if low:
		for side in [-1,1]:
			art.ball(group,Vector3(0,0.68,0.11*side),Vector3(0.18,0.14,0.04),TEAL)
			for i in 4:
				var a := i*0.72-1.08
				art.ball(group,Vector3(sin(a)*0.13,0.7+cos(a)*0.13,0.11*side),Vector3(0.062,0.07,0.04),TEAL)

func window(x: float):
	var glass = box(Vector3(x,1.94,-7.48),Vector3(3.02,2.3,0.04),"b3e3ed")
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("c8edf5")
	glass.material_override = mat
	for i in 10:
		var s := rng.randf_range(0.25,0.67)
		art.ball(room,Vector3(x+rng.randf_range(-1.15,1.15),0.96+s*0.6,-7.43),Vector3(s,1.6*s,0.07),["87c28b","b9d882","78bfab"][i%3])
	for dx in [-1.5,0.0,1.5]:
		box(Vector3(x+dx,1.92,-7.34),Vector3(0.08,2.36,0.11),WHITE,0.01)
	for y in [0.76,2.3,3.08]:
		box(Vector3(x,y,-7.34),Vector3(3.18,0.09,0.16),WHITE,0.02)
	for side in [-1,1]:
		for k in 4:
			box(Vector3(x+side*(1.3+0.15*k),1.97,-7.2+0.075*(k%2)),Vector3(0.18,2.54,0.12),["f6b26a","ffd18a"][k%2],0.055)

func cartons(rect: Rect2) -> Node3D:
	var center := rect.get_center()
	var group = art.group(room,Vector3(center.x,0,center.y))
	var along := 0 if rect.size.x>rect.size.y else 1
	var count := maxi(1,roundi(rect.size[along]/0.8))
	for i in count:
		var size := Vector3(rect.size.x,room.BOX_HEIGHT,rect.size.y)
		var at := Vector3(0,size.y/2,0)
		size[along*2] = rect.size[along]/count
		at[along*2] = (i-(count-1)/2.0)*size[along*2]
		size[along*2] -= 0.03
		art.box(group,at,size,"d9a263",0.02)
		var tape := size+Vector3.ONE*0.008
		tape[along*2] = 0.09
		art.box(group,at,tape,"f6e2b8")
	group.hide()
	return group

func legs(rect: Rect2, h: float):
	for x in [rect.position.x+0.12,rect.end.x-0.12]:
		for z in [rect.position.y+0.12,rect.end.y-0.12]:
			box(Vector3(x,h/2,z),Vector3(0.12,h,0.12),WOOD,0.02,true)
	art.shadow(room,Vector3(rect.get_center().x,0.009,rect.get_center().y),rect.size.x*1.28,rect.size.y*1.3)

func sofa():
	legs(room.HIDES[0],0.44)
	room.obstacle(Vector3(-7.6,0.942,1.21),Vector3(3.1,1.065,1.18),false)
	box(Vector3(-7.6,0.52,1.21),Vector3(3.1,0.22,1.18),"237474",0.07)
	box(Vector3(-7.6,1.0,1.64),Vector3(3.1,0.97,0.31),TEAL,0.13)
	for side in [-1,1]:
		box(Vector3(-7.6+1.42*side,0.86,1.21),Vector3(0.3,0.55,1.18),TEAL,0.12)
		box(Vector3(-7.6+0.63*side,0.72,1.13),Vector3(1.26,0.26,1.02),"4db4a6",0.12)
		box(Vector3(-7.6+0.95*side,1.12,1.42),Vector3(0.58,0.56,0.24),[GOLD,ROSE][(side+1)/2],0.11).rotation_degrees.z = side*16

func table():
	legs(room.HIDES[1],0.85)
	room.obstacle(Vector3(0,0.62,-4.75),Vector3(2.32,0.60,1.6),false)
	box(Vector3(0,0.85,-4.75),Vector3(2.32,0.12,1.6),OAK,0.04)
	box(Vector3(0,0.918,-4.75),Vector3(2.34,0.044,1.62),WHITE,0.02)
	for side in [-1,1]:
		for pair in [[0.62,0.6,WHITE],[0.42,0.05,ROSE],[0.35,0.018,ROSE]]:
			var thickness := 0.036 if pair[2]==WHITE else 0.042
			box(Vector3(0,pair[0],-4.75+0.81*side),Vector3(2.34,pair[1],thickness),pair[2],0.008)
			box(Vector3(1.16*side,pair[0],-4.75),Vector3(thickness,pair[1],1.62),pair[2],0.008)
		for i in 18:
			art.ball(room,Vector3(i*0.13-1.105,0.32,-4.75+0.81*side),Vector3(0.13,0.086,0.035),WHITE)
	art.pot(room,Vector3(-0.4,1.01,-4.75),0.27,0.13,0.14,TEAL)
	for i in 5:
		art.ball(room,Vector3(-0.4+0.13*cos(i*1.25),1.13,-4.75+0.13*sin(i*1.25)),Vector3.ONE*0.16,[ROSE,GOLD][i%2])
	plant(Vector3(0.7,0.94,-4.64),0.46)

func bedroom():
	legs(room.HIDES[2],0.43)
	room.obstacle(Vector3(7.65,0.65,0.25),Vector3(1.94,0.47,2.62),false)
	box(Vector3(7.65,0.5,0.25),Vector3(1.94,0.17,2.62),OAK,0.045)
	box(Vector3(7.65,0.69,0.25),Vector3(1.94,0.24,2.62),WHITE,0.1)
	box(Vector3(7.65,0.81,-0.08),Vector3(2,0.22,2.06),"6494b1",0.09)
	for i in 6:
		box(Vector3(7.65,0.919,-0.85+i*0.28),Vector3(1.91,0.01,0.04),"bad5dc")
	for x in [7.2,8.1]:
		box(Vector3(x,0.93,1.23),Vector3(0.8,0.24,0.5),WHITE,0.11)

func window_seat():
	var center := Vector3(-8.2,0,-2.35)
	var seat = art.group(room,center)
	rug(center,2.34,1.54,"e78353")
	for side in [-1,1]:
		box(center+Vector3(side*0.62,0.46,0),Vector3(0.17,0.92,1.16),GOLD,0.04,true)
		var roof = art.box(seat,Vector3(side*0.37,1.09,0),Vector3(1.05,0.18,1.3),"ffae20",0.06)
		roof.rotation.z = -side*0.55
	box(center+Vector3(0,0.55,-0.52),Vector3(1.2,1.1,0.13),"ba6233",0.02,true)
	box(center+Vector3(0,0.9,0),Vector3(1.26,0.22,1.18),GOLD,0.03)
	room.obstacle(center+Vector3(0,1.05,0),Vector3(1.26,0.52,1.18),false)
	art.ball(seat,Vector3(0,0.04,0),Vector3(1.2,0.08,1.19),WHITE)
	art.ball(seat,Vector3(0,1.05,0.67),Vector3(0.25,0.19,0.06),WHITE)
	for i in 4:
		var a := i*0.72-1.08
		art.ball(seat,Vector3(sin(a)*0.17,1.08+cos(a)*0.16,0.67),Vector3(0.083,0.1,0.06),WHITE)

func plant(at: Vector3, s: float):
	var p = art.group(room,at)
	p.scale *= s
	if at.y == 0:
		room.obstacle(at+Vector3.UP*0.26*s,Vector3(0.52,0.52,0.52)*s)
	art.pot(p,Vector3(0,0.26,0),0.31,0.21,0.52,WHITE)
	art.pot(p,Vector3(0,0.47,0),0.33,0.33,0.10,"e17f55")
	for i in 14:
		var trunk = art.group(p,Vector3(0,0.47,0))
		trunk.rotation.y = i*2.4
		trunk.rotation.x = 0.14+0.075*i
		art.ball(trunk,Vector3(0,0.39,0),Vector3(0.24,1.1-0.031*i,0.097),["478563","81b866","3a9675"][i%3])

func rug(at: Vector3, width: float, depth: float, color: String):
	for i in 4:
		art.ball(room,at+Vector3.UP*(0.003+0.002*i),Vector3(width-i*0.095,0.01,depth-i*0.095),[WHITE,color,WHITE,color][i])

func shelf(at: Vector3, angle: float, width: float):
	var unit = art.group(room,at)
	unit.rotation.y = angle
	room.obstacle(at+Vector3.UP*0.85,Vector3(width,1.7,0.52).rotated(Vector3.UP,angle).abs())
	art.box(unit,Vector3(0,0.85,-0.23),Vector3(width,1.7,0.06),WOOD)
	for side in [-1,1]:
		art.box(unit,Vector3(side*(width/2-0.04),0.85,0),Vector3(0.08,1.7,0.52),OAK,0.02)
	for i in 5:
		var y := i*0.4+0.07
		art.box(unit,Vector3(0,y,0),Vector3(width,0.08,0.52),OAK,0.02)
		if i<4:
			for k in int((width-0.26)/0.103):
				var h := rng.randf_range(0.18,0.316)
				art.box(unit,Vector3(0.15-width/2+k*0.103,y+0.04+h/2,0.02),Vector3(0.097,h,0.35),BOOKS[rng.randi_range(0,5)],0.01)
	plant(at+Vector3.UP*1.71,0.7)

func furnish():
	# A central island, spice jars and a long counter around the kitchen loop.
	cabinet(Vector3(-6.85,0,-5.17),2.45,1.08,0.98,TEAL)
	cabinet(Vector3(-6.07,0,-7.02),4.75,0.78,1.02,TEAL)
	for i in 5:
		art.pot(room,Vector3(-7.36+i*0.41,1.19,-7),0.116,0.116,0.27,BOOKS[i])
		art.pot(room,Vector3(-7.36+i*0.41,1.34,-7),0.127,0.127,0.054,WOOD)
	plant(Vector3(-7.56,1.02,-5.2),0.56)
	box(Vector3(-9.36,1.12,-6.78),Vector3(1.12,2.24,1.14),"a7d8cc",0.105,true)
	for h in [0.76,1.71]:
		box(Vector3(-9.7,h,-6.18),Vector3(0.07,0.48,0.09),WHITE,0.035)
	plant(Vector3(-9.44,0,-3.71),1.26)
	plant(Vector3(-2.56,0,-6.92),1.1)
	cabinet(Vector3(1.74,0,-7.03),1.8,0.71,1.04,ROSE)
	plant(Vector3(2.24,1.08,-7.04),0.64)
	# Study. A narrow strip behind the freestanding bookshelf opens at both ends.
	shelf(Vector3(9.12,0,-5),-PI/2,2.9)
	legs(room.HIDES[3],0.77)
	box(Vector3(7,0.8,-5),Vector3(2.16,0.14,1.3),OAK,0.045)
	room.obstacle(Vector3(7,0.8,-5),Vector3(2.16,0.14,1.3),false)
	box(Vector3(7,0.94,-5.29),Vector3(0.51,0.14,0.24),INK,0.02)
	box(Vector3(7,1.29,-5.29),Vector3(1.11,0.64,0.09),INK,0.04)
	box(Vector3(7,1.29,-5.236),Vector3(1.03,0.56,0.02),"4a8994")
	plant(Vector3(7.78,0.87,-4.91),0.51)
	rug(Vector3(4.48,0,-5.82),2.4,2.72,"699ea8")
	plant(Vector3(3.6,0,-6.84),1.34)
	# Living room and central corridor. The two short returns form a recess.
	rug(Vector3(-5.5,0,-0.84),3.61,2.76,"48a69e")
	plant(Vector3(-9.55,0,-2.46),0.99)
	for i in 3:
		art.ball(room,Vector3(-5.81+0.25*i,0.14,-1.6+sin(i)*0.27),Vector3.ONE*0.26,BOOKS[i+1])
	for x in [-2.51,-1.31]:
		box(Vector3(x,1.42,1.37),Vector3(0.19,2.84,0.96),"a9d3bf",0.013,true)
	rug(Vector3(-1.88,0,1.26),0.9,0.82,ROSE)
	plant(Vector3(1.67,0,-1.41),1.07)
	rug(Vector3(4.9,0,0.3),2.9,3.84,"7699c0")
	cabinet(Vector3(8.29,0,-2.1),2.21,0.52,0.86,"7995bc")
	plant(Vector3(9.03,0.9,-2.03),0.62)
	# Laundry room with tiled floor, washer and two baskets.
	box(Vector3(-6.56,0.001,5.03),Vector3(6.85,0.007,4.79),"bfe2dd")
	for i in 11:
		box(Vector3(-9.64+0.62*i,0.005,5.04),Vector3(0.012,0.003,4.78),WHITE)
	for i in 8:
		box(Vector3(-6.56,0.005,2.75+0.62*i),Vector3(6.85,0.003,0.012),WHITE)
	for x in [-9.12,-7.82]:
		box(Vector3(x,0.78,3.36),Vector3(1.24,1.56,1.29),WHITE,0.065,true)
		for i in 2:
			art.pot(room,Vector3(x,0.71,4.02+0.05*i),0.49-i*0.11,0.49-i*0.11,0.072,[TEAL,INK][i]).rotation.x=PI/2
		box(Vector3(x+0.26,1.33,4.02),Vector3(0.42,0.12,0.04),TEAL,0.03)
	for x in [-7.44,-6.36]:
		box(Vector3(x,0.48,5.68),Vector3(1,0.96,0.86),OAK,0.11,true)
		for j in 5:
			box(Vector3(x,0.16+0.17*j,5.68),Vector3(1.016,0.05,0.88),"ffd69d",0.025)
		for k in 3:
			box(Vector3(x,0.99+0.1*k,5.67),Vector3(0.72,0.11,0.54),BOOKS[k],0.05)
	# Shoe cabinet divides the entrance hall, leaving a passage along the wall.
	cabinet(Vector3(-1.06,0,6.49),2.9,0.8,1.15,WOOD)
	box(Vector3(1.79,1.43,7.42),Vector3(1.84,2.86,0.12),WOOD,0.04)
	art.ball(room,Vector3(1.17,1.18,7.26),Vector3.ONE*0.17,GOLD)
	rug(Vector3(1.78,0,6.52),2.08,1.32,ROSE)
	plant(Vector3(-2.53,0,2.51),1.28)
	# Dressing room.
	cabinet(Vector3(7.92,0,3.68),2.94,0.81,1.51,ROSE)
	plant(Vector3(8.9,1.55,3.73),0.81)
	rug(Vector3(5.01,0,5.84),2.7,2.87,"d98992")
	room.curtain = art.group(room,Vector3(8.2,3.18,6.1))
	for i in 19:
		art.box(room.curtain,Vector3(-1.74+i*0.192,-1.5,0.05*(i%2)),Vector3(0.22,3,0.12),["58acaa","80c7bd"][i%2],0.055)
	for x in [-7.72,0,6.97]:
		var z: float = room.SOUTH[room.room_index(Vector2(x,0))-3]-0.12
		for dx in [-0.62,0.62]:
			var p := Vector3(x+dx,2.16,z)
			box(p,Vector3(1.04,1.14,0.08),WOOD,0.025)
			box(p-Vector3(0,0,0.055),Vector3(0.94,1.04,0.04),WHITE)
			art.ball(room,p-Vector3(0,0,0.09),Vector3(0.65,0.65,0.04),GOLD if dx<0 else TEAL)

func cabinet(at: Vector3, width: float, depth: float, height: float, paint: String):
	box(at+Vector3.UP*height/2,Vector3(width,height,depth),paint,0.04,true)
	box(at+Vector3.UP*height,Vector3(width+0.056,0.085,depth+0.05),WHITE,0.03)
	for side in [-1,1]:
		for i in 3:
			var p := at+Vector3(width*0.32*(i-1),height*0.5,side*depth/2)
			box(p,Vector3(width*0.302,height*0.82,0.034),paint,0.012)
			art.ball(room,p+Vector3(0,height*0.22,0.04*side),Vector3(0.14,0.08,0.08),GOLD)
