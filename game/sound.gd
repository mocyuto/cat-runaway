extends Node

const FOUND := preload("res://audio/found.wav")
const LOST_CAT := preload("res://audio/lost.wav")
# 追跡の曲に切り替わる距離と、通常の曲に戻る距離。境目での頻繁な切り替わり防止
const NEAR := 4.0
const AWAY := 5.0
# 「見つけた！」の後、「どこ行ったの？」まで空ける秒数。一続きのセリフに聞こえるのを防止
const LINE_GAP := 2.0

var music := AudioStreamPlayer.new()
var chase_music := AudioStreamPlayer.new()
var paw := AudioStreamPlayer.new()
var curtain := AudioStreamPlayer.new()
var meow := AudioStreamPlayer.new()
var snack := AudioStreamPlayer.new()
var crash := AudioStreamPlayer.new()
var slipper := AudioStreamPlayer3D.new()
var rustle := AudioStreamPlayer3D.new()
var voice := AudioStreamPlayer3D.new()
var listener := AudioListener3D.new()
var spotted := false
var line_gap := 0.0
var found_pending := false
var meow_pending := false

var music_level := 0.60
var effects_level := 0.85
var muted := false
var focused := true
var music_db := -6.0
var target_db := -6.0
var near := false
var chasing := false
var chase_mix := 0.0
var in_play := false
var last_paw_running := false

func _ready():
	music.stream = preload("res://audio/hide_and_seek.mp3")
	chase_music.stream = preload("res://audio/chase.mp3")
	paw.stream = preload("res://audio/paw.wav")
	curtain.stream = preload("res://audio/curtain.wav")
	meow.stream = preload("res://audio/meow.wav")
	snack.stream = preload("res://audio/snack.wav")
	crash.stream = preload("res://audio/crash.wav")
	slipper.stream = preload("res://audio/slipper.wav")
	rustle.stream = curtain.stream
	rustle.pitch_scale = 0.76
	voice.finished.connect(play_next_line)
	for source in [slipper,rustle,voice]:
		# Distance is mixed below so a close step never overrides the volume setting.
		source.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	for node in [music,chase_music,paw,curtain,meow,snack,crash,slipper,rustle,voice,listener]:
		add_child(node)
	listener.make_current()
	update_music()
	music.play()
	music.stream_paused = not focused

func stop_effects(finish_line := false):
	meow_pending = false
	if not finish_line:
		found_pending = false
		voice.stop()
	for source in [paw,curtain,meow,snack,crash,slipper,rustle]:
		source.stop()

func stop_all():
	stop_effects()
	reset_chase()
	music.stop()

func reset_chase():
	spotted = false
	line_gap = 0.0
	near = false
	chasing = false
	chase_mix = 0.0
	chase_music.stop()
	update_music()

func audible() -> bool:
	return focused and not muted and effects_level>0

func set_focus(active: bool):
	focused = active
	if not is_node_ready():
		return
	if not focused:
		stop_effects()
	update_music()

func toggle_mute():
	muted = not muted
	if muted:
		stop_effects()
	update_music()

func set_level(is_music: bool, value: float):
	if is_music:
		music_level = clampf(value,0,1)
		update_music()
	else:
		stop_effects()
		effects_level = clampf(value,0,1)

func update_music():
	var silent := muted or not focused or music_level==0
	# Both tracks follow the same slider and distance settings. Leave the
	# chase slightly louder so the faster footsteps do not mask the strings.
	music.volume_db = music_db+linear_to_db(maxf(0.0001,music_level*sqrt(1.0-chase_mix)))
	chase_music.volume_db = music_db+3.0+linear_to_db(maxf(0.0001,music_level*sqrt(chase_mix)))
	music.stream_paused = silent or chase_mix==1.0
	chase_music.stream_paused = silent

func _process(dt):
	var goal := 1.0 if chasing else 0.0
	if music_db==target_db and chase_mix==goal:
		return
	music_db = move_toward(music_db,target_db,dt*12)
	if chase_mix!=goal:
		if chase_mix==0.0:
			chase_music.play()
		# React promptly to discovery, ease back after escaping, and reverse
		# a fade in progress if the owner immediately spots the cat again.
		var duration := 0.18 if chasing or not in_play else 0.75
		chase_mix = move_toward(chase_mix,goal,dt/duration)
		if chase_mix==0.0:
			chase_music.stop()
	update_music()

func change_phase(game):
	# On a quick catch the cat replies after the owner's last syllable.
	var finish_line: bool = game.phase==game.Phase.LOST and voice.playing and (voice.stream==FOUND or found_pending)
	stop_effects(finish_line)
	in_play = game.phase==game.Phase.PLAY
	chasing = false
	if in_play:
		update_chase(game)
	target_db = -10.0 if in_play else -6.0
	if game.phase==game.Phase.LOST and audible():
		meow_pending = true
		if not finish_line:
			play_next_line()

func update_chase(game):
	near = game.pos.distance_to(game.keeper.position)<=(AWAY if near else NEAR)
	chasing = near or game.keeper.mode==game.Owner.Mode.CHASE

func play_next_line():
	if found_pending and audible():
		found_pending = false
		voice.stream = FOUND
		voice.play()
		return
	if meow_pending and audible():
		meow.volume_db = -5.0+linear_to_db(effects_level)
		meow.play()
	meow_pending = false

func update_sighting(owner, dt: float):
	line_gap = LINE_GAP if voice.playing and voice.stream==FOUND else maxf(0,line_gap-dt)
	# Full detection includes looking under furniture. Brief occlusion and
	# investigating a noise alone do not count as losing sight of the cat.
	if not spotted and owner.visible and owner.alert>=0.9999:
		spotted = true
		found_pending = audible()
		if not voice.playing:
			play_next_line()
	elif spotted and not owner.visible and owner.alert<=0.0 and not voice.playing and not found_pending and line_gap==0:
		spotted = false
		if audible():
			voice.stream = LOST_CAT
			voice.play()

func play_paw(step: int, running: bool, crawling: bool):
	# A short sprint must be audible even if it only covers one step.
	if not audible() or (running and last_paw_running and paw.playing):
		return
	last_paw_running = running
	var beat := floori(step/2.0) if running else step
	paw.pitch_scale = 1.04 if beat%2==0 else 0.96
	paw.volume_db = (-21.0 if crawling else (-11.0 if running else -16.0))+linear_to_db(effects_level)
	paw.play()

func play_curtain():
	if audible():
		curtain.volume_db = -7.0+linear_to_db(effects_level)
		curtain.play()

func play_snack():
	if audible():
		snack.volume_db = -8.0+linear_to_db(effects_level)
		snack.play()

func play_crash():
	if audible():
		crash.volume_db = -3.0+linear_to_db(effects_level)
		crash.play()

func place_listener(cat: Vector2, yaw: float, owner: Vector2):
	listener.position = Vector3(cat.x,0.24,cat.y)
	listener.rotation.y = yaw
	slipper.position = Vector3(owner.x,0.04,owner.y)
	rustle.position = Vector3(owner.x,0.56,owner.y)
	voice.position = Vector3(owner.x,1.15,owner.y)
	var distance := cat.distance_to(owner)
	target_db = -10.0-6.0*clampf(1-distance/5.0,0,1)
	var level := linear_to_db(maxf(0.0001,effects_level))-2.2*distance
	slipper.volume_db = level-2.0
	rustle.volume_db = level-5.0
	voice.volume_db = linear_to_db(maxf(0.0001,effects_level))-1.5-minf(distance,10)*0.7

func play_step(step: int):
	if audible():
		slipper.pitch_scale = 0.96 if step%2==0 else 1.04
		slipper.play()

func play_peek():
	if audible():
		rustle.play()
