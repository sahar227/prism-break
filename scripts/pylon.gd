extends "res://scripts/foe.gd"
## A reactor. Rooms use it as an objective that keeps calling drones; the Eclipse hides behind four of them.
var boss = null
var every := 6.0
var state := "idle"
var stt := 0.0
var t := 0.0
var calls := 0
var title := "REACTOR"

func _ready() -> void:
	kind = "pylon"; maxhp = (560.0 * Run.boss_hp()) if boss else 210.0 * Run.foe_hp(); hp = maxhp; rad = 1.1; mid = 1.7; col = Color(1, 0.75, 0.35); add_to_group("enemy"); collision_layer = 0; collision_mask = 0; t = randf() * 3
	setup_model("pylon", 1.25); add_box(Vector3(2.0, 4.2, 2.0), Vector3(0, 2.0, 0), self, "pylon"); model.scale = Vector3.ONE * 0.01; create_tween().tween_property(model, "scale", Vector3.ONE * 1.25, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	Fx.pillar(global_position, col, 1.2, 24, 0.9); Sfx.at("combine", global_position, 2)
func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or boss and not boss.active: return false
	hp -= d; feedback(d, pos, false, info); if hp <= 0.0: _die()
	return true
func _die() -> void:
	alive = false; var c := center(); remove_from_group("enemy"); G.on_kill("REACTOR", {}); Fx.explosion(c, col, 5, true); Fx.confetti(c, col, 60, 15, 0.28, true); Sfx.play("explode_big", 0, 1.2); Fx.paint_kill(c, G.RAINBOW[randi() % 7], 5); G.level.drop(c, 3); Fx.shake(0.5)
	if boss: boss.hand_down(self)
	queue_free()
func _physics_process(dt: float) -> void:
	tick_flash(dt); if not alive: return
	t += dt; var sp := joint("spin"); if sp: sp.rotate_y(dt * 2.0)
	if boss: return
	if t > every and G.level.alive_count() < 9 and calls < 8:
		t = 0.0; calls += 1; Fx.ring(global_position + Vector3.UP * 0.2, col, 5, 0.5); var l: Array = G.level._mix(2.0); G.level.spawn(l[0], global_position + Vector3(randf_range(-2.5, 2.5), 0.4 if l[0] != "wisp" else 3.0, 2.4))
