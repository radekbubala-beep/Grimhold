class_name PlayerInventory
extends Node
## Host-owned inventory of one player, mirrored to that player.
## A "box" argument in requests is -1 for the player's own slots or the sid of a chest.

signal updated

var player: Player
var box := ItemBox.new(Tuning.INVENTORY_SLOTS)
var weapon := ""  ## Empty = bare fists.
var armor := "armor_0"
var _armed := false
var _shown_armor := -1


## A run begins with empty hands: tools and the first weapon are made from what lies on the ground.
func starting_kit() -> void:
	weapon = ""
	armor = "armor_0"
	push()


## Ready to fight and build at once (test range, automated tests).
func full_kit() -> void:
	weapon = Items.weapon_line(player.cls) + "_0"
	for id: String in ["axe", "pick", "hammer"]:
		box.add(id, 1)
	box.add("potion_hp", 2)
	match player.cls:
		"archer":
			box.add("arrow", 40)
		"mage":
			box.add("potion_mana", 3)
	push()


## Tools work while carried. The test range can hand them out for free.
func has_tool(id: String) -> bool:
	return (Devtools.on("tools") and (id != "hook" or player.knows("hook"))) or box.count(id) > 0


## Host -> owner.
func push() -> void:
	if not player.offline:
		_sync.rpc_id(player.pid, box.slots, weapon, armor)
	var r := Items.rarity_of(armor)
	if _armed != (weapon != "") or _shown_armor != r:
		_armed = weapon != ""
		_shown_armor = r
		_show_gear.rpc(_armed, r)


## Team mates see whether this player holds a weapon, and the rarity of the armour worn.
@rpc("authority", "call_local", "reliable")
func _show_gear(on: bool, armor_rarity: int) -> void:
	player.show_armed(on)
	player.show_armor(armor_rarity)


@rpc("authority", "call_local", "reliable")
func _sync(slots: Array, w: String, a: String) -> void:
	box.slots = slots
	weapon = w
	armor = a
	updated.emit()


## Host. What does not fit falls to the ground.
func give(id: String, n: int, announce := true) -> void:
	var left := box.add(id, n)
	if left > 0:
		Game.inst.drops.spawn(id, left, player.global_position, true)
	push()
	if announce and left < n and not player.offline:
		_got.rpc_id(player.pid, id, n - left)


@rpc("authority", "call_local", "reliable")
func _got(id: String, n: int) -> void:
	Game.inst.hud.pickup(id, n)


## Own slots plus every chest close enough to feed crafting. Works on both sides.
func sources() -> Array:
	var out: Array = [box]
	for sid: int in Game.inst.structures.boxes:
		var s: Structure = Game.inst.structures.all.get(sid)
		if s and s.position.distance_to(player.global_position) < Recipes.CHEST_RANGE:
			out.append(Game.inst.structures.boxes[sid])
	return out


func station_near(station: String) -> bool:
	if station == "":
		return true
	for s: Structure in Game.inst.structures.all.values():
		if s.def().get("station", "") == station and s.position.distance_to(player.global_position) < Recipes.STATION_RANGE:
			return true
	return false


# --- Requests (owner -> host) -------------------------------------------------------

func _allowed() -> bool:
	if not multiplayer.is_server():
		return false
	var id := multiplayer.get_remote_sender_id()
	return (id == player.pid or id == 0) and not player.downed


func _box(which: int) -> ItemBox:
	if which < 0:
		return box
	var s: Structure = Game.inst.structures.all.get(which)
	if s and s.position.distance_to(player.global_position) < 6.0:
		return Game.inst.structures.boxes.get(which)
	return null


func _after(a: int, b: int) -> void:
	push()
	for sid: int in [a, b]:
		if sid >= 0 and Game.inst.structures.boxes.has(sid):
			Game.inst.structures.push_chest(sid)


@rpc("any_peer", "call_local", "reliable")
func req_move(from_box: int, fi: int, to_box: int, ti: int) -> void:
	if not _allowed():
		return
	var a := _box(from_box)
	var b := _box(to_box)
	if a and b:
		ItemBox.move(a, fi, b, ti)
		_after(from_box, to_box)


## Sends a whole stack to the other side (inventory <-> chest).
@rpc("any_peer", "call_local", "reliable")
func req_transfer(from_box: int, i: int, to_box: int) -> void:
	if not _allowed():
		return
	var a := _box(from_box)
	var b := _box(to_box)
	if a == null or b == null or a == b or i < 0 or i >= a.slots.size() or a.slots[i] == null:
		return
	var left := b.add(a.slots[i].id, a.slots[i].n)
	if left > 0:
		a.slots[i].n = left
	else:
		a.slots[i] = null
	_after(from_box, to_box)


@rpc("any_peer", "call_local", "reliable")
func req_drop(i: int) -> void:
	if not _allowed() or i < 0 or i >= box.slots.size() or box.slots[i] == null:
		return
	var s: Dictionary = box.slots[i]
	box.slots[i] = null
	var ahead := Basis(Vector3.UP, player.yaw) * Vector3.FORWARD * 1.5
	Game.inst.drops.spawn(s.id, s.n, player.global_position + ahead, true)
	push()


## Right click: equip gear or consume.
@rpc("any_peer", "call_local", "reliable")
func req_use(i: int) -> void:
	if not _allowed() or i < 0 or i >= box.slots.size() or box.slots[i] == null:
		return
	_use(i)


@rpc("any_peer", "call_local", "reliable")
func req_quick(id: String) -> void:
	if not _allowed():
		return
	for i in box.slots.size():
		if box.slots[i] != null and box.slots[i].id == id:
			_use(i)
			return
	Game.inst.toast_to(player.pid, "Brak: " + Items.get_name_of(id))


func _use(i: int) -> void:
	var id: String = box.slots[i].id
	var d: Dictionary = Items.DB[id]
	match str(d.kind):
		"weapon":
			if d.cls != player.cls:
				Game.inst.toast_to(player.pid, "Tej broni używa: " + Classes.DB[d.cls].name)
				return
			box.slots[i] = {"id": weapon, "n": 1} if weapon != "" else null
			weapon = id
		"armor":
			box.slots[i] = {"id": armor, "n": 1}
			armor = id
		"use":
			if d.has("recall"):
				var heart := Game.inst.structures.heart()
				if heart == null:
					Game.inst.toast_to(player.pid, "Najpierw umieść artefakt")
					return
				_recall.rpc_id(player.pid, Game.inst.structures.spot_by(heart))
			if d.has("heal"):
				if player.hp >= player.max_hp:
					Game.inst.toast_to(player.pid, "Masz pełne życie")
					return
				player.heal(d.heal)
			if not d.has("recall"):
				_drank.rpc_id(player.pid)
			if d.has("mana"):
				_mana_up.rpc_id(player.pid, float(d.mana))
			if d.has("vigor"):
				_vigor.rpc_id(player.pid)
			box.slots[i].n -= 1
			if box.slots[i].n <= 0:
				box.slots[i] = null
		_:
			return
	push()


@rpc("authority", "call_local", "reliable")
func _drank() -> void:
	Sfx.play("potion")


@rpc("authority", "call_local", "reliable")
func _recall(to: Vector3) -> void:
	player.teleport(to)
	Sfx.play("nova")


@rpc("authority", "call_local", "reliable")
func _mana_up(amount: float) -> void:
	player.mana = minf(player.max_mana, player.mana + amount)


@rpc("authority", "call_local", "reliable")
func _vigor() -> void:
	player.stamina = 100.0
	player.mana = player.max_mana


@rpc("any_peer", "call_local", "reliable")
func req_craft(id: String) -> void:
	if not _allowed():
		return
	var r := Recipes.find(id)
	if r.is_empty() or Items.DB[id].get("cls", player.cls) != player.cls or (r.has("node") and not player.knows(r.node)):
		return
	var src := sources()
	if not station_near(r.station) or not ItemBox.can_pay(src, r.cost):
		Game.inst.toast_to(player.pid, "Nie można teraz tego wytworzyć")
		return
	ItemBox.pay(src, r.cost)
	if Items.DB[id].kind == "weapon" and weapon == "":
		# The first weapon goes straight to the hand.
		weapon = id
		push()
		_got.rpc_id(player.pid, id, 1)
	else:
		give(r.id, r.n)
	for sid: int in Game.inst.structures.boxes:
		if Game.inst.structures.boxes[sid] in src:
			Game.inst.structures.push_chest(sid)
