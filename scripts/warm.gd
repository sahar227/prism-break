extends Node
## Browser build: draws every model and effect once behind the loading screen, so nothing has to compile mid-fight.
var q := []
var hold: Node3D
var n := 0

## One of every shader and material stays alive (in G.keep), so the browser never has to rebuild one mid-fight.
func _mats() -> void:
	var keep: Array = G.keep
	for f in ResourceLoader.list_directory("res://shaders"): if f.ends_with(".gdshader"): keep.append(load("res://shaders/" + f))
	var ms := [G.level.glow(Color.WHITE), G.level.field_mat]
	for add in [false, true]:
		for ward in [false, true]:
			var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(1, 1, 1, 0.5)
			if add: m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			if ward: m.emission_enabled = true; m.rim_enabled = true
			ms.append(m)
	var rail := ShaderMaterial.new(); rail.shader = load("res://shaders/rail.gdshader"); ms.append(rail); keep.append_array(ms)
	for side in 2:      # one set beside the flashing light, one far from it: they compile differently
		for i in ms.size() + 3:
			var x: GeometryInstance3D
			if i < ms.size(): x = MeshInstance3D.new(); var b := SphereMesh.new(); b.radius = 0.3; b.height = 0.6; b.material = ms[i]; x.mesh = b
			else: x = Label3D.new(); x.text = "HYDRA"; x.font = G.hud.fnum; x.billboard = BaseMaterial3D.BILLBOARD_ENABLED if i < ms.size() + 2 else BaseMaterial3D.BILLBOARD_DISABLED; x.no_depth_test = i == ms.size() + 1; x.fixed_size = i == ms.size() + 1; x.pixel_size = 0.001 if i == ms.size() + 1 else 0.006
			x.set_meta("n", 9999); hold.add_child(x); x.position = Vector3(i * 0.6 - 2.5, 1.5, 0) if side == 0 else Vector3(i * 6.0 - 24, 14, -40)

func _ready() -> void:
	hold = Node3D.new(); G.level.menu_cam.add_child(hold); hold.position = Vector3(0, 0, -9); _mats()
	for f in ResourceLoader.list_directory("res://assets/models"): if f.ends_with(".glb"): q.append(f.get_basename())
	for f in ResourceLoader.list_directory("res://assets/audio"): if f.ends_with(".wav") and not f.begins_with("mus_"): Sfx._snd(f.get_basename())

func _process(_d: float) -> void:
	n += 1; var p: Vector3 = hold.global_position
	if n % 6 == 1:
		Fx.flash(p, G.RAINBOW[n % 7], 1.0, 0.4); Fx.ring(p, Color.WHITE, 2, 0.4, Vector3(0, 0.5, 1)); Fx.beam(p - Vector3.ONE, p + Vector3.ONE, Color.WHITE, 0.1, 0.4); Fx.pillar(p, Color.WHITE, 1, 4, 0.4); Fx.marker(p, Color.WHITE, 2, 0.4)
		Fx.burst(p, Color.WHITE, 6); Fx.confetti(p, Color.WHITE, 6); Fx.smoke(p, Color.WHITE, 3); Fx.number(p, 10, Color.WHITE)
		G.shots.eshot(p, Vector3.UP, 1, Color.WHITE, 0, 0.3, {life = 0.3}); G.shots.shockwave(p, Color.WHITE, 2.0, 6.0, 0.0)
	for c in hold.get_children(): if n - c.get_meta("n") > 3: c.queue_free()
	for i in 2:
		if q: var m: Node3D = G.model(q.pop_back()); m.set_meta("n", n); hold.add_child(m); m.position.x = i * 2.0 - 1.0
	if q.is_empty() and n > 45:
		for c in hold.get_children(): if c is Label3D: c.hide(); c.reparent(G)      # keeps the text materials alive too
		hold.queue_free(); G.shots.clear(); queue_free(); if OS.has_feature("web"): JavaScriptBridge.eval("window.prismReady && window.prismReady()")
