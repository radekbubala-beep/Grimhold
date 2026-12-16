class_name Shots
extends Node3D
## Projectiles. Every peer flies them; only the host resolves hits.

const KINDS := {
	"arrow": {"speed": 46.0, "grav": 8.0, "color": Color("d8ccb0"), "size": Vector3(0.05, 0.05, 0.8)},
	"hotarrow": {"speed": 46.0, "grav": 8.0, "color": Color("ff8a3c"), "size": Vector3(0.06, 0.06, 0.8), "glow": 2.5, "ignite": 6.0},
	"piercer": {"speed": 60.0, "grav": 3.0, "color": Color("f2e2a8"), "size": Vector3(0.07, 0.07, 1.1), "glow": 1.5, "pierce": true},
	"firearrow": {"speed": 46.0, "grav": 8.0, "color": Color("ff8a3c"), "size": Vector3(0.08, 0.08, 0.8), "glow": 3.0, "aoe": 3.5, "burn": 8.0},
	"bolt": {"speed": 34.0, "grav": 0.0, "color": Color("8fb4ff"), "size": Vector3(0.18, 0.18, 0.3), "glow": 3.0},
	"fireball": {"speed": 24.0, "grav": 3.0, "color": Color("ff7a2e"), "size": Vector3(0.4, 0.4, 0.4), "glow": 3.5, "aoe": 2.8, "burn": 5.0},
	"turret": {"speed": 30.0, "grav": 0.0, "color": Color("b48cff"), "size": Vector3(0.12, 0.12, 0.35), "glow": 3.0},
	"bomb": {"speed": 17.0, "grav": 14.0, "color": Color("ff8a3c"), "size": Vector3(0.28, 0.28, 0.28), "glow": 1.5, "aoe": 3.6, "burn": 7.0},
	"ballista": {"speed": 55.0, "grav": 0.0, "color": Color("e0d6bd"), "size": Vector3(0.12, 0.12, 1.6), "pierce": true},
	"bone_arrow": {"speed": 17.0, "grav": 4.0, "color": Color("ffa664"), "size": Vector3(0.042, 0.042, 0.78), "glow": 1.2, "hostile": true},
}

## kind -> [sound, dB, pitch]
const SOUNDS := {"arrow": ["bow", 0.0, 1.0], "firearrow": ["bow", 0.0, 0.85], "hotarrow": ["bow", 0.0, 0.9], "piercer": ["bow", 4.0, 0.75], "bolt": ["bolt", 0.0, 1.0],
	"fireball": ["fireball", 0.0, 1.0], "turret": ["bolt", -3.0, 1.35], "bone_arrow": ["bone_release", 0.0, 1.0],
	"bomb": ["swing", 4.0, 0.8], "ballista": ["bow", 5.0, 0.6]}


const Trail = preload("res://scripts/world/combat_trail.gd")
const BowRig = preload("res://scripts/player/bow_rig.gd")


class Shot:
	extends Node3D
	var kind := ""
	var trail: Trail
	var visual := Node3D.new()
	var offset := Vector3.ZERO
	var vel := Vector3.ZERO
	var by := 0
	var dmg := 0.0
	var life := 4.0
	var through: Array[RID] = []  ## Monsters already pierced.


## Host. by: player id, 0 = construction, -1 = monster.
func fire(kind: String, from: Vector3, dir: Vector3, by: int, dmg: float, speed := 1.0) -> void:
	_spawn.rpc(kind, from, dir, by, dmg, speed)


@rpc("authority", "call_local", "reliable")
func _spawn(kind: String, from: Vector3, dir: Vector3, by: int, dmg: float, speed: float) -> void:
	var d: Dictionary = KINDS[kind]
	var s := Shot.new()
	s.kind = kind
	s.vel = dir * float(d.speed) * speed
	s.by = by
	s.dmg = dmg
	s.position = from
	s.add_child(s.visual)
	var caster: Player = Game.inst.players.get(by) if Game.inst else null
	var spell := kind in ["bolt", "fireball"]
	var arrow := kind in ["arrow", "piercer"]
	if caster and caster._body and (spell or arrow):
		caster._body.projectile(kind)
	if spell:
		var r := 0.15 if kind == "fireball" else 0.075
		var core := Grey.cyl(s.visual, 0.0, r, r * 2.8, Vector3.ZERO, Grey.flat(d.color, 2.0), 6)
		core.rotation.x = PI * 0.5
		Grey.ball(s.visual, r * 0.77, Vector3.ZERO, Grey.flat(Color.WHITE, 1.0))
		s.trail = Trail.new(Color(d.color, 0.73), 0.115)
		s.visual.add_child(s.trail)
		s.trail.top_level = true
	elif arrow:
		var shaft := Node3D.new()
		s.visual.add_child(shaft)
		shaft.position.z = 0.39
		BowRig.fletch(shaft, Grey.flat(d.color, d.get("glow", 0.0)))
	else:
		Grey.box(s, d.size, Vector3.ZERO, Grey.flat(d.color, d.get("glow", 0.0)))
	if kind == "bone_arrow":
		var tip := Grey.cyl(s, 0.0, 0.067, 0.16, Vector3(0,0,-0.45), Grey.flat(Color("efe1ba")), 5)
		tip.rotation.x = -PI * 0.5
		Grey.box(s, Vector3(.12,.024,.15), Vector3(0,0,.32), Grey.flat(Color("9b3836")))
	add_child(s)
	_aim(s)
	var snd: Array = SOUNDS[kind]
	if caster and caster.local and (spell or arrow):
		# Ease the rendered projectile from the weapon onto the eye ray. Physics stays on that ray.
		s.offset = caster.view.launch_origin
		caster.view.launch_origin = Vector3.ZERO
		s.visual.position = s.offset
	else:
		if caster and caster._body:
			var body := caster._body
			if spell and body._focus:
				s.offset = s.to_local(body._focus.global_position)
			elif arrow and body._bow and body._bow.arrow.visible:
				s.offset = s.to_local(body._bow.arrow.to_global(Vector3.FORWARD * BowRig.LENGTH * 0.5))
			s.visual.position = s.offset
		Sfx.at(snd[0], from, snd[1], snd[2])
	if s.trail:
		_trail_sample(s, 0.0)


func _aim(s: Shot) -> void:
	if s.vel.length() > 0.1 and absf(s.vel.normalized().y) < 0.99:
		s.look_at(s.global_position + s.vel)


func _physics_process(delta: float) -> void:
	for c in get_children():
		var s := c as Shot
		var d: Dictionary = KINDS[s.kind]
		s.vel.y -= float(d.grav) * delta
		var next := s.position + s.vel * delta
		var mask := Tuning.L_WORLD | Tuning.L_BUILD | Tuning.L_RES
		mask |= Tuning.L_PLAYER if d.has("hostile") else Tuning.L_ENEMY
		if s.by > 0 and not d.has("hostile"):
			mask |= Tuning.L_WILDLIFE
		var q := PhysicsRayQueryParameters3D.create(s.position, next, mask, s.through)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		s.life -= delta
		if hit:
			if multiplayer.is_server():
				_resolve(s, d, hit)
			if s.trail or s.kind in ["arrow", "piercer"]:
				Game.inst.fx.scatter(hit.position, hit.normal, d.color, s.trail != null)
			else:
				Game.inst.fx.burst(hit.position, d.color, 5)
			if d.has("pierce") and (hit.collider is Enemy or hit.collider is Game.Wildlife.Animal):
				s.through.append(hit.rid)
				s.position = hit.position
			else:
				s.queue_free()
		elif s.life <= 0.0:
			s.queue_free()
		else:
			s.position = next
			_aim(s)
			s.visual.position = s.offset * (1.0 - smoothstep(0.0, 0.12, 4.0 - s.life))
			if s.trail:
				_trail_sample(s, delta)


func _trail_sample(s: Shot, delta: float) -> void:
	var spread := s.global_basis.y * (0.13 if s.kind == "fireball" else 0.063)
	var center := s.visual.global_position
	s.trail.sample(delta, true, center - spread, center + spread)


func _resolve(s: Shot, d: Dictionary, hit: Dictionary) -> void:
	var g := Game.inst
	var p: Player = g.players.get(s.by)
	if d.has("aoe"):
		if s.kind == "fireball" and p and p.perk("embers"):
			g.raid.add_fire_zone(hit.position, 2.8, 4.0, 6.0, s.by)
		g.fx.play.rpc("ring", hit.position, {"r": d.aoe, "c": d.color, "s": "explosion"})
		g.structures.ignite(hit.position, d.aoe)
		if p:
			g.wildlife.blast(hit.position + hit.normal * 0.02, d.aoe, p, s.dmg)
		for e: Enemy in g.raid.within(hit.position, d.aoe):
			e.burn(d.burn, 3.0, s.by)
			e.take(s.dmg, s.by, (e.global_position - hit.position).normalized() * 3.0)
	elif hit.collider is Game.Wildlife.Animal:
		g.wildlife.hit(hit.collider, p, s.dmg)
	elif hit.collider is Enemy:
		var e: Enemy = hit.collider
		var dmg := s.dmg
		if s.kind.ends_with("arrow") or s.kind == "piercer":
			if p and p.perk("weakspot") and hit.position.y - e.global_position.y > float(e.def().height) * 0.72:
				dmg *= 2.0
				g.fx.play.rpc("ring", hit.position, {"r": 0.7, "c": Color("f2e2a8")})
			if p and p.perk("scavenge") and s.kind != "piercer" and randf() < 0.5:
				p.inv.give("arrow", 1, false)
		if s.kind == "bolt" and p and p.perk("shatter") and e.chilled():
			dmg *= 2.0
			g.fx.play.rpc("ring", hit.position, {"r": 0.8, "c": Color("8fd0ff")})
		if d.has("ignite"):
			e.burn(d.ignite, 3.0, s.by)
		e.take(dmg, s.by, s.vel.normalized() * 1.5)
	elif d.has("hostile"):
		if hit.collider is Player:
			hit.collider.hurt(s.dmg, s.position - s.vel)
		elif hit.collider is Structure:
			g.structures.damage(hit.collider, s.dmg)
