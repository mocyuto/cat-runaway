extends RefCounted
## タッチ操作。左半分で移動、右半分で見回し、右下のボタンで走行

# 指の番号はブラウザが決めるため、32bitの範囲外を「なし」に使用
const NONE := -(1<<40)
const RADIUS := 90.0
const DEAD := 0.25
const RUN_RADIUS := 72.0
const LOST_GUARD := 0.8

var game
var tap := NONE
var mover := NONE
var looker := NONE
var runner := NONE
var origin := Vector2.ZERO
var stick := Vector2.ZERO
# 指ごとの前回位置。ブラウザ版のevent.relativeは複数指で混ざるため不使用
var last := {}

func reset():
	tap = NONE
	mover = NONE
	looker = NONE
	runner = NONE
	stick = Vector2.ZERO
	last.clear()

func running() -> bool:
	return runner!=NONE

func direction() -> Vector2:
	return stick.normalized() if stick.length()>DEAD else Vector2.ZERO

func press(index: int, at: Vector2):
	if game.hud.upright:
		return
	last[index] = at
	if game.phase!=game.Phase.PLAY:
		# 捕まった瞬間に移動中だった指での、「もう一度」の誤操作防止
		if game.phase!=game.Phase.LOST or game.result_time>LOST_GUARD:
			tap = index
			game.hud.grab(at)
	elif game.hud.PAUSE_TOUCH.has_point(at):
		game.set_phase(game.Phase.PAUSE)
	elif game.hud.SOUND_TOUCH.has_point(at):
		game.hud.toggle_sound()
	elif at.distance_to(game.hud.run_center())<RUN_RADIUS+14:
		if runner==NONE:
			runner = index
	elif at.x<game.hud.size.x/2:
		if mover==NONE:
			mover = index
			origin = at
			stick = Vector2.ZERO
	elif looker==NONE:
		looker = index

func drag(index: int, at: Vector2):
	var relative: Vector2 = at-last.get(index,at)
	last[index] = at
	if index==tap:
		game.hud.drag(at)
	elif index==mover:
		stick = ((at-origin)/RADIUS).limit_length()
	# 走りながら同じ指で見回し
	elif index==looker or index==runner:
		game.look(relative*1.4)

func release(index: int, at: Vector2, canceled: bool):
	last.erase(index)
	if index==tap:
		tap = NONE
		if game.hud.dragging>=0:
			game.hud.end_drag(true)
		# ブラウザが新しいタブを許可するのは指を離したときのみ
		elif not canceled:
			game.hud.click(at)
	elif index==mover:
		mover = NONE
		stick = Vector2.ZERO
	elif index==looker:
		looker = NONE
	elif index==runner:
		runner = NONE
