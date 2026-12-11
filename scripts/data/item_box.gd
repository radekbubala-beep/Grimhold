class_name ItemBox
extends RefCounted
## Slot container used by player inventories and chests. Slots are null or {id, n}.

var slots: Array = []


func _init(size: int = 0) -> void:
	slots.resize(size)


func count(id: String) -> int:
	var total := 0
	for s: Variant in slots:
		if s != null and s.id == id:
			total += int(s.n)
	return total


## Adds items, returns how many did not fit.
func add(id: String, n: int) -> int:
	var cap := Items.stack_of(id)
	for s: Variant in slots:
		if n > 0 and s != null and s.id == id and s.n < cap:
			var put: int = mini(n, cap - int(s.n))
			s.n += put
			n -= put
	for i in slots.size():
		if n > 0 and slots[i] == null:
			var put: int = mini(n, cap)
			slots[i] = {"id": id, "n": put}
			n -= put
	return n


## Removes up to n items, returns how many were removed.
func take(id: String, n: int) -> int:
	var removed := 0
	for i in range(slots.size() - 1, -1, -1):
		var s: Variant = slots[i]
		if removed < n and s != null and s.id == id:
			var got: int = mini(n - removed, int(s.n))
			s.n -= got
			removed += got
			if s.n <= 0:
				slots[i] = null
	return removed


func fits(id: String, n: int) -> bool:
	var room := 0
	var cap := Items.stack_of(id)
	for s: Variant in slots:
		if s == null:
			room += cap
		elif s.id == id:
			room += cap - int(s.n)
	return room >= n


static func total(boxes: Array, id: String) -> int:
	var t := 0
	for b: ItemBox in boxes:
		t += b.count(id)
	return t


static func can_pay(boxes: Array, cost: Dictionary) -> bool:
	for id: String in cost:
		if total(boxes, id) < int(cost[id]):
			return false
	return true


static func pay(boxes: Array, cost: Dictionary) -> void:
	for id: String in cost:
		var left := int(cost[id])
		for b: ItemBox in boxes:
			left -= b.take(id, left)
			if left <= 0:
				break


## Moves a stack between two boxes: merge when equal, otherwise swap.
static func move(from: ItemBox, fi: int, to: ItemBox, ti: int) -> void:
	if fi < 0 or fi >= from.slots.size() or ti < 0 or ti >= to.slots.size():
		return
	if from == to and fi == ti:
		return
	var a: Variant = from.slots[fi]
	var b: Variant = to.slots[ti]
	if a == null:
		return
	if b != null and b.id == a.id:
		var put: int = mini(int(a.n), Items.stack_of(a.id) - int(b.n))
		b.n += put
		a.n -= put
		if a.n <= 0:
			from.slots[fi] = null
		return
	to.slots[ti] = a
	from.slots[fi] = b
