extends RefCounted
## Local forward is -Z. Feet swing in opposite pairs; the towel follows the wrist.
const FUR := "f59038"
const STRIPE := "c25727"
const CREAM := "fff3da"
const INK := "38272c"
const SKIN := "ffc298"
const SHIRT := "4ca7a0"
const PANTS := "374e66"
const SLIPPER := "df3f32"
var cat: Node3D
var head: Node3D
var eyes: Array[Node3D] = []
var paws: Array[Node3D] = []
var tail: Array[Node3D] = []
var person: Node3D
var torso: Node3D
var face: Node3D
var feet: Array[Node3D] = []
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var hands: Array[Node3D] = []
var towel: Node3D
var art

func build(parent, shapes):
	art = shapes
	cat = art.group(parent)
	person = art.group(parent)
	kitten()
	owner()

func kitten():
	art.shadow(cat,Vector3(0,0.018,0),0.43,0.7)
	art.ball(cat,Vector3(0,0.224,0.024),Vector3(0.292,0.294,0.504),FUR)
	art.ball(cat,Vector3(0,0.214,-0.132),Vector3(0.256,0.27,0.23),CREAM)
	for i in 3:
		art.ball(cat,Vector3(0,0.277,0.008+i*0.064),Vector3(0.268-i*0.016,0.202-0.013*i,0.039),STRIPE)
	for i in 4:
		var paw = art.group(cat,Vector3(0.083*(1 if i%2 else -1),0,-0.139 if i<2 else 0.167))
		paws.append(paw)
		art.ball(paw,Vector3(0,0.14,0),Vector3(0.107,0.203,0.12),FUR)
		art.ball(paw,Vector3(0,0.055,-0.02),Vector3(0.117,0.107,0.155),CREAM)
	var link := cat
	for i in 10:
		link = art.group(link,Vector3(0,0.25,0.225) if i==0 else Vector3(0,0,0.049))
		tail.append(link)
		art.ball(link,Vector3.ZERO,Vector3(0.078,0.078,0.112),CREAM if i>7 else (STRIPE if i%3==1 else FUR))
	head = art.group(cat,Vector3(0,0.375,-0.19))
	art.ball(head,Vector3.ZERO,Vector3(0.436,0.363,0.369),FUR)
	art.ball(head,Vector3(0,-0.068,-0.038),Vector3(0.406,0.225,0.325),CREAM)
	for i in [-1,0,1]:
		art.ball(head,Vector3(i*0.05,0.135,-0.08),Vector3(0.036,0.074,0.14),STRIPE).rotation.x = -0.69
	for side in [-1,1]:
		var ear = art.group(head,Vector3(0.144*side,0.153,0))
		ear.rotation.z = -0.32*side
		for j in 2:
			var cone = art.pot(ear,Vector3(0,0,-j*0.034),0.01,0.104-0.04*j,0.206-0.08*j,[FUR,"ff9885"][j],4)
			cone.scale.z = 0.68
		var eye = art.group(head,Vector3(side*0.091,0.003,-0.164))
		eyes.append(eye)
		art.ball(eye,Vector3.ZERO,Vector3(0.058,0.074,0.042),INK)
		art.ball(eye,Vector3(-0.007,0.014,-0.019),Vector3.ONE*0.017,"ffffff")
		art.ball(head,Vector3(side*0.124,-0.043,-0.14),Vector3(0.055,0.025,0.028),"ff9d87")
		art.ball(head,Vector3(side*0.038,-0.056,-0.172),Vector3(0.107,0.084,0.063),CREAM)
		for k in 2:
			art.ball(head,Vector3(side*0.185,-0.057+0.027*k,-0.151),Vector3(0.151,0.005,0.005),"744031").rotation.z = side*(0.19*k-0.1)
	art.ball(head,Vector3(0,-0.032,-0.204),Vector3(0.046,0.029,0.026),"913c39")
	art.pot(cat,Vector3(0,0.282,-0.155),0.156,0.156,0.043,"db4638")
	art.ball(cat,Vector3(0,0.233,-0.307),Vector3.ONE*0.055,"ffca36")

func animate_cat(t: float, stride: float, moving: bool, curled := false):
	var blink := fmod(t,4.4) < 0.135 or curled
	for eye in eyes:
		eye.scale.y = 0.10 if blink else 1.0
	head.position.y = (0.245 if curled else 0.375) + 0.009*sin(3*t) + (0.012*sin(stride*2) if moving else 0.0)
	head.rotation = Vector3(0.035*sin(3*t),0.85 if curled else 0.12*sin(1.7*t),0.065*sin(2*t))
	for i in 4:
		var f := sin(stride+PI*(1 if i in [1,2] else 0)) if moving else 0.0
		paws[i].position.y = maxf(0,0.05*f)
		paws[i].position.z = (-0.139 if i<2 else 0.167) + (0.08*cos(stride)*(1 if i in [0,3] else -1) if moving else 0.0)
	for i in tail.size():
		tail[i].rotation.x = (-0.2 if i==0 else 0.025) if curled else (-0.42 if i<4 else 0.16)
		tail[i].rotation.y = 0.38 if curled else sin(t*3-0.25*i)*0.18

func owner():
	art.shadow(person,Vector3(0,0.018,0),0.89,0.64)
	torso = art.group(person)
	art.pot(torso,Vector3(0,0.237,0),0.207,0.264,0.56,SHIRT)
	art.ball(torso,Vector3(0,0.47,0),Vector3(0.5,0.22,0.42),SHIRT)
	face = art.group(torso)
	art.ball(face,Vector3.ZERO,Vector3(0.435,0.47,0.44),SKIN)
	art.ball(face,Vector3(0,0.074,0.065),Vector3(0.49,0.47,0.46),"58383a")
	art.ball(face,Vector3(0,0.272,0.19),Vector3(0.26,0.25,0.26),"58383a")
	for side in [-1,1]:
		art.ball(face,Vector3(side*0.08,-0.01,-0.198),Vector3(0.037,0.054,0.029),INK)
		art.ball(face,Vector3(side*0.107,-0.06,-0.182),Vector3(0.069,0.034,0.026),"f48270")
		art.ball(face,Vector3(side*0.099,0.148,-0.129),Vector3(0.297,0.143,0.182),"58383a").rotation.z = -side*0.4
		var foot = art.group(person)
		feet.append(foot)
		art.ball(foot,Vector3(0,0.047,-0.064),Vector3(0.209,0.078,0.374),"9f2922")
		art.ball(foot,Vector3(0,0.083,-0.103),Vector3(0.214,0.159,0.285),SLIPPER)
		art.ball(foot,Vector3(0,0.124,0.018),Vector3(0.129,0.139,0.145),CREAM)
		art.ball(foot,Vector3(0,0.158,-0.13),Vector3(0.06,0.016,0.045),CREAM)
		for j in 2:
			legs.append(art.ball(person,Vector3.ZERO,Vector3(0.185,1,0.186),PANTS))
			arms.append(art.ball(person,Vector3.ZERO,Vector3(0.144,1,0.143),SHIRT if j==0 else SKIN))
		hands.append(art.ball(person,Vector3.ZERO,Vector3(0.145,0.173,0.15),SKIN))
	towel = art.group(person)
	art.box(towel,Vector3(0,-0.16,0),Vector3(0.238,0.405,0.113),CREAM,0.045)
	art.box(towel,Vector3(0,-0.297,0),Vector3(0.239,0.037,0.115),"fab36a")

func segment(node: Node3D, a: Vector3, b: Vector3):
	node.position = (a+b)*0.5
	node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	node.scale.y = a.distance_to(b)+0.088

func animate_owner(stride: float, moving: bool, crouch: float, reach: float, look := 0.0):
	var sway := sin(stride) if moving else 0.0
	var hip := Vector3(0,0.865+absf(sway)*0.024-0.505*crouch,0.145*crouch)
	torso.position = hip
	torso.rotation.x = -crouch*1.39
	face.position = Vector3(0,0.73,-0.035-0.195*crouch)
	face.rotation = Vector3(crouch*1.23,-look,0)
	for i in 2:
		var side := i*2-1
		var foot := Vector3(side*0.133,maxf(0,side*sway)*0.088,-side*0.24*sway)
		feet[i].position = foot
		var knee := Vector3(side*(0.115+0.1*crouch),0.482-0.2*crouch,-0.092+foot.z*0.5-0.23*crouch)
		segment(legs[i*2],hip+Vector3(side*0.113,0,0),knee)
		segment(legs[i*2+1],knee,foot+Vector3.UP*0.125)
		var shoulder := torso.transform*Vector3(0.22*side,0.46,0)
		var hand := hip+Vector3(0.293*side,-0.158,side*sway*0.18-0.103-0.4*crouch)
		if i == 1:
			hand = hand.lerp(Vector3(0.047,0.204,-0.665),reach)
		hands[i].position = hand
		var elbow := (hand+shoulder)*0.5+Vector3(side*0.1,0,0.096)
		segment(arms[i*2],shoulder,elbow)
		segment(arms[i*2+1],elbow,hand)
	towel.position = hands[0].position+Vector3(0,0.2*crouch,-0.05)
