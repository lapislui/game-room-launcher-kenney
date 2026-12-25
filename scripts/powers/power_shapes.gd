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


## A breaking wave 16 m wide and 3.7 m tall, curling over towards -Z. Seen from
## both sides.
static func wave() -> ArrayMesh:
	return _keep("wave", func() -> ArrayMesh:
		var side := [Vector2(3.4, -1.5), Vector2(2.6, 0.2), Vector2(1.6, 1.7), Vector2(0.6, 2.9), Vector2(-0.5, 3.6), Vector2(-1.5, 3.55), Vector2(-2.2, 2.9),
			Vector2(-1.5, 2.95), Vector2(-0.8, 2.5), Vector2(-0.3, 1.5), Vector2(-0.3, 0.3), Vector2(-0.8, -1.5)]
		var out := PackedVector3Array()
		const ACROSS := 14
		var corner := func(k: int, j: int) -> Vector3:
			var share := float(k) / ACROSS * 2.0 - 1.0
			var tall := (1.0 - 0.75 * pow(absf(share), 3.0)) * (1.0 + 0.09 * sin(k * 2.3))
			var at: Vector2 = side[j]
			return Vector3(share * 8.0, at.y * tall if at.y > 0.0 else at.y, at.x + 0.25 * sin(k * 1.7 + j * 0.4))
		for k in ACROSS:
			for j in side.size() - 1:
				var a: Vector3 = corner.call(k, j)
				var b: Vector3 = corner.call(k + 1, j)
				var c: Vector3 = corner.call(k + 1, j + 1)
				var d: Vector3 = corner.call(k, j + 1)
				out.append_array([a, c, b, a, d, c])
		return _commit(out))


## The foam along its top.
static func wave_crest() -> ArrayMesh:
	return _keep("wave_crest", func() -> ArrayMesh:
		var out := PackedVector3Array()
		var ball := SphereMesh.new()
		ball.radial_segments = 6
		ball.rings = 3
		for k in 26:
			var share := k / 25.0 * 2.0 - 1.0
			var tall := 1.0 - 0.75 * pow(absf(share), 3.0)
			var size := 0.55 + 0.25 * sin(k * 2.1)
			var lump := _rough(_triangles(ball), 0.12, k)
			out.append_array(_moved(lump, Transform3D(Basis.from_scale(Vector3(1.1, 0.75, 1.0) * size), Vector3(share * 7.8, 3.3 * tall + 0.12 * sin(k * 1.3), -1.7 + 0.3 * sin(k * 1.9)))))
		return _commit(out))


## A dragon's head, about 2 m long: snout, jaw, horns and a mane.
static func dragon_head() -> ArrayMesh:
	return _keep("dragon_head", func() -> ArrayMesh:
		var skull := _forward(_lathe([Vector2(0, -0.75), Vector2(0.5, -0.5), Vector2(0.56, -0.05), Vector2(0.36, 0.45), Vector2(0.32, 0.95), Vector2(0, 1.15)], 8))
		var out := _moved(skull, Transform3D(Basis.from_scale(Vector3(0.95, 0.68, 1.0)), Vector3(0, 0.08, 0)))
		var jaw := _forward(_lathe([Vector2(0, -0.5), Vector2(0.34, -0.3), Vector2(0.26, 0.6), Vector2(0, 0.95)], 6))
		out.append_array(_moved(jaw, Transform3D(Basis(Vector3.RIGHT, -0.35).scaled_local(Vector3(1.0, 0.4, 1.0)), Vector3(0, -0.4, -0.1))))
		var horn := _lathe([Vector2(0.11, 0), Vector2(0.09, 0.4), Vector2(0, 1.15)], 5)
		var spike := _lathe([Vector2(0.13, 0), Vector2(0, 0.8)], 4)
		for side: float in [-1.0, 1.0]:
			out.append_array(_moved(horn, Transform3D(Basis(Vector3.BACK, -side * 0.35) * Basis(Vector3.RIGHT, 1.0), Vector3(side * 0.28, 0.35, 0.1))))
			for k in 3:
				out.append_array(_moved(spike, Transform3D(Basis(Vector3.BACK, -side * (0.9 + k * 0.5)) * Basis(Vector3.RIGHT, 1.0), Vector3(side * 0.42, 0.15 - k * 0.2, 0.4))))
		return _commit(out))


## One piece of a dragon's body, 1 m in radius, with a fin on its back.
static func dragon_part() -> ArrayMesh:
	return _keep("dragon_part", func() -> ArrayMesh:
		var out := _forward(_lathe([Vector2(0, -0.8), Vector2(0.6, -0.65), Vector2(0.72, 0), Vector2(0.52, 0.65), Vector2(0, 0.8)], 8))
		var fin := _lathe([Vector2(0.3, 0), Vector2(0, 0.95)], 4)
		out.append_array(_moved(fin, Transform3D(Basis(Vector3.RIGHT, 0.65).scaled_local(Vector3(0.3, 1.0, 1.2)), Vector3(0, 0.55, 0.1))))
		return _commit(out))


# What the Light Ring makes.

## A fist about 1.6 m across, knuckles forward.
static func fist() -> ArrayMesh:
	return _keep("fist", func() -> ArrayMesh:
		var out := _block(Vector3(1.3, 1.1, 0.9), Vector3(0, 0, 0.25))
		for k in 4:
			var x := (k - 1.5) * 0.34
			out.append_array(_block(Vector3(0.3, 0.42, 0.5), Vector3(x, 0.32 - absf(k - 1.3) * 0.05, -0.38)))
			out.append_array(_block(Vector3(0.28, 0.6, 0.3), Vector3(x, -0.18, -0.36)))
		out.append_array(_moved(_block(Vector3(0.32, 0.34, 0.95), Vector3.ZERO), Transform3D(Basis(Vector3.UP, 0.75), Vector3(-0.42, -0.15, -0.55))))
		var wrist := _lathe([Vector2(0, -0.6), Vector2(0.42, -0.6), Vector2(0.5, 0.5), Vector2(0, 0.5)], 8)
		out.append_array(_moved(_forward(wrist), Transform3D(Basis(), Vector3(0, 0, 1.2))))
		return _commit(out))


## A hammer 5 m long: its handle starts at the origin, its head hangs at the far end.
static func hammer() -> ArrayMesh:
	return _keep("hammer", func() -> ArrayMesh:
		var out := _block(Vector3(0.28, 0.28, 4.2), Vector3(0, 0.5, -2.1))
		out.append_array(_block(Vector3(1.5, 2.2, 1.5), Vector3(0, 0.4, -4.6)))
		for y: float in [-0.75, 1.55]:
			out.append_array(_block(Vector3(1.8, 0.3, 1.8), Vector3(0, y, -4.6)))
		return _commit(out))


## A birdcage, 1 m in radius, standing on the ground.
static func cage() -> ArrayMesh:
	return _keep("cage", func() -> ArrayMesh:
		var out := PackedVector3Array()
		for k in 14:
			var turn := Basis(Vector3.UP, k * TAU / 14.0)
			for j in 6:
				var a := turn * Vector3(cos(j * PI / 12.0), sin(j * PI / 12.0), 0)
				var b := turn * Vector3(cos((j + 1) * PI / 12.0), sin((j + 1) * PI / 12.0), 0)
				var way := (b - a).normalized()
				out.append_array(_moved(_block(Vector3(0.022, 0.022, a.distance_to(b)), Vector3.ZERO), Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else turn.x), (a + b) / 2.0)))
			for high: float in [0.02, 0.5]:
				var far := sqrt(1.0 - high * high)
				var one := turn * Vector3(far, high, 0)
				var two := Basis(Vector3.UP, (k + 1) * TAU / 14.0) * Vector3(far, high, 0)
				out.append_array(_moved(_block(Vector3(0.03, 0.03, one.distance_to(two)), Vector3.ZERO), Transform3D(Basis.looking_at(two - one), (one + two) / 2.0)))
		return _commit(out))


## A stubby cannon, 2 m long.
static func cannon() -> ArrayMesh:
	return _keep("cannon", func() -> ArrayMesh:
		return _commit(_forward(_lathe([Vector2(0, -0.9), Vector2(0.45, -0.7), Vector2(0.5, 0.1), Vector2(0.32, 0.2), Vector2(0.32, 0.8), Vector2(0.42, 0.85), Vector2(0.42, 1.05), Vector2(0, 1.05)], 8))))


## A sword 2 m long.
static func sword() -> ArrayMesh:
	return _keep("sword", func() -> ArrayMesh:
		var out := _moved(_forward(_lathe([Vector2(0, -0.5), Vector2(0.15, -0.45), Vector2(0.13, 0.8), Vector2(0, 1.2)], 4)), Transform3D(Basis.from_scale(Vector3(1, 0.35, 1))))
		out.append_array(_block(Vector3(0.6, 0.1, 0.1), Vector3(0, 0, 0.5)))
		out.append_array(_block(Vector3(0.09, 0.09, 0.4), Vector3(0, 0, 0.72)))
		return _commit(out))


## An engine and two wagons, 13 m in all, nose at -5 and on the ground.
static func train() -> ArrayMesh:
	return _keep("train", func() -> ArrayMesh:
		var out := _moved(_forward(_lathe([Vector2(0, -2.0), Vector2(1.0, -2.0), Vector2(1.0, 1.7), Vector2(0.8, 1.9), Vector2(0, 1.9)], 12)), Transform3D(Basis(), Vector3(0, 1.75, -2.6)))
		out.append_array(_block(Vector3(2.3, 2.6, 1.8), Vector3(0, 2.0, 0.1)))
		out.append_array(_block(Vector3(2.6, 0.2, 2.2), Vector3(0, 3.4, 0.1)))
		out.append_array(_block(Vector3(2.0, 0.35, 4.6), Vector3(0, 0.7, -2.0)))
		out.append_array(_moved(_lathe([Vector2(0, 0), Vector2(0.24, 0), Vector2(0.24, 0.7), Vector2(0.42, 1.1), Vector2(0, 1.1)], 8), Transform3D(Basis(), Vector3(0, 2.6, -3.6))))
		out.append_array(_moved(_lathe([Vector2(0, 0), Vector2(0.35, 0), Vector2(0.3, 0.45), Vector2(0, 0.6)], 8), Transform3D(Basis(), Vector3(0, 2.6, -2.0))))
		for k in 5:  # the cowcatcher
			out.append_array(_moved(_block(Vector3(0.12, 0.12, 1.1), Vector3.ZERO), Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3((k - 2) * 0.42, 0.55, -4.8 + absf(k - 2) * 0.12))))
		for wagon in 2:
			out.append_array(_block(Vector3(2.2, 2.1, 3.2), Vector3(0, 1.85, 3.0 + wagon * 3.6)))
			out.append_array(_block(Vector3(2.4, 0.15, 3.4), Vector3(0, 3.0, 3.0 + wagon * 3.6)))
		var wheel := _lathe([Vector2(0, -0.1), Vector2(1, -0.1), Vector2(1, 0.1), Vector2(0, 0.1)], 10)
		for side: float in [-1.0, 1.0]:
			for at: Array in [[-3.6, 0.5], [-2.4, 0.5], [-0.4, 0.75], [2.2, 0.45], [3.8, 0.45], [5.8, 0.45], [7.4, 0.45]]:
				out.append_array(_moved(wheel, Transform3D(Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3(at[1], 1, at[1])), Vector3(side * 1.1, at[1], at[0]))))
		return _commit(out))


# ---------------------------------------------------------------- the workshop

static func _block(size: Vector3, at: Vector3) -> PackedVector3Array:
	var box := BoxMesh.new()
	box.size = size
	return _moved(_triangles(box), Transform3D(Basis(), at))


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
