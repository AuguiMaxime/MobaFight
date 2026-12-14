class_name Zone
extends Node3D
## Zone au sol : dégâts périodiques, soin, impact retardé (météore) ou piège.

var team := Combat.TEAM_PLAYER
var source: Actor
var radius := 3.0
var mult := 0.3
var tick := 0.5
var duration := 3.0
var delay := 0.0
var heal_tick := 0.0     # fraction des PV max des alliés par tick
var opts := {}
var color := Color(1, 0.4, 0.1)
var follow: Node3D
var is_trap := false

var _t := 0.0
var _tick_acc := 0.0
var _disc: MeshInstance3D
var _triggered := false


func _ready() -> void:
	if delay > 0.0:
		Fx.telegraph(global_position, radius, color, delay)
	else:
		_make_disc()


func _make_disc() -> void:
	_disc = Fx.disc(radius, color, 0.5 if is_trap else 0.3)
	_disc.position = Vector3(0, 0.07, 0)
	if is_trap:
		_disc.scale = Vector3(0.6, 1, 0.6)
	add_child(_disc)


func _physics_process(delta: float) -> void:
	_t += delta
	if is_instance_valid(follow):
		global_position = Vector3(follow.global_position.x, 0, follow.global_position.z)
	if delay > 0.0:
		if _t >= delay and not _triggered:
			_triggered = true
			Fx.burst(global_position + Vector3(0, 0.5, 0), radius, color, 0.4)
			Fx.ring(global_position, radius * 1.2, color, 0.5)
			for a in Combat.in_radius(team, global_position, radius):
				Combat.hit(_src(), a, mult, opts)
			queue_free()
		return
	if is_trap:
		var foes := Combat.in_radius(team, global_position, radius)
		if not foes.is_empty():
			Fx.burst(global_position, 1.2, color, 0.25)
			Combat.hit(_src(), foes[0], mult, opts)
			queue_free()
			return
	else:
		_tick_acc += delta
		if _tick_acc >= tick:
			_tick_acc -= tick
			for a in Combat.in_radius(team, global_position, radius):
				Combat.hit(_src(), a, mult, opts)
			if heal_tick > 0.0:
				for a in Combat.allies_of(team):
					if Combat.flat_dist(a.global_position, global_position) <= radius:
						a.heal(a.max_hp * heal_tick)
			if _disc:
				_disc.scale = Vector3.ONE * (1.0 if _disc.scale.x < 1.0 else 0.96)
	if _t >= duration:
		queue_free()


func _src() -> Actor:
	return source if is_instance_valid(source) else null
