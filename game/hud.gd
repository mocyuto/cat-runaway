extends Control

const CREAM := Color("fff6df")
const TEAL := Color("165455")
const INK := Color("373133")
const RED := Color("ca482d")
const GOLD := Color("ffc454")
const DARK := Color("213c3bef")
const SITE := "https://yutosuzuki.com/games/cat-runaway/"
const START := Rect2(102,451,346,73)
const SHARE := Rect2(102,540,346,50)
const TITLE := Rect2(102,597,346,40)
const AGAIN := Rect2(468,388,344,60)
const BACK := Rect2(468,466,344,60)
const CONTINUE := Rect2(468,310,344,60)
const EXIT := Rect2(1166,26,88,42)
const SOUND := Rect2(1001,26,151,42)
const MUTE := Rect2(924,425,292,60)
# スマホの指で押せる大きさ
const PAUSE_TOUCH := Rect2(1104,20,150,76)
const SOUND_TOUCH := Rect2(938,20,150,76)
const SMALLEST_TOUCH := 19
const TRACKS := [Rect2(940,277,260,6),Rect2(940,370,260,6)]

const LEVEL_UP := ["","飼い主が本気になってきた！","飼い主がもっと本気になった！","飼い主が全力で探してる！"]
# 称号と、もらえる得点
const RANKS := [
	[0,"見習いにゃんこ"],[50,"かくれんぼ好き"],[100,"すきま名人"],[200,"廊下の忍者"],
	[350,"おふろ嫌いの達人"],[550,"つかまらない猫"],[800,"伝説のにゃんこ"]
]

var game
var dragging := -1
var regular: Font
var bold: Font
var enter_key := "↵"
var open_url: Callable = OS.shell_open
# HUDの座標で表した画面全体
var screen := Rect2(0,0,1280,720)
var upright := false

func _ready():
	size = Vector2(1280,720)
	if game.web:
		# ブラウザはシステムフォント非対応、同梱フォントに「↵」なし
		enter_key = "Enter"
		regular = load("res://fonts/ZenMaruGothic-Medium.ttf")
		bold = load("res://fonts/ZenMaruGothic-Black.ttf")
	else:
		regular = SystemFont.new()
		regular.font_names = PackedStringArray(["Hiragino Maru Gothic ProN","Hiragino Sans"])
		bold = SystemFont.new()
		bold.font_names = PackedStringArray(["Hiragino Sans","Hiragino Kaku Gothic ProN"])
		bold.font_weight = 800
	get_viewport().size_changed.connect(layout)

# スマホは画面全体に部屋を映し、HUDは中央に配置
func layout():
	var window := get_window()
	var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND if game.touch else Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect!=aspect:
		window.content_scale_aspect = aspect
	# 高解像度のスマホで重くならないよう、部屋だけ720p相当で描画
	window.scaling_3d_scale = minf(1.0,720.0/minf(window.size.x,window.size.y)) if game.touch else 1.0
	var view := get_viewport_rect().size
	position = ((view-size)/2).round()
	screen = Rect2(-position,view)
	upright = game.touch and view.y>view.x
	if upright:
		# 押したままの指が、案内の裏でボタンを決定するのを防止
		end_drag(false)
		game.fingers.reset()
		if game.phase==game.Phase.PLAY:
			game.set_phase(game.Phase.PAUSE)
	queue_redraw()

func run_center() -> Vector2:
	return screen.end-Vector2(170,170)

func sound_button() -> Rect2:
	return SOUND_TOUCH if game.touch else SOUND

func with_key(text: String, key: String) -> String:
	return text if game.touch else text+"    "+key

func label(at: Vector2, string: String, px: int, paint: Color, heavy := false, centered := false):
	var font := bold if heavy else regular
	if game.touch:
		px = maxi(px,SMALLEST_TOUCH)
	if centered:
		at.x -= font.get_string_size(string,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	draw_string(font,at,string,HORIZONTAL_ALIGNMENT_LEFT,-1,px,paint)

func panel(rect: Rect2, paint: Color, radius: int):
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.bg_color = paint
	draw_style_box(style,rect)

func button(rect: Rect2, text: String, primary := false):
	var hover := rect.has_point(get_local_mouse_position())
	if primary:
		panel(Rect2(rect.position+Vector2(0,5),rect.size),Color("953925"),31)
	panel(rect,(RED.lightened(0.12) if hover else RED) if primary else (TEAL if hover else Color("ede5ce")),31)
	label(rect.get_center()+Vector2(0,8),text,23,CREAM if primary or hover else TEAL,true,true)

func paw(p: Vector2, s: float, paint: Color, angle := 0.0):
	draw_circle(p,s*0.52,paint)
	for x in [-1,1]:
		draw_circle(p+Vector2(x*0.34,0.15).rotated(angle)*s,0.32*s,paint)
	for i in 4:
		var a := angle+(i-1.5)*0.61
		draw_circle(p+Vector2(sin(a),-cos(a))*s*0.93,s*0.239,paint)

func sparkle(p: Vector2, s: float, paint: Color):
	var points := PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.UP.rotated(i*PI/4)*s*(1.0 if i%2==0 else 0.34))
	draw_colored_polygon(points,paint)

func click(at: Vector2):
	match game.phase:
		game.Phase.TITLE,game.Phase.LOST:
			if sound_button().has_point(at):
				toggle_sound()
			elif START.has_point(at):
				game.start()
			elif not game.web and EXIT.has_point(at):
				game.request_exit()
			elif game.phase==game.Phase.LOST and SHARE.has_point(at):
				open_url.call(share_url())
			elif game.phase==game.Phase.LOST and TITLE.has_point(at):
				game.show_title()
		game.Phase.PAUSE:
			if CONTINUE.has_point(at):
				game.set_phase(game.Phase.PLAY)
			elif AGAIN.has_point(at):
				game.start()
			elif BACK.has_point(at):
				game.show_title()
			elif Rect2(472,226,336,54).has_point(at):
				game.sensitivity = 0.3+(at.x-490)/300*1.7
			elif MUTE.has_point(at):
				toggle_sound()
			else:
				grab(at)

func grab(at: Vector2):
	if game.phase!=game.Phase.PAUSE:
		return
	for i in TRACKS.size():
		if TRACKS[i].grow(32 if game.touch else 19).has_point(at):
			dragging = i
			drag(at)
			break

func rank(points: int) -> String:
	return RANKS.filter(func(r): return r[0]<=points).back()[1]

func next_rank(points: int) -> String:
	for r in RANKS:
		if r[0]>points:
			return "次の称号まであと%d点" % (r[0]-points)
	return "いちばん上の称号！"

func share_url() -> String:
	var text := "「おふろはイヤ！」で %d 点とって、称号「%s」をもらったよ！" % [game.score(),rank(game.score())]
	return "https://x.com/intent/post?text=%s&url=%s" % [text.uri_encode(),SITE.uri_encode()]

func toggle_sound():
	game.sound.toggle_mute()
	queue_redraw()

func drag(at: Vector2):
	if dragging>=0:
		var track: Rect2 = TRACKS[dragging]
		game.sound.set_level(dragging==0,(at.x-track.position.x)/track.size.x)
		queue_redraw()

func end_drag(preview: bool):
	if preview and dragging==1:
		game.sound.play_paw(0,true,false)
	dragging = -1

func sound_badge(rect: Rect2):
	var silent: bool = game.sound.muted
	panel(rect,RED if silent else DARK,22)
	var p := rect.position+Vector2(25,floorf(rect.size.y/2))
	draw_rect(Rect2(p-Vector2(9,4),Vector2(7,8)),CREAM)
	draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-4),p+Vector2(2,-9),
		p+Vector2(2,9),p+Vector2(-5,4)]),CREAM)
	if silent:
		for side in [-1,1]:
			draw_line(p+Vector2(6,side*4),p+Vector2(14,-side*4),CREAM,2,true)
	else:
		for radius in [7,12]:
			draw_arc(p, radius,-0.74,0.74,12,CREAM,2,true)
	label(p+Vector2(65,6),("" if game.touch else "M  ")+("解除" if silent else "消音"),16,CREAM,true,true)

func _draw():
	if upright:
		turn_sideways()
	elif game.phase==game.Phase.PLAY:
		play()
	elif game.phase==game.Phase.PAUSE:
		pause_menu()
	else:
		cover()

func turn_sideways():
	draw_rect(screen,TEAL)
	paw(Vector2(640,230),70,GOLD,-0.24)
	label(Vector2(640,440),"スマホを横にしてね",84,CREAM,true,true)

func cover():
	panel(Rect2(53,80,444,570),Color("48281538"),46)
	panel(Rect2(53,72,444,570),CREAM,46)
	if not game.web:
		panel(EXIT,DARK,22)
		label(Vector2(1210,54),"終了",16,CREAM,true,true)
	sound_badge(sound_button())
	paw(Vector2(125,140),17,RED,-0.24)
	label(Vector2(159,145),"C A T   R U N A W A Y",19,TEAL,true)
	sparkle(Vector2(409,127),15,GOLD)
	sparkle(Vector2(432,146),8,GOLD)
	if game.phase==game.Phase.TITLE:
		label(Vector2(97,247),"おふろは",76,TEAL,true)
		label(Vector2(95,342),"イヤ！",101,RED,true)
		paw(Vector2(414,314),25,GOLD,0.34)
		label(Vector2(275,379),"逃げた時間  1秒につき1点",20,INK,true,true)
		label(Vector2(275,407),"飼い主から%dm以内なら2倍！" % game.BONUS_RADIUS,20,RED,true,true)
		label(Vector2(275,435),"おやつを取ると+%d点！" % game.snack.POINTS,20,RED,true,true)
		button(START,with_key("あそぶ",enter_key),true)
		if game.record.best>0:
			label(Vector2(275,555),"最高 %d 点   「%s」" % [game.record.best,rank(game.record.best)],20,INK,true,true)
		label(Vector2(275,587),"画面の左側をなぞって移動" if game.touch else "W A S D   移動       Shift   走る",17,TEAL,true,true)
		label(Vector2(275,614),"右側をなぞって見回す" if game.touch else "マウス・トラックパッドで見回す",16,INK,false,true)
	else:
		var points: int = game.score()
		label(Vector2(275,196),"つかまった！",36,TEAL,true,true)
		label(Vector2(275,250),"%d 点" % points,52,RED,true,true)
		label(Vector2(275,288),"「%s」" % rank(points),27,TEAL,true,true)
		label(Vector2(275,313),next_rank(points),17,RED,true,true)
		label(Vector2(275,341),"逃げた時間  %s    2倍  %s" % [game.Record.format(game.tenths()),game.Record.format(floori(game.bonus_time*10+0.00001))],18,INK,true,true)
		label(Vector2(275,364),"おやつ  %d こ     いたずら  %d / %d" % [game.snack.eaten,game.prank.done.size(),game.prank.SPOTS.size()],16,TEAL,false,true)
		panel(Rect2(97,374,356,42),GOLD,21)
		if game.record.updated:
			paw(Vector2(128,398),12,RED,-0.25)
		var caption: String = "新記録" if game.record.updated else "最高スコア"
		label(Vector2(282,403),"%s   %d 点" % [caption,game.record.best],21,INK,true,true)
		if game.record.write_failed:
			label(Vector2(275,438),"記録を保存できませんでした",14,RED,false,true)
		button(START,with_key("もう一度",enter_key),true)
		button(SHARE,"Xで共有")
		label(Vector2(275,623),"タイトルに戻る",18,TEAL,true,true)

func pause_menu():
	draw_rect(screen,Color("10242599"))
	panel(Rect2(421,98,438,524),CREAM,40)
	label(Vector2(640,170),"ひとやすみ",39,TEAL,true,true)
	label(Vector2(640,220),"視点の感度   %.1f  ×" % game.sensitivity,18,INK,true,true)
	draw_line(Vector2(490,254),Vector2(790,254),TEAL,5,true)
	draw_circle(Vector2(490+300*(game.sensitivity-0.3)/1.7,254),12,RED)
	button(CONTINUE,with_key("つづける","Enter" if game.web else "Esc"),true)
	button(AGAIN,with_key("やり直す","R"))
	button(BACK,"タイトルに戻る")
	label(Vector2(640,563),"左側をなぞって移動、右側で見回す" if game.touch else "WASD  移動     Shift  走る     ← →  視点",16,TEAL,true,true)
	label(Vector2(640,591),"現在  %d 点     最高スコア  %d 点" % [game.score(),game.record.best],17,TEAL,true,true)
	draw_map()
	draw_sound_menu()

func draw_sound_menu():
	panel(Rect2(886,156,368,369),CREAM,27)
	label(Vector2(1070,201),"サウンド",22,TEAL,true,true)
	for i in TRACKS.size():
		var level: float = game.sound.music_level if i==0 else game.sound.effects_level
		var track: Rect2 = TRACKS[i]
		var handle := track.position+Vector2(level*track.size.x,3)
		label(track.position-Vector2(0,22),"BGM" if i==0 else "効果音・声",18,INK,true)
		label(track.position+Vector2(234,-22),"%d%%" % roundi(level*100),17,TEAL,true,true)
		panel(track,Color("d8d3be"),3)
		panel(Rect2(track.position,Vector2(level*track.size.x,6)),TEAL,3)
		draw_circle(handle,12,RED)
	button(MUTE,with_key("音を出す" if game.sound.muted else "消音する","M"))

func draw_map():
	var center := Vector2(210,340)
	panel(Rect2(26,156,368,369),CREAM,27)
	label(Vector2(210,201),"家の地図",22,TEAL,true,true)
	var scale_m := 16.0
	var bounds := Rect2(center+game.House.LIMIT.position*scale_m,game.House.LIMIT.size*scale_m)
	draw_rect(bounds,Color("f0dab9"))
	draw_rect(bounds,TEAL,false,3)
	for rect in game.room.walls:
		draw_rect(Rect2(center+rect.position*scale_m,rect.size*scale_m),TEAL)
	for i in game.room.plugged:
		var rect: Rect2 = game.House.HIDES[i]
		draw_box(Rect2(center+rect.position*scale_m,rect.size*scale_m))
	# 部屋の名前が読めるよう、文字より先に描画
	for i in game.prank.SPOTS.size():
		if i not in game.prank.done:
			# 壁の線と重ならないよう、部屋の内側寄り
			var at: Vector2 = game.prank.SPOTS[i]
			draw_mark(center+at.move_toward(game.room.center(game.room.room_index(at)),0.6)*scale_m)
	if game.snack.out:
		draw_fish(center+game.snack.spot*scale_m,14,Color("4fa3d1"))
	for i in game.House.ROOMS.size():
		var p := center+Vector2((i%3-1)*104,(i/3-1)*83)
		label(p+Vector2(0,5),game.House.ROOMS[i],13,INK,true,true)
	for i in [7,8]:
		if i in game.room.plugged:
			continue
		draw_circle(center+game.House.HIDES[i].get_center()*scale_m,6,GOLD)
	var cat: Vector2 = center+game.pos*scale_m
	draw_circle(cat,8,RED)
	draw_line(cat,cat+Vector2.UP.rotated(-game.yaw)*17,RED,4,true)
	# 文字が大きいスマホで箱と重ならない間隔
	var gap := 22 if game.touch else 0
	paw(Vector2(87-gap,492),10,RED)
	label(Vector2(106-gap,495),"現在地",15,INK,true)
	draw_circle(Vector2(208-gap,490),6,GOLD)
	label(Vector2(226-gap,495),"猫の抜け穴",15,INK,true)
	draw_box(Rect2(319,483,16,14))
	label(Vector2(343,495),"箱",15,INK,true)

func draw_box(rect: Rect2):
	draw_rect(rect,Color("dfae70"))
	draw_rect(rect,Color("9a6230"),false,2)

func play():
	var npc = game.keeper
	var alarm := float(npc.alert)
	var pursuit: bool = npc.mode==npc.Mode.CHASE
	var plugging: bool = npc.mode==npc.Mode.PLUG
	var trapped: bool = plugging and game.House.HIDES[npc.inspect_id].has_point(game.pos)
	var status: String = game.House.ROOMS[game.room.room_index(game.pos)]
	if game.hiding>=0:
		status = game.House.HIDE_NAMES[game.hiding]
	elif game.noise>0:
		status = "音がした！"
	if npc.reach_time>0:
		status = "つかまる！"
	elif pursuit:
		status = "逃げて！"
	elif plugging:
		status = "ふさがれる！" if trapped else "箱でふさいでる"
	elif npc.mode==npc.Mode.PEEK and npc.inspect_id==game.hiding:
		status = "のぞいてくる！" if npc.timer<1.5 else "のぞいてる！"
	elif alarm>0:
		status = "見られてる"
	elif npc.mode==npc.Mode.SEARCH:
		status = "探してる"
	panel(Rect2(26,24,247,63),RED if pursuit or trapped or npc.reach_time>0 else DARK,32)
	var eye := Vector2(67,54)
	var points := PackedVector2Array()
	for i in 33:
		var a := i*TAU/32
		points.append(eye+Vector2(cos(a)*21,sin(a)*(2+11*alarm)))
	draw_polyline(points,CREAM,3,true)
	if alarm>0:
		draw_circle(eye,alarm*8,GOLD)
	label(Vector2(106,63),status,22,CREAM,true)
	if game.touch:
		draw_touch()
		panel(PAUSE_TOUCH,DARK,30)
		label(PAUSE_TOUCH.get_center()+Vector2(0,9),"休憩",25,CREAM,true,true)
		sound_badge(SOUND_TOUCH)
	else:
		panel(Rect2(1117,24,138,45),DARK,23)
		label(Vector2(1186,54),"Esc   休憩",17,CREAM,true,true)
		sound_badge(Rect2(951,25,151,43))
	# Two slipper prints orbit the centre in camera-relative direction.
	var offset: Vector2 = (npc.position-game.pos).rotated(game.yaw)
	var dist: float = npc.position.distance_to(game.pos)
	var angle := Vector2.UP.angle_to(offset)
	var marker := Vector2(640,360)+offset.normalized()*Vector2(516,208)
	draw_circle(marker,29,DARK)
	var color := Color("ff806a") if dist<3 else CREAM
	for side in [-1,1]:
		var p := marker+Vector2(side*8,side*4+sin(npc.stride)*side*3).rotated(angle)
		draw_set_transform(p,angle,Vector2.ONE)
		panel(Rect2(-5,-12,10,17),color,5)
		draw_circle(Vector2(0,9),4,color)
	draw_set_transform(Vector2.ZERO)
	panel(Rect2(marker+Vector2(-32,27),Vector2(64,25)).grow(5 if game.touch else 0),DARK,12)
	# Round up so a distance outside the bonus radius never appears inside it.
	label(marker+Vector2(0,46),"%.1f m" % (ceilf(dist*10)/10),14,CREAM,true,true)
	draw_score()
	draw_stamina()
	draw_hold()
	# 足跡のマークを隠さないよう、同じ場所に片方だけ表示
	if leveled_up():
		draw_level_up()
	else:
		draw_snack()
	if trapped:
		hint("箱でふさがれる！  早く外へ出て！")
	elif plugging:
		hint("%sが箱でふさがれる！  別の場所へ逃げよう" % game.House.HIDE_NAMES[npc.inspect_id])
	elif game.web and game.mouse_free>1:
		hint("画面をクリックすると、マウスで見回せるよ")
	elif npc.mode==npc.Mode.PEEK and npc.inspect_id==game.hiding:
		hint("のぞいてくる！  今のうちに反対側へ" if npc.timer<1.5 else "視線を切って逃げよう！")
	elif game.prank.near>=0 and game.hiding<0 and not pursuit:
		hint("じっとすると%sよ  ·  大きな音で飼い主が来る！" % game.prank.NAMES[game.prank.near][0])
	elif game.tired and game.hiding<0:
		hint("息切れして走れない！  隠れると早く回復するよ")
	elif game.elapsed<6 and game.hiding==4:
		hint("「おふろだよ〜」    %s   ·   黄色い枠は猫の抜け穴" % ("左側を上になぞって前へ" if game.touch else "W で前へ"))
	elif game.snack.seen==1 and game.snack.out and game.snack.LIFE-game.snack.timer<5:
		hint("おやつが出たよ！  消える前に取ると+%d点" % game.snack.POINTS)
	elif game.hiding>=0:
		hint("足元をよく見て、逃げ道を探そう")
	elif game.elapsed<16:
		hint("%sで家の地図   ·   走ると音で気づかれるよ" % ("「休憩」" if game.touch else "Esc "))

func draw_touch():
	var fingers = game.fingers
	var held: bool = fingers.mover!=fingers.NONE
	var base: Vector2 = fingers.origin if held else Vector2(screen.position.x+190,screen.end.y-180)
	draw_circle(base,fingers.RADIUS,Color(DARK,0.45 if held else 0.3))
	draw_arc(base,fingers.RADIUS,0,TAU,48,Color(CREAM,0.7),3,true)
	draw_circle(base+fingers.stick*fingers.RADIUS,38,Color(CREAM,0.9 if held else 0.6))
	var at := run_center()
	var pressed: bool = fingers.running()
	draw_circle(at,fingers.RUN_RADIUS,Color(RED,0.95) if pressed and not game.tired else Color(DARK,0.6))
	draw_arc(at,fingers.RUN_RADIUS,0,TAU,48,Color(CREAM,0.7),3,true)
	label(at+Vector2(0,10),"走る",28,Color(CREAM,0.45 if game.tired else 1.0),true,true)

func draw_score():
	var bonus: bool = game.in_bonus_range()
	panel(Rect2(425,22,430,58),GOLD,29)
	paw(Vector2(455,55),13,INK,-0.22)
	var points := "%d 点" % game.score()
	label(Vector2(539,61),points,30 if points.length()<8 else 23,INK,true,true)
	panel(Rect2(611,30,72,42),RED if bonus else TEAL,21)
	label(Vector2(647,59),"×2" if bonus else "×1",23,CREAM,true,true)
	label(Vector2(765,59),game.Record.format(game.tenths()),23,INK,true,true)

func draw_fish(p: Vector2, s: float, paint: Color):
	draw_colored_polygon(PackedVector2Array([p+Vector2(-0.45,0)*s,p+Vector2(-1.1,-0.5)*s,p+Vector2(-1.1,0.5)*s]),paint)
	draw_set_transform(p,0,Vector2(1,0.55))
	draw_circle(Vector2(s*0.15,0),s*0.8,paint)
	draw_set_transform(Vector2.ZERO)
	draw_circle(p+Vector2(s*0.55,-s*0.1),s*0.12,CREAM)

# まだいたずらしていない物の「！」
func draw_mark(p: Vector2):
	draw_colored_polygon(PackedVector2Array([p+Vector2(-3,-9),p+Vector2(3,-9),p+Vector2(1.5,2),p+Vector2(-1.5,2)]),RED)
	draw_circle(p+Vector2(0,6),2.2,RED)

func draw_hold():
	var prank = game.prank
	if prank.held>0:
		panel(Rect2(520,690,240,18),DARK,9)
		panel(Rect2(524,694,maxf(10,232*prank.held/prank.HOLD),10),GOLD,5)

func draw_snack():
	var snack = game.snack
	var prank = game.prank
	if prank.cheer>0:
		panel(Rect2(465,90,350,42),GOLD,21)
		label(Vector2(640,119),"%s！  +%d点" % [prank.NAMES[prank.last][1],prank.POINTS],20,INK,true,true)
	elif snack.cheer>0:
		panel(Rect2(465,90,350,42),GOLD,21)
		draw_fish(Vector2(505,111),16,TEAL)
		label(Vector2(655,119),"おやつゲット！  +%d点" % snack.POINTS,20,INK,true,true)
	elif snack.out:
		var hurry: bool = snack.timer<=snack.HURRY
		panel(Rect2(425,90,430,42),RED if hurry else DARK,21)
		draw_fish(Vector2(457,111),16,CREAM if hurry else GOLD)
		# カメラから見た、おやつの方向
		var angle := Vector2.UP.angle_to((snack.spot-game.pos).rotated(game.yaw))
		var points := PackedVector2Array()
		for corner in [Vector2(0,-13),Vector2(10,10),Vector2(0,4),Vector2(-10,10)]:
			points.append(Vector2(500,111)+corner.rotated(angle))
		draw_colored_polygon(points,CREAM)
		label(Vector2(590,118),game.House.ROOMS[snack.room],19,CREAM,true,true)
		label(Vector2(698,118),"%.1f m" % snack.spot.distance_to(game.pos),19,CREAM,true,true)
		label(Vector2(795,118),"あと%d秒" % ceili(snack.timer),19,CREAM,true,true)

func draw_stamina():
	if game.stamina>=1:
		return
	panel(Rect2(26,95,247,36),RED if game.tired else DARK,18)
	label(Vector2(36 if game.touch else 46,119),"息切れ…" if game.tired else "体力",16,CREAM,true)
	panel(Rect2(122,108,130,10),Color("fff6df40"),5)
	# 角丸が崩れない最小幅
	panel(Rect2(122,108,maxf(10,130*game.stamina),10),CREAM if game.tired else GOLD,5)

func leveled_up() -> bool:
	var level: int = game.keeper.level
	return level>0 and level<LEVEL_UP.size() and game.elapsed-game.Owner.LEVELS[level].at<3

func draw_level_up():
	panel(Rect2(465,90,350,42),RED,21)
	label(Vector2(640,118),LEVEL_UP[game.keeper.level],19,CREAM,true,true)

func hint(message: String):
	var px := 24 if game.touch else 18
	var width := regular.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+64
	panel(Rect2(640-width/2,635,width,49),DARK,25)
	label(Vector2(640,667),message,px,CREAM,false,true)
