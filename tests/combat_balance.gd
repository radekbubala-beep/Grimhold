extends "res://tests/smoke.gd"


func _run() -> void:
	for cls: String in ["warrior", "archer", "mage"]:
		var g := await start(cls, [])
		var p := g.me()
		p.restore(10.0)
		var count := p.inv.box.count("potion_hp")
		p.inv.req_quick("potion_hp")
		p.inv.req_quick("potion_hp")
		ok(p.hp == 45 and p.inv.box.count("potion_hp") == count - 1, cls + " healing lock")
		p.healing_cd = 0.01
		await frames(3)
		p.inv.req_quick("potion_hp")
		ok(p.hp == 80, cls + " healing ready")
		var near := await _dummy(g, p, 1.1)
		var far := await _dummy(g, p, 2.0)
		for tier in Items.TIERS:
			p.inv.gear.main = Items.weapon_line(cls) + "_" + str(tier)
			for slot in Items.ARMOR_SLOTS:
				p.inv.gear[slot] = Items.armor_id(cls, slot, tier)
			p.inv.push()
			p.restore(p.max_hp)
			p.hurt(Bestiary.DB.ghoul.dmg, near.global_position)
			var loss := (p.max_hp - p.hp) / p.max_hp
			ok(loss > 0.07 and loss < 0.30, cls + " incoming " + str(loss))
			var damage: float
			if cls == "warrior":
				var before := near.hp
				p.act.req_melee(p.aim_dir())
				damage = before - near.hp
				ok(far.hp == far.max_hp, "single target")
			else:
				p.act.req_shot("arrow" if cls == "archer" else "bolt", p.eye(), p.aim_dir(), 1.0)
				damage = g.shots.get_child(-1).dmg
			for kind in ["ghoul", "spitter"]:
				var hits := ceili(Bestiary.hp_for(kind, 1) / damage)
				ok(hits >= 2 and hits <= 4, "%s %d vs %s: %d" % [cls, tier, kind, hits])
	var ghoul: Dictionary = Bestiary.DB.ghoul
	for wall in ["wall", "wall_stone"]:
		var blows := ceili(Parts.DB[wall].hp / (ghoul.dmg * ghoul.build_mult))
		ok(blows == (12 if wall == "wall" else 32), wall)
	print("RESULT %d checks, %d failed" % [_checks, _fails])
	get_tree().quit(1 if _fails else 0)
