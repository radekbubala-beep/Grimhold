extends Node3D
## Rigid, articulated meshes. Bake the coloured facets once per species and joint.
const BONE := "e7d4a3"
const DARK := "211d29"
const HIDE := "56372e"
const RIM := "bd8749"
const IRON := "404153"

static var parts := {}
var joints := {}
var kind: String
var skin: String
var cloth: String
var heavy: bool
var body: StandardMaterial3D
var eyes: StandardMaterial3D
var surface: SurfaceTool
var joint: MeshInstance3D
var cache_key: String
var gait := 0.0
var clock := 0.0


func _finish() -> void:
	if surface:
		surface.generate_normals()
		parts[cache_key] = surface.commit()
		joint.mesh = parts[cache_key]
		surface = null


func _part(id: String, parent: String, pos: Vector3) -> void:
	_finish()
	cache_key = kind + "/" + id
	var pivot: Node3D = self if parent == "" else joints[parent]
	joint = Grey.mesh(pivot, parts.get(cache_key), pos, eyes if id == "eyes" else body)
	joints[id] = joint
	if not joint.mesh:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func _tri(a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)


# Tapered cross sections, with an optional flattened second axis.
func _rod(a: Vector3, b: Vector3, r: float, t: float, color: String, depth := 1.0, sides := 8, caps := true) -> void:
	if not surface:
		return
	surface.set_color(Color(color))
	var axis := (b - a).normalized()
	var z := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.95 else Vector3.FORWARD).normalized()
	var x := z.cross(axis)
	var prev := x
	for i in range(1, sides + 1):
		var angle := TAU * i / sides
		var point := x * cos(angle) + z * sin(angle) * depth
		var p := a + prev * r
		var q := a + point * r
		var u := b + prev * t
		var v := b + point * t
		_tri(p, q, u)
		_tri(q, v, u)
		if caps:
			_tri(a, q, p)
			_tri(b, u, v)
		prev = point


func _oval(p: Vector3, size: Vector3, color: String) -> void:
	if not surface:
		return
	for i in 5:
		var a := PI * (i / 5.0 - 0.5)
		var b := a + PI / 5
		_rod(p + Vector3.UP * sin(a) * size.y, p + Vector3.UP * sin(b) * size.y,
			maxf(0.001, cos(a) * size.x), maxf(0.001, cos(b) * size.x), color, size.z / size.x, 10, false)


func build(k: String, mat: StandardMaterial3D, glow: StandardMaterial3D, seed_id: int) -> void:
	kind = k
	body = mat
	eyes = glow
	clock = seed_id * 2.4
	heavy = k in ["brute", "boss"]
	skin = Bestiary.DB[k].color.to_html(false)
	cloth = {"boss":"532c55", "brute":"813e32", "ghoul":"56405d", "spitter":"295259"}.get(k, DARK)
	if k == "stalker":
		_wolf()
	else:
		scale = Vector3.ONE * (2.12 if k == "boss" else (1.32 if heavy else 1.0))
		_humanoid()
	_finish()


func _humanoid() -> void:
	var skeleton := kind == "spitter"
	var width := 0.37 if heavy else 0.23
	_part("chest", "", Vector3(0,.82,0))
	if skeleton:
		_rod(Vector3(0,0,.03),Vector3(0,.65,.03),.05,.036,"b29b77")
		_oval(Vector3.ZERO,Vector3(.17,.1,.11),BONE)
		for i in 4:
			var y := .26 + .068*i
			var w := .145 + .022*i
			for s: float in [-1,1]:
				_rod(Vector3(0,y,.045),Vector3(s*w,y,0),.026,.027,BONE)
				_rod(Vector3(s*w,y,0),Vector3(0,y-.045,-.12),.027,.018,BONE)
		_rod(Vector3(0,.2,-.12),Vector3(0,.51,-.12),.021,.031,BONE)
		_rod(Vector3(-.14,.14,.12),Vector3(.23,.66,.17),.085,.095,HIDE)
		for i in 4:
			_rod(Vector3(.18+i*.03,.64,.17),Vector3(.27+i*.035,.78+.03*(i%2),.17),.014,.018,RIM)
	else:
		_rod(Vector3.ZERO,Vector3(0,.48,-.07),width*.65,width*1.21,skin,.72,12)
		_oval(Vector3(0,.49,-.07),Vector3(width*1.22,.19,width*.85),skin)
		for s: float in [-1,1]:
			for i in 3:
				_rod(Vector3(s*.018,.21+i*.067,-.192-i*.025),Vector3(s*width*.72,.26+i*.067,-.168),.012,.024,"423242" if heavy else "899675")
		if heavy:
			for s: float in [-1,1]:
				_rod(Vector3(s*width,.54,-.265),Vector3(-s*.23,.08,-.17),.054,.05,HIDE)
			_oval(Vector3(0,.38,-.31),Vector3(.135,.15,.06),RIM)
			_oval(Vector3(0,.38,-.35),Vector3(.095,.115,.05),IRON)
	_rod(Vector3(0,.47,-.05),Vector3(0,.7,-.14),.125,.09,skin)
	_rod(Vector3(0,.48,-.065),Vector3(0,.6,-.085),width*1.22,width*.8,cloth,.86)
	_rod(Vector3(0,.575,-.08),Vector3(0,.63,-.09),width*.93,width*.8,cloth)
	for i in 9:
		var a := TAU*i/9
		var d := Vector3(sin(a),0,cos(a)*.8)
		_rod(d*width*.67,d*width*.94 - Vector3(0,.16+.048*(i%3),0),width*.37,.009,cloth if i%2 else HIDE)
	_rod(Vector3.ZERO,Vector3(0,.095,0),width*.85,width*.77,HIDE,.88)
	_oval(Vector3(0,.045,-width*.72),Vector3(.066,.055,.024),RIM)
	if kind == "boss":
		_part("sigil","chest",Vector3(0,.375,-.41))
		joint.material_override = eyes
		_rod(Vector3(0,-.116,0),Vector3.ZERO,.004,.064,"ffffff",.62,4)
		_rod(Vector3.ZERO,Vector3(0,.116,0),.064,.004,"ffffff",.62,4)
	_face()
	for s: int in [-1,1]:
		var suffix := str(s)
		_part("leg"+suffix,"",Vector3(s*width*.54,.82,0))
		var r := .045 if skeleton else width*.42
		_rod(Vector3.ZERO,Vector3(0,-.38,-.055),r,r*.76,skin)
		_oval(Vector3(0,-.38,-.055),Vector3(r,r,r),skin)
		_part("shin"+suffix,"leg"+suffix,Vector3(0,-.38,-.055))
		_rod(Vector3.ZERO,Vector3(0,-.36,.055),r*.85,r*.6,skin)
		_rod(Vector3(0,-.36,.055),Vector3(0,-.17,.03),r*.84,r*1.02,HIDE)
		_rod(Vector3(0,-.19,.03),Vector3(0,-.155,.03),r*1.11,r*1.06,RIM)
		_oval(Vector3(0,-.365,-.015),Vector3(maxf(.075,r),.076,.158),HIDE if skeleton or heavy else skin)
		if skeleton:
			_archer_arm(s)
		else:
			_arm(s,width)


func _face() -> void:
	var skull := kind == "spitter"
	var size := 1.24 if heavy else 1.0
	_part("head","chest",Vector3(0,.71,-.13 if skull else -.24))
	joint.scale = Vector3.ONE * size
	_oval(Vector3(0,.052,0),Vector3(.19,.198,.177),skin)
	_oval(Vector3(0,-.045,-.06),Vector3(.144,.106,.133),skin)
	_oval(Vector3(0,-.101,-.113),Vector3(.121,.057,.089),DARK)
	if skull:
		_rod(Vector3(0,-.064,-.19),Vector3(0,-.002,-.19),.033,.004,DARK,.5)
	else:
		_rod(Vector3(0,-.047,-.2),Vector3(0,.04,-.16),.042,.022,skin)
	for s: float in [-1,1]:
		_oval(Vector3(s*.077,.026,-.156),Vector3(.068,.056,.031),DARK)
		_rod(Vector3(s*.017,.055,-.184),Vector3(s*.158,.098,-.11),.031,.044,skin)
		_rod(Vector3(s*.11,-.03,-.138),Vector3(s*.165,.006,-.08),.035,.04,skin)
		if heavy:
			var end := Vector3(s*.36,.2,.04)
			_rod(Vector3(s*.14,.09,0),end,.098,.061,"a68964")
			_rod(end,Vector3(s*.36,.51,-.06) if kind == "boss" else Vector3(s*.4,.39,-.06),.064,.004,BONE)
			_rod(Vector3(s*.15,.1,0),Vector3(s*.22,.14,.012),.103,.092,RIM)
			if kind == "boss":
				_rod(end,Vector3(s*.53,.49,.11),.044,.002,BONE)
		elif not skull:
			_rod(Vector3(s*.15,0,0),Vector3(s*.31,.11,.08),.067,.003,skin,.6)
	for i in 7:
		var x := (i-3)*.028
		_rod(Vector3(x,-.073,-.195+absf(x)*.24),Vector3(x,-.107,-.195+absf(x)*.24),.014,.012 if skull else .003,BONE,1,5)
	if kind == "boss":
		_rod(Vector3(0,.139,0),Vector3(0,.181,0),.195,.191,RIM)
		for i in range(-2,3):
			var root_pos := Vector3(i*.077,.158,-.16+absi(i)*.041)
			_rod(root_pos,root_pos+Vector3(i*.041,.248-absi(i)*.048,.043),.047,.002,RIM,.74,5)
		for i in range(-3,4):
			var root_pos := Vector3(i*.051,-.097,-.08+absi(i)*.021)
			_rod(root_pos,root_pos+Vector3(i*.023,-.235+absi(i)*.039,-.068),.058,.002,DARK)
	elif not skull:
		for i in 5:
			var x := (i-2)*.059
			_rod(Vector3(x,.165,.025),Vector3(x,.29-absf(x)*.48,.185),.063,.004,IRON if heavy else "35433c")
	_part("eyes","head",Vector3.ZERO)
	for s: float in [-1,1]:
		_oval(Vector3(s*.077,.022,-.186),Vector3(.032,.023,.016),"ffffff")
	if kind == "boss":
		_oval(Vector3(0,.142,-.158),Vector3(.024,.043,.017),"ffffff")
	_part("jaw","head",Vector3(0,-.07,-.04))
	_oval(Vector3(0,-.067,-.061),Vector3(.118,.05,.106),skin)
	for s: float in [-1,1]:
		_rod(Vector3(s*.088,-.07,-.131),Vector3(s*.096,.045 if heavy else -.02,-.16),.023,.004,BONE)


func _arm(s: int, width: float) -> void:
	var id := str(s)
	var r := .15 if heavy else .08
	_part("arm"+id,"chest",Vector3(s*width,.49,-.07))
	_rod(Vector3.ZERO,Vector3(s*.09,-.39,.06),r,r*.71,skin)
	_oval(Vector3.ZERO,Vector3(r*1.35,r*1.23,r*1.4),IRON if heavy else skin)
	if heavy:
		_rod(Vector3.ZERO,Vector3(0,.04,0),.216,.223,RIM)
		for i in 3:
			_rod(Vector3(s*.11,.12,(i-1)*.107),Vector3(s*.24,.31,(i-1)*.16),.055,.003,BONE)
	_part("hand"+id,"arm"+id,Vector3(s*.09,-.39,.06))
	_rod(Vector3.ZERO,Vector3(0,-.33,0),r*1.06,r*.72,skin)
	_rod(Vector3(0,-.08,0),Vector3(0,-.29,0),r*1.16,r*.95,IRON if heavy else HIDE)
	for y: float in [-.1,-.25]:
		_rod(Vector3(0,y,0),Vector3(0,y-.029,0),r*1.18,r*1.17,RIM if heavy else "ab9674")
	_oval(Vector3(0,-.39,0),Vector3(r*1.09,r*1.24,r),skin)
	for i in 4:
		var p := Vector3((i-1.5)*(.066 if heavy else .043),-.50 if heavy else -.43,0)
		_rod(p,p+Vector3(0,-.146,-.066),.034 if heavy else .024,.004,BONE)


func _archer_arm(s: int) -> void:
	var id := str(s)
	_part("arm"+id,"chest",Vector3(s*.219,.49,0))
	_oval(Vector3.ZERO,Vector3(.092,.084,.085),cloth)
	_rod(Vector3.ZERO,Vector3(0,0,-.34),.043,.031,BONE)
	_part("hand"+id,"arm"+id,Vector3(0,0,-.34))
	_oval(Vector3.ZERO,Vector3(.051,.05,.05),BONE)
	_rod(Vector3.ZERO,Vector3(0,0,-.32),.036,.025,BONE)
	_rod(Vector3(0,0,-.12),Vector3(0,0,-.26),.046,.041,HIDE)
	_oval(Vector3(0,0,-.32),Vector3(.058,.071,.061),BONE)
	if s == 1:
		_part("bow","hand1",Vector3(0,0,-.32))
		for sign_y: int in [-1,1]:
			var p := Vector3(0,.37*sign_y,.038)
			var q := Vector3(0,.62*sign_y,.18)
			_rod(Vector3.ZERO,p,.032,.024,"986039")
			_rod(p,q,.024,.014,"c78d50")
			_rod(q,q+Vector3(0,.055*sign_y,-.009),.021,.012,RIM)
		for sign_y: int in [-1,1]:
			_part("string"+str(sign_y),"bow",Vector3(0,.62*sign_y,.18))
			_rod(Vector3.ZERO,Vector3(0,-.62*sign_y,0),.005,.005,"ede1bc",1,4)
		_part("arrow","bow",Vector3.ZERO)
		_rod(Vector3.ZERO,Vector3(0,0,-.82),.012,.012,BONE)
		_rod(Vector3(0,0,-.82),Vector3(0,0,-.93),.04,.002,IRON,1,4)


func _wolf() -> void:
	var fur := "373443"
	var light := "afa69b"
	_part("chest","",Vector3(0,.71,0))
	_rod(Vector3(0,0,.49),Vector3(0,.055,-.37),.208,.286,skin,1.14,10)
	_oval(Vector3(0,.01,.4),Vector3(.23,.24,.25),skin)
	_rod(Vector3(0,.02,-.26),Vector3(0,.26,-.59),.315,.195,fur)
	_oval(Vector3(0,-.015,-.436),Vector3(.206,.25,.19),light)
	for i in 5:
		var p := Vector3(0,.34-i*.034,-.48+i*.13)
		_rod(p,p+Vector3(0,.092,.225),.127-i*.012,.004,fur)
	for s: float in [-1,1]:
		for i in 3:
			var p := Vector3(s*.21,.19-i*.105,-.41)
			_rod(p,p+Vector3(s*.123,-.115,.21),.12,.003,skin if i==1 else fur)
	_part("tail","chest",Vector3(0,.056,.48))
	_rod(Vector3.ZERO,Vector3(0,-.14,.36),.076,.125,fur)
	_rod(Vector3(0,-.14,.36),Vector3(0,-.27,.55),.125,.079,skin)
	_rod(Vector3(0,-.27,.55),Vector3(0,-.28,.71),.079,.004,light)
	_part("head","chest",Vector3(0,.244,-.618))
	_oval(Vector3.ZERO,Vector3(.225,.216,.233),skin)
	_rod(Vector3(0,-.027,-.116),Vector3(0,-.072,-.398),.14,.083,light,.68)
	_oval(Vector3(0,-.052,-.393),Vector3(.089,.057,.058),DARK)
	for s: float in [-1,1]:
		_rod(Vector3(s*.126,.1,.036),Vector3(s*.194,.354,.065),.103,.004,fur,.67,5)
		_rod(Vector3(s*.135,.157,-.012),Vector3(s*.187,.307,.029),.053,.003,"96655e",.36,5)
		_rod(Vector3(s*.148,-.031,-.072),Vector3(s*.29,-.167,.057),.111,.004,light)
		_rod(Vector3(s*.039,.043,-.195),Vector3(s*.187,.098,-.095),.045,.061,fur)
		_rod(Vector3(s*.067,-.109,-.323),Vector3(s*.077,-.195,-.329),.022,.003,BONE)
	_part("eyes","head",Vector3.ZERO)
	for s: float in [-1,1]:
		_oval(Vector3(s*.097,.022,-.197),Vector3(.041,.024,.021),"ffffff")
	_part("jaw","head",Vector3(0,-.091,-.08))
	_rod(Vector3.ZERO,Vector3(0,-.066,-.275),.105,.068,light,.56)
	_rod(Vector3(0,.03,0),Vector3(0,-.025,-.278),.09,.066,DARK,.38)
	for i in 4:
		var s := -1 if i%2 else 1
		var knee := .104 if i<2 else -.131
		_part("leg"+str(i),"",Vector3(s*.167,.717,-.33 if i<2 else .399))
		_rod(Vector3.ZERO,Vector3(0,-.32,knee),.126 if i<2 else .158,.075,skin,1.2)
		_part("shin"+str(i),"leg"+str(i),Vector3(0,-.32,knee))
		var ankle := Vector3(0,-.19,-knee)
		_rod(Vector3.ZERO,ankle,.079,.047,skin)
		_rod(ankle,Vector3(0,-.33,-knee),.052,.049,fur)
		_oval(Vector3(0,-.335,-knee-.042),Vector3(.075,.067,.117),fur)


func _draw(draw: float, release: float) -> void:
	var arm: Node3D = joints.arm1
	arm.rotation = Vector3(-.87+.93*maxf(draw,release),.17-.26*maxf(draw,release),0)
	var bow: Node3D = joints.bow
	bow.basis = arm.basis.inverse() * Basis(Vector3.BACK,.36-.26*draw)
	var extension := .38*draw
	var nock := Vector3(-.018,0,.18+extension)
	for i: int in [-1,1]:
		var line: Node3D = joints["string"+str(i)]
		line.rotation.x = -i*atan2(extension,.62)
		line.scale.y = sqrt(1.0+pow(extension/.62,2))
	joints.arrow.position = nock
	joints.arrow.visible = draw > .05 and release == 0
	var target: Vector3 = arm.transform * joints.hand1.transform * bow.transform * nock
	target += Vector3(-.15,.025,.13)*release
	var back: Node3D = joints["arm-1"]
	var hand: Node3D = joints["hand-1"]
	var delta := target - back.position
	var direction := delta.normalized()
	var bend := Vector3(-1,-.65+draw*.81,.38).slide(direction).normalized()
	var elbow := delta*.5 + bend*sqrt(maxf(.001,.34*.34-delta.length_squared()*.25))
	back.basis = Basis.looking_at(elbow)
	hand.basis = back.basis.inverse()*Basis.looking_at(delta-elbow)
	hand.scale.z = (delta-elbow).length()/.32


func pose(dt: float, phase: float, speed: float, wind: float, hit: float, stunned: bool) -> void:
	clock += dt
	gait = move_toward(gait,0.0 if stunned else speed,dt*9.0)
	var wolf := kind == "stalker"
	var wave := sin(phase)*gait
	var breath := sin(clock*2.7)*.016
	var chest: Node3D = joints.chest
	chest.position.y = (.71 if wolf else .82)+breath-absf(wave)*.04
	chest.rotation = Vector3(breath + (.16 if stunned else 0.0),wave*.105,wave*.042)
	joints.head.rotation.x = breath*2 - .24*wind + .19*hit + (.15 if kind == "ghoul" else 0.0)
	joints.jaw.rotation.x = -.07-breath*2-.39*wind
	if wolf:
		joints.tail.rotation = Vector3(.19*wave,.23*sin(clock*4),0)
		chest.position.y += -.14*wind+.095*hit
		position.z = .1*wind-.26*hit
		joints.head.rotation.x = .18*wind-.21*hit
	else:
		chest.rotation.x += (.29*wind-.44*hit if heavy else -.18+.27*wind-.19*hit)
		if kind == "spitter":
			chest.rotation.x = breath
			_draw(wind,hit)
	for i in (4 if wolf else 2):
		var s := -1 if i%2 else 1
		var id := str(i if wolf else s)
		var step := phase + (PI if s<0 else 0.0) + (2.24 if i>=2 else 0.0)
		var swing := sin(step)*gait
		var flex := maxf(0,cos(step))*gait
		var leg: Node3D = joints["leg"+id]
		leg.position.y = (.717 if wolf else .82) - (.107 if wolf else .086)*swing*swing
		leg.rotation.x = (.63 if wolf else .48)*swing+.28*flex
		joints["shin"+id].rotation.x = -.61*flex
		if wolf:
			leg.rotation.x += (.67 if i<2 else -.45)*hit
		elif kind != "spitter":
			var power := 1.0 if heavy or s>0 else .22
			joints["arm"+id].rotation = Vector3(.12-.37*swing+power*(2.08*wind+1.57*hit),0,s*(.14+.24*wind-.13*hit))
			joints["hand"+id].rotation.x = (.48 if heavy else .84) + .47*wind-.39*hit
