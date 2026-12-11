class_name Grey
## Greybox helpers: cached materials and primitive meshes.

const GRID_CODE := "
shader_type spatial;
uniform vec3 base : source_color = vec3(0.4);
uniform float cell = 1.0;
uniform bool local_space = false;
uniform float strength = 0.35;
varying vec3 gp;
varying vec3 gn;
void vertex() {
	gp = local_space ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gn = local_space ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
float grid(vec2 p) {
	vec2 q = p / cell;
	vec2 w = fwidth(q);
	vec2 a = abs(fract(q - 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(w * 0.4, w * 1.4, a);
	return max(l.x, l.y) * (1.0 - clamp(max(w.x, w.y) * 4.0, 0.0, 1.0));
}
void fragment() {
	vec3 n = abs(gn);
	vec2 p = n.y > 0.6 ? gp.xz : (n.x > n.z ? gp.zy : gp.xy);
	ALBEDO = base * (1.0 - grid(p) * strength);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"

static var _shader: Shader
static var _mats := {}


static func grid(color: Color, local_space := false, cell := 1.0) -> ShaderMaterial:
	var key := "g%s%s%s" % [color.to_html(), local_space, cell]
	if not _mats.has(key):
		if _shader == null:
			_shader = Shader.new()
			_shader.code = GRID_CODE
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("base", color)
		m.set_shader_parameter("cell", cell)
		m.set_shader_parameter("local_space", local_space)
		_mats[key] = m
	return _mats[key]


static func flat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "f%s%s" % [color.to_html(), glow]
	if not _mats.has(key):
		_mats[key] = flat_unique(color, glow)
	return _mats[key]


## Not cached: safe to animate.
static func flat_unique(color: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	m.metallic_specular = 0.15
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(color, 1.0)
		m.emission_energy_multiplier = glow
	return m


static func mesh(parent: Node, m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return mesh(parent, m, pos, mat)


static func cyl(parent: Node, top: float, bottom: float, h: float, pos: Vector3, mat: Material, sides := 8) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	return mesh(parent, m, pos, mat)


static func ball(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	return mesh(parent, m, pos, mat)


static func capsule(parent: Node, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 14
	m.rings = 4
	return mesh(parent, m, pos, mat)


static func col_box(body: CollisionObject3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return col(body, s, pos)


static func col_cyl(body: CollisionObject3D, r: float, h: float, pos: Vector3) -> CollisionShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return col(body, s, pos)


static func col_capsule(body: CollisionObject3D, r: float, h: float, pos: Vector3) -> CollisionShape3D:
	var s := CapsuleShape3D.new()
	s.radius = r
	s.height = h
	return col(body, s, pos)


static func col(body: CollisionObject3D, s: Shape3D, pos: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = pos
	body.add_child(c)
	return c
