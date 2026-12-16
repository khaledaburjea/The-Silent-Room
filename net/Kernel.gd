extends Node2D
## A walkable scheduler. Allocation.gd is the only authority on lock ownership.
## All controls, including the optional guided playback, issue the same actions.

signal completed(stats: Dictionary)
signal sound(id: String)
signal pause_requested

const Board = preload("res://net/Allocation.gd")
const Art = preload("res://net/Sprites.gd")
const STAGES := [preload("res://net/Sector1.png"), preload("res://net/Sector2.png")]
const AR := preload("res://art/Arabic.ttf")
const TECH := preload("res://art/Tech.ttf")
const MONO := preload("res://art/Mono.ttf")
const PALETTE := [Color("ff79c4"), Color("4beaff"), Color("ffbf48")]
const AMBER := Color("ffbe4c")
const WHITE := Color("f0fbff")
const AQUA := Color("63ffde")
const CORAL := Color("ff537e")
const INK := Color("060f28")
const SOFT := Color("a8c1e1")
const SPAWN := Vector2(640,384)
const GATE := Vector2(640,232)
const PADS := [Vector2(242,348), Vector2(1038,348), Vector2(734,526)]
const DOCKS := [Vector2(344,376),Vector2(936,376),Vector2(640,528)]
const TAGS := [Vector2(242,184),Vector2(1038,184),Vector2(934,501)]
const LETTER := ["A","B","C"]

var board := Board.new()
var art := Art.new(PALETTE)
var act := 1
var pos := SPAWN
var velocity := Vector2.ZERO
var facing := -1
var clock := 0.0
var age := 0.0
var stride := 0.0
var feet := 0.0
var auto_target := -1
var hover := -1
var hint_pad := -1
var message := ""
var msg_time := 0.0
var msg_color := AQUA
var active_bot := -1
var moving_lock := -1
var last_event := ""
var event_time := 99.0
var cycle: Array = []
var solved := false
var exit_time := 0.0
var sent := false
var stats := {"rollbacks":0, "blocked":0, "cycles":0, "resets":0, "seconds":0}
var demo := false
var demo_cursor := 0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_setup(1)

func _setup(number: int) -> void:
	act = number
	board.setup(act)
	cycle = board.cycle()
	solved = false
	age = 0.0
	exit_time = 0.0
	auto_target = -1
	hover = -1
	hint_pad = -1
	active_bot = -1
	message = ""
	msg_time = 0.0
	event_time = 99.0
	last_event = ""
	pos = SPAWN
	velocity = Vector2.ZERO
	facing = -1 if act == 1 else 1
	demo_cursor = 0
	queue_redraw()

func _station() -> int:
	for i in board.count:
		if pos.distance_to(DOCKS[i]) < 70.0:
			return i
	return -1

func _pick(point: Vector2) -> int:
	for i in board.count:
		if point.distance_to(PADS[i]+Vector2(0,-42)) < 94.0:
			return i
		if Rect2(TAGS[i]-Vector2(113,52),Vector2(226,104)).has_point(point):
			return i
	return -1

func _say(text: String, color: Color = AQUA, time: float = 2.4) -> void:
	message = text
	msg_color = color
	msg_time = time

func _help() -> void:
	hint_pad = board.hint()
	sound.emit("ping")
	if hint_pad >= 0:
		_say("اتجه نحو العلامة الصفراء ثم تفاعل مع العملية.", AMBER,3.7)

func _restart() -> void:
	stats.resets += 1
	_setup(act)
	sound.emit("tap")
	_say("عدت إلى بداية المرحلة.",WHITE)

func _input(event: InputEvent) -> void:
	if demo or solved or sent or not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		match code:
			KEY_E, KEY_SPACE, KEY_ENTER:
				auto_target = -1
				_activate()
			KEY_R:
				_restart()
			KEY_H:
				_help()
	elif event is InputEventMouseMotion:
		hover = _pick(make_canvas_position_local(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point := make_canvas_position_local(event.position)
		if point.y>=628:
			if point.x>=176 and point.x<292 or (point.x>=1140 and _station()>=0):
				auto_target = -1
				_activate()
			elif point.x>=292 and point.x<396:
				_help()
			elif point.x>=396 and point.x<496:
				_restart()
			elif point.x>=496 and point.x<649:
				get_viewport().set_input_as_handled()
				pause_requested.emit()
			return
		var pick := _pick(point)
		if pick >= 0:
			auto_target = pick
			sound.emit("tap")

func _process(delta: float) -> void:
	if sent or not is_visible_in_tree():
		return
	var dt := minf(delta,0.1)
	clock += dt
	age += dt
	event_time += dt
	msg_time -= dt
	if solved:
		exit_time += dt
		if exit_time > 3.35:
			if act == 1:
				_setup(2)
				sound.emit("ping")
			else:
				sent = true
				stats.seconds = roundi(clock)
				completed.emit(stats.duplicate())
		queue_redraw()
		return
	if not demo:
		var right := Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
		var left := Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
		var up := Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
		var down := Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		var direction := Vector2(int(right)-int(left),int(down)-int(up))
		if direction.length() > 0:
			auto_target = -1
		if auto_target == -1:
			_walk(direction.normalized()*dt*252)
		elif _approach(auto_target,dt):
			auto_target = -1
			_activate()
	queue_redraw()

func _walk(offset: Vector2) -> void:
	var old := pos
	pos.x = clampf(pos.x+offset.x,344.0,936.0)
	# Snap to the mouth of the lower bridge before descending.
	if act == 2 and pos.y >= 397 and absf(pos.x-640)<60 and offset.y>0 and offset.x==0:
		pos.x = clampf(pos.x,622.0,658.0)
	if pos.y > 398:
		pos.x = clampf(pos.x,622.0,658.0)
	var bottom := 541.0 if act==2 and absf(pos.x-640)<=18 else 398.0
	pos.y = clampf(pos.y+offset.y,342.0,bottom)
	velocity = pos-old
	if absf(velocity.x)>0.1:
		facing = 1 if velocity.x>0 else -1
	elif pos.y>440:
		facing = 1
	feet += velocity.length()
	stride += velocity.length()*0.062
	if feet>=65:
		sound.emit("step")
		feet = 0.0
	if _station()==hint_pad and hint_pad!=-1:
		msg_time = 0.0

func _approach(i: int, dt: float) -> bool:
	var goal: Vector2 = DOCKS[i]
	if pos.y > 398 and i != 2:
		goal = SPAWN
	elif i == 2 and absf(pos.x-640)>1.0:
		goal = SPAWN
	_walk(pos.move_toward(goal,dt*250.0)-pos)
	return pos.distance_to(DOCKS[i]) < 1.0

func _activate() -> void:
	if solved or event_time<0.45 or (last_event=="released" and event_time<1.1):
		return
	var i := _station()
	if i==-1:
		_say("اقترب من إحدى العمليات أولاً.", AMBER)
		sound.emit("tap")
		return
	if board.finished(i):
		_say("اكتملت هذه العملية. انتقل إلى التالية.",WHITE)
		sound.emit("tap")
		return
	var lock := board.needs(i)
	var held := board.holds(i)
	last_event = board.interact(i)
	cycle = board.cycle()
	hint_pad = -1
	active_bot = i
	moving_lock = held if last_event=="rollback" else lock
	event_time = 0.0
	match last_event:
		"rollback":
			stats.rollbacks += 1
			sound.emit("ping")
			_say("تحرّر المورد %s وانكسرت حلقة الانتظار." % LETTER[held])
		"granted":
			if cycle.is_empty():
				sound.emit("ok")
				_say("حصلت العملية على %s وتحتاج الآن إلى %s." % [LETTER[lock],LETTER[board.needs(i)]])
			else:
				sound.emit("bad")
				stats.cycles += 1
				_say("تكوّنت حلقة انتظار بين ثلاث عمليات!" if act==2 else "عادت حلقة الانتظار. جرّب ترتيباً مختلفاً.",CORAL,3.8)
		"blocked":
			stats.blocked += 1
			sound.emit("bad")
			_say("المورد %s مشغول. ساعد العملية التي تحتجزه أولاً." % LETTER[lock],CORAL)
		"released":
			sound.emit("ok")
			_say("اكتملت العملية وأعادت الموردين %s و %s." % [LETTER[held],LETTER[lock]])
			if board.cleared():
				solved = true
				velocity = Vector2.ZERO
				sound.emit("solve")

## Deterministic camera demo. Walk to the same pads as the player and issue
## a normal interaction. The second act intentionally demonstrates a cycle.
func demo_tick(delta: float) -> void:
	if not demo:
		age = 0.0
	demo = true
	if solved or sent or not is_visible_in_tree():
		return
	var route := [[2.3,0],[5.9,1],[10.25,0],[14.35,0]] if act==1 else [
		[2.8,2],[6.8,2],[8.9,1],[12.6,0],[16.9,2],[20.7,2]]
	if demo_cursor >= route.size() or age < route[demo_cursor][0]:
		velocity = Vector2.ZERO
		return
	var i: int = route[demo_cursor][1]
	if _approach(i,minf(delta,0.1)) and age >= route[demo_cursor][0]+0.84:
		var distance := 0.0
		if demo_cursor>0:
			var previous: int = route[demo_cursor-1][1]
			distance = DOCKS[previous].distance_to(DOCKS[i])
		else:
			distance = SPAWN.distance_to(DOCKS[i])
		if age >= route[demo_cursor][0]+maxf(1.0,distance/240.0+0.84):
			_activate()
			demo_cursor += 1

# ---------------- Lights, gates and walking sprites ----------------

func _glow(at: Vector2, radius: Vector2, color: Color, strength: float) -> void:
	draw_texture_rect(art.glow,Rect2(at-radius,2.0*radius),false,Color(color,strength))

func _stroke(path: Array, color: Color, width: float = 3.0) -> void:
	draw_polyline(PackedVector2Array(path),color,width)

func _box(x: float, y: float, width: float, height: float, color: Color) -> void:
	draw_rect(Rect2(x,y,width,height),color)

func _gate() -> void:
	var live := cycle.is_empty()
	var hue := (AQUA if solved else PALETTE[1]) if live else CORAL
	var phase := (1.0+cos(clock*4.1))*0.5
	_glow(GATE,Vector2(180,180),hue,0.12+0.09*phase)
	for i in 3:
		var angle := clock*(0.55 if live else -0.24)+TAU*i/3.0
		draw_arc(GATE,71,angle,angle+1.64,24,Color(hue,0.85),3)
		draw_arc(GATE,63,-angle,-angle+0.75,13,Color(hue,0.4),2)
	for i in 32:
		var angle := i*TAU/32.0
		var p := GATE+Vector2.RIGHT.rotated(angle)*56
		_box(roundf(p.x),roundf(p.y),2,2,Color(hue,0.4))
	_glow(GATE,Vector2(77,77),hue,0.23)
	if solved and exit_time>1.0:
		_stroke([GATE+Vector2(-24,0),GATE+Vector2(-8,16),GATE+Vector2(26,-18)],AQUA,9)
		var r := minf(1,(exit_time-1.0)*1.7)
		draw_arc(GATE,r*265,0,TAU,96,Color(hue,1-r),4)
	elif not live:
		var cy := 232.0
		_box(619,cy-7,42,28,hue)
		_box(625,cy-21,6,18,hue)
		_box(649,cy-21,6,18,hue)
		_box(628,cy-25,24,6,hue)
		_box(636,cy+1,8,6,INK)
		_box(638,cy+6,4,8,INK)
	else:
		_type(AR,"متاح",Vector2(640,211),20,WHITE)
		for i in board.count:
			var at := _slot(i)
			var free := board.owner(i)==-1
			if last_event=="rollback" and event_time<0.45 and moving_lock==i:
				free = false
			var ink := AQUA if free else Color("476487")
			_panel(at,Vector2(27,29),Color("081530"),ink,5)
			_type(MONO,LETTER[i],at,20,ink)
	if solved:
		return
	for i in board.count:
		var done := board.finished(i)
		var sign_x := -1 if i==0 else 1
		for j in 4:
			var amount := fposmod(clock*1.15+j*0.25,1.0)
			var alpha := 0.30+0.58*pow(amount,2)
			var c: Color = CORAL if not live else (AQUA if done else PALETTE[i])
			if i<2:
				var x := 640+sign_x*(192+j*20)
				var y := 363
				var side := sign_x if live and not done else -sign_x
				_stroke([Vector2(x-4*side,y-7),Vector2(x+3*side,y),Vector2(x-4*side,y+7)],Color(c,alpha),3)
			elif j<3:
				var y := 427+j*15
				_stroke([Vector2(633,y-4),Vector2(640,y+3),Vector2(647,y-4)],Color(c,alpha),3)

func _slot(i: int) -> Vector2:
	return Vector2(640+32*(i-(board.count-1)*0.5),245)

func _transfer() -> void:
	if moving_lock<0 or active_bot==-1 or event_time>0.45 or last_event not in ["granted","rollback"]:
		return
	var t := smoothstep(0.0,0.45,event_time)
	if last_event=="rollback":
		t = 1.0-t
	var start := _slot(moving_lock)
	var end: Vector2 = PADS[active_bot]+Vector2(0,-52)
	var point := start.lerp(end,t)-Vector2(0,43*sin(PI*t))
	_glow(point,Vector2(80,80),AQUA,0.68)
	_panel(point,Vector2(32,32),INK,AQUA,6)
	_type(MONO,LETTER[moving_lock],point,22,AQUA)

func _hero() -> void:
	var moving := velocity.length()>0.12
	var walk := sin(stride) if moving else 0.0
	var bounce := roundf(absf(walk)*4) if moving else roundf(1.3*cos(clock*4))
	var p := pos.round()
	if solved and act==2 and exit_time>2.0:
		var phase := smoothstep(2.0,3.1,exit_time)
		p = p.lerp(GATE,phase)
		p.y -= sin(phase*PI)*95
		if phase>=1.0:
			return
	_glow(p+Vector2(0,-5),Vector2(62,19),Color.BLACK,0.85)
	_glow(p+Vector2(0,-27),Vector2(74,70),AMBER,0.15)
	draw_set_transform(p,0,Vector2(facing,1))
	# Two oscillating, pixel-stepped scarf tails.
	for j in 2:
		var length := (18 if moving else 13) - j*4
		for b in length:
			var t := float(b)/length
			var xx := -18.0-3.0*b
			var yy := -53.0-bounce+roundf((t*(4 if moving else 17)+t*sin(t*5-9*clock+0.4*j)*9)/3)*3+j*10
			_box(xx,yy,4,10-j*3,Color("c13246"))
			_box(xx,yy,3,7-j*3,Color("f77922"))
			_box(xx,yy,3,3,AMBER)
	for step in [-1,1]:
		var offset: float = roundf(walk*8.0)*step
		var leg_x: float = -11.0+step*8+offset
		var rise := maxf(0,offset)*0.72
		draw_texture_rect(art.boot, Rect2(leg_x,-21-rise,24,21),false)
	draw_texture_rect(art.hood,Rect2(-34,-91-bounce,69,81),false)
	_glow(Vector2(13,-65-bounce),Vector2(44,19),PALETTE[1],0.5)
	draw_set_transform(Vector2.ZERO)

func _bot(i: int) -> void:
	var completed_now := board.finished(i)
	var age_s := event_time if i==active_bot else 100.0
	var color: Color = PALETTE[i]
	var pad: Vector2 = PADS[i]
	var excited := not cycle.is_empty()
	var hue := AQUA if completed_now else color
	var pulse := (sin(clock*3.1+i)+1)*0.5
	var radius := 42 if i==2 else 60
	_glow(pad,Vector2(radius*1.7,30),hue,0.36+0.22*pulse)
	if completed_now and age_s>1.0:
		_stroke([pad+Vector2(-14,-3),pad+Vector2(-3,6),pad+Vector2(17,-12)],AQUA,5)
		if age_s<1.42:
			draw_arc(GATE,(age_s-1.0)*145,0,TAU,36,Color(hue,1.0-(age_s-1.0)/0.42),3)
		return
	var p := pad+Vector2(0,-59.0+sin(clock*3.2+i*2.2)*5.0)
	var facing_in := -1 if i==1 else 1
	if i<2:
		p.x += sin(clock*1.65+i)*9+facing_in*(8 if board.holds(i)>=0 else -19)
	else:
		p.x += sin(clock*1.9)*4
	if active_bot==i and age_s<0.66 and last_event in ["blocked","rollback"]:
		p.x += sin(age_s*59)*11*(1.0-age_s/0.66)
	if completed_now:
		var fly := smoothstep(0,1.0,age_s)
		var d := GATE-p
		for k in 9:
			var off := maxf(0,fly-0.026*k)
			var tail := p+d*off-Vector2(0,77*sin(off*PI))
			draw_circle(tail,6-k*0.42,Color(color,0.79-k*0.075))
		p += d*fly-Vector2(0,77*sin(fly*PI))
	p = p.round()
	_glow(p+Vector2(0,30),Vector2(60,90),color,0.5)
	var size := maxf(0.01,1.0-smoothstep(0.67,1.0,age_s)) if completed_now else 1.0
	draw_set_transform(p,0,Vector2.ONE*size)
	for j in 4:
		var flame := fposmod(5.5*clock+0.25*j,1.0)
		var width := 6*(1-flame)+1
		_box((j-1.5)*6,29+flame*17,width,width,Color(color,1-flame))
	_box(-2,-47,4,20,INK)
	_box(-6,-50,12,9,INK)
	_box(-4,-49,8,6,CORAL if excited else color)
	_glow(Vector2(0,-46),Vector2(19,19),CORAL if excited else color,0.55)
	for j in [-1,1]:
		var x: int = j*38
		var y := 8+roundf(5*sin(clock*4+j))
		draw_texture_rect(art.mitts[i],Rect2(x-7,y,15,18),false)
	draw_texture_rect(art.bots[i],Rect2(-36,-33,72,63),false)
	for j in [-1,1]:
		var x: int = j*11+facing_in*2
		if excited:
			_stroke([Vector2(x-5,-10), Vector2(x+4,-1)],WHITE,3)
			_stroke([Vector2(x-5,-1), Vector2(x+4,-10)],WHITE,3)
		elif completed_now:
			_stroke([Vector2(x-5,-2), Vector2(x,-8),Vector2(x+5,-2)],color,3)
		else:
			var blink := fposmod(clock+i*1.73,3.1)<0.12
			_box(x-3,-6 if blink else -11,6,3 if blink else 12,color)
			_box(x-3,-6 if blink else -11,6,3,WHITE)
		_glow(Vector2(x,-5),Vector2(21,19),color,0.44)
	draw_set_transform(Vector2.ZERO)

func _particles() -> void:
	for k in 98:
		var x := (419*k+20)%1260
		var y := fposmod((k*101)-clock*(8+k%7*5),591)+43
		var c: Color = PALETTE[k%3] if k%4==0 else WHITE
		var alpha := 0.2+0.24*sin(2.7*clock+k)
		var size := 2 if k%3!=0 else 4
		_box(x,roundf(y),size,size,Color(c,maxf(0.03,alpha)))
		if k%7==0:
			_box(x,roundf(y)+size+2,size,11,Color(c,0.18))
	if active_bot>=0 and event_time<0.95:
		for j in 24:
			var angle := TAU*j/24
			var radius := event_time*(j%5*32+34)
			var p: Vector2 = Vector2.from_angle(angle)*radius+PADS[active_bot]+Vector2(0,-38)
			_box(p.x,p.y,4,4,Color(PALETTE[active_bot],1.0-event_time/0.95))

# ----------------- Interface -----------------

func _type(font: Font, content: String, mid: Vector2, px: int, color: Color, anchor: int = 0) -> void:
	var width := font.get_string_size(content,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var origin := mid+Vector2(-width*0.5*(1-anchor),(font.get_ascent(px)-font.get_descent(px))*0.5)
	var dir := TextServer.DIRECTION_RTL if font==AR else TextServer.DIRECTION_LTR
	draw_string(font,origin.round(),content,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color,3,dir)

func _panel(mid: Vector2, extent: Vector2, fill: Color, edge: Color, cut: float=8) -> void:
	var x := extent.x/2.0
	var y := extent.y/2.0
	var path := PackedVector2Array([
		mid+Vector2(-x+cut,-y),mid+Vector2(x,-y),mid+Vector2(x,y-cut),
		mid+Vector2(x-cut,y),mid+Vector2(-x,y),mid+Vector2(-x,-y+cut),mid+Vector2(-x+cut,-y)
	])
	draw_colored_polygon(path,fill)
	draw_polyline(path,edge,2,true)

func _labels(i: int) -> void:
	if board.finished(i):
		return
	var p: Vector2 = TAGS[i]
	var edge: Color = PALETTE[i]
	var selected := _station()==i or auto_target==i or hover==i
	if hint_pad==i:
		edge = AMBER
	if selected:
		_glow(p,Vector2(187,98),edge,0.5)
	var hold := board.holds(i)
	var request := board.needs(i)
	_panel(p,Vector2(222,84),Color("07142cf7"),edge if selected else edge.darkened(0.31))
	_box(p.x-102,p.y-41,52,3,edge)
	_type(TECH,"P%d" % (i+1),p+Vector2(-74,0),25,edge)
	_box(p.x-45,p.y-26,2,52,Color("274867"))
	for j in 2:
		var lock := hold if j==0 else request
		var x := p.x-10+76*j
		var glyph: String = LETTER[lock] if lock!=-1 else "–"
		var col := WHITE if j==0 else (AQUA if board.owner(lock)==-1 else CORAL)
		_type(AR,"يحمل" if j==0 else "يطلب", Vector2(x,p.y-20),17,SOFT)
		_panel(Vector2(x,p.y+12),Vector2(38,34),Color("182c48") if j==0 else INK, col if j==1 else Color("304967"),4)
		_type(MONO,glyph,Vector2(x,p.y+12),22,col)
	var x := p.x+28
	var y := p.y+12
	_box(x-10,y-1,20,2,SOFT)
	_stroke([Vector2(x+2,y-6), Vector2(x+9,y),Vector2(x+2,y+6)],SOFT,2)
	if hint_pad==i:
		var at := p+Vector2(0,-57.0+sin(clock*6.4)*4.0)
		_stroke([at+Vector2(-11,-6),at+Vector2(0,1),at+Vector2(11,-6)],AMBER,5)
	if selected:
		for side in [-1,1]:
			var x0: float = p.x+side*117
			_box(x0-2,p.y-31,4,63,edge)
			_box(x0-2,p.y-38,4,4,edge)
			_box(x0-2,p.y+35,4,4,edge)

func _hotkey(base: float, key: String, text: String) -> void:
	var w := maxf(32,MONO.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+18)
	_panel(Vector2(base+w*0.5,670),Vector2(w,30),Color("10223e"),Color("345075"),4.0)
	_type(MONO,key,Vector2(base+w*0.5,670),16,WHITE)
	_type(AR,text,Vector2(base+w+10,670),18,SOFT,1)

func _top() -> void:
	var err := not cycle.is_empty()
	var block := "تجنّب الانتظار الدائري" if act==2 else "اكسر حلقة الانتظار"
	var instruction := "المورد C متاح. إذا أخذته العملية الثالثة فستطلب A بعدها."
	if act==1 and err:
		instruction = "كل عملية تنتظر مورداً تحتجزه الأخرى. أرجع إحداهما إلى نقطة الحفظ."
	elif act==2 and err:
		block = "حلقة انتظار جديدة"
		instruction = "أرجع عملية واحدة إلى نقطة الحفظ لتحرير موردها."
	elif act==1 and not board.finished(0) and not board.finished(1):
		block = "مرّر المورد المتاح"
		var next := board.hint()
		instruction = "امنح المورد %s للعملية P%d كي تكتمل وتحرّر الموردين." % [LETTER[board.needs(next)],next+1]
	elif act==1 or board.finished(0) or board.finished(1) or board.finished(2) or board.holds(2)!=-1:
		block = "أكمل تنفيذ العمليات"
		instruction = "امنح كل عملية ما تطلبه. عند اكتمالها ستُعيد الموردين."
	if solved:
		block = "انكسرت حلقة الانتظار" if act==1 else "عاد المصعد إلى العمل"
		instruction = "المسار الأول جاهز. تبقّى تشغيل محرّك المصعد." if act==1 else "كل الموارد متاحة. جارٍ الخروج من النظام."
	var color := AQUA if solved else (CORAL if err else PALETTE[1])
	for j in 3:
		var at := Vector2(50+j*10,42)
		_stroke([at+Vector2(-4,8),at+Vector2(4,-8)],color,5)
	_type(MONO,"NEXUS  /  KERNEL     0%d / 02" % act,Vector2(91,42),16,SOFT,1)
	_type(TECH,"DEADLOCK" if err else ("ONLINE" if solved else "SCHEDULER"),Vector2(43,83),32,color,1)
	_type(AR,block,Vector2(1232,41),30,WHITE,-1)
	_type(AR,instruction,Vector2(1232,86),21,Color("d1e6f7"),-1)

func _bottom() -> void:
	_hotkey(46,"WASD","تحرّك")
	_hotkey(189,"E","تفاعل")
	_hotkey(302,"H","تلميح")
	_hotkey(407,"R","إعادة")
	if not demo and not solved:
		_panel(Vector2(537,670),Vector2(42,32),Color("10223e"),Color("345075"),4.0)
		_box(530,663,4,14,WHITE)
		_box(540,663,4,14,WHITE)
		_type(AR,"تحليل",Vector2(599,670),19,SOFT)
	var i := _station()
	var text := "اقترب من عملية أو انقر عليها للتفاعل."
	var color := SOFT
	var show_e := false
	if solved:
		text = "جارٍ تحميل المسار التالي…" if act==1 else "اكتمل التنفيذ بنجاح"
		color = AQUA
	elif msg_time>0 and (i==-1 or event_time<1.6 or last_event=="blocked" or hint_pad>=0):
		text = message
		color = msg_color
	elif i>=0 and not board.finished(i):
		show_e = true
		var lock := board.needs(i)
		if cycle.has(i):
			text = "أعد العملية وحرّر المورد %s" % LETTER[board.holds(i)]
			color = AMBER
		elif board.owner(lock)>=0:
			text = "المورد %s مشغول لدى P%d" % [LETTER[lock],board.owner(lock)+1]
			color = CORAL
			show_e = false
		else:
			text = "امنح العملية المورد %s" % LETTER[lock]
			color = AQUA
	elif msg_time>0:
		text = message
		color = msg_color
	if show_e:
		_panel(Vector2(1216,669),Vector2(40,38),color,color,6)
		_type(MONO,"E",Vector2(1216,669),21,INK)
	_type(AR,text,Vector2(1175 if show_e else 1232,669),23,color,-1)

func _draw() -> void:
	draw_texture_rect(STAGES[act-1],Rect2(0,0,1280,720),false)
	_particles()
	_gate()
	for i in board.count:
		_bot(i)
		_labels(i)
	_hero()
	_transfer()
	_top()
	_bottom()
	if act==2 and age<0.4:
		_box(0,0,1280,720,Color(INK,1.0-age/0.4))
	if solved and act==1 and exit_time>2.98:
		_box(0,0,1280,720,Color(INK,minf(1.0,(exit_time-2.98)/0.36)))
