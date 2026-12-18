extends RefCounted
## A suspended solo day. Only plain Variants are stored. No player Nodes or RPC state.
const VERSION := 1
static var pending := {}


static func path() -> String:
	return "user://day_%s.save" % Settings.profile_mode


static func available() -> bool:
	return FileAccess.file_exists(path())


static func suspend(g: Game) -> bool:
	if Net.online or Net.sandbox or g.phase != Game.Phase.DAY or g._dawn_pending or not g._pending_rewards.is_empty() or available():
		return false
	var p := g.me()
	var roster: Dictionary = Net.players.duplicate(true)
	roster[1].perks = p.perks
	var data := {
		"legacy_core": g.world.legacy_core, "version": VERSION, "seed": Net.match_seed, "roster": roster, "night": g.night,
		"clock": g.clock, "elapsed": g.elapsed, "stats": g.stats, "mastery": g._mastery_gained,
		"directions": g.raid._dirs, "hinted": g._hinted, "next_enemy": g.raid._next,
		"slots": p.inv.box.slots, "gear": p.inv.gear, "quarters": p.inv._quarters,
		"pos": p.position, "yaw": p.yaw, "pitch": p.pitch, "hp": p.hp, "mana": p.mana,
		"stamina": p.stamina, "healing": p.healing_cd, "pieces": [], "boxes": {},
		"production": g.structures.production, "resources": [], "animals": [], "drops": []
	}
	for s: Structure in g.structures.all.values():
		data.pieces.append([s.sid, s.part, s.position, s.rotation.y, s.support, s.hp, s.is_open])
	for sid in g.structures.boxes:
		data.boxes[sid] = g.structures.boxes[sid].slots
	for n in g.world.nodes:
		if not n.alive or n.hp < n.hits():
			data.resources.append([n.rid, n.alive, n.hp, n.weak, n.regrow_night])
	for animal in g.wildlife.herd:
		data.animals.append([animal.id, animal.position, animal.rotation.y, animal.hp, animal.due])
	for d in g.drops.all.values():
		data.drops.append([d.item, d.n, d.position, d.manual])
	var temp := path() + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if not file:
		return false
	file.store_var(data)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(temp, path()) != OK:
		return false
	Settings.save_profile()
	g._settled = true # No end-of-run reward until the resumed run actually ends.
	Net.leave_to_menu()
	return true


static func resume_day() -> bool:
	var file := FileAccess.open(path(), FileAccess.READ)
	if not file:
		return false
	var data: Variant = file.get_var(false)
	file.close()
	if not data is Dictionary or data.get("version") != VERSION or not data.has("roster"):
		return false
	# Retire the obsolete currency in older suspended runs, including reserved costs.
	var stores: Array = data.boxes.values()
	stores.append(data.slots)
	for slots in stores:
		for i in slots.size():
			if slots[i] != null and slots[i].id == "dawn_shard":
				slots[i] = null
	data.drops = data.drops.filter(func(row): return row[0] != "dawn_shard")
	for queue in data.production.values():
		for job in queue.jobs:
			job.cost.erase("dawn_shard")
	pending = data
	Net.leave()
	Net._begin(data.seed, data.roster, 0)
	return true


static func restore(g: Game) -> void:
	var data := pending
	g._set_phase(Game.Phase.DAY, data.clock, data.night, "")
	g.stats = data.stats
	g.elapsed = data.elapsed
	g._mastery_gained = data.mastery
	g.raid._dirs.assign(data.directions)
	g.raid._next = data.next_enemy
	g._hinted = data.hinted
	for entry in data.resources:
		var n: ResNode = g.world.nodes[entry[0]]
		n.hp = entry[2]
		n.regrow_night = -1
		if entry[1]:
			n.set_weak(entry[3])
		else:
			n.alive = false
			n._vis.hide()
			for child in n.get_children():
				if child is CollisionShape3D:
					child.disabled = true
			if n.is_big():
				g.world.nav.set_point_solid(g.world.cell(n.position), false)
	for row in data.animals:
		var animal = g.wildlife.herd[row[0]]
		animal.reset_at(row[1],row[2])
		animal.hp = row[3]
		animal.due = -1
		if animal.hp <= 0:
			animal.collision_layer = 0
			animal.hide()
	var st := g.structures
	for row in data.pieces:
		st._next = row[0] # Preserve gaps left by demolished stations.
		var sid := st.place(row[1],row[2],row[3],row[4])
		var piece: Structure = st.all[sid]
		piece.hp = row[5]
		if row[6]:
			piece.set_open(true)
		if data.boxes.has(sid):
			st.boxes[sid].slots = data.boxes[sid]
	st.production = data.production
	for key: int in st.production:
		st.work_sound(key)
	for row in data.drops:
		g.drops._spawn(g.drops._next, row[0], row[1], row[2], row[3])
		g.drops._next += 1
	var p := g.me()
	p.position = data.pos
	p.yaw = data.yaw
	p.pitch = data.pitch
	p.inv.box.slots = data.slots
	p.inv.gear = data.gear
	p.inv._quarters = data.quarters
	p.inv.push()
	p.restore(data.hp)
	p.mana = data.mana
	p.stamina = data.stamina
	p.healing_cd = data.healing
	pending = {}
	if DirAccess.remove_absolute(path()) != OK:
		push_error("Nie udało się usunąć wykorzystanego zapisu dnia")
