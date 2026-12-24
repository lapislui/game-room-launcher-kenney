class_name PowerShapes
extends RefCounted
## The shapes powers throw and build: rocks, ice spears, missiles, crystals,
## stone slabs. Made in code, flat-shaded like the Kenney models, and kept, so
## a hundred shots share one mesh. Long things point along -Z.

const ROCKS := 4  # different rocks to pick from

static var _made := {}


## A lump about 1 m in radius.
static func rock(which := 0) -> ArrayMesh:
	return _keep("rock%d" % (which % ROCKS), func() -> ArrayMesh:
		var ball := SphereMesh.new()
		ball.radial_segments = 8
		ball.rings = 4
		ball.radius = 1.0
		ball.height = 2.0
		return _commit(_rough(_triangles(ball), 0.24, which + 1)))


## An ice spear, 2 m long.
static func spear() -> ArrayMesh:
	return _keep("spear", func() -> ArrayMesh:
		return _commit(_forward(_lathe([Vector2(0, -0.8), Vector2(0.15, -0.45), Vector2(0.2, 0.25), Vector2(0, 1.2)], 6))))


## A flat metal blade, 2 m long.
static func shard() -> ArrayMesh:
	return _keep("shard", func() -> ArrayMesh:
		var blade := _lathe([Vector2(0, -0.8), Vector2(0.3, -0.5), Vector2(0.34, 0.1), Vector2(0, 1.2)], 4)
		return _commit(_forward(_moved(blade, Transform3D(Basis.from_scale(Vector3(1, 1, 0.3)))))))


## A disc with a cutting edge, 1 m in radius, lying flat.
static func disc() -> ArrayMesh:
	return _keep("disc", func() -> ArrayMesh:
		return _commit(_rough(_lathe([Vector2(0, -0.2), Vector2(0.6, -0.17), Vector2(1.0, 0), Vector2(0.6, 0.17), Vector2(0, 0.2)], 12), 0.08, 5)))


## A missile with fins, 2 m long.
static func missile() -> ArrayMesh:
	return _keep("missile", func() -> ArrayMesh:
		var out := _lathe([Vector2(0, -0.9), Vector2(0.2, -0.9), Vector2(0.26, -0.7), Vector2(0.26, 0.5), Vector2(0.17, 0.85), Vector2(0, 1.1)], 8)
		var fin := BoxMesh.new()
		fin.size = Vector3(0.9, 0.45, 0.05)
		for turn: float in [0.0, PI / 2.0]:
			out.append_array(_moved(_triangles(fin), Transform3D(Basis(Vector3.UP, turn), Vector3(0, -0.65, 0))))
		return _commit(_forward(out)))


## A square of web, 1 m from the middle to a corner, facing along Z.
static func web() -> ArrayMesh:
	return _keep("web", func() -> ArrayMesh:
		var out := PackedVector3Array()
		for k in 8:
			var a := Vector3.UP.rotated(Vector3.BACK, k * TAU / 8.0)
			var b := Vector3.UP.rotated(Vector3.BACK, (k + 1) * TAU / 8.0)
			out.append_array(_strand(Vector3.ZERO, a))
			for r: float in [0.35, 0.65, 0.92]:
				out.append_array(_strand(a * r, b * r))
		return _commit(out))


## Ice growing round something 1 m in radius that stands on the origin.
static func crystals() -> ArrayMesh:
	return _keep("crystals", func() -> ArrayMesh:
		var chance := RandomNumberGenerator.new()
		chance.seed = 7
		var out := PackedVector3Array()
		for k in 11:
			var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 10.0) if k < 10 else Vector3.ZERO
			var tall := chance.randf_range(1.3, 2.3) if k < 10 else 2.6
			var one := _lathe([Vector2(0.24, 0), Vector2(0.32, tall * 0.65), Vector2(0, tall)], 6)
			var lean := Basis(way.cross(Vector3.UP).normalized(), -chance.randf_range(0.1, 0.4)) if k < 10 else Basis()
			out.append_array(_moved(one, Transform3D(lean, way * 0.75)))
		return _commit(out))


## A wall or pillar of broken stone filling a box of this size.
static func slabs(size: Vector3) -> ArrayMesh:
	return _keep("slabs%s" % size, func() -> ArrayMesh:
		var out := PackedVector3Array()
		var count := maxi(1, roundi(size.x / 0.8))
		var wide := size.x / count
		for k in count:
			var box := BoxMesh.new()
			box.size = Vector3(wide * 1.12, size.y * (1.0 + 0.07 * (k % 3 - 1)), size.z * (1.0 + 0.5 * (k % 2)))
			box.subdivide_height = 3
			box.subdivide_width = 1
			box.subdivide_depth = 1
			out.append_array(_moved(_rough(_triangles(box), 0.09, 20 + k), Transform3D(Basis(), Vector3((k + 0.5) * wide - size.x / 2.0, 0, 0))))
		return _commit(out))


## A floating sheet of ice.
static func floe(radius: float, thick: float) -> ArrayMesh:
	return _keep("floe%s,%s" % [radius, thick], func() -> ArrayMesh:
		var sheet := _lathe([Vector2(0, -0.5), Vector2(0.8, -0.5), Vector2(1.0, 0.42), Vector2(0.93, 0.5), Vector2(0, 0.5)], 11)
		return _commit(_moved(_rough(sheet, 0.09, 11, true), Transform3D(Basis.from_scale(Vector3(radius, thick, radius))))))


## A six-sided plate lying flat, 1 m to a corner and 1 m thick (scale it).
static func plate() -> ArrayMesh:
	return _keep("plate", func() -> ArrayMesh:
		return _commit(_lathe([Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)], 6)))


## The rim of that plate.
static func plate_rim() -> ArrayMesh:
	return _keep("plate_rim", func() -> ArrayMesh:
		var out := PackedVector3Array()
		var bar := BoxMesh.new()
		bar.size = Vector3(0.07, 1.6, 1.03)
		for k in 6:
			var turn := Basis(Vector3.UP, (k + 0.5) * TAU / 6.0)
			out.append_array(_moved(_triangles(bar), Transform3D(turn, turn * Vector3(cos(PI / 6.0), 0, 0))))
		return _commit(out))


## An open funnel for a whirlwind: UV.x goes round it, UV.y goes down it.
static func funnel(bottom: float, top: float, height: float) -> ArrayMesh:
	return _keep("funnel%s,%s,%s" % [bottom, top, height], func() -> ArrayMesh:
		return _tube_wall([Vector2(bottom, 0), Vector2(lerpf(bottom, top, 0.35), height * 0.5), Vector2(top, height)], 24, false))


## A low band standing on a circle of 1 m radius: solid at the foot, clear at
## the top (in its vertex colours). A shockwave that doesn't sink into a slope.
static func band() -> ArrayMesh:
	return _keep("band", func() -> ArrayMesh: return _tube_wall([Vector2(1.0, -0.3), Vector2(1.0, 0.06), Vector2(1.05, 0.7)], 40, true))


## One tube through all these points, this wide at each (as a share of `width`).
## Its vertex colours hold which way it runs, for power_beam.gdshader.
static func tube(points: PackedVector3Array, width: float, shares: Array[float]) -> ArrayMesh:
	const SIDES := 8
	var colours := PackedColorArray()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in points.size():
		var along := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		if along.is_zero_approx():
			along = Vector3.UP
		var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.FORWARD).normalized()
		for s in SIDES:
			var out := side.rotated(along, s * TAU / SIDES)
			verts.append(points[k] + out * width * shares[k])
			normals.append(out)
			colours.append(Color(along.x * 0.5 + 0.5, along.y * 0.5 + 0.5, along.z * 0.5 + 0.5))
			if k > 0:
				var a := (k - 1) * SIDES + s
				var b := (k - 1) * SIDES + (s + 1) % SIDES
				indices.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	return _mesh_of(verts, normals, indices, PackedVector2Array(), colours)


# ---------------------------------------------------------------- the workshop

static func _keep(id: String, build: Callable) -> ArrayMesh:
	if not _made.has(id):
		_made[id] = build.call()
	return _made[id]


static func _triangles(mesh: PrimitiveMesh) -> PackedVector3Array:
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		out.append(verts[index])
	return _outward(out)


## Spins a profile (radius, height) from the bottom up round Y.
static func _lathe(profile: Array, sides: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in profile.size() - 1:
		var low: Vector2 = profile[k]
		var high: Vector2 = profile[k + 1]
		for s in sides:
			var a := Vector3.RIGHT.rotated(Vector3.UP, s * TAU / sides)
			var b := Vector3.RIGHT.rotated(Vector3.UP, (s + 1) * TAU / sides)
			var corner := [a * low.x + Vector3(0, low.y, 0), b * low.x + Vector3(0, low.y, 0), b * high.x + Vector3(0, high.y, 0), a * high.x + Vector3(0, high.y, 0)]
			if low.x > 0.0:
				out.append_array([corner[0], corner[1], corner[2]])
			if high.x > 0.0:
				out.append_array([corner[0], corner[2], corner[3]])
	return _outward(out)


## Turns every triangle to face away from the middle of the shape.
static func _outward(tris: PackedVector3Array) -> PackedVector3Array:
	var middle := Vector3.ZERO
	for v in tris:
		middle += v / tris.size()
	var out := PackedVector3Array()
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var b := tris[k + 1]
		var c := tris[k + 2]
		var facing := (c - a).cross(b - a)
		if facing.length_squared() < 1e-12:
			continue
		if facing.dot((a + b + c) / 3.0 - middle) < 0.0:
			out.append_array([a, c, b])
		else:
			out.append_array([a, b, c])
	return out


## Pushes the corners about, the same way for corners that meet.
static func _rough(tris: PackedVector3Array, amount: float, seed_number: int, flat := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var chance := RandomNumberGenerator.new()
	for v in tris:
		chance.seed = hash([v.snapped(Vector3.ONE * 0.01), seed_number])
		var shift := Vector3(chance.randf_range(-1, 1), 0.0 if flat else chance.randf_range(-1, 1), chance.randf_range(-1, 1))
		out.append(v + shift * amount)
	return _outward(out)


static func _moved(tris: PackedVector3Array, by: Transform3D) -> PackedVector3Array:
	return by * tris


## Up becomes forward.
static func _forward(tris: PackedVector3Array) -> PackedVector3Array:
	return _moved(tris, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0)))


static func _strand(from: Vector3, to: Vector3) -> PackedVector3Array:
	var side := (to - from).normalized().cross(Vector3.BACK) * 0.02
	return PackedVector3Array([from - side, from + side, to + side, from - side, to + side, to - side])


## Flat-shaded: every triangle has its own corners.
static func _commit(tris: PackedVector3Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	for k in range(0, tris.size(), 3):
		var facing := (tris[k + 2] - tris[k]).cross(tris[k + 1] - tris[k]).normalized()
		normals.append_array([facing, facing, facing])
	return _mesh_of(tris, normals, PackedInt32Array())


static func _tube_wall(profile: Array, sides: int, fading: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	for k in profile.size():
		var at: Vector2 = profile[k]
		var share := float(k) / (profile.size() - 1)
		for s in sides + 1:
			var out := Vector3.RIGHT.rotated(Vector3.UP, s * TAU / sides)
			verts.append(out * at.x + Vector3(0, at.y, 0))
			normals.append(out)
			uvs.append(Vector2(float(s) / sides, 1.0 - share))
			colours.append(Color(1, 1, 1, 1.0 if not fading or k < profile.size() - 1 else 0.0))
			if k > 0 and s < sides:
				var a := (k - 1) * (sides + 1) + s
				indices.append_array([a, a + sides + 1, a + 1, a + 1, a + sides + 1, a + sides + 2])
	return _mesh_of(verts, normals, indices, uvs, colours)


static func _mesh_of(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array,
		uvs := PackedVector2Array(), colours := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	if not colours.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
