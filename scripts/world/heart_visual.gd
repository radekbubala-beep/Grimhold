extends Node3D
## Static masonry, moving jewel and its orbit each use one vertex-coloured mesh.
const SLATE := Color("363346")
const EDGE := Color("635d70")
const IRON := Color("231d32")
const GOLD := Color("cb9049")
const LIGHT := Color("ffda88")
const BRONZE := Color("744022")
const FIRE := Color("a650ff")
const VIOLET := Color("b673ff")
var st := SurfaceTool.new()
var turn := Basis.IDENTITY
var jewel: MeshInstance3D
var orbit: MeshInstance3D
var mat := ShaderMaterial.new()
var lamp: OmniLight3D
var age := 0.0


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color, glow := 0.0) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-14:
		return
	st.set_normal(turn * n.normalized())
	st.set_color(col)
	st.set_uv(Vector2(glow, 0))
	for v: Vector3 in [a,b,c]:
		st.add_vertex(turn * v)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, glow := 0.0) -> void:
	tri(a,b,c,col,glow)
	tri(a,c,d,col,glow)


func polar(r: float, y: float, a: float) -> Vector3:
	return Vector3(r*sin(a), y, r*cos(a))


func band(r: float, y: float, top: float, h: float, col: Color, glow := 0.0, count := 16) -> void:
	for i in count:
		var a := (i-0.5)*TAU/count
		var b := a+TAU/count
		quad(polar(r,y,a), polar(r,y,b), polar(top,h,b), polar(top,h,a), col, glow)


func rod(a: Vector3, b: Vector3, width: float, col: Color, glow := 0.0) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()*width
	var v := axis.cross(u)
	for offset: Vector3 in [u,v,-u,-v]:
		var next := axis.cross(offset)
		quad(a+offset,b+offset,b+next,a+next,col,glow)


func gem(at: Vector3, w: float, h: float, col: Color, glow: float) -> void:
	for i in 5:
		var a := at+polar(w,0,i*TAU/5)
		var b := at+polar(w,0,(i+1)*TAU/5)
		tri(a,b,at+Vector3.UP*h,col,glow)
		tri(b,a,at-Vector3.UP*h,col.darkened(0.25),glow)


func paving() -> void:
	for i in 4:
		turn = Basis(Vector3.UP,i*PI/2)
		for j in 4:
			var x := j*0.625-1.25
			var a := Vector3(x+0.006,0.15,0.006)
			var b := Vector3(x+0.619,0.15,0.006)
			for k in 2:
				var z := Vector3.BACK*k*0.625
				if i < 2:
					quad(a+z,b+z,b+z+Vector3.BACK*0.613,a+z+Vector3.BACK*0.613,SLATE.lightened(0.025*((j+i+k*2)%4)))
			quad(Vector3(x,-0.05,1.25),Vector3(x+0.624,-0.05,1.25),Vector3(x+0.624,0.15,1.25),Vector3(x,0.15,1.25),SLATE)
		for x in [0.0,0.038]:
			rod(Vector3(-1.11+x,0.153,1.11-x),Vector3(1.11-x,0.153,1.11-x),0.012,GOLD)
		for side in [-1,1]:
			var tip := Vector3(1.02,0.155,1.02)
			var mid := Vector3(0.83,0.155,0.83)
			var wing := mid+Vector3(side,0,-side)*0.092
			tri(tip,mid,wing,LIGHT if side==1 else BRONZE)
			tri(mid,wing,Vector3(0.62,0.155,0.62),GOLD)
	turn = Basis.IDENTITY
	band(1.05,0.155,1.01,0.155,GOLD,0,48)
	band(0.91,0.156,0.895,0.156,BRONZE,0,48)
	for i in 32:
		turn = Basis(Vector3.UP,i*TAU/32)
		var peak := Vector3(0,0.16,0.99)
		for side in [-1,1]:
			var end := Vector3(side*0.043,0.16,0.945)
			rod(peak,end,0.009,VIOLET,0.65)
			if i%2==0:
				rod(end,Vector3(0,0.16,0.916),0.009,VIOLET,0.65)
	turn = Basis.IDENTITY


func shrine() -> void:
	paving()
	var layers := [[0.88,0.15],[0.88,0.22,IRON],[0.81,0.29,EDGE],[0.78,0.29,GOLD],
		[0.78,0.33,BRONZE],[0.72,0.36,LIGHT],[0.66,0.42,SLATE],[0.62,0.71,IRON],
		[0.71,0.77,BRONZE],[0.73,0.8,GOLD],[0.73,0.86,SLATE],[0.7,0.89,LIGHT],
		[0.56,0.89,GOLD],[0.46,0.81,IRON],[0.0,0.81,SLATE]]
	for i in range(1,layers.size()):
		var a: Array = layers[i-1]
		var b: Array = layers[i]
		band(a[0],a[1],b[0],b[1],b[2])
	band(0.44,0.82,0.41,0.82,FIRE,1.8,32)
	band(0.29,0.82,0.25,0.82,VIOLET,1.5,32)
	band(0.16,0.82,0,0.86,FIRE,2)
	for i in 16:
		turn = Basis(Vector3.UP,i*TAU/16)
		for side in [-1,1]:
			var knee := Vector3(0.089*side,0.59,0.658)
			rod(Vector3(0.093*side,0.39,0.673),knee,0.018,GOLD)
			rod(knee,Vector3(0,0.715,0.65),0.021,LIGHT)
		gem(Vector3(0,0.526,0.651),0.047,0.107,VIOLET,1.1)
		gem(Vector3(0,0.804,0.728),0.024,0.037,LIGHT,0)
		if i%4==2:
			spire()
	turn = Basis.IDENTITY


func spire() -> void:
	# A swept, ridged blade with a gilded spine and two stepped fins.
	for k in 3:
		var last: Array = []
		for row in [[0.24,0.81,0.14],[0.65,0.75,0.127],[0.94,0.78,0.145],[1.24,0.84,0.093],[1.58,0.79,0.06],[1.92,0.655,0.001]]:
			var w: float = row[2]*(1.0-k*0.23)
			var pos := Vector3(0,0.24+(row[0]-0.24)*(1-k*0.155),row[1]+k*0.077)
			var ring := [pos+Vector3.BACK*w,pos+Vector3.RIGHT*w,pos+Vector3.FORWARD*w,pos+Vector3.LEFT*w]
			if last:
				for j in 4:
					quad(last[j],last[(j+1)%4],ring[(j+1)%4],ring[j],EDGE if j==0 else IRON)
					if j!=2:
						rod(last[j],ring[j],0.017 if k==0 else 0.011,LIGHT if j==0 else GOLD)
			last = ring
		if k==0:
			gem(last[0],0.046,0.108,LIGHT,0.25)
	gem(Vector3(0,0.97,1.015),0.097,0.205,GOLD,0)
	gem(Vector3(0,0.97,1.066),0.071,0.139,FIRE,1.2)
	for j in 12:
		var a := polar(0.79,1.18,0)
		var b := polar(0.79,1.18,PI/2)
		var t := j/12.0
		var u := (j+1)/12.0
		rod(a.lerp(b,t)-Vector3.UP*0.21*sin(PI*t),a.lerp(b,u)-Vector3.UP*0.21*sin(PI*u),0.012,GOLD)
		if j%3==0:
			gem(a.lerp(b,t)-Vector3.UP*0.21*sin(PI*t),0.025,0.034,LIGHT,0.2)


func crystal() -> void:
	# Offset belts split the long amethyst faces into alternating planes.
	var palette := [Color("411581"),Color("9251ea"),Color("6024c7"),Color("b78cfb"),
		Color("3d176f"),Color("8135c8"),Color("55169a"),Color("9d58f6")]
	for i in 8:
		var a := i*TAU/8
		var b := (i+1)*TAU/8
		var bottom := Vector3.DOWN*0.593
		var top := Vector3.UP*0.717
		var left := polar(0.35,-0.116,a)
		var right := polar(0.35,-0.116,b)
		var mid := polar(0.346,0.154,a+TAU/16)
		var next := polar(0.346,0.154,b+TAU/16)
		var cut := polar(0.21,0.398,b)
		var prev := polar(0.21,0.398,a)
		tri(bottom,left,right,palette[(i+4)%8],0.42)
		tri(left,right,mid,palette[(i+1)%8],0.86)
		tri(mid,right,next,palette[(i+6)%8],0.53)
		tri(mid,next,cut,palette[i],0.6)
		tri(mid,cut,prev,palette[(i+3)%8],0.75)
		tri(prev,cut,top,palette[(i+2)%8],0.95)
		if i%2==0:
			rod(bottom,left,0.005,VIOLET,1.1)
			rod(prev,top,0.004,Color("d9bbff"),1.1)
			var center := polar(0.36,0.015,a)
			var crown := polar(0.31,0.251,a)
			var foot := polar(0.273,-0.23,a)
			for side in [-1,1]:
				var elbow := polar(0.359,0.018,a+side*0.24)
				rod(crown,elbow,0.009,LIGHT,0.6)
				rod(elbow,foot,0.009,LIGHT,0.6)
			gem(center,0.036,0.094,Color("f6dcff"),2.0)


func finish() -> MeshInstance3D:
	var mesh := Grey.mesh(self,st.commit(),Vector3.ZERO,mat)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return mesh


func build(live: bool) -> void:
	mat.shader = preload("res://scripts/world/heart.gdshader")
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	shrine()
	finish()
	crystal()
	jewel = finish()
	jewel.position.y = 1.65
	for i in 6:
		turn = Basis(Vector3.UP,i*TAU/6)
		gem(Vector3(0,0.145*cos(i*PI),0.608),0.048,0.125,VIOLET,1.6)
	orbit = finish()
	orbit.position.y = 1.57
	if live:
		lamp = OmniLight3D.new()
		lamp.position.y = 1.32
		lamp.light_color = Color("a450ff")
		lamp.omni_range = 4.5
		add_child(lamp)
		var sparks := GPUParticles3D.new()
		sparks.name = "CurseMotes"
		sparks.amount = 32
		sparks.lifetime = 2.6
		sparks.position.y = 0.8
		sparks.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 4, 2))
		var flow := ParticleProcessMaterial.new()
		flow.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		flow.emission_ring_axis = Vector3.UP
		flow.emission_ring_radius = 0.56
		flow.emission_ring_inner_radius = 0.28
		flow.emission_ring_height = 0.03
		flow.direction = Vector3.UP
		flow.spread = 12.0
		flow.initial_velocity_min = 0.22
		flow.initial_velocity_max = 0.48
		flow.gravity = Vector3(0, 0.06, 0)
		flow.scale_min = 0.012
		flow.scale_max = 0.032
		var fade := Gradient.new()
		fade.set_color(0, Color(0.75, 0.4, 1, 0))
		fade.add_point(0.2, Color(0.75, 0.4, 1, 0.8))
		fade.set_color(2, Color(0.75, 0.4, 1, 0))
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		flow.color_ramp = ramp
		sparks.process_material = flow
		var mote := SphereMesh.new()
		mote.radius = 1.0
		mote.height = 2.0
		mote.radial_segments = 4
		mote.rings = 2
		var mote_mat := Grey.flat_unique(Color(0.8, 0.49, 1, 0.85), 1.6)
		mote_mat.vertex_color_use_as_albedo = true
		mote.material = mote_mat
		sparks.draw_pass_1 = mote
		sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sparks)
	set_process(live)


func _process(delta: float) -> void:
	age += delta
	var t := fmod(age,1.65)
	var pulse := exp(-140.0*(t-0.26)**2)+0.58*exp(-115.0*(t-0.53)**2)
	jewel.position.y = 1.65+0.052*sin(age*1.7)
	jewel.rotation.y = age*0.235
	jewel.scale = Vector3.ONE*(1.0+pulse*0.052)
	orbit.rotation.y = age*0.51
	orbit.position.y = 1.57+0.107*sin(age*2.1)
	mat.set_shader_parameter("beat",pulse)
	lamp.light_energy = 1.4+pulse*1.35
