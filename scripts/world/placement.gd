extends RefCounted
## Logical volumes stay closed even when a door swings open.
const EPS := 0.006


static func _radius(axis: Vector3, basis: Basis, size: Vector3) -> float:
	return 0.5 * (absf(axis.dot(basis.x)) * size.x + absf(axis.dot(basis.z)) * size.z)


static func _height(part: String) -> float:
	return Parts.DB[part].size.y + (Parts.BOARD if part == "stairs" else 0.0)


static func adjacent(part: String, xf: Transform3D, s: Structure) -> bool:
	var a: Vector3 = Parts.DB[part].size
	var b: Vector3 = Vector3(Parts.MODULE, Parts.BOARD, Parts.MODULE) if s.part == "heart" else s.def().size
	if part == "heart":
		a = Vector3(Parts.MODULE, Parts.BOARD, Parts.MODULE)
	var delta := s.position - xf.origin
	if minf(_height(part) - delta.y, _height(s.part) + delta.y) < -EPS:
		return false
	var gap := Parts.LADDER_OFFSET - 0.1 if "ladder" in [part, s.part] else 0.0
	for axis: Vector3 in [xf.basis.x, xf.basis.z, s.basis.x, s.basis.z]:
		if absf(delta.dot(axis)) > _radius(axis, xf.basis, a) + _radius(axis, s.basis, b) + gap + EPS:
			return false
	return true


static func conflict(part: String, xf: Transform3D, s: Structure) -> String:
	var a: Dictionary = Parts.DB[part]
	var b := s.def()
	var delta := s.position - xf.origin
	var dy := minf(_height(part) - delta.y, _height(s.part) + delta.y)
	if dy < -EPS:
		return ""
	# Separating axes of both rotated footprints.
	for axis: Vector3 in [xf.basis.x, xf.basis.z, s.basis.x, s.basis.z]:
		if absf(delta.dot(axis)) >= _radius(axis, xf.basis, a.size) + _radius(axis, s.basis, b.size) - EPS:
			return ""
	if (b.cat != 0 and delta.y < 0) or (a.cat != 0 and delta.y > 0):
		return "Nie można budować na wyposażeniu"
	if dy <= EPS:
		return ""
	if a.cat == 0 and b.cat == 0:
		var ka: String = a.get("snap", "")
		var kb: String = b.get("snap", "")
		# The lattice embeds feet into the top 15 cm of a deck.
		if ka == "floor" and kb != "floor" and absf(delta.y) < EPS:
			return ""
		if kb == "floor" and ka != "floor" and absf(delta.y) < EPS:
			return ""
		if _joint(ka, xf, kb, s.transform, s.part) or _joint(kb, s.transform, ka, xf, part):
			return ""
	return "Elementy nachodzą na siebie"


static func _joint(a: String, xf: Transform3D, b: String, other: Transform3D, other_part: String) -> bool:
	var local := xf.affine_inverse() * other.origin
	var parallel := absf(xf.basis.x.dot(other.basis.x))
	var half := Parts.MODULE * 0.5
	if a == "wall" and b == "wall" and parallel < EPS:
		return absf(absf(local.x) - half) < EPS and absf(absf(local.z) - half) < EPS
	if a == "wall" and b == "pillar":
		return absf(absf(local.x) - half) < EPS and absf(local.z) < EPS
	if a == "roof" and b == "wall":
		return parallel < EPS and absf(absf(local.x) - half) < EPS and absf(local.z) < EPS and absf(local.y) < EPS and other_part == "gable"
	if a == "ladder" and b == "wall":
		return parallel > 0.999 and absf(local.z + Parts.LADDER_OFFSET) < EPS
	return a == "ladder" and b == "floor" and absf(local.y - Parts.STOREY) < EPS and local.z <= -half + EPS


static func grounded(part: String, xf: Transform3D) -> bool:
	if xf.origin.y >= 0.25:
		return false
	# Allow foundation banks to follow the shallow valley relief.
	var tolerance := 0.115 if Parts.DB[part].cat == 0 else 0.055
	var ground := Game.inst.world.get_node("Ground")
	var contact := false
	var half: Vector3 = Parts.DB[part].size * 0.5
	for x: float in [-1, 0, 1]:
		for z: float in [-1, 0, 1]:
			var p := xf * Vector3(x * half.x, 0, z * half.z)
			var gap: float = p.y - ground.height_at(p)
			contact = contact or gap <= 0.045
			if absf(gap) > tolerance:
				return false
	return contact


## A table may straddle a seam, but every corner and the centre must bear weight.
static func support(part: String, xf: Transform3D, near: Array, values: Dictionary = {}) -> float:
	var d: Dictionary = Parts.DB[part]
	var wall: bool = d.get("snap") == "wall"
	var needs_base: bool = wall or d.cat != 0 or part in ["stairs", "spikes", "pillar"]
	var decks := []
	var best := 0.0
	for s: Structure in near:
		if (s.def().cat != 0 and s.part != "heart") or s.part == "spikes":
			continue
		var strength: float = values.get(s.sid, s.support) - Structures.loss(part, xf.origin.y, s.position.y)
		if strength <= 0.01:
			continue
		var dy := xf.origin.y - s.position.y
		var deck: bool = s.def().get("snap") == "floor" or s.part == "heart"
		if needs_base:
			if deck and (absf(dy - Parts.BOARD) < EPS or (d.cat == 0 and absf(dy) < EPS)):
				decks.append(s)
			elif wall and s.def().get("snap") == "wall" and absf(dy - s.def().size.y) < EPS:
				decks.append(s)
			elif part == "gable" and s.part == "roof" and _joint("roof", s.transform, "wall", xf, part):
				best = maxf(best, strength)
			elif part == "pillar" and s.part == "pillar" and (xf.origin - s.position - Vector3.UP * Parts.STOREY).length() < EPS:
				best = maxf(best, strength)
			continue
		if d.get("snap") == "floor" and deck:
			# Carry a neighbouring tile along a shared edge, never a corner or a stacked lip.
			var offset := (xf.affine_inverse() * s.position).abs()
			var aligned := maxf(absf(xf.basis.x.dot(s.basis.x)), absf(xf.basis.x.dot(s.basis.z)))
			if offset.y < EPS and aligned > 0.99999 and minf(offset.x, offset.z) < EPS and absf(maxf(offset.x, offset.z) - Parts.MODULE) < EPS:
				best = maxf(best, strength)
			continue
		if s.part == "stairs":
			var landing := s.transform.affine_inverse() * xf.origin
			if absf(dy - Parts.STOREY) < EPS and absf(landing.z + Parts.MODULE) < EPS and absf(landing.x) <= (Parts.MODULE - s.def().size.x) * 0.5 + EPS:
				best = maxf(best, strength)
			continue
		if part == "ladder" and deck and absf(dy + Parts.STOREY) < EPS:
			var mount := xf.affine_inverse() * s.position
			if absf(mount.z + Parts.MODULE * 0.5 + Parts.LADDER_OFFSET) < EPS and absf(mount.x) < EPS:
				best = maxf(best, strength)
			continue
		# A corner alone cannot carry an adjacent panel.
		if d.get("snap") in ["floor", "roof", "spire"] and s.part not in ["pillar", "ladder"]:
			var local := xf.affine_inverse() * s.position
			if absf(local.x) > Parts.MODULE * 0.5 - EPS and absf(local.z) > Parts.MODULE * 0.5 - EPS:
				continue
		if dy < -EPS:
			continue
		if absf(dy - s.def().size.y) < EPS or (s.part == "ladder" and absf(dy - Parts.STOREY) < EPS):
			best = maxf(best, strength)
		elif absf(dy) < EPS and (deck or part == "ladder"):
			best = maxf(best, strength)
	if decks.is_empty():
		return best
	var half: Vector3 = d.size * 0.5
	var weakest := 1.0
	for x: float in [-1, 0, 1]:
		for z: float in [-1, 0, 1]:
			var point := xf * Vector3(x * half.x, 0, 0 if wall else z * half.z)
			var bearing := 0.0
			for floor_piece: Structure in decks:
				var local := floor_piece.transform.affine_inverse() * point
				var extent: Vector3 = (Vector3(Parts.MODULE, Parts.BOARD, Parts.MODULE) if floor_piece.part == "heart" else floor_piece.def().size) * 0.5
				if absf(local.x) <= extent.x + EPS and absf(local.z) <= extent.z + EPS:
					bearing = maxf(bearing, values.get(floor_piece.sid, floor_piece.support) - Structures.loss(part, point.y, floor_piece.position.y))
			weakest = minf(weakest, bearing)
	return maxf(best, weakest)
