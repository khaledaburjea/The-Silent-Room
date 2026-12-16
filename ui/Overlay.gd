extends Node2D
## Resolution-independent instrument layer. Positions use 1280 × 720 design units.
const AR=preload("res://art/Arabic.ttf")
const TECH=preload("res://art/Tech.ttf")
const MONO=preload("res://art/Mono.ttf")
const LOGO=preload("res://art/mark.svg")
const PROFILE=preload("res://art/decals/Desk.png")
const AQUA=Color("59f9dc")
const BLUE=Color("61ceff")
const GOLD=Color("ffbf55")
const HOT=Color("ff5685")
const WHITE=Color("effbff")
const GREY=Color("b4cce2")
const NIGHT=Color("070e20")
const GLASS=Color("070e20ee")
const MID=Vector2(640,360)
const BOUNDS=Rect2(0,0,1280,720)
const ZONES={
	"start":Rect2(76,406,272,63), "watch":Rect2(76,488,272,57),
	"sound":Rect2(74,626,195,53), "exit":Rect2(532,4,216,32),
	"pause":Rect2(39,27,63,54), "action":Rect2(436,421,408,86),
	"guide":Rect2(790,22,453,81), "resume":Rect2(462,322,356,54),
	"audio":Rect2(462,392,356,54), "quit":Rect2(462,462,356,54),
	"save":Rect2(649,466,305,64), "contain":Rect2(326,466,305,64)
}
var game
var matte=ShaderMaterial.new()
var markers={}
var shadow:Node2D

func _ready():
	matte.shader=preload("res://ui/Veil.gdshader")
	shadow=Node2D.new()
	shadow.material=matte
	shadow.z_index=-1
	shadow.draw.connect(func(): shadow.draw_rect(BOUNDS,Color.WHITE))
	add_child(shadow)
	shadow.queue_redraw()

func zone(id:String)->Rect2:
	var result:Rect2=ZONES[id]
	if game.stage=="kernel" and id in ["resume","audio","quit"]:
		result.position.x=116.
	return result

func inside(id:String,pos:Vector2):
	return zone(id).has_point(pos)

func marker_at(p:Vector2)->String:
	var best=78.
	var selected=""
	for id in markers:
		var d=p.distance_to(markers[id])
		if d<best:
			selected=id
			best=d
	return selected.trim_suffix("_pin")

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func panel(r:Rect2,c:Color=GLASS,edge:Color=Color("#345470"),radius:float=11.):
	var a=r.position
	var b=r.end
	var path=PackedVector2Array([a+Vector2(radius,0),Vector2(b.x,a.y),b-Vector2(0,radius),b-Vector2(radius,0),Vector2(a.x,b.y),a+Vector2(0,radius),a+Vector2(radius,0)])
	draw_colored_polygon(path,c)
	draw_polyline(path,edge,1.35,true)

func type(f:Font,txt:String,x:float,y:float,px:int,c:Color,align=0):
	var width=f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var draw_at=Vector2(x-width*(align+1)*.5,y+(f.get_ascent(px)-f.get_descent(px))*.5)
	draw_string(f,draw_at.round(),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c,3,TextServer.DIRECTION_RTL if f==AR else TextServer.DIRECTION_LTR)

func ar(txt,x,y,px,c=WHITE,align=0):
	type(AR,txt,x,y,px,c,align)

func mono(txt,x,y,px=18,c=GREY,align=0):
	type(MONO,txt,x,y,px,c,align)

func bars(x,y,c):
	for j in 3:
		draw_line(Vector2(x+j*9,y+8),Vector2(x+j*9+7,y-8),c,5,true)

func button(id:String,txt:String,key:String,accent=AQUA,primary=false):
	var r:Rect2=zone(id)
	var hover=r.has_point(get_global_mouse_position()) and not game.auto_show
	var fill=accent.lightened(.24 if hover else 0.) if primary else (Color("183057") if hover else GLASS)
	var ink=NIGHT if primary else WHITE
	if hover:r.position.x+=4
	panel(r,fill,accent if hover or primary else Color("526583"))
	var p=r.get_center()
	var start=r.position.x+41
	if key!="":
		mono(key,start,p.y,17,ink if primary else accent)
		box(start+34,p.y-12,1,24,Color(ink,.45))
	ar(txt,r.end.x-26,p.y+2,25 if primary else 22,ink,1)

func _draw():
	if game==null: return
	var stage=game.stage
	markers.clear()
	matte.set_shader_parameter("lobby",1. if stage=="menu" else 0.)
	matte.set_shader_parameter("shade",.69 if stage in ["choice","archive","finish"] or game.paused else 0.)
	shadow.visible=stage!="kernel"
	match stage:
		"menu": title()
		"wakeup":
			var a=1.-smoothstep(.64,2.69,game.age)
			letterbox(a*56.)
			var alpha=smoothstep(.0,.44,game.age)*(1.-smoothstep(1.74,2.45,game.age))
			mono("N E X U S    /    2 0 8 7",640,651,18,Color(WHITE,alpha))
		"room": hud()
		"archive": archive()
		"dive","surface": tunnel()
		"kernel":
			if game.inspection>0.:
				draw_rect(BOUNDS,Color(NIGHT,.85))
				mono("0 2    /    D E A D L O C K",288,215,18,HOT)
				ar("ماذا حدث؟",288,278,39)
				ar("حجزت كلّ عملية مورداً،",288,355,26)
				ar("ثم طلبت ما تحتجزه التالية.",288,401,26)
				ar("أعد واحدة منها إلى نقطة الحفظ.",288,477,22,AQUA)
				graph(game.net.board)
			if game.age<.45 and not game.paused: draw_rect(BOUNDS,Color(AQUA,(1.-game.age/.45)*.9))
		"choice": dilemma()
		"descent":
			letterbox(60.*smoothstep(.0,1.,game.age))
			draw_rect(BOUNDS,Color(NIGHT,smoothstep(.7,1.66,game.age)))
		"finish": ending()
	if game.auto_show and not game.recording and stage!="menu":
		panel(ZONES["exit"],GLASS,Color("36546d"),6.)
		ar("إنهاء العرض",667,22,17,AQUA)
		mono("ESC",574,21,15)
	if game.paused: pause_screen()

func title():
	var t=game.now
	bars(82,167,GOLD)
	mono("N E X U S     /     2 0 8 7",126,167,18,WHITE,-1)
	var origin=Vector2(72,202)
	var r=Rect2(origin,Vector2(617,102))
	draw_texture_rect(LOGO,Rect2(origin+Vector2(2,5),r.size),false,Color("03091eff"))
	if fmod(t,5.8)<.18:
		draw_texture_rect(LOGO,Rect2(origin+Vector2(7,-2),r.size),false,Color("#ff1578ab"))
	draw_texture_rect(LOGO,r,false)
	box(79,347,64,3,GOLD)
	ar("الفصل الأول   /   الطابق الصامت",160,348,27,WHITE,-1)
	button("start","ابدأ اللعب","ENTER",AQUA,true)
	button("watch","شاهد التجربة","T",GOLD)
	var c=GREY if game.mute else AQUA
	for i in 12:
		var h=2. if game.mute else 5.+abs(sin(i*2.44+game.now*3.4))*17.
		box(79+i*5,651-h*.5,3,h,c)
	ar("الصوت مغلق" if game.mute else "الصوت مفعّل",158,652,19,WHITE,-1)
	mono("[M]",300,651,16,GREY)
	mono("01   /   DEADLOCK",1210,651,18,WHITE,1)
	box(1218,644,4,15,HOT)

func marker(id:String,col:Color):
	var point:Vector3=game.OBJECTS[id]
	var cam:Camera3D=game.cam
	if cam.is_position_behind(point):return
	var center=cam.unproject_position(point)
	if not BOUNDS.has_point(center):return
	var d=point.distance_to(cam.position)
	if id=="echo" and cam.position.z> -3.84: center=cam.unproject_position(game.OBJECTS["elevator"])
	markers[id]=center
	if id==game.nearby:return
	var pos=center-Vector2(0,clampf(538./max(.8,d),64,174)+sin(game.now*3.)*3.)
	if pos.y<120. or pos.x<39. or pos.x>1241.: return
	var size=14.5 if id=="log" else 18.
	var path=PackedVector2Array([pos-Vector2(0,size),pos+Vector2(size,0),pos+Vector2(0,size),pos-Vector2(size,0),pos-Vector2(0,size)])
	draw_colored_polygon(path,GLASS)
	draw_polyline(path,col,2.,true)
	draw_circle(pos,5.,col,true,-1,true)
	if d>2.1:
		panel(Rect2(pos.x-31,pos.y-51,62,26),GLASS,Color(col,.45),5)
		mono("%.1f M"%d,pos.x,pos.y-39,15,col)
	markers[id+"_pin"]=pos

func hud():
	var cam=game.cam
	var fixed=game.fixed
	var accent=AQUA if fixed else GOLD
	panel(Rect2(819,26,422,73),GLASS,Color("2b4967"))
	box(1237,27,4,59,accent)
	mono("01   /   "+("TRANSIT" if fixed else "DEADLOCK"),1214,47,16,accent,1)
	ar("ادخل المصعد واختر الطابق صفر" if fixed else "اتصل بلوحة المصعد الحمراء",1214,79,24,WHITE,1)
	if not game.auto_show:
		panel(Rect2(834,46,42,34),Color("152741"),Color("486580"),6)
		mono("G",855,63,20,AQUA)
	panel(Rect2(38,27,202,53),GLASS,Color("2b4967"))
	for i in 2: box(59+i*8,45,4,17,WHITE)
	mono("TOWER   /   17",98,53,17,AQUA,-1)
	if not fixed: marker("kiosk",GOLD)
	else: marker("echo",AQUA)
	if not game.log_read and not fixed: marker("log",BLUE)
	if game.assist.is_empty():
		draw_circle(MID,4.,NIGHT)
		draw_circle(MID,2.3,WHITE)
		if game.nearby!="":
			draw_arc(MID,10.,.15,TAU-.15,32,accent,1.4,true)
			var msg={"log":"افتح أرشيف لينا","kiosk":"ادخل إلى النظام" if not fixed else "افحص حالة النظام","elevator":"استدعِ المصعد","echo":"الطابق صفر"}
			panel(Rect2(486,441,308,56),GLASS,accent)
			panel(Rect2(496,450,42,38),accent,accent,5)
			mono("E",517,469,23,NIGHT)
			ar(msg[game.nearby],658,470,23)
	if game.notice_life>0.:
		panel(Rect2(311,566,658,63),GLASS,GOLD)
		ar(game.notice,640,600,22)
	elif game.age<6.35 and not game.log_read and not fixed:
		radio("أنا عالقة في الطابق صفر. أصلِح المصعد وانزل إليّ.", "LINA    /    03:17")
	elif fixed and game.age<4.25 and cam.position.z> -3.8:
		radio("ما كان لازم تصلّح المصعد. مين طلب منك تنزل؟", "UNKNOWN    /    03:18",HOT)
	if not game.auto_show:
		panel(Rect2(38,643,481,48),GLASS,Color("264460"))
		if OS.has_feature("web") or game.touch:
			ar("اسحب للنظر، واضغط على الجهاز للتوجّه إليه",277,670,20)
		else:
			mono("WASD",86,667,17,AQUA)
			ar("حركة",151,670,19)
			mono("E",226,667,19,AQUA)
			ar("تفاعل",277,670,19)
			mono("G",356,667,19,AQUA)
			ar("توجّه للهدف",435,670,19)

func radio(txt:String,id:String,tint:Color=BLUE):
	var h=482.
	panel(Rect2(296,h+29,688,97),GLASS,Color(tint,.87))
	box(980,h+29,4,77,tint)
	if tint==BLUE:
		draw_texture_rect_region(PROFILE,Rect2(310,h+39,76,76),Rect2(36,92,340,340))
	else:
		mono("?",349,h+79,49,tint)
	mono(id,956,h+56,17,tint,1)
	ar(txt,956,h+96,23,WHITE,1)
	for i in 19:
		var size=4.+abs(sin(i*2.5+game.now*4.))*13.
		box(414+i*5,h+56-size*.5,3,size,tint)

func archive():
	panel(Rect2(237,155,806,403),GLASS,BLUE,24)
	draw_texture_rect_region(PROFILE,Rect2(270,204,181,181),Rect2(36,92,340,340))
	mono("LINA   /   2078.05.17",1001,211,20,BLUE,1)
	ar("تسجيل قبل تسع سنوات",1001,267,36,WHITE,1)
	ar("إذا سمعت صوتي يطلب منك النزول، انتبه.",1001,341,25,WHITE,1)
	ar("نسخت نِكسس ذاكرتي ليلة اختفائي.",1001,387,25,WHITE,1)
	ar("النسخة تعرف كل شيء عنّا. حتى اسمي.",1001,434,25,GOLD,1)
	box(270,470,730,1,Color("284561"))
	mono("E   /   ESC",278,513,18,BLUE,-1)
	ar("إغلاق التسجيل",1001,514,22,GREY,1)

func dilemma():
	panel(Rect2(272,124,736,478),GLASS,GOLD,25)
	mono("FLOOR   00     //     N E X U S",640,175,20,GOLD)
	ar("من الذي اتصل بي؟",640,235,43)
	ar("لينا الحقيقية غادرت البرج قبل تسع سنوات.",640,304,25)
	ar("أنا نسختها. أوقفت نِكسس المصعد كي تبقيني هنا.",640,346,25)
	ar("إذا فتحتَ القناة سأخرج إلى شبكة المدينة. هل تثق بي؟",640,398,24,AQUA)
	button("save","افتح القناة","1",AQUA,true)
	button("contain","اعزل المصعد","2",GOLD)
	ar("عثرتَ على تسجيل لينا الأصلي" if game.log_read else "الأرشيف الشخصي لم يُفتح",640,565,19,GREY)

func ending():
	var linked=game.chosen==0
	var accent=AQUA if linked else GOLD
	var s=game.stats
	var stamp=int(s.get("seconds",0))
	draw_rect(BOUNDS,Color(NIGHT,.53))
	mono("O S    Q U E S T     /     0 1",640,118,20,accent)
	ar("صوت واحد في كل المدينة" if linked else "صمت الطابق صفر",640,195,49)
	ar("فتحتَ القناة. أضاءت شاشات البرج كلّها باسم لينا." if linked else "عزلتَ المصعد عن الشبكة. انطفأت شاشته وبقي البرج آمناً.",640,266,25)
	ar("ثم وصلت رسالة من خارج البرج… «لماذا سرقتَ صوتي؟»" if linked else "قبل أن يُغلق الباب، كتبت لينا… «أنا أيضاً أخاف أن أنسى.»",640,313,24,accent)
	box(306,367,668,1,Color("3d5769"))
	var items=[["%02d:%02d"%[stamp/60,stamp%60],"زمن الإصلاح"],[str(s.get("rollbacks",0)),"عمليات التراجع"],[str(s.get("cycles",0)),"حلقات جديدة"],["1/1" if game.log_read else "0/1","تسجيلات لينا"]]
	for i in 4:
		var x=381+i*174
		type(TECH,items[i][0],x,422,33,WHITE)
		ar(items[i][1],x,470,20,GREY)
	box(306,510,668,1,Color("3d5769"))
	ar("اكتمل الفصل الأول",640,564,26,accent)
	if not game.auto_show: ar("اضغط للعودة إلى البداية",640,625,20,WHITE)
	if game.auto_show:draw_rect(BOUNDS,Color(NIGHT,smoothstep(5.84,6.78,game.age)))

func pause_screen():
	draw_rect(BOUNDS,Color(NIGHT,.86))
	var x=640
	if game.stage=="kernel":
		x=294
		graph(game.net.board)
	mono("O S    Q U E S T    /    01",x,183,18,AQUA)
	ar("إيقاف مؤقت",x,249,41)
	button("resume","متابعة","ESC",AQUA,true)
	button("audio","تشغيل الصوت" if game.mute else "كتم الصوت","M",GOLD)
	button("quit","العودة إلى البداية","Q",HOT)

func letterbox(h:float):
	box(0,0,1280,h,NIGHT)
	box(0,720-h,1280,h,NIGHT)

func tunnel():
	var t=game.aperture
	var dir=game.phase
	letterbox(67.*smoothstep(.0,.72,game.age)*(1.-smoothstep(2.65,3.56,game.age)))
	if t<.001: return
	draw_rect(BOUNDS,Color(Color("020619"),t))
	var pivot=MID
	var base=Color("37e6e7")
	var rhythm=sin(dir*3.14)
	for i in range(18,0,-1):
		var z=fposmod(.12*i-dir*.62,2.16)
		var r=46./(z+.039)
		var col=Color(base if i%4 else HOT,t*(.85-z*.34))
		var v=PackedVector2Array()
		for j in 9:
			var a=TAU*j/8.+PI/8.+.17*rhythm+z*.13
			var p=pivot+Vector2(cos(a),sin(a))*r*1.22
			v.append(p)
		draw_polyline(v,col,1.+r*.004,true)
		if i%3==0: draw_arc(pivot,r*1.27,dir+i,dir+2.62+i,30,col,3.,true)
	for i in 116:
		var a=i*2.391+sin(dir)*.15
		var r=27./(.022+fposmod(i*.312-dir*.89,1.))
		var u=Vector2(cos(a),sin(a))
		var c=Color([BLUE,AQUA,WHITE,HOT][i%4],clampf(t*r/272.,0.,1.))
		draw_line(pivot+u*r,pivot+u*r*(1.08+.2*(i%4)),c,1.+r*.004,true)
	for j in 25:
		var p=Vector2(fposmod(sin(dir*10.+j*124.)*3850,1280),fposmod(cos(dir*6.+j*3.87)*1320,720))
		box(p.x,p.y,12+j*2,1+j%3,Color(HOT if j%3==0 else AQUA,t*.47))
	draw_circle(pivot,23.*t,Color(WHITE,t))
	if game.stage=="dive":draw_rect(BOUNDS,Color(AQUA,smoothstep(2.35,2.74,game.age)))
	else:draw_rect(BOUNDS,Color(AQUA,1.-smoothstep(.0,.39,game.age)))


# Edges are derived from the current owner of each pending request.
# A directed cycle is conclusive because each resource has just one instance.
func graph(board):
	panel(Rect2(539,87,662,542),Color("081329f9"),Color("3a6383"),22)
	var loop=board.cycle()
	var active=not loop.is_empty()
	var status=HOT if active else AQUA
	mono("WAIT-FOR GRAPH",578,131,18,status,-1)
	ar("خريطة الانتظار",1166,135,30,WHITE,1)
	box(578,170,582,1,Color("2d4863"))
	var points=[Vector2(714,327),Vector2(1024,327)]
	if board.count==3: points=[Vector2(702,264),Vector2(1038,264),Vector2(870,431)]
	var count_edges=0
	for i in board.count:
		var need=board.needs(i)
		var j=board.owner(need)
		if j<0:continue
		count_edges+=1
		var a:Vector2=points[i]
		var b:Vector2=points[j]
		var along=(b-a).normalized()
		var perp=along.orthogonal()
		var offset=perp*22. if board.count==2 else Vector2.ZERO
		var p=a+along*47.+offset
		var q=b-along*47.+offset
		var tint=HOT if loop.has(i) else GOLD
		draw_line(p,q,tint,2.5,true)
		draw_colored_polygon(PackedVector2Array([q,q-along*14.+perp*7.,q-along*14.-perp*7.]),tint)
		var l=(p+q)*.5
		panel(Rect2(l.x-15,l.y-15,30,30),NIGHT,tint,5)
		mono(["A","B","C"][need],l.x,l.y,21,WHITE)
	for i in board.count:
		var c=game.net.PALETTE[i] if not board.finished(i) else AQUA
		var o:Vector2=points[i]
		draw_circle(o,46.,Color(c,.13),true,-1,true)
		draw_arc(o,45.,0.,TAU,60,c,2.,true)
		type(TECH,"P%d"%(i+1),o.x,o.y-6,26,c)
		var held=board.holds(i)
		var text="DONE" if board.finished(i) else ("LOCK "+["A","B","C"][held] if held>=0 else "FREE")
		mono(text,o.x,o.y+17,14,WHITE)
	box(578,501,582,1,Color("2d4863"))
	var tip="حلقة مغلقة. لن تتقدّم أي عملية قبل تحرير مورد."
	if not active:
		tip="لا توجد حلقة. إحدى العمليات قادرة على التقدّم." if count_edges else "لا تنتظر أي عملية مورداً محجوزاً الآن."
	ar(tip,870,542,23,status)
	ar("يتّجه السهم من العملية المنتظرة إلى من يحتجز المورد.",870,587,20,GREY)
