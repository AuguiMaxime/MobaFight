extends SceneTree
## Fabrique les animations de combat du jeu à partir des poses décrites dans tools/anim_recipes.gd.
##   godot --headless --path . -s res://tools/bake_anims.gd            (toutes)
##   godot --headless --path . -s res://tools/bake_anims.gd -- warrior  (une seule famille)
## Résultat : assets/anims/<famille>.res (AnimationLibrary), partagé par tous les squelettes KayKit.
##
## Une pose est un dictionnaire ; une valeur absente reprend celle de la pose précédente.
##   t        instant (s)          e     courbe d'arrivée : s douce, x accélère, o freine, b dépasse, l linéaire
##   hip      décalage du bassin [x, y, z]            hr   rotation du bassin [avant, gauche, roulis] en degrés
##   ch       rotation du buste [avant, gauche, roulis]   hd   regard (indépendant du buste)
##   R, L     main : [angle, rayon, hauteur] autour des épaules (0 = devant, + = vers sa gauche)
##   Rw, Lw   direction de l'objet tenu [angle, montée]   Rr, Lr  torsion
##   fl, fr   pieds : [x, z, hauteur, angle, pointe]      rel  1 = membres solidaires du bassin (saut, chute)
##   root     rotation du corps entier [avant, gauche, roulis] autour du point rp (hauteur)
## Le personnage regarde vers +Z, sa gauche est +X.

const Recipes := preload("res://tools/anim_recipes.gd")
const FPS := 60.0
const BONES := 23
const ANGLE_CH := ["hr", "ch", "hd", "root"]
const TOL := 0.006      # rad : clés supprimées si l'interpolation les retrouve

var sk: Skeleton3D
var ap: AnimationPlayer
var prefix := ""
var rest: Array[Transform3D] = []
var grest: Array[Transform3D] = []
var id := {}


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	var src: Node = (load("res://assets/kaykit/skeletons/Skeleton_Warrior.glb") as PackedScene).instantiate()
	sk = src.find_children("*", "Skeleton3D", true, false)[0]
	ap = src.find_children("*", "AnimationPlayer", true, false)[0]
	prefix = String(ap.get_animation("Idle").track_get_path(0)).get_slice(":", 0)
	for b in BONES:
		id[sk.get_bone_name(b)] = b
		rest.append(sk.get_bone_rest(b))
		grest.append(sk.get_bone_global_rest(b))
	DirAccess.make_dir_recursive_absolute("res://assets/anims")
	var sets: Dictionary = Recipes.all()
	for set_name in sets:
		if not only.is_empty() and not only.has(set_name):
			continue
		var lib := AnimationLibrary.new()
		var clips: Dictionary = sets[set_name]
		for clip in clips:
			lib.add_animation(clip, _bake(clips[clip]))
		ResourceSaver.save(lib, "res://assets/anims/%s.res" % set_name, ResourceSaver.FLAG_COMPRESS)
		print(set_name, " : ", clips.size(), " animations")
	src.free()
	quit()


# ------------------------------------------------------------------ Cuisson
func _bake(r: Dictionary) -> Animation:
	var a := Animation.new()
	var keys := _expand(r)
	var length: float = keys[-1]["t"]
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if r.get("loop", false) else Animation.LOOP_NONE
	for m in ["strike", "trail", "lock", "speed"]:
		if r.has(m):
			a.set_meta(m, r[m])
	var n := int(round(length * FPS))
	var frames: Array = []
	for i in n + 1:
		var t := length * i / n
		frames.append(_solve(r, keys, t))
	_write(a, frames, length)
	return a


func _expand(r: Dictionary) -> Array:
	var out: Array = []
	var cur: Dictionary = r["stance"].duplicate(true)
	for k in r["keys"]:
		cur = cur.duplicate(true)
		cur["e"] = "s"
		var turned: Array = cur["root"]
		for f in k:
			cur[f] = k[f]
		if k.has("home"):
			# Retour en garde après un tour complet : on ne se dévisse pas.
			cur["root"] = turned.map(func(v): return roundf(v / 360.0) * 360.0)
		out.append(cur)
	return out


func _ease(k: String, x: float) -> float:
	match k:
		"l": return x
		"x": return x * x * x
		"i": return x * x
		"o": return 1.0 - pow(1.0 - x, 3.0)
		"b":
			var y := x - 1.0
			return 1.0 + 2.4 * y * y * y + 1.4 * y * y
	return x * x * (3.0 - 2.0 * x)


func _val(keys: Array, t: float, f: String) -> Array:
	var a: Dictionary = keys[0]
	for k in keys:
		if k["t"] <= t + 0.00001:
			a = k
		else:
			var x: float = (t - a["t"]) / (k["t"] - a["t"])
			var w := _ease(k["e"], clampf(x, 0.0, 1.0))
			var va := _arr(a[f])
			var vb := _arr(k[f])
			var o := []
			for i in va.size():
				o.append(lerpf(va[i], vb[i], w))
			return o
	return _arr(a[f])


func _arr(v) -> Array:
	return v if v is Array else [v]


static func _dir(yaw: float, pitch: float) -> Vector3:
	var y := deg_to_rad(yaw)
	var p := deg_to_rad(pitch)
	return Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p))


static func _eul(v: Array) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(v[1])) * Basis(Vector3.RIGHT, deg_to_rad(v[0])) * Basis(Vector3.BACK, deg_to_rad(v[2]))


## Base orthonormée : axe principal exact, second axe au plus près de l'indice.
static func _frame(main_axis: int, m: Vector3, hint_axis: int, h: Vector3) -> Basis:
	m = m.normalized()
	h = (h - m * h.dot(m))
	if h.length() < 0.001:
		h = m.cross(Vector3(0.3, 0.8, 0.5))
	h = h.normalized()
	var v := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	v[main_axis] = m
	v[hint_axis] = h
	var third := 3 - main_axis - hint_axis
	v[third] = v[(third + 1) % 3].cross(v[(third + 2) % 3])
	return Basis(v[0], v[1], v[2])


func _solve(r: Dictionary, keys: Array, t: float) -> Array:
	var length: float = keys[-1]["t"]
	var loop: bool = r.get("loop", false)
	# Le bassin et le buste mènent, la tête et les mains suivent d'une image : le mouvement s'enchaîne.
	var lead := clampf(t + float(r.get("lead", 0.017)), 0.0, length) if not loop else t
	var g: Array[Transform3D] = []
	g.resize(BONES)
	var base := {}
	if r.has("base"):
		base = _sample_base(r["base"], fposmod(t * float(r.get("base_speed", 1.0)), ap.get_animation(r["base"]).length))
	g[0] = Transform3D.IDENTITY
	var hp := _val(keys, lead, "hip")
	var hr := _eul(_val(keys, lead, "hr"))
	var hips := Transform3D(hr, grest[1].origin + Vector3(hp[0], hp[1], hp[2]))
	if not base.is_empty():
		hips = Transform3D(hr * (base[1] as Transform3D).basis, (base[1] as Transform3D).origin + Vector3(hp[0], hp[1], hp[2]))
	g[1] = hips
	var chv := _val(keys, lead, "ch")
	var s1 := _eul([chv[0] * 0.4, chv[1] * 0.4, chv[2] * 0.4])
	var s2 := _eul([chv[0] * 0.6, chv[1] * 0.6, chv[2] * 0.6])
	g[2] = g[1] * Transform3D(rest[2].basis * s1, rest[2].origin)
	g[3] = g[2] * Transform3D(rest[3].basis * s2, rest[3].origin)
	var rel: float = _val(keys, t, "rel")[0]
	var id_q := Quaternion.IDENTITY
	var rel_body := Basis(id_q.slerp(hr.get_rotation_quaternion(), rel))
	var rel_chest := Basis(id_q.slerp(g[3].basis.get_rotation_quaternion(), rel))
	g[14] = Transform3D(rel_body * _eul(_val(keys, t, "hd")), g[3] * rest[14].origin)
	# Bras droit
	var mid := g[3] * Vector3(0, 0.134, 0)
	var slot_r := _arm(g, r, keys, t, "R", mid, rel_chest, Transform3D.IDENTITY, Vector3.INF)
	# Bras gauche : libre, ou sur le manche de l'arme
	var grip := Vector3.INF
	if r.has("grip") or keys[0].has("grip"):
		var gv := _val(keys, t, "grip")
		grip = Vector3(gv[0], gv[1], gv[2])
	_arm(g, r, keys, t, "L", mid, rel_chest, slot_r, grip)
	# Jambes
	for side in [["fl", 15, 1.0], ["fr", 19, -1.0]]:
		var ul: int = side[1]
		if not base.is_empty():
			var bb: Dictionary = base
			for b in [ul, ul + 1, ul + 2, ul + 3]:
				g[b] = g[sk.get_bone_parent(b)] * (bb[b] as Transform3D)
			continue
		var fv := _val(keys, t, side[0])
		var toe: float = fv[4] if fv.size() > 4 else 0.0
		var fyaw := Basis(Vector3.UP, deg_to_rad(fv[3]))
		var ankle := Vector3(fv[0], fv[2] + grest[17].origin.y, fv[1])
		# Pointe : la cheville monte quand le pied se plie vers l'avant.
		var fb := fyaw * Basis(Vector3.RIGHT, deg_to_rad(toe))
		ankle.y += absf(sin(deg_to_rad(toe))) * 0.09
		var body := Transform3D(hr, hips.origin) * Transform3D(Basis.IDENTITY, -grest[1].origin)
		ankle = ankle.lerp(body * ankle, rel)
		fb = rel_body * fb
		_leg(g, ul, ankle, fb)
	# Rotation du corps entier
	var rt := _val(keys, lead, "root")
	var rp: float = _val(keys, lead, "rp")[0]
	var rb := _eul(rt)
	var root_x := Transform3D(rb, Vector3(0, rp, 0) - rb * Vector3(0, rp, 0))
	var loc: Array = [root_x]
	for b in range(1, BONES):
		loc.append(g[sk.get_bone_parent(b)].affine_inverse() * g[b])
	return loc


func _arm(g: Array[Transform3D], r: Dictionary, keys: Array, t: float, s: String, mid: Vector3, relb: Basis, slot_r: Transform3D, grip: Vector3) -> Transform3D:
	var right := s == "R"
	var u := 9 if right else 4
	var slot := 13 if right else 8
	var mode: String = r.get(s + "m", "blade" if right else "hand")
	var pos: Vector3
	var w: Vector3
	var gripped := grip != Vector3.INF
	var gw := 0.0
	var pv := _val(keys, t, s)
	pos = mid + relb * (_dir(pv[0], 0.0) * pv[1] + Vector3(0, pv[2], 0))
	var wv := _val(keys, t, s + "w")
	w = relb * _dir(wv[0], wv[1])
	if gripped:
		gw = _val(keys, t, "gw")[0]
		pos = pos.lerp(slot_r * grip, gw)
	var shoulder: Vector3 = g[3] * rest[u].origin
	var roll := deg_to_rad(_val(keys, t, s + "r")[0])
	# Première estimation de l'avant-bras (pour l'orientation naturelle de la main).
	var elbow := _elbow(shoulder, pos, _pole(right, relb, pos - mid), 0.242, 0.40)
	var fore := (pos - elbow).normalized()
	var fs := 1.0 if right else -1.0      # sens des doigts sur l'axe X de la prise
	var sb: Basis
	match mode:
		"gun":
			var gx := w
			sb = _frame(0, gx, 1, relb * Vector3.UP)
			sb = Basis(gx.normalized(), roll) * sb
		"shield":
			sb = _frame(2, w, 1, relb * Vector3.UP)
			sb = Basis(w.normalized(), roll) * sb
		"book":
			# L'indication donne le sens du livre ; les pages regardent le porteur.
			w = relb * _dir(wv[0] + 180.0, 50.0 + wv[1] * 0.5)
			sb = _frame(1, w, 2, relb * _dir(wv[0], 20.0))
			sb = Basis(w.normalized(), roll) * sb
		_:
			var hint := fore * fs + relb * (g[3].basis * Vector3(0.12 * -fs, 0.05, 0.12)) * 0.5
			sb = _frame(1, w, 0, hint)
			if mode == "blade":
				# Le tranchant suit la trajectoire de la lame.
				var wn := _val(keys, t + 0.012, s + "w")
				var wp := _val(keys, t - 0.012, s + "w")
				var vel := (_dir(wn[0], wn[1]) - _dir(wp[0], wp[1])) / 0.024
				vel -= w * vel.dot(w)
				var k := smoothstep(4.0, 14.0, vel.length())
				if k > 0.0:
					var e := (relb * vel).normalized()
					if e.dot(sb.x) < 0.0:
						e = -e
					sb = _frame(1, w, 0, sb.x.lerp(e, k * 0.9))
			sb = Basis(w.normalized(), roll) * sb
	if gripped and gw > 0.0:
		var gb := _frame(1, slot_r.basis.y, 0, fore * fs)
		if r.get("Rm", "blade") == "gun":
			gb = _frame(1, slot_r.basis.y.lerp(slot_r.basis.x, 0.0), 0, fore * fs)
		sb = Basis(sb.get_rotation_quaternion().slerp(gb.get_rotation_quaternion(), gw))
	# Main puis poignet : la prise est exacte, le poignet absorbe une partie de l'angle.
	var hand_b := sb * rest[slot].basis.inverse()
	var hand_p := pos - hand_b * rest[slot].origin
	var wrist_b := hand_b
	var wrist_p := hand_p - wrist_b * rest[u + 3].origin
	var d := wrist_p - shoulder
	var maxl := 0.242 + 0.259 - 0.004
	if d.length() > maxl:
		var fix := d.normalized() * maxl - d
		wrist_p += fix
		hand_p += fix
	elbow = _elbow(shoulder, wrist_p, _pole(right, relb, pos - mid), 0.2424, 0.2594)
	g[u] = Transform3D(_limb(right, elbow - shoulder, wrist_p - elbow, relb), shoulder)
	g[u + 1] = Transform3D(_limb(right, wrist_p - elbow, elbow - shoulder, relb, true), elbow)
	g[u + 2] = Transform3D(wrist_b, wrist_p)
	g[u + 3] = Transform3D(hand_b, hand_p)
	g[slot] = g[u + 3] * rest[slot]
	return g[slot]


## Le coude pointe vers l'extérieur, vers le bas et un peu vers l'arrière.
func _pole(right: bool, relb: Basis, _to: Vector3) -> Vector3:
	return relb * Vector3(-0.7 if right else 0.7, -0.75, -0.45).normalized()


func _elbow(a: Vector3, c: Vector3, pole: Vector3, l1: float, l2: float) -> Vector3:
	var d := c - a
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var n := d.normalized()
	var x := (dist * dist + l1 * l1 - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(0.0, l1 * l1 - x * x))
	var p := (pole - n * pole.dot(n))
	if p.length() < 0.001:
		p = n.cross(Vector3.UP)
	return a + n * x + p.normalized() * h


## Oriente un os de bras : Y le long de l'os, Z = axe de pliure du coude (proche de la pose de repos).
func _limb(right: bool, along: Vector3, other: Vector3, relb: Basis, _fore := false) -> Basis:
	var y := along.normalized()
	var pole := relb * Vector3(-0.7 if right else 0.7, -0.75, -0.45)
	var h := pole.cross(y)
	if h.length() < 0.05:
		h = Vector3.UP
	return _frame(1, y, 2, h * (1.0 if right else -1.0))


func _leg(g: Array[Transform3D], u: int, ankle: Vector3, foot_b: Basis) -> void:
	var hip: Vector3 = g[1] * rest[u].origin
	var l1 := rest[u + 1].origin.length()
	var l2 := rest[u + 2].origin.length()
	var d := ankle - hip
	var maxl := l1 + l2 - 0.002
	if d.length() > maxl:
		ankle = hip + d.normalized() * maxl
	var fwd := (foot_b * Vector3(0, 0, 1) + g[1].basis * Vector3(0, 0, 1)).normalized()
	var knee := _elbow(hip, ankle, fwd, l1, l2)
	for i in 2:
		var y := ((knee - hip) if i == 0 else (ankle - knee)).normalized()
		g[u + i] = Transform3D(_frame(1, y, 0, fwd.cross(y)), hip if i == 0 else knee)
	g[u + 2] = Transform3D(foot_b * grest[u + 2].basis, ankle)
	g[u + 3] = g[u + 2] * rest[u + 3]


func _sample_base(clip: String, t: float) -> Dictionary:
	var a := ap.get_animation(clip)
	var out := {}
	for b in range(1, BONES):
		var x := rest[b]
		var path := NodePath("%s:%s" % [prefix, sk.get_bone_name(b)])
		var tr := a.find_track(path, Animation.TYPE_ROTATION_3D)
		if tr >= 0:
			x.basis = Basis(a.rotation_track_interpolate(tr, t))
		tr = a.find_track(path, Animation.TYPE_POSITION_3D)
		if tr >= 0:
			x.origin = a.position_track_interpolate(tr, t)
		out[b] = x
	return out


# ------------------------------------------------------------------ Écriture (clés réduites)
func _write(a: Animation, frames: Array, length: float) -> void:
	var n := frames.size() - 1
	for b in BONES:
		var path := NodePath("%s:%s" % [prefix, sk.get_bone_name(b)])
		var qs: Array = []
		var ps: Array = []
		for f in frames:
			var q: Quaternion = (f[b] as Transform3D).basis.orthonormalized().get_rotation_quaternion()
			if not qs.is_empty() and q.dot(qs[-1]) < 0.0:
				q = -q
			qs.append(q)
			ps.append((f[b] as Transform3D).origin)
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, path)
		for i in _reduce(n, func(i, j, k): return (qs[i] as Quaternion).slerp(qs[k], float(j - i) / (k - i)).angle_to(qs[j]) < TOL):
			a.rotation_track_insert_key(tr, length * i / n, qs[i])
		tr = a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(tr, path)
		if b > 1:
			a.position_track_insert_key(tr, 0.0, rest[b].origin)
		else:
			for i in _reduce(n, func(i, j, k): return (ps[i] as Vector3).lerp(ps[k], float(j - i) / (k - i)).distance_to(ps[j]) < 0.002):
				a.position_track_insert_key(tr, length * i / n, ps[i])


func _reduce(n: int, ok: Callable) -> Array:
	var out := [0]
	var i := 0
	while i < n:
		var best := i + 1
		for k in range(i + 2, mini(n, i + 16) + 1):
			var good := true
			for j in range(i + 1, k):
				if not ok.call(i, j, k):
					good = false
					break
			if not good:
				break
			best = k
		out.append(best)
		i = best
	return out
