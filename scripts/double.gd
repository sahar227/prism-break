extends "res://scripts/foe.gd"
## Mini boss. A bleached copy of the hero you picked, with your gun, your dash and your ultimate.

signal died
var title := "THE UNDERSTUDY"
var origin := Vector3.ZERO
var arena_r := 28.0
var state := "intro"
var stt := 0.0
var t := 0.0
var n := 0
var side := 1.0
var atk := 1.0
var dcd := 1.0
var dv := Vector3.ZERO
var dash_t := 0.0
var aimp := Vector3.ZERO
var ulted := false
var tired := 0
var _beam: MeshInstance3D
var _hit := false

func _ready() -> void:
	kind = "double"; maxhp = 2100.0 * Run.boss_hp(); hp = maxhp; rad = 0.9; mid = 1.3; col = Color(0.92, 0.94, 1.0); add_to_group("enemy"); collision_layer = G.L_ENEMY; collision_mask = G.L_WORLD | G.L_FIELD
	var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = 0.5; c.height = 2.2; cs.shape = c; cs.position.y = 1.1; add_child(cs); setup_model(Run.hero.model, 1.35)
	add_collision_exception_with(add_box(Vector3(1.7, 1.8, 1.4), Vector3(0, 1.1, 0), self, "body")); add_collision_exception_with(add_box(Vector3(1.0, 0.9, 1.0), Vector3(0, 2.4, 0), self, "head"))
	var g: Node3D = load("res://scripts/weapons.gd").world_copy(G.model(G.player.guns.DATA[Run.hero.gun].model)); model.add_child(g); g.position = [Vector3(0.265, 1.15, -0.33), Vector3(0.45, 1.13, -0.62), Vector3(0.24, 1.22, -0.36), Vector3(0.3, 0.86, -0.42)][Run.hero.gun]; g.scale = Vector3.ONE * 1.25; parts.append_array(G.meshes(g))
	for x in parts:   # drain the colour out of every surface, on copies
		for i in x.mesh.get_surface_count():
			var src: Material = x.get_surface_override_material(i) if x.get_surface_override_material(i) else x.mesh.surface_get_material(i); var mt: Material = src.duplicate(); var nm: String = src.resource_name; var gl := nm.begins_with("glow")
			var v := 0.12 if nm == "dark" else (0.9 if gl or nm in ["armor", "white"] else 0.6); G.tint(mt, Color(v, v, v * 1.04, 1.0), Color(1, 1, 1) if gl else Color.BLACK); x.set_surface_override_material(i, mt)
	_beam = MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = 1; cy.bottom_radius = 1; cy.height = 1; cy.radial_segments = 6; cy.material = G.level.glow(Color(1, 0.3, 0.4)); _beam.mesh = cy; _beam.top_level = true; _beam.visible = false; _beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_beam)

func take_hit(d: float, pos: Vector3, _dir: Vector3, info: Dictionary) -> bool:
	if not alive or state == "intro": return false
	if dash_t > 0.0: feedback(0, pos, false, info, true); return false      # it learned that from you
	var crit: bool = info.get("collider") is Node and info.collider.has_meta("tag") and info.collider.get_meta("tag") == "head"; d *= 1.7 if crit else 1.0
	if state == "tired": d *= 1.5
	hp -= d; feedback(d, pos, crit, info)
	if hp <= 0.0: _die()
	return true
func _go(s: String) -> void: state = s; stt = 0.0; n = 0; _beam.visible = false
func _muz() -> Vector3: return global_transform * Vector3(0.36, 1.6, -0.9)
func _dash(to: Vector3, tm := 0.24) -> void:
	to.y = 0; dv = to.normalized() * 34; dash_t = tm; dcd = randf_range(1.1, 2.2); _hit = false; Sfx.at("dash", global_position, 3); Fx.burst(center(), col, 14, 6, 0.12, 0.4, -dv.normalized(), 0)
	if (global_position + dv * tm - origin).length() > arena_r - 3: dv = ((origin - global_position) * Vector3(1, 0, 1)).normalized() * 34

func _physics_process(dt: float) -> void:
	tick_flash(dt); if not alive: return
	t += dt; stt += dt; atk -= dt; dcd -= dt; dash_t -= dt; var d := to_player(); var l := Vector2(d.x, d.z).length(); var fl := Vector3(d.x, 0, d.z).normalized(); var rage := hp < maxhp * 0.5; var hv := Vector3.ZERO; velocity.y -= 27 * dt; var gun: int = Run.hero.gun
	match state:
		"intro": if stt > 2.6: _go("fight")
		"fight":
			hv = (fl.cross(Vector3.UP) * side + fl * clampf((l - 13) * 0.2, -1, 1)).normalized() * 9.5; if fmod(t, 1.7) < dt and randf() < 0.6: side = -side
			if is_on_floor() and randf() < dt * 0.7: velocity.y = 11.5; Sfx.at("jump", global_position)
			if dcd <= 0: _dash(fl.cross(Vector3.UP) * side + Fx._rv() * 0.4)
			if rage and not ulted: ulted = true; _go("ult"); G.hud.card(Run.hero.ult, "...BUT NOT YOURS"); Sfx.play("overdrive", 2, 0.8)
			elif atk <= 0: _go("kick" if randf() < 0.25 and l < 16 else "shoot"); aimp = G.player.center()
		"shoot":
			hv = fl.cross(Vector3.UP) * side * 5.0; var m := _muz()
			match gun:
				0: if stt > 0.35 + n * 0.075: n += 1; G.shots.eshot(m, lead(m, 34, 0.4) + Fx._rv() * 0.05, 34, col, 6); Sfx.at("pixie", m, -2, 0.8); if n >= 14: _rest()
				1: if stt > 0.5 + n * 0.75: n += 1; Sfx.at("boom", m, 3, 0.9); Fx.flash(m, col, 0.8, 0.12, false); for i in 11: G.shots.eshot(m, lead(m, 27, 0.4) + Fx._rv() * 0.17, 27, col, 7, 0.24); if n >= 3: _rest()
				2:
					hv *= 0.4; var c := fmod(stt, 1.15); if c < 0.7: aimp = aimp.lerp(G.player.center(), 1 - exp(-dt * 10))
					var dir := (aimp - m).normalized(); var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(m, m + dir * 90, G.L_WORLD)); var e: Vector3 = h.position if h else m + dir * 90
					_beam.visible = c < 0.95; var w := 0.02 if c < 0.7 else 0.05; _beam.global_transform = Transform3D(Fx._along(dir).scaled_local(Vector3(w, m.distance_to(e), w)), (m + e) * 0.5)
					if c >= 0.95 and n <= int(stt / 1.15): n += 1; Fx.beam(m, e, col, 0.2, 0.35); Sfx.at("lance", m, 5, 0.8); Fx.burst(e, col, 12, 9); var pc: Vector3 = G.player.center(); if Geometry3D.get_closest_point_to_segment(pc, m, e).distance_to(pc) < 0.7: G.player.hurt(20, m)
					if n >= 3 and c > 1.0: _rest()
				_: if stt > 0.35 + n * 0.3: n += 1; Sfx.at("gum", m, 3, 0.9); var pv: Vector3 = G.player.velocity; G.shots.mortar(m, G.level.ground(G.player.global_position + Vector3(pv.x, 0, pv.z) * 0.5 * (n % 3) + Fx._rv() * Vector3(1.5, 0, 1.5)), G.RAINBOW[n % 7].lerp(col, 0.6), 13, 2.8, 0.95); if n >= 6: _rest()
		"kick":
			if n == 0 and stt > 0.4: n = 1; _dash(fl, 0.42); Fx.flash(center(), Color(1, 0.4, 0.4), 1.2, 0.2)
			elif n == 0: Fx.burst(center(), Color(1, 0.5, 0.5), 1, 4, 0.1, 0.3)
			elif dash_t <= 0: _rest()
			if n == 1 and not _hit and near(G.player.center()) < 1.4: _hit = true; Sfx.at("stomp", center(), 3, 1.4); if G.player.hurt(20, center()): G.player.velocity += fl * 18 + Vector3.UP * 9
		"ult":
			if stt > 0.8 + n * 0.5 and n < 9:
				n += 1; Sfx.at("explode", center(), 1, 1.3); Fx.ring(center(), col, 7, 0.4)
				for i in 18: var a := i * TAU / 18 + n * 0.17; G.shots.eshot(center(), Vector3(sin(a), -0.03, cos(a)), 15, col, 8, 0.38)
				if n % 3 == 0: G.shots.shockwave(global_position, col, 28, 17, 12)
			if stt > 5.8: _rest(); stt = -0.6
		"tired": if stt > 1.5: _go("fight"); atk = 0.5 if rage else 1.0
	if dash_t > 0: velocity = dv
	else: velocity.x = lerpf(velocity.x, hv.x, 1 - exp(-dt * 9)); velocity.z = lerpf(velocity.z, hv.z, 1 - exp(-dt * 9))
	rotation.y = lerp_angle(rotation.y, atan2(-fl.x, -fl.z), 1 - exp(-dt * 14)); move_and_slide()
	if global_position.y < origin.y - 8: global_position = origin + Vector3.UP * 4; velocity = Vector3.ZERO
	model.rotation = model.rotation.lerp(Vector3(0.45 if state == "tired" else (-0.25 if dash_t > 0 else 0.0), 0, -side * 0.12 if state == "fight" else 0.0), 1 - exp(-dt * 10)); model.position.y = absf(sin(t * 9)) * 0.1 * minf(1, velocity.length() / 6) if is_on_floor() else 0.0
func _rest() -> void:
	tired += 1; atk = randf_range(0.7, 1.3); _go("tired" if tired % 2 == 0 or ulted and state == "ult" else "fight")
	if state == "tired": Sfx.at("empty", center(), 6, 0.6); Fx.smoke(center(), col, 5, 1.2)

func _die() -> void:
	alive = false; hp = 0; _beam.visible = false; G.on_kill("UNDERSTUDY", {}); G.add_style("ONLY ONE YOU", 140); G.slowmo(0.2, 1500); Sfx.play("crack", 4)
	for i in 10: Fx.burst(center() + Fx._rv(), G.RAINBOW[i % 7], 14, 10); Sfx.at("crack", center(), 0, 1.0 + i * 0.06); model.scale = Vector3.ONE * (1.35 + 0.04 * (i % 2)); await get_tree().create_timer(0.09).timeout
	var c := center(); Fx.explosion(c, Run.hero.col, 9, true); Fx.confetti(c, Run.hero.col, 200, 26, 0.35, true); Sfx.play("explode_big", 4); Fx.shake(1.0); for i in 7: Fx.ring(c, G.RAINBOW[i], 9 + i * 3, 0.6 + i * 0.12, Fx._rv() + Vector3.UP); Fx.paint_kill(c + Fx._rv() * 5, G.RAINBOW[i], 5)
	G.level.drop(c, 8); died.emit(); queue_free()
