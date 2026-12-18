class_name PlayerInventory
extends Node
## Host-owned inventory of one player, mirrored to that player.
## A "box" argument in requests is -1 for the player's own slots or the sid of a chest.

signal updated

## The "box" of the worn equipment in move requests; its slot indices follow Items.GEAR_SLOTS.
const GEAR := -2

var player: Player
var box := ItemBox.new(Tuning.INVENTORY_SLOTS)
## What is worn: Items.GEAR_SLOTS -> item id, "" for an empty slot. Empty hands = bare fists.
var gear := {}
var _shown := []
var _quarters := {"axe": 0, "pick": 0}


## Preserve fractional work across hits and targets without rounding weak hits separately.
func iron_damage(tool: String, damage: int) -> int:
	var work: int = _quarters[tool] + damage
	_quarters[tool] = work % 4
	return damage + (work >> 2)


func _init() -> void:
	for slot: String in Items.GEAR_SLOTS:
		gear[slot] = ""


## The weapon in the right (main) hand and in the left hand.
func main() -> String:
	return gear.main


func off() -> String:
	return gear.off


## A run begins with empty hands: tools and the first weapon are made from what lies on the ground.
func starting_kit() -> void:
	for slot: String in gear:
		gear[slot] = ""
	push()


## Ready to fight and build at once (test range, automated tests). The warrior gets the sword and the shield.
func full_kit() -> void:
	gear.main = Items.weapon_line(player.cls) + "_0"
	if player.cls == "warrior" and gear.off == "":
		gear.off = "shield_0"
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
	return (Devtools.on("tools") and (id != "hook" or player.knows("hook"))) or box.count(id) > 0 or improved(id)


func improved(tool: String) -> bool:
	return tool in Items.IRON_TOOLS and box.count("iron_" + tool) > 0


func appearance() -> Dictionary:
	var look := gear.duplicate()
	for tool: String in Items.IRON_TOOLS:
		look[tool] = improved(tool)
	return look


# --- What the gear gives -----------------------------------------------------------------

## Part of every blow the worn armour stops.
func armor_cut() -> float:
	var cut := 0.0
	for slot: String in Items.ARMOR_SLOTS:
		if gear[slot] != "":
			cut += float(Items.DB[gear[slot]].armor)
	return cut


func armor_hp() -> int:
	var hp := 0
	for slot: String in Items.ARMOR_SLOTS:
		if gear[slot] != "":
			hp += int(Items.DB[gear[slot]].hp)
	return hp


## The armour badge shows the chest piece (0, plain clothes, without one).
func badge_rarity() -> int:
	return Items.rarity_of(gear.chest) if gear.chest != "" else 0


## A shield in the left hand: a block stops more and the shield perks work.
func has_shield() -> bool:
	return Items.line_of(gear.off) == "shield"


## Two weapons: swings alternate between the hands.
func dual() -> bool:
	return gear.main != "" and Items.line_of(gear.off) in Items.hands_of(player.cls).main


## Can this item be worn in this slot by this player's class?
func fits(id: String, slot: String) -> bool:
	var d: Dictionary = Items.DB.get(id, {})
	match str(d.get("kind", "")):
		"armor":
			return d.slot == slot and d.cls == player.cls
		"weapon":
			if d.cls != player.cls or slot not in ["main", "off"]:
				return false
			if slot == "off":
				return d.hand != "two" and d.line in Items.hands_of(player.cls).off
			return d.line in Items.hands_of(player.cls).main
	return false


## Where a right click puts a weapon or a piece of armour; "" when this class cannot wear it.
## A one-handed weapon that also fits the left hand goes there when the right one is busy and the left one free.
func slot_for(id: String) -> String:
	var d: Dictionary = Items.DB.get(id, {})
	if d.get("kind", "") == "armor":
		return d.slot if fits(id, d.slot) else ""
	if fits(id, "main") and fits(id, "off"):
		var main_free: bool = gear.main == "" or Items.DB[gear.main].hand == "two"
		return "off" if not main_free and gear.off == "" else "main"
	if fits(id, "main"):
		return "main"
	return "off" if fits(id, "off") else ""


## Host -> owner, and the rest of the team sees the hands, the armour badge and the health that armour gives.
func push() -> void:
	if not player.offline:
		_sync.rpc_id(player.pid, box.slots, gear)
	var hp := float(player.info().hp + armor_hp())
	var look := appearance()
	var now := [look, hp]
	if now != _shown:
		_shown = now
		_show_gear.rpc(look, hp)
		if player.hp > hp:
			player.restore(hp)


@rpc("authority", "call_local", "reliable")
func _show_gear(look: Dictionary, hp: float) -> void:
	player.max_hp = hp
	player.show_hands(Items.line_of(look.main), Items.line_of(look.off))
	player.show_armor(Items.rarity_of(look.chest))
	if player._body:
		player._body.dress(look)


@rpc("authority", "call_local", "reliable")
func _sync(slots: Array, worn: Dictionary) -> void:
	box.slots = slots
	gear = worn
	updated.emit()


## Host: wears the item at src[i] in the slot. What the slot held goes back to src[i]; a two-handed weapon also sends
## the left-hand item to the bag, a left-hand item a two-handed one. Returns false (and says why) when it cannot.
func wear(src: ItemBox, i: int, slot: String) -> bool:
	if i < 0 or i >= src.slots.size() or src.slots[i] == null or slot not in gear:
		return false
	var id: String = src.slots[i].id
	if not fits(id, slot):
		var d: Dictionary = Items.DB[id]
		if d.kind == "weapon" and d.cls != player.cls:
			Game.inst.toast_to(player.pid, "Tej broni używa: " + Classes.DB[d.cls].name)
		elif d.kind in ["weapon", "armor"]:
			Game.inst.toast_to(player.pid, "%s nie pasuje do: %s" % [d.name, Items.SLOT_NAMES[slot]])
		return false
	var freed: Array[String] = []
	if slot == "main" and Items.DB[id].hand == "two" and gear.off != "":
		freed.append("off")
	if slot == "off" and gear.main != "" and Items.DB[gear.main].hand == "two":
		freed.append("main")
	var old: String = gear[slot]
	var room := box.slots.count(null) + (1 if src == box and old == "" else 0)
	if room < freed.size():
		Game.inst.toast_to(player.pid, "Brak miejsca w plecaku")
		return false
	src.slots[i] = {"id": old, "n": 1} if old != "" else null
	gear[slot] = id
	for s: String in freed:
		box.add(gear[s], 1)
		gear[s] = ""
	return true


## Host: takes off what the slot holds, into dst[ti] if it is free (or holds something that fits this slot: then the
## two swap), otherwise into the first free slot.
func take_off(slot: String, dst: ItemBox, ti := -1) -> bool:
	var id: String = gear.get(slot, "")
	if id == "":
		return false
	if ti >= 0 and ti < dst.slots.size() and dst.slots[ti] != null:
		if fits(dst.slots[ti].id, slot):
			return wear(dst, ti, slot)
		ti = -1
	if ti < 0 or ti >= dst.slots.size():
		ti = dst.slots.find(null)
	if ti < 0:
		Game.inst.toast_to(player.pid, "Brak miejsca w plecaku")
		return false
	dst.slots[ti] = {"id": id, "n": 1}
	gear[slot] = ""
	return true


## Host: puts an item on at once, for free (test range, tests). What it replaces is gone, so the bag stays clean.
func put_on(id: String, slot := "") -> bool:
	slot = slot if slot != "" else slot_for(id)
	if slot == "" or not fits(id, slot):
		return false
	if slot == "main" and Items.DB[id].hand == "two":
		gear.off = ""
	if slot == "off" and _two_handed():
		gear.main = ""
	gear[slot] = id
	push()
	return true


## Host. What does not fit falls to the ground.
func give(id: String, n: int, announce := true, audible := true) -> void:
	var left := box.add(id, n)
	if left > 0:
		Game.inst.drops.spawn(id, left, player.global_position, true)
	push()
	if announce and left < n and not player.offline:
		_got.rpc_id(player.pid, id, n - left, audible)


@rpc("authority", "call_local", "reliable")
func _got(id: String, n: int, audible := true) -> void:
	Game.inst.hud.pickup(id, n, audible)


## Own slots plus every chest close enough to feed crafting. Works on both sides.
func sources() -> Array:
	var out: Array = [box]
	for sid: int in Game.inst.structures.boxes:
		var s: Structure = Game.inst.structures.all.get(sid)
		if s and s.position.distance_to(player.global_position) < Recipes.CHEST_RANGE:
			out.append(Game.inst.structures.boxes[sid])
	return out


func station_at(sid: int) -> String:
	if sid == -1:
		return ""
	var s: Structure = Game.inst.structures.all.get(sid)
	if s == null or s.position.distance_to(player.global_position) >= Recipes.STATION_RANGE:
		return "invalid"
	return s.def().get("station", "invalid")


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
	if from_box == GEAR or to_box == GEAR:
		_gear_move(from_box, fi, to_box, ti)
		return
	var a := _box(from_box)
	var b := _box(to_box)
	if a and b:
		ItemBox.move(a, fi, b, ti)
		_after(from_box, to_box)


## Dragging onto or off the worn equipment.
func _gear_move(from_box: int, fi: int, to_box: int, ti: int) -> void:
	var n := Items.GEAR_SLOTS.size()
	if from_box == GEAR and to_box == GEAR:
		# Swapping the hands (two axes), when each item fits the other hand.
		if fi < 0 or ti < 0 or fi >= n or ti >= n or fi == ti:
			return
		var a: String = gear[Items.GEAR_SLOTS[fi]]
		var b: String = gear[Items.GEAR_SLOTS[ti]]
		if a != "" and fits(a, Items.GEAR_SLOTS[ti]) and (b == "" or fits(b, Items.GEAR_SLOTS[fi])):
			gear[Items.GEAR_SLOTS[ti]] = a
			gear[Items.GEAR_SLOTS[fi]] = b
			push()
		return
	if from_box == GEAR:
		var dst := _box(to_box)
		if dst and fi >= 0 and fi < n and take_off(Items.GEAR_SLOTS[fi], dst, ti):
			_after(-1, to_box)
		return
	var src := _box(from_box)
	if src and ti >= 0 and ti < n and wear(src, fi, Items.GEAR_SLOTS[ti]):
		_after(from_box, -1)


## Right click on a worn item: back to the bag.
@rpc("any_peer", "call_local", "reliable")
func req_unequip(gi: int) -> void:
	if _allowed() and gi >= 0 and gi < Items.GEAR_SLOTS.size() and take_off(Items.GEAR_SLOTS[gi], box):
		push()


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
		"weapon", "armor":
			var slot := slot_for(id)
			if slot == "":
				Game.inst.toast_to(player.pid, "Tej broni używa: " + Classes.DB[d.cls].name)
				return
			if not wear(box, i, slot):
				return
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
				if player.healing_cd > 0.0:
					Game.inst.toast_to(player.pid, "Mikstura życia za %d s" % ceili(player.healing_cd))
					return
				player.healing_cd = d.cooldown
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


func _two_handed() -> bool:
	return gear.main != "" and Items.DB[gear.main].hand == "two"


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
func req_craft(id: String, station_sid := -1) -> void:
	if not _allowed():
		return
	var r := Recipes.find(id)
	var src := sources()
	if r.get("station", null) != station_at(station_sid) or not Recipes.available(r, player, src):
		Game.inst.toast_to(player.pid, "Nie można teraz tego wytworzyć")
		return
	var stations := Game.inst.structures
	var key := -player.pid if station_sid == -1 else station_sid
	if stations.production.has(key) and stations.production[key].jobs.size() >= Structures.QUEUE_LIMIT:
		Game.inst.toast_to(player.pid, "Kolejka jest pełna")
		return
	var cost := Recipes.cost_for(r, src)
	ItemBox.pay(src, cost)
	push()
	stations.enqueue(key, id, cost)
	for sid: int in Game.inst.structures.boxes:
		if Game.inst.structures.boxes[sid] in src:
			Game.inst.structures.push_chest(sid)


@rpc("any_peer", "call_local", "reliable")
func req_collect(sid: int) -> void:
	if not _allowed() or sid <= 0 or station_at(sid) == "invalid":
		return
	var stations := Game.inst.structures
	if not stations.production.has(sid):
		return
	var ready: Dictionary = stations.production[sid].ready
	for id: String in ready.keys():
		var n: int = ready[id]
		ready.erase(id)
		receive_product(id, n)
	stations.publish(sid)


func receive_product(id: String, n: int) -> void:
	var slot := slot_for(id) if Items.DB[id].kind in ["weapon", "armor"] else ""
	if n == 1 and slot != "" and gear[slot] == "" and (slot != "off" or not _two_handed()):
		# Made for an empty slot: straight on (the first weapon into the hand, a first helmet onto the head).
		gear[slot] = id
		push()
		_got.rpc_id(player.pid, id, 1)
	else:
		give(id, n)
