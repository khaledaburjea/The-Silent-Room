extends Node3D
## Apartment 17. Static hard-surface pieces share a single mesh and light field.
## Each bay is authored separately so it can be rearranged in a future chapter.
const MAT = preload("res://world/Habitat.gdshader")
const RAIN = preload("res://world/Storm.gdshader")
const HALO = preload("res://world/Halo.gdshader")
const TECH = preload("res://art/Tech.ttf")
const MONO = preload("res://art/Mono.ttf")
const STEEL = Color("#485776")
const INK = Color("#0b1023")
const BASE = Color("#232b43")
const EDGE = Color("#7689a2")
const GOLD = Color("#ffab44")
const IVORY = Color("#c4ced1")
const SEA = Color("#37ebeb", .2)
const PINK = Color("#ff4299", .2)
const WARM = Color("#ffb554", .2)
const LIGHT = Color("#b7fff9", .2)
const SIGNAL = Color("#ffffff", .05)
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const TAU6 = TAU/6.
const KIOSK = Vector3(.23,1.46,-3.49)
const LOG = Vector3(-2.46,1.27,-3.45)
const LIFT = Vector3(2.56,1.43,-4.04)
const ECHO = Vector3(2.56,1.48,-6.38)

var st: SurfaceTool
var metal:=ShaderMaterial.new()
var rain:=ShaderMaterial.new()
var door_l: MeshInstance3D
var door_r: MeshInstance3D
var alert_glow: MeshInstance3D
var screen: MeshInstance3D
var cabin_sign: Label3D
var steps: Array[Rect2]=[]
var towers: Array[MeshInstance3D]=[]
var drones: Array[Node3D]=[]
var clock:=0.
var open_amount:=0.
var repaired:=false
var dim:=0.
var rng:=RandomNumberGenerator.new()

func _ready():
	rng.seed=17017
	metal.shader=MAT
	rain.shader=RAIN
	var city=load("res://art/City.jpg")
	metal.set_shader_parameter("panorama",city)
	panel(city,Vector3(1.65,1.65,-27),Vector2(92,46))
	start_batch()
	shell()
	window()
	lift()
	workstation()
	terminal()
	furnishings()
	ceiling()
	finish_batch("Apartment")
	for k in [-1,1]:
		start_batch()
		door(k)
		var m=finish_batch("DoorLeft" if k==-1 else "DoorRight")
		if k==-1: door_l=m
		else: door_r=m
	traffic()

func start_batch():
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(metal)

func finish_batch(title:String)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	mi.name=title
	mi.mesh=st.commit()
	st=null
	add_child(mi)
	return mi

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	st.set_color(col)
	st.set_normal((b-a).cross(c-a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func box(pos:Vector3,size:Vector3,col:Color=BASE,basis_:Basis=Basis.IDENTITY):
	var x=basis_.x*size.x*.5
	var y=basis_.y*size.y*.5
	var z=basis_.z*size.z*.5
	for f in 3:
		quad(pos+z-x-y,pos+z+x-y,pos+z+x+y,pos+z-x+y,col)
		quad(pos-z+x-y,pos-z-x-y,pos-z-x+y,pos-z+x+y,col)
		var t=x
		x=y
		y=z
		z=t

func obstacle(x:float,z:float,w:float,d:float):
	steps.append(Rect2(x-w*.5-.25,z-d*.5-.25,w+.5,d+.5))

func solid(p:Vector3,s:Vector3,c:Color):
	box(p,s,c)
	obstacle(p.x,p.z,s.x,s.z)

func can_enter(pos:Vector3)->bool:
	if abs(pos.x)>5.32 or pos.z>4.02: return false
	if pos.z < -3.88 and (open_amount<.85 or abs(pos.x-2.56)>1.02 or pos.z< -6.01): return false
	for r in steps:
		if r.has_point(Vector2(pos.x,pos.z)): return false
	return true

func rod(a:Vector3,b:Vector3,r:float,col:Color=BASE,sides:int=8,top:float=-1.):
	var v=(b-a).normalized()
	var off=v.cross(X if abs(v.x)<.8 else Y).normalized()
	var t=r if top<0 else top
	for i in sides:
		var nxt=off.rotated(v,TAU/sides)
		quad(a+r*off,a+r*nxt,b+t*nxt,b+t*off,col)
		st.set_normal(v)
		st.add_vertex(b)
		st.add_vertex(b+t*off)
		st.add_vertex(b+t*nxt)
		off=nxt

func wire(a:Vector3,b:Vector3,bow:Vector3,r:float,col:Color=INK,num:int=10):
	var u=a
	for i in range(1,num+1):
		var f=i/float(num)
		var v=a.lerp(b,f)+4.*bow*f*(1.-f)
		rod(u,v,r,col,5)
		u=v

func plane(pos:Vector3,size:Vector2,mat:Material,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	var q:=QuadMesh.new()
	q.size=size
	q.material=mat
	m.mesh=q
	m.position=pos
	m.rotation=rot
	add_child(m)
	return m

func picture(tex:Texture2D)->StandardMaterial3D:
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=tex
	return mat

func panel(tex:Texture2D,pos:Vector3,size:Vector2,yaw:float=0.0)->MeshInstance3D:
	return plane(pos,size,picture(tex),Y*yaw)

func decal(file:String,pos:Vector3,size:Vector2,yaw:float=0.0)->MeshInstance3D:
	return panel(load("res://art/decals/"+file+".png"),pos,size,yaw)

func glow(p:Vector3,w:float,h:float,c:Color,rot:Vector3=Vector3.ZERO)->MeshInstance3D:
	var g=ShaderMaterial.new()
	g.shader=HALO
	g.set_shader_parameter("tint",c)
	return plane(p,Vector2(w,h),g,rot)

func label(txt:String,pos:Vector3,h:float,col:Color,rot:Vector3=Vector3.ZERO,mono:bool=false)->Label3D:
	var l=Label3D.new()
	l.font=MONO if mono else TECH
	l.font_size=80
	l.pixel_size=h/65.
	l.text=txt
	l.modulate=Color(col,1.)
	l.position=pos
	l.rotation=rot
	l.outline_size=0
	l.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(l)
	return l

func shell():
	box(Vector3(0,-.08,0),Vector3(11.3,.16,8.7),Color("#33405a",.5))
	box(Vector3(0,3.72,0),Vector3(11.4,.24,8.72),BASE)
	for i in [-1,1]:
		box(Vector3(i*5.68,1.8,0),Vector3(.2,3.7,8.7))
		for t in range(-4,5):
			var x=i*5.55
			box(Vector3(x,1.77,t),Vector3(.08,3.4,.97),STEEL)
			box(Vector3(x-i*.05,.6,t),Vector3(.05,.96,.94),BASE)
			box(Vector3(x-i*.03,3.16,t),Vector3(.1,.46,.97),BASE)
			for j in 5:
				box(Vector3(x-i*.09,3.06+j*.04,t),Vector3(.025,.022,.59),INK)
		for h in [.12,1.1,2.84,3.46]:
			box(Vector3(i*5.45,h,0),Vector3(.145,.115,8.65),INK)
		box(Vector3(i*5.37,.19,0),Vector3(.025,.024,8.64),PINK if i<0 else SEA)
	box(Vector3(0,1.8,4.41),Vector3(11.4,3.6,.3),BASE)
	for j in range(-5,6):
		box(Vector3(j,1.77,4.235),Vector3(.967,3.4,.14),STEEL)
		box(Vector3(j,1.83,4.16),Vector3(.86,2.51,.08),BASE)
		for h in [.45,3.23]:
			box(Vector3(j,h,4.155),Vector3(.85,.06,.08),INK)
	for i in [-1,1]:
		box(Vector3(i*2.76,3.18,4.11),Vector3(4.67,.052,.18),WARM)
	box(Vector3(0,.13,4.12),Vector3(11.2,.26,.22),INK)
	box(Vector3(.1,1.84,4.11),Vector3(.45,3.6,.31),STEEL)
	# Lift access lane with recessed brass strips and distance markings.
	for x in [1.45,3.67]:
		box(Vector3(x,.003,-.915),Vector3(.036,.005,6.73),GOLD)
		for j in 9:
			box(Vector3(x,.006,-3.8+j*.75),Vector3(.145,.009,.036),IVORY)
	for z in [-2.64,-2.44,-2.24,.75,.95,1.15]:
		for j in [-1,1]:
			box(Vector3(2.56+j*.145,.004,z),Vector3(.34,.007,.065),GOLD,Basis(Y,-j*.51))
	for i in 18:
		box(Vector3(1.49+.125*i,.006,-4.07),Vector3(.067,.008,.211),GOLD,Basis(Y,.43))
	label("LIFT   /   17",Vector3(2.56,.012,-1.64),.172,Color("#f7b960"),X*(-PI/2.))
	label("N E X U S     /     H A B I T A T",Vector3(1.99,2.09,4.095),.115,WARM,Y*PI,true)

func window():
	box(Vector3(-2.46,.27,-4.36),Vector3(6.32,.54,.29),BASE)
	box(Vector3(-2.46,.48,-4.18),Vector3(6.35,.155,.48),STEEL)
	box(Vector3(-2.46,3.5,-4.28),Vector3(6.44,.31,.34),INK)
	for x in [-5.44,-3.58,-.67,.62]:
		var w=.16 if x< -5. or x>0 else .071
		box(Vector3(x,1.92,-4.26),Vector3(w,3.28,.19),INK)
		box(Vector3(x-w*.35,1.94,-4.15),Vector3(w*.19,3.19,.022),EDGE)
		for h in [.64,3.25]:
			box(Vector3(x,h,-4.22),Vector3(w+.053,.22,.24),BASE)
	plane(Vector3(-2.44,1.93,-4.119),Vector2(6.29,2.91),rain)
	for i in 4:
		box(Vector3(-2.46,3.4-.065*i,-4.009),Vector3(6.36,.027,.25),BASE,Basis(X,.22))
	box(Vector3(-2.49,3.47,-3.97),Vector3(6.32,.175,.35),STEEL)
	box(Vector3(-2.49,3.39,-3.79),Vector3(6.04,.037,.03),SEA)
	glow(Vector3(-2.49,3.34,-3.65),7.6,.95,SEA)
	for i in 4:
		wire(Vector3(-7,2.8+i*.2,-6.9),Vector3(.8,5.24-i*.15,-5),-Y*(.67+i*.075),.012)
	# Nearby exoskeleton and skywalk to establish depth past the moving raindrops.
	for i in [-1,1]:
		var x=-2.2+i*4.46
		box(Vector3(x,0,-7.8),Vector3(1.5,24,1.1),BASE)
		for j in range(-6,6):
			box(Vector3(x,j*2,-7.35),Vector3(1.68,1.78,.55),INK)
			box(Vector3(x,j*2+.685,-7.04),Vector3(1.32,.056,.09),PINK if i<0 else SEA)
			for k in 7:
				box(Vector3(x,j*2-.067*k,-7.02),Vector3(.97,.028,.17),STEEL)
	for j in 3:
		rod(Vector3(-10,-1.75-.13*j,-7),Vector3(7,-.69-.13*j,-6),.04,INK)
	rod(Vector3(-10,-1.75,-6.99),Vector3(7,-.69,-5.99),.017,PINK)
	for i in 5:
		wire(Vector3(-5.5,3.54,-3.63+i*.034),Vector3(-3.53+i*.083,3.6,-3.71),-Y*(.24+i*.156),.021)

func lift():
	box(Vector3(.95,1.8,-4.4),Vector3(.71,3.64,.32),BASE)
	box(Vector3(4.78,1.8,-4.4),Vector3(1.84,3.64,.32),BASE)
	box(Vector3(2.56,3.13,-4.36),Vector3(2.64,1.03,.37),STEEL)
	for i in [-1,1]:
		var x=2.56+i*1.364
		box(Vector3(x,1.5,-4.18),Vector3(.27,3.05,.38),STEEL)
		box(Vector3(x,1.42,-3.99),Vector3(.225,2.71,.086),INK)
		box(Vector3(x,1.38,-3.933),Vector3(.054,2.36,.036),SIGNAL)
		for h in [.235,2.51]:
			box(Vector3(x,h,-3.98),Vector3(.295,.41,.15),EDGE)
			for j in 3:
				box(Vector3(x,h+.037-j*.055,-3.89),Vector3(.17,.029,.033),INK)
		box(Vector3(x+i*.176,1.8,-4.201),Vector3(.1,3.6,.183),BASE)
	box(Vector3(2.56,2.76,-4.105),Vector3(3.07,.29,.46),BASE)
	box(Vector3(2.56,2.635,-3.875),Vector3(2.35,.041,.03),SIGNAL)
	box(Vector3(2.56,3.045,-4.084),Vector3(2.26,.37,.17),INK)
	label("▲",Vector3(1.64,3.03,-3.97),.16,WARM)
	label("17   /   LIFT",Vector3(2.56,3.046,-3.98),.202,IVORY)
	label("▼",Vector3(3.48,3.03,-3.97),.16,SEA)
	alert_glow=glow(Vector3(2.56,2.65,-3.77),4.9,2.5,Color("#ff183b"))
	box(Vector3(4.82,1.82,-4.155),Vector3(1.29,2.84,.17),INK)
	decal("Sector",Vector3(4.82,1.82,-4.059),Vector2(1.25,2.50))
	for i in range(6):
		box(Vector3(4.84,.42-.044*i,-4.047),Vector3(.91,.022,.154),STEEL)
	# Glass lift car
	box(Vector3(2.56,-.082,-5.39),Vector3(3,.162,2.39),BASE)
	box(Vector3(2.56,2.725,-5.39),Vector3(3,.21,2.39),STEEL)
	for k in [-1,1]:
		box(Vector3(2.56+k*1.326,1.41,-5.39),Vector3(.12,2.81,2.46),STEEL)
		box(Vector3(2.56+k*1.22,1.42,-6.39),Vector3(.13,2.8,.2),BASE)
		for h in [.045,2.57]:
			box(Vector3(2.56+k*1.19,h,-5.39),Vector3(.096,.036,2.4),LIGHT)
		for j in 4:
			box(Vector3(2.56+k*1.251,1.55,-4.67-j*.5),Vector3(.07,2.34,.46),BASE)
			box(Vector3(2.56+k*1.206,1.42,-4.67-j*.5),Vector3(.023,2.25,.028),SEA)
		rod(Vector3(2.56+k*1.13,.93,-4.49),Vector3(2.56+k*1.13,.93,-6.32),.036,EDGE)
	box(Vector3(2.56,.31,-6.57),Vector3(2.54,.63,.18),INK)
	box(Vector3(2.56,.66,-6.475),Vector3(2.54,.032,.13),SEA)
	box(Vector3(2.56,1.52,-6.485),Vector3(1.54,.74,.104),INK)
	box(Vector3(2.56,1.52,-6.425),Vector3(1.4,.64,.043),BASE)
	box(Vector3(2.56,1.219,-6.399),Vector3(1.37,.018,.018),WARM)
	cabin_sign=label("↓   00",Vector3(2.56,1.52,-6.38),.302,WARM)
	label("N E X U S     /     T R A N S I T",Vector3(2.56,.43,-6.458),.098,SEA,Vector3.ZERO,true)
	for j in 3:
		box(Vector3(2.56,2.59,-4.68-.62*j),Vector3(1.68,.06,.125),LIGHT)

func door(k:int):
	var x=2.56+k*.623
	box(Vector3(x,1.31,-4.323),Vector3(1.244,2.62,.13),BASE)
	box(Vector3(x,1.38,-4.24),Vector3(1.146,2.23,.08),STEEL)
	box(Vector3(x,1.34,-4.19),Vector3(1.027,1.82,.04),BASE)
	box(Vector3(x-k*.571,1.31,-4.174),Vector3(.05,2.59,.045),INK)
	box(Vector3(x-k*.572,1.31,-4.142),Vector3(.016,2.57,.024),SIGNAL)
	box(Vector3(x,1.392,-4.152),Vector3(1.032,.47,.06),INK)
	for j in 4:
		box(Vector3(x-k*.226+j*.14*k,1.39,-4.113),Vector3(.051,.237,.027),SIGNAL,Basis(Z,k*.5))
	for h in [.23,2.415]:
		box(Vector3(x,h,-4.161),Vector3(1.128,.15,.056),BASE)
		for j in range(12):
			box(Vector3(x-.42+j*.081,h,-4.123),Vector3(.044,.088,.021),INK,Basis(Z,.36))
	for side in [-1,1]:
		box(Vector3(x+side*.403,1.34,-4.165),Vector3(.023,1.72,.045),STEEL)

func terminal():
	solid(Vector3(.23,.2,-3.74),Vector3(.98,.37,.746),BASE)
	box(Vector3(.23,.64,-3.76),Vector3(.68,.96,.51),STEEL)
	box(Vector3(.23,.583,-3.486),Vector3(.51,.42,.04),INK)
	for i in 7:
		box(Vector3(.23,.445+.045*i,-3.45),Vector3(.435,.015,.016),EDGE)
	box(Vector3(.23,1.485,-3.715),Vector3(.974,1.267,.395),INK)
	box(Vector3(.23,1.485,-3.522),Vector3(.886,1.115,.037),BASE)
	screen=decal("Offline",KIOSK,Vector2(.794,.9925))
	for k in [-1,1]:
		box(Vector3(.23+k*.486,1.52,-3.658),Vector3(.069,1.075,.356),EDGE)
		box(Vector3(.23+k*.482,1.52,-3.47),Vector3(.018,.833,.052),SIGNAL)
		for h in [.934,2.041]:
			box(Vector3(.23+k*.457,h,-3.666),Vector3(.132,.145,.45),GOLD)
			rod(Vector3(.23+k*.457,h,-3.44),Vector3(.23+k*.457,h,-3.426),.036,BASE,6)
		wire(Vector3(.23+k*.338,1.,-3.77),Vector3(.23+k*.315,.026,-4.21),Vector3(k*.283,-.13,.065),.033)
	box(Vector3(.23,.891,-3.46),Vector3(.94,.12,.303),BASE)
	for i in 7:
		box(Vector3(-.125+i*.119,.955,-3.402),Vector3(.081,.018,.089),WARM if i==0 else EDGE)
	label("N X    |    17",Vector3(.23,2.084,-3.49),.049,IVORY)
	# Feed couplings leading to the lift controller.
	for i in 4:
		var h=.39+i*.146
		rod(Vector3(.43,h,-4.048),Vector3(1.21,h,-4.048),.051,STEEL,12)
		rod(Vector3(.942,h,-4.048),Vector3(1.,h,-4.048),.066,GOLD if i==2 else EDGE)

func workstation():
	solid(Vector3(-2.74,.776,-3.632),Vector3(3.61,.102,1.026),BASE)
	box(Vector3(-2.74,.796,-3.118),Vector3(3.55,.017,.022),SEA)
	for x in [-4.23,-1.22]:
		box(Vector3(x,.363,-3.72),Vector3(.484,.716,.776),INK)
		for j in 3:
			box(Vector3(x,.126+.212*j,-3.325),Vector3(.44,.177,.037),STEEL)
			box(Vector3(x,.147+.212*j,-3.294),Vector3(.294,.034,.031),INK)
	box(Vector3(LOG.x,.851,-3.66),Vector3(.52,.044,.36),INK)
	box(Vector3(LOG.x,1.035,-3.705),Vector3(.112,.416,.12),EDGE)
	box(Vector3(LOG.x,1.27,-3.51),Vector3(1.39,.738,.109),INK)
	decal("Desk",LOG,Vector2(1.327,.6635))
	glow(LOG+Z*.026,2.74,1.61,Color("#064594"))
	for i in [-1,1]:
		box(Vector3(LOG.x+i*.814,1.069,-3.754),Vector3(.202,.49,.281),BASE)
		for j in [1.0,1.195]:
			rod(Vector3(LOG.x+i*.814,j,-3.64),Vector3(LOG.x+i*.814,j,-3.571),.088,INK,14)
			rod(Vector3(LOG.x+i*.814,j,-3.594),Vector3(LOG.x+i*.814,j,-3.564),.041,STEEL,12)
		wire(Vector3(-2.46,1.05,-3.755),Vector3(-2.46+i*.94,.14,-4.017),Vector3(i*.13,-.54,-.302),.017)
	box(Vector3(LOG.x,.846,-3.276),Vector3(.752,.041,.227),INK)
	for i in range(15):
		for j in range(4):
			var c=STEEL
			if j==0: c=SEA
			if i==0 or i==14: c=PINK
			box(Vector3(-2.78+i*.045,.872,-3.351+.047*j),Vector3(.038,.021,.037),c)
	box(Vector3(-1.893,.846,-3.279),Vector3(.115,.048,.16),EDGE)
	rod(Vector3(-3.497,.827,-3.319),Vector3(-3.497,1.035,-3.319),.075,IVORY,16,.096)
	rod(Vector3(-3.497,1.035,-3.319),Vector3(-3.497,1.054,-3.319),.098,INK,16)
	rod(Vector3(-3.497,.892,-3.319),Vector3(-3.497,.965,-3.319),.096,GOLD,16)
	for i in 5:
		box(Vector3(-3.895,.851+i*.045,-3.62),Vector3(.455,.045,.35),[BASE,IVORY,GOLD,STEEL,INK][i],Basis(Y,.1*i-.12))
	# Articulated amber lamp.
	var base=Vector3(-4.386,.84,-3.83)
	rod(base,base+Y*.047,.151,BASE,12)
	rod(base,base+Vector3(-.174,.652,0),.031,EDGE)
	rod(base+Vector3(-.174,.652,0),base+Vector3(.207,.932,0),.036,STEEL)
	rod(base+Vector3(.207,.91,0),base+Vector3(.207,.704,0),.078,INK,16,.215)
	rod(base+Vector3(.207,.704,0),base+Vector3(.207,.653,0),.215,WARM,16)
	glow(base+Vector3(.207,.62,.234),1.5,1.35,Color("#ff7722"))
	chair(Vector3(-3.08,0,-2.238))
	plant(Vector3(-1.23,.83,-3.722),.478)
	plant(Vector3(-5.035,0,-3.65),1.86)

func chair(p:Vector3):
	obstacle(p.x,p.z,.689,.72)
	for i in 5:
		var f=Vector3(.38,0,0).rotated(Y,i*TAU/5.)
		rod(p+Y*.206,p+Y*.078+f,.038,INK)
		rod(p+f,p+f+Y*.105,.069,BASE)
	rod(p+Y*.153,p+Y*.562,.072,EDGE)
	box(p+Y*.542,Vector3(.712,.134,.673),INK)
	box(p+Y*.621,Vector3(.676,.063,.658),STEEL)
	box(p+Vector3(0,.994,.309),Vector3(.655,.846,.145),BASE,Basis(X,.147))
	box(p+Vector3(0,.966,.391),Vector3(.52,.617,.079),INK,Basis(X,.147))
	for i in [-1,1]:
		box(p+Vector3(.314*i,.964,.379),Vector3(.031,.689,.033),GOLD,Basis(X,.147))
		box(p+Vector3(.355*i,.727,0),Vector3(.039,.344,.056),EDGE)
		box(p+Vector3(.355*i,.882,0),Vector3(.076,.049,.426),BASE)
	for i in 4:
		box(p+Vector3(0,1.065+i*.046,.459+i*.006),Vector3(.222,.014,.029),SEA if i==3 else STEEL)

func plant(p:Vector3,scale_:float):
	var s=scale_
	if s>1.: obstacle(p.x,p.z,.55,.54)
	rod(p,p+Y*.259*s,.123*s,BASE,12,.166*s)
	rod(p+Y*.226*s,p+Y*.278*s,.178*s,EDGE,12)
	rod(p+Y*.255*s,p+Y*.281*s,.158*s,INK,12)
	for i in 32:
		var f=X.rotated(Y,i*2.413)
		var r=p+Y*.256*s
		var h=r+Y*rng.randf_range(.17,.61)*s+f*.142*s
		var tip=h+f*rng.randf_range(.073,.276)*s+Y*rng.randf_range(-.174,.214)*s
		var w=f.cross(Y)*.063*s
		var shade=Color("#2a8b7c").lightened(rng.randf_range(-.17,.38))
		quad(r,h-w,tip,h+f*.036*s,shade)
		quad(r,h+f*.036*s,tip,h+w,shade.darkened(.36))

func furnishings():
	# Sleep pod along the west wall.
	solid(Vector3(-4.525,.199,1.401),Vector3(1.966,.398,3.393),INK)
	box(Vector3(-4.52,.46,1.401),Vector3(1.893,.203,3.293),IVORY)
	box(Vector3(-4.52,.596,.995),Vector3(1.927,.123,2.488),STEEL)
	box(Vector3(-4.52,.643,2.133),Vector3(1.933,.115,.267),BASE)
	for i in 11:
		box(Vector3(-4.52,.66,.066+i*.137),Vector3(1.913,.015,.012),EDGE)
	for i in 2:
		box(Vector3(-4.97+i*.856,.636,2.626),Vector3(.76,.148,.537),IVORY,Basis(Y,.12-i*.18))
	box(Vector3(-3.53,.29,1.39),Vector3(.06,.043,3.172),PINK)
	glow(Vector3(-3.47,.29,1.39),4.2,.81,PINK,Y*(PI/2))
	box(Vector3(-5.34,2.014,1.42),Vector3(.245,1.49,3.13),INK)
	for i in 19:
		box(Vector3(-5.17,1.412+i*.064,1.42),Vector3(.089,.032,2.93),PINK if i in [0,18] else BASE)
	for j in [-1,1]:
		box(Vector3(-5.334,1.626,-1.8+j*.594),Vector3(.229,2.4,1.124),BASE)
		box(Vector3(-5.193,1.664,-1.8+j*.594),Vector3(.082,2.26,1.035),STEEL)
		for i in 7:
			box(Vector3(-5.13,2.27+i*.051,-1.8+j*.594),Vector3(.034,.032,.55),INK)
		box(Vector3(-5.09,1.16,-1.8+j*.24),Vector3(.11,.281,.074),GOLD)
	# Illustration and records rack.
	box(Vector3(-1.98,1.964,4.033),Vector3(1.484,2.3,.113),INK)
	decal("Poster",Vector3(-1.98,1.964,3.971),Vector2(1.35,2.16),PI)
	box(Vector3(5.387,1.79,1.55),Vector3(.235,2.526,1.605),INK)
	decal("Poster",Vector3(5.251,1.79,1.55),Vector2(1.46,2.336),-PI/2)
	for i in range(3):
		var z=-2.973+i*1.092
		solid(Vector3(5.037,1.499,z),Vector3(.838,2.998,1.064),INK)
		for j in range(9):
			var y=.344+j*.296
			box(Vector3(4.568,y,z),Vector3(.09,.258,.88),STEEL)
			box(Vector3(4.512,y,z),Vector3(.056,.195,.798),INK)
			for k in range(6):
				box(Vector3(4.477,y,z-.326+k*.097),Vector3(.042,.138,.064),BASE)
				box(Vector3(4.45,y+.039,z-.326+k*.097),Vector3(.021,.013,.039),SEA if (i+j+k)%6 else WARM)
			for k in 3:
				box(Vector3(4.46,y+.059-k*.061,z+.29),Vector3(.067,.026,.112),SEA if k==0 else EDGE)
		for k in [-1,1]:
			box(Vector3(4.436,1.49,z+k*.482),Vector3(.115,2.99,.057),BASE)
			box(Vector3(4.371,1.49,z+k*.482),Vector3(.018,2.507,.011),SEA)
		for k in 3:
			wire(Vector3(4.524,2.684,z),Vector3(5.103,3.617,z+k*.126),Vector3(-.238,.27,.1*k),.042)
	obstacle(4.51,-1.872,.212,3.289)
	for i in range(2):
		var p=Vector3(3.99-i*1.38,0,3.549)
		solid(p+Y*.49,Vector3(1.278,.979,.876),STEEL)
		box(p+Y*.966,Vector3(1.33,.18,.91),BASE)
		for j in [-1,1]:
			box(p+Vector3(j*.415,.509,-.046),Vector3(.085,1.066,.951),GOLD)
			box(p+Vector3(0,.477+j*.205,-.446),Vector3(.63,.063,.093),INK)
	plant(Vector3(4.757,0,2.516),1.678)
	for z in [-3.11,-2.98,-2.81]:
		wire(Vector3(-4.74,.041,z),Vector3(-3.8,.043,-3.68),Vector3(.22,0,.713),.022)

func ceiling():
	for j in range(-3,5):
		box(Vector3(0,3.592,j),Vector3(11.204,.115,.922),INK)
		for i in [-1,1]:
			box(Vector3(2.48*i,3.485,j),Vector3(3.7,.131,.896),BASE)
			box(Vector3(2.56*i,3.401,j),Vector3(.408,.08,.874),INK)
			box(Vector3(2.56*i,3.343,j),Vector3(.138,.045,.79),LIGHT if j%3!=0 else BASE)
			box(Vector3(i*.516,3.395,j),Vector3(.186,.253,.957),STEEL)
		if j%3==0:
			box(Vector3(0,3.327,j),Vector3(11.204,.226,.261),BASE)
			box(Vector3(0,3.201,j),Vector3(10.65,.033,.072),INK)
	for i in [-1,1]:
		for j in 3:
			rod(Vector3(i*(4.626+.271*j),3.248,-4.27),Vector3(i*(4.626+.271*j),3.248,4.28),.114,STEEL if j!=0 else GOLD)
			for z in [-3.44,-1.564,.25,2.,3.612]:
				rod(Vector3(i*(4.626+.271*j),3.248,z),Vector3(i*(4.626+.271*j),3.248,z+.121),.139,INK)
		for j in 5:
			wire(Vector3(3.8*i,3.6,-2.9),Vector3(5.52*i,3.33,-1.932+j*.295),Vector3(0,-.356-j*.098,0),.03)

func traffic():
	for i in 6:
		start_batch()
		var d=1 if i%2==0 else -1
		box(Vector3(0,0,0),Vector3(1.42,.229,.42),INK)
		box(Vector3(-d*.07,.155,0),Vector3(.724,.22,.41),BASE)
		box(Vector3(.128*d,.14,.21),Vector3(.452,.113,.027),SEA)
		box(Vector3(d*.59,.05,.201),Vector3(.25,.057,.031),LIGHT)
		box(Vector3(-d*.65,0,.21),Vector3(.134,.081,.031),PINK)
		box(Vector3(-d*1.119,0,.21),Vector3(.954,.023,.017),PINK)
		var obj=finish_batch("SkyCab")
		obj.position=Vector3(0,[-1.2,2.9,4.02,1.46,5.76,-2.5][i],-11.8-i*1.732)
		drones.append(obj)

func tick(delta:float):
	clock+=delta
	rain.set_shader_parameter("clock",clock)
	for i in drones.size():
		drones[i].position.x=(1. if i%2==0 else -1.)*(fposmod(i*9.37+clock*(2.52+i*.46),40.)-20.)
	if repaired:
		open_amount=minf(1.,open_amount+delta/1.86)
		door_l.position.x=-1.22*smoothstep(.1,1.,open_amount)
		door_r.position.x=-door_l.position.x
	metal.set_shader_parameter("blackout",dim)

func set_repaired(on:bool):
	repaired=on
	open_amount=0.
	door_l.position.x=0.
	door_r.position.x=0.
	metal.set_shader_parameter("recovery",1. if on else 0.)
	screen.material_override=picture(load("res://art/decals/Online.png" if on else "res://art/decals/Offline.png"))
	alert_glow.mesh.material.set_shader_parameter("tint",Color("#33ffd1") if on else Color("#ff183b"))
