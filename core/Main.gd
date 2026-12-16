extends Node
## The story state machine. Only the kernel controls resource ownership.
const Room = preload("res://world/Loft.gd")
const Kernel = preload("res://net/Kernel.gd")
const Sound = preload("res://audio/Score.gd")
const Interface = preload("res://ui/Overlay.gd")

const HOME = Vector3(-.57,1.61,2.08)
const TERMINAL = Vector3(.23,1.61,-2.15)
const CARRIAGE = Vector3(2.56,1.61,-5.04)
const ARCHIVE = Vector3(-2.01,1.61,-2.04)
const PEEP = Vector3(-2.45,1.78,-1.412)
const FOCUS = Vector3(.23,1.46,-3.295)
const OBJECTS={"kiosk":Room.KIOSK, "log":Room.LOG, "elevator":Room.LIFT, "echo":Room.ECHO}

var loft=Room.new()
var cam=Camera3D.new()
var score=Sound.new()
var ui=Interface.new()
var net
var stage:="menu"
var closing:=false
var age:=0.
var now:=0.
var paused:=false
var log_read:=false
var fixed:=false
var auto_show:=false
var recording:=false
var chosen:=-1
var stats:={}
var focused:=""
var nearby:=""
var feet:=0.
var bob:=0.
var speed:=Vector3.ZERO
var turn:=Vector2.ZERO
var from_camera:Transform3D
var from_fov:float
var notice:=""
var notice_life:=0.
var mute:=false
var assist:=""
var waypoints: Array[Vector3]=[]
var touch:=false
var dragging:=false
var performance_checked:=false
var movie_time:=0.
var demo_step:=0
var demo_hold:=0.
var inspection:=0.
var graph_shown:=false
var aperture:=0.
var phase:=0.

func _ready():
	get_tree().auto_accept_quit=false
	add_child(loft)
	add_child(cam)
	cam.near=.032
	cam.far=90
	cam.make_current()
	add_child(score)
	ui.game=self
	add_child(ui)
	touch=DisplayServer.is_touchscreen_available()
	reset()
	recording="--tour" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		var choice=JavaScriptBridge.eval("new URLSearchParams(location.search).get('play')")
		if choice=="story" or choice=="tour":
			start(choice=="tour")
	if recording:
		auto_show=true
		print("OS QUEST | cinematic walkthrough started")

func reset():
	if is_instance_valid(net): net.queue_free()
	net=null
	paused=false
	auto_show=false
	log_read=false
	fixed=false
	demo_step=0
	inspection=0.
	graph_shown=false
	demo_hold=0.
	notice_life=0.
	assist=""
	speed=Vector3.ZERO
	loft.visible=true
	loft.dim=0.
	loft.cabin_sign.text="↓   00"
	loft.set_repaired(false)
	score.mode("city")
	aim(PEEP,Vector3(-2.49,1.99,-5.),58.)
	change("menu")

func change(next:String):
	from_camera=cam.transform
	from_fov=cam.fov
	stage=next
	age=0.
	aperture=0.
	phase=0.
	focused=""
	nearby=""
	notice_life=0.
	speed=Vector3.ZERO
	if stage=="room":
		turn=Vector2(cam.rotation.y,cam.rotation.x)
	cursor()
	if recording: print("At %.2fs | %s" % [movie_time,stage])

func cursor():
	var capture=stage=="room" and not paused and not auto_show and not touch
	if capture and not OS.has_feature("web"):
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func aim(p:Vector3,target:Vector3,fov:float):
	cam.position=p
	cam.look_at(target)
	cam.fov=fov

func blend(p:Vector3,target:Vector3,fov:float,t:float):
	var destination=Transform3D(Basis.IDENTITY,p).looking_at(target)
	cam.transform=from_camera.interpolate_with(destination,t)
	cam.fov=lerpf(from_fov,fov,t)

func start(demo:bool):
	auto_show=demo
	score.cue("tap")
	change("wakeup")

func pause_toggle():
	paused=not paused
	if is_instance_valid(net):
		net.process_mode=Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	score.cue("tap")
	cursor()

func silence():
	mute=not mute
	AudioServer.set_bus_mute(0,mute)

func _input(event):
	if recording or closing: return
	var key=0
	var pointer=event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT
	if event is InputEventKey and event.pressed and not event.echo:
		key=event.physical_keycode if event.physical_keycode else event.keycode
	if key==KEY_M: silence()
	if key==KEY_F11 and not OS.has_feature("web"):
		if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var press=pointer and event.pressed
	var ok= key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E]
	var back=key==KEY_ESCAPE or key==KEY_P or (stage=="kernel" and key==KEY_TAB)
	if pointer and not event.pressed: dragging=false
	if stage=="menu":
		if (press and ui.inside("watch",event.position)) or key==KEY_T:
			start(true)
		elif ok or (press and ui.inside("start",event.position)):
			start(false)
		elif press and ui.inside("sound",event.position):
			silence()
		return
	if auto_show:
		if back or (press and ui.inside("exit",event.position)): reset()
		return
	if paused:
		if back or ok or (press and ui.inside("resume",event.position)):
			pause_toggle()
		elif key==KEY_Q or (press and ui.inside("quit",event.position)):
			reset()
		elif press and ui.inside("audio",event.position):
			silence()
		return
	if stage=="wakeup" and key in [KEY_G,KEY_ENTER,KEY_SPACE]:
		aim(HOME,Vector3(-.12,1.43,-3.42),68.)
		change("room")
		if key==KEY_G: route("kiosk")
		return
	if stage=="archive":
		if ok or back or press: change("room")
		return
	if stage=="choice":
		if key==KEY_1 or (press and ui.inside("save",event.position)): choose(0)
		if key==KEY_2 or (press and ui.inside("contain",event.position)): choose(1)
		return
	if stage=="finish":
		if (ok or press or back) and age>.65: reset()
		return
	if stage=="room" or stage=="kernel":
		if back or (press and stage=="room" and ui.inside("pause",event.position) and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED):
			pause_toggle()
			return
	if stage!="room": return
	if event is InputEventMouseMotion and (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or dragging):
		turn.x-=event.relative.x*.0032
		turn.y=clampf(turn.y-event.relative.y*.0032,-1.38,1.38)
		assist=""
		return
	if press:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			interact()
		else:
			var marker=ui.marker_at(event.position)
			if not marker.is_empty(): route(marker)
			elif ui.inside("action",event.position) and not nearby.is_empty(): interact()
			elif ui.inside("guide",event.position): route("echo" if fixed else "kiosk")
			else:
				dragging=true
	if ok: interact()
	if key==KEY_G: route("echo" if fixed else "kiosk")

func interact():
	if stage!="room": return
	if nearby.is_empty():
		notify_player("اقترب من الجهاز أو اضغط G للتوجّه إلى الهدف.")
		return
	assist=""
	match nearby:
		"log":
			log_read=true
			score.cue("voice")
			change("archive")
		"elevator":
			score.cue("bad")
			notify_player("المصعد متوقّف. اتصل بالشاشة الحمراء على يسارك.")
		"kiosk":
			if fixed:
				notify_player("عادت الطاقة. ادخل المصعد واختر الطابق صفر.")
			else:
				score.cue("dive")
				change("dive")
		"echo":
			score.cue("voice")
			change("choice")

func choose(k:int):
	chosen=k
	score.cue("ok" if k==0 else "bad")
	loft.cabin_sign.text="LINK" if k==0 else "OFF"
	change("descent")

func notify_player(message):
	notice=message
	notice_life=3.3

func begin_kernel():
	net=Kernel.new()
	net.completed.connect(solved)
	net.pause_requested.connect(pause_toggle)
	net.sound.connect(score.cue)
	add_child(net)
	move_child(ui,-1)
	loft.visible=false
	change("kernel")

func solved(report:Dictionary):
	stats=report
	fixed=true
	loft.visible=true
	net.queue_free()
	net=null
	score.cue("surface")
	score.mode("ending")
	change("surface")

func _process(raw_delta):
	var dt=minf(raw_delta,.22 if OS.has_feature("web") else .1)
	if OS.has_feature("web") and not performance_checked and now>3.3:
		performance_checked=true
		if Engine.get_frames_per_second()<16:
			# On low-power devices retain the full-size HUD and 2D artwork.
			get_viewport().scaling_3d_scale=.62
	ui.queue_redraw()
	if paused or closing: return
	now+=dt
	age+=dt
	movie_time+=dt
	notice_life-=dt
	if stage!="kernel": loft.tick(dt)
	match stage:
		"menu":
			aim(PEEP+Vector3(.028*sin(now*.48),.018*sin(now*.64),0),Vector3(-2.49,1.99,-5),58.)
			if recording and age>2.8: start(true)
		"wakeup":
			var t=smoothstep(.0,2.68,age)
			blend(HOME,Vector3(-.12,1.43,-3.42),68.,t)
			cam.position.x+=.656*sin(t*PI)
			if age>=2.72:
				score.cue("voice")
				change("room")
		"room":
			roam(dt)
			if auto_show: tour(dt)
		"archive":
			if auto_show and age>4.65: change("room")
		"dive":
			var t=smoothstep(.0,1.58,age)
			blend(FOCUS,Room.KIOSK,49.,t)
			cam.rotation.z=.1*t*t
			aperture=smoothstep(.85,1.53,age)
			phase=max(0.,age-.85)*1.39
			if age-dt<1.51 and age>=1.51: score.mode("kernel")
			if age>2.74: begin_kernel()
		"kernel":
			if auto_show and is_instance_valid(net):
				if not graph_shown and net.cycle.size()==3 and net.event_time>1.24:
					graph_shown=true
					inspection=4.2
					net.process_mode=Node.PROCESS_MODE_DISABLED
					score.cue("ping")
				if inspection>0.:
					inspection=maxf(0.,inspection-dt)
					if inspection<=0.: net.process_mode=Node.PROCESS_MODE_INHERIT
				else: net.demo_tick(dt)
		"surface":
			aperture=1.-smoothstep(.624,1.46,age)
			phase=(2.44-age)*1.43
			if age>=.81 and not loft.repaired:
				loft.set_repaired(true)
				score.cue("lift")
			var t=smoothstep(.5,3.46,age)
			blend(Vector3(.87,1.61,-.78),Vector3(2.424,1.37,-4.36),66.,t)
			if age>=3.55: change("room")
		"choice":
			if auto_show and age>5.94: choose(1)
		"descent":
			loft.dim=smoothstep(.23,1.5,age)*(.38 if chosen==0 else 1.)
			blend(Vector3(2.56,1.52,-5.65),Room.ECHO,61.,smoothstep(.0,2.,age))
			if age>1.66:
				score.cue("voice")
				change("finish")
		"finish":
			if recording and age>5.20: score.mode("off")
			if auto_show and age>6.82:
				if recording:
					print("Completed walkthrough: ", stats)
					get_tree().quit()
				else: reset()

func down(k):
	return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)

func route(id:String):
	# A short waypoint graph shared by click navigation and the guided tour.
	# The central walkway keeps all paths clear of the desk and server racks.
	waypoints.clear()
	var p=cam.position
	if p.z< -3.64: waypoints.append(Vector3(2.56,1.61,-3.11))
	if p.x< -2.31 and p.z< -1.45:
		if p.x< -3.1: waypoints.append(Vector3(-4.11,1.61,-1.102))
		else: waypoints.append(Vector3(-2.11,1.61,-1.079))
	if p.x>4.096 and p.z>1.58: waypoints.append(Vector3(3.703,1.61,1.046))
	if p.z>2.714 and p.x<=4.096: waypoints.append(Vector3(p.x,1.61,1.64))
	if p.x< -2.51 and p.z>-.76: waypoints.append(Vector3(-2.38,1.61,-.817))
	if id=="echo":
		waypoints.append(Vector3(2.56,1.61,-2.926))
		waypoints.append(CARRIAGE)
	elif id=="log":
		waypoints.append(ARCHIVE)
	elif id=="elevator":
		waypoints.append(Vector3(2.56,1.61,-2.71))
	else:
		waypoints.append(TERMINAL)
	assist=id
	notice_life=0.

func roam(dt:float):
	var keys=Vector2.ZERO
	if not auto_show:
		var look_dir=int(down(KEY_LEFT))-int(down(KEY_RIGHT))
		turn.x+=look_dir*dt*1.95
		turn.y=clampf(turn.y+dt*(int(down(KEY_UP))-int(down(KEY_DOWN)))*1.35,-1.38,1.38)
		keys=Vector2(int(down(KEY_D))-int(down(KEY_A)),int(down(KEY_S))-int(down(KEY_W)))
		if keys.length_squared() or look_dir!=0: assist=""
	var p=cam.position
	p.y=1.61
	var step=Vector3.ZERO
	if assist!="":
		var target=waypoints[0]
		var poi:Vector3=OBJECTS[assist]
		if waypoints.size()>1 and assist!="echo": poi=target
		var gaze=(poi-p).normalized()
		turn.x=lerp_angle(turn.x,atan2(-gaze.x,-gaze.z),1-exp(-dt*4.55))
		turn.y=lerp_angle(turn.y,asin(clampf(gaze.y,-1.,1.)),1-exp(-dt*4.42))
		step=p.move_toward(target,dt*(1.714 if auto_show else 2.91))-p
		speed=Vector3.ZERO
	else:
		var dir=Vector3(keys.x,0,keys.y).normalized().rotated(Vector3.UP,turn.x)
		speed=speed.move_toward(dir*(4.25 if down(KEY_SHIFT) else 2.77),dt*17.)
		step=speed*dt
	var last=p
	var substeps=ceili(step.length()/.085)
	for i in substeps:
		var u=step/substeps
		if loft.can_enter(p+Vector3.RIGHT*u.x): p.x+=u.x
		if loft.can_enter(p+Vector3.BACK*u.z): p.z+=u.z
	var stride=last.distance_to(p)
	feet+=stride
	if feet>.89:
		score.cue("walk")
		feet-=.89
	bob=lerpf(bob,clampf(stride/maxf(dt,.001)/2.7,.0,1.),minf(1.,dt*9))
	cam.position=p+Vector3.UP*(.023*bob*sin(feet*TAU/.89)+.004*sin(now*2.66))
	cam.rotation=Vector3(turn.y,turn.x,-speed.x*.0029)
	focus()
	if assist!="":
		if p.distance_to(waypoints[0])<.035:
			waypoints.pop_front()
			if waypoints.is_empty():
				var id=assist
				assist=""
				nearby=id
				if not auto_show: interact()
		elif stride<.001:
			assist=""
			notify_player("الممرّ ضيّق هنا. تحرّك قليلاً ثم أعد المحاولة.")

func focus():
	nearby=""
	focused=""
	var best=0.17
	for id in OBJECTS:
		if id=="echo" and not fixed or id=="elevator" and fixed: continue
		var vector=OBJECTS[id]-cam.position
		var d=vector.length()
		var dot=-cam.basis.z.dot(vector.normalized())
		if d<2.03 and (id!="echo" or cam.position.z< -4.31):
			var rating=dot*.67+(2.1-d)*.45
			if rating>best:
				best=rating
				nearby=id
		if dot>.983: focused=id

func tour(dt:float):
	# Replay the same approach and interaction commands available to the player.
	if not assist.is_empty(): return
	demo_hold+=dt
	var delay=[4.15,.95,.51,1.15,2.65,1.3]
	if demo_step>=delay.size() or demo_hold<delay[demo_step]: return
	match demo_step:
		0: route("log")
		1: interact()
		2: route("kiosk")
		3: interact()
		4: route("echo")
		5: interact()
	demo_step+=1
	demo_hold=0.

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not closing:
		closing=true
		# Give the audio mixer time to retire its last playback buffer.
		score.set_process(false)
		for stream in score.get_children():
			if stream is AudioStreamPlayer: stream.stop()
		await get_tree().create_timer(.15).timeout
		get_tree().quit()
