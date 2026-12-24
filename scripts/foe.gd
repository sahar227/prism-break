extends CharacterBody3D
## Shared damage feedback for everything hostile.

var kind := ""
var hp := 100.0
var maxhp := 100.0
var rad := 0.6
var mid := 1.0
var col := Color(1, 0.3, 0.2)
var model: Node3D
var alive := true
var parts: Array = []
var _flash := -1.0       # above 0: lit. It then rests 0.1 s, so fast guns make enemies blink, not glow
var burn_t := 0.0
var burn_d := 0.0
var chill_t := 0.0
var mark_t := 0.0
var acid_t := 0.0
var hits := 0            # for Layering
var _btick := 0.0
static var flash_mat: StandardMaterial3D

func center() -> Vector3: return global_position + Vector3.UP * mid
func radius() -> float: return rad
## Distance from a point to our surface (bosses with many parts override this).
func near(p: Vector3) -> float: return maxf(0.0, center().distance_to(p) - rad)
func pull(_v: Vector3) -> void: pass

func add_box(size: Vector3, at: Vector3, parent: Node, tag := "", layer := 4) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = layer; b.collision_mask = 0; b.set_meta("own", self); b.set_meta("tag", tag)
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c); parent.add_child(b); b.position = at; return b

## Hold still (or let go) without losing hitboxes.
func freeze(on: bool) -> void:
	for c in find_children("*", "CollisionObject3D", true, false) + [self]: c.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

func setup_model(n: String, s := 1.0) -> Node3D:
	model = G.model(n); model.scale = Vector3.ONE * s; add_child(model); parts = G.meshes(model)
	if flash_mat == null:
		flash_mat = StandardMaterial3D.new(); flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; flash_mat.albedo_color = Color(1.6, 1.6, 1.8, 0.75); flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return model

func joint(n: String) -> Node3D: return model.find_child(n, true, false) as Node3D

func feedback(dmg: float, pos: Vector3, crit: bool, info: Dictionary, blocked := false) -> void:
	crit = crit or info.get("rc", false)
	if blocked:
		Sfx.at("shield", pos, -2); Fx.burst(pos, Color(0.8, 0.85, 1), 5, 8, 0.08, 0.25); Fx.number(pos, dmg, Color(0.6, 0.62, 0.72)); G.hud.hitmark(false, false); return
	if not info.get("quiet", false): G.hud.hitmark(crit, hp <= 0.0); Sfx.play("crit" if crit else "hit", -5)
	G.landed += 1
	Fx.number(pos, dmg, Color(1, 0.9, 0.25) if crit else Color.WHITE, crit); Fx.burst(pos, col, 4 if not crit else 10, 9, 0.1, 0.3)
	if G.player: G.player.gain(minf(dmg, 150.0) * 0.022)
	if _flash <= -0.1:
		_flash = 0.055
		for p in parts: if is_instance_valid(p): p.material_overlay = flash_mat

func tick_flash(dt: float) -> void:
	chill_t -= dt; mark_t -= dt; acid_t -= dt
	if acid_t > 0.0 and alive and randf() < dt * 5.0: Fx.burst(center() + Fx._rv() * rad * 0.7, Color(0.6, 1, 0.1), 1, 3, 0.13, 0.4, Vector3.DOWN)
	if burn_t > 0.0 and alive:
		burn_t -= dt; _btick -= dt
		if _btick <= 0.0: _btick = 0.35; Fx.burst(center() + Fx._rv() * rad * 0.6, Color(1, 0.35, 0.3), 5, 4, 0.14, 0.45, Vector3.UP, -6.0); G.shots.damage(self, burn_d, center(), Vector3.UP, {quiet = true, dot = true})
		if burn_t <= 0.0: burn_d = 0.0
	if not is_inside_tree(): return
	if _flash > 0.0:
		_flash -= dt
		if _flash <= 0.0:
			for p in parts: if is_instance_valid(p): p.material_overlay = null
	else: _flash -= dt

func to_player() -> Vector3: return G.player.center() - center()
func can_see(from: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, G.player.center(), G.L_WORLD)).is_empty()
func lead(from: Vector3, speed: float, k := 0.7) -> Vector3:
	var t := from.distance_to(G.player.center()) / (speed * Run.foe_shot())
	return (G.player.center() + G.player.velocity * Vector3(1, 0.25, 1) * t * k - from).normalized()
