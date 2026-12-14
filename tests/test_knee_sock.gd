extends SceneTree
## Knee, sock and breezer side stripe. 2026-11-19: a bent knee showed the sock
## as a flat-topped tube in front of the knee (a lid, with a gap behind it),
## and the breezer side stripe was torn into a jagged band by the pad bumps.
## 2026-12-14: the sock is now ONE skinned mesh per leg (skater_visual.gd
## build_skinned_sock) from under the breezer hem over the knee into the skate
## cuff - two rigid pieces (shin sock + thigh sock) left a seam where they
## crossed at a bent knee.
## Checks: one skinned sock per leg with a shin-guard knee cap in front; the
## thigh-to-shin weighting blends gradually; posed through skating strides the
## surface neither tears nor collapses and its top stays up under the breezer
## hem; the stripe coordinate is a smooth band down the outside of each
## breezer leg.
const Gear = preload("res://scripts/gear_builder.gd")
var failures := 0
func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	call_deferred("run")

func verts(m: Mesh) -> PackedVector3Array:
	return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

## Posed (skeleton-space) vertices of a skinned mesh, as the GPU skins them.
func skinned(inst: MeshInstance3D, skel: Skeleton3D) -> PackedVector3Array:
	var a: Array = inst.mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / vs.size()
	var mats := []
	for b in range(inst.skin.get_bind_count()):
		mats.append(skel.get_bone_global_pose(skel.find_bone(inst.skin.get_bind_name(b))) * inst.skin.get_bind_pose(b))
	var out := PackedVector3Array()
	for k in range(vs.size()):
		var p := Vector3.ZERO
		for j in range(per):
			var w := weights[k * per + j]
			if w > 0.0: p += (mats[bones[k * per + j]] as Transform3D) * vs[k] * w
		out.append(p)
	return out

func run() -> void:
	var v = load("res://scripts/skater_visual.gd").new()
	root.add_child(v)
	await process_frame
	check(v.socks.size() == 2, "Each skater leg has a sock")
	check(v.sock_thighs.size() == 0, "No separate thigh sock: one piece per leg")
	for s in v.socks:
		check(s.skin != null and s.skin.get_bind_count() == 2, "Sock is skinned to the thigh and shin bones")
	check(v.socks[0].material_override == v.socks[1].material_override, "Both socks share the sock material")
	var sock: MeshInstance3D = v.socks[0]
	var a: Array = sock.mesh.surface_get_arrays(0)
	var rest_v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var wts: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per: int = wts.size() / rest_v.size()
	var knee: Vector3 = (v.rest["lowerleg01.L"] as Transform3D).origin
	# Shin-guard knee cap: forward of the shin axis just below the joint
	# (measured across the axis - the rest shin is not vertical).
	var ankle: Vector3 = (v.rest["foot.L"] as Transform3D).origin
	var down_s := (ankle - knee).normalized()
	var fwd := (Vector3.BACK - down_s * down_s.dot(Vector3.BACK)).normalized()
	var front := -INF
	var back := INF
	for p in rest_v:
		var d := p - knee
		var along := d.dot(down_s)
		if along > 0.0 and along < 0.045:   # the top 12% of the shin, as the rigid sock test measured
			var radial := d - down_s * along
			front = maxf(front, radial.dot(fwd))
			back = minf(back, radial.dot(fwd))
	check(front + back > 0.010, "Shin-guard knee cap bulges forward (front %.3f vs back %.3f)" % [front, -back])
	# Thigh weight changes gradually ring to ring (no hard seam in the bend).
	var ring := Gear.SOCK_SIDES + 1
	var worst_jump := 0.0
	for k in range(ring, rest_v.size(), ring):
		worst_jump = maxf(worst_jump, absf(wts[k * per] - wts[(k - ring) * per]))
	check(worst_jump < 0.4, "Thigh/shin weights blend over several rings (largest step %.2f)" % worst_jump)
	# Posed through skating strides: no tearing or collapse, top stays up.
	var rest_len := []
	for t in range(0, idx.size(), 3):
		for e in range(3):
			rest_len.append(rest_v[idx[t + e]].distance_to(rest_v[idx[t + (e + 1) % 3]]))
	var worst_stretch := 0.0
	var worst_flips := 0
	var worst_front_flips := 0
	var worst_cover := INF
	var skel: Skeleton3D = v.skeleton
	var rest_n := []
	for t in range(0, idx.size(), 3):
		rest_n.append((rest_v[idx[t + 1]] - rest_v[idx[t]]).cross(rest_v[idx[t + 2]] - rest_v[idx[t]]).normalized())
	for speed in [0.0, 3.0, 8.0]:
		for f in range(240):
			v.animate(speed, 1.0 / 120, 0, speed > 0.5)
			if f % 20 != 19: continue
			for i in range(2):
				var posed := skinned(v.socks[i], skel)
				var li := 0
				var flips := 0
				var front_flips := 0
				for t in range(0, idx.size(), 3):
					for e in range(3):
						var r0: float = rest_len[li]
						li += 1
						if r0 < 0.002: continue
						worst_stretch = maxf(worst_stretch, posed[idx[t + e]].distance_to(posed[idx[t + (e + 1) % 3]]) / r0)
					# A posed face turned more than 90 deg from its rest facing
					# (relative to the bone that carries it) is folded inside out.
					var pn := (posed[idx[t + 1]] - posed[idx[t]]).cross(posed[idx[t + 2]] - posed[idx[t]])
					var sfx := ".L" if i == 0 else ".R"
					var w: float = wts[idx[t] * per]
					var bone_b: Basis = skel.get_bone_global_pose(skel.find_bone(("upperleg01" if w > 0.5 else "lowerleg01") + sfx)).basis * (v.rest[("upperleg01" if w > 0.5 else "lowerleg01") + sfx] as Transform3D).basis.inverse()
					if pn.length() > 1e-9 and pn.normalized().dot(bone_b * (rest_n[t / 3] as Vector3)) < 0.0:
						flips += 1
						# Facing the front or sides at rest (not the back of the knee).
						if (rest_n[t / 3] as Vector3).z > -0.3: front_flips += 1
				worst_flips = maxi(worst_flips, flips)
				worst_front_flips = maxi(worst_front_flips, front_flips)
				var sfx2 := ".L" if i == 0 else ".R"
				var knee_p := skel.get_bone_global_pose(skel.find_bone("lowerleg01" + sfx2)).origin
				var top := Vector3.ZERO
				for k in range(ring): top += posed[k]
				top /= ring
				worst_cover = minf(worst_cover, top.distance_to(knee_p))
	# Bending the knee ~80 deg lengthens the path over the knee cap by about a
	# quarter circle at the sock radius (~0.12 m) over the 0.16 m blend band
	# (SOCK_BLEND): ~1.8-1.9x on the front edges. A torn or spiking surface
	# would go well past that.
	check(worst_stretch < 2.1, "Sock stretches over the knee no more than a real bend does (largest edge x%.2f)" % worst_stretch)
	# Behind a deep bend the skinned sock compresses into a crease (as a real
	# one does) and a few faces fold there, up under the breezer and out of
	# sight (rear knee render 2026-12-14). The front and sides never fold,
	# and the crease stays small.
	check(worst_front_flips == 0, "No fold on the front or sides of the knee (%d faces)" % worst_front_flips)
	check(worst_flips < idx.size() / 3 * 0.03, "Crease behind the knee stays small (%d of %d faces folded)" % [worst_flips, idx.size() / 3])
	check(worst_cover > Gear.SOCK_THIGH_LEN * 0.97, "Sock top stays %.2f m up the thigh (worst %.3f)" % [Gear.SOCK_THIGH_LEN, worst_cover])
	var hem := INF
	if v.mesh_kit:
		for p in verts(v.kit_pants.mesh): hem = minf(hem, p.y)
	if v.mesh_kit:
		# The breezer leg opening is lower than the thigh sock's top, so it tucks in.
		var knee_rest: float = (v.rest["lowerleg01.L"] as Transform3D).origin.y
		check(knee_rest + Gear.SOCK_THIGH_LEN > hem + 0.04, "Thigh sock top (%.3f) goes up under the breezer hem (%.3f)" % [knee_rest + Gear.SOCK_THIGH_LEN, hem])
		# --- Breezer side stripe: one straight band down the outside of each leg.
		var arrays: Array = v.kit_pants.mesh.surface_get_arrays(0)
		var pv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var hip: Vector3 = (v.rest["upperleg01.L"] as Transform3D).origin
		var knee_l: Vector3 = (v.rest["lowerleg01.L"] as Transform3D).origin
		var slices := [0, 0, 0, 0, 0]
		var worst_off := 0.0
		for k in range(pv.size()):
			var p := pv[k]
			if p.x <= 0.0 or uv2[k].x <= 0.975: continue
			# Distance in front of / behind the outward line through the leg axis.
			var c := Geometry3D.get_closest_point_to_segment(p, hip, knee_l)
			worst_off = maxf(worst_off, absf(p.z - c.z))
			var t := inverse_lerp(hip.y, knee_l.y + 0.08, p.y)
			if t >= 0.0 and t < 1.0: slices[int(t * 5.0)] += 1
		check(worst_off < 0.045, "Breezer stripe stays a narrow band on the outside (worst %.3f m off the side line)" % worst_off)
		check(slices.min() > 0, "Breezer stripe runs unbroken hip to hem (points per slice %s)" % str(slices))
	print("Knee/sock/stripe failures: %d" % failures)
	quit(1 if failures > 0 else 0)
