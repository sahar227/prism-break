extends CanvasLayer
## HUD, menus, results and the full-screen post effect. Everything is drawn in one Control.

const INK := Color(0.075, 0.055, 0.16)
var post: ShaderMaterial
var view: Control
var menu: Control
var body: Control
var disp: FontVariation
var fnum: Font
var toast_txt := ""
var toast_t := 0.0
var toast_d := 1.0
var card_a := ""
var card_b := ""
var card_t := 0.0
var card_i := -1
var hit_t := 0.0
var hit_crit := false
var kill_t := 0.0
var hurts := []
var feed := []
var boss_name := ""
var _hurt := 0.0
var _low := 0.0           # 0 healthy .. 1 nearly dead, eased
var _beat := 0.0          # heartbeat phase
var _ripple := 9.0
var _white := 0.0
var _hp := 100.0
var _bosshp := 0.0
var _rank_pop := 0.0
var _dead := 0.0
var _res := false
var mode := "title"
var sel := 0
var lineup_on := false
var picking := false
var picked := ""
var _fus := ""
var _ft := 0.0
var _ids := []
var _ptitle := ""

func _ready() -> void:
	G.hud = self; layer = 2; process_mode = PROCESS_MODE_ALWAYS
	disp = FontVariation.new(); disp.base_font = load("res://assets/fonts/Unbounded.ttf"); disp.variation_opentype = {"wght": 850}; fnum = load("res://assets/fonts/ChakraPetch-Bold.ttf")
	var pl := CanvasLayer.new(); pl.layer = 1; add_child(pl); var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; post = ShaderMaterial.new(); post.shader = load("res://shaders/post.gdshader"); r.material = post; pl.add_child(r)
	view = Control.new(); view.set_anchors_preset(Control.PRESET_FULL_RECT); view.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(view); view.draw.connect(_draw_hud)
	G.styled.connect(func(l, p): feed.push_front({l = l, p = p, t = 0.0}); if feed.size() > 6: feed.resize(6))
	G.ranked.connect(func(_r): _rank_pop = 1.0)
	menu = Control.new(); menu.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(menu); _title()

# ------------------------------------------------------------------ menus
func _sb(c: Color, skew := 0.18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.skew = Vector2(skew, 0); s.set_corner_radius_all(3); s.content_margin_left = 30; s.content_margin_right = 30; s.content_margin_top = 11; s.content_margin_bottom = 11; return s
func _btn(t: String, f: Callable, c := Color(1, 0.16, 0.42)) -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.add_theme_font_override("font", disp); b.add_theme_font_size_override("font_size", 22); b.custom_minimum_size = Vector2(380, 58)
	b.add_theme_stylebox_override("normal", _sb(INK)); b.add_theme_stylebox_override("hover", _sb(c)); b.add_theme_stylebox_override("pressed", _sb(c.darkened(0.2))); var fs := _sb(c); b.add_theme_stylebox_override("focus", fs)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(k, Color.WHITE)
	b.mouse_entered.connect(func(): Sfx.play("ui_hover", -4); b.grab_focus()); b.pressed.connect(func(): Sfx.play("ui_click"); f.call()); return b
func _lab(t: String, s: int, f: Font, c := INK) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_override("font", f); l.add_theme_font_size_override("font_size", s); l.add_theme_color_override("font_color", c); return l
func _col(x := 110.0, y := 0.0) -> VBoxContainer:
	for c in menu.get_children(): c.queue_free()
	menu.visible = true; var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); menu.add_child(v); v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); v.offset_left = x; v.offset_top = y; v.offset_right = x + 620; v.alignment = BoxContainer.ALIGNMENT_CENTER; return v
func _first(v: Node) -> void:
	for c in v.get_children(): if c is Button: c.grab_focus.call_deferred(); return

func _title() -> void:
	mode = "title"; if G.level.is_node_ready() or lineup_on: G.level.show_heroes(false)
	lineup_on = false; var v := _col(); var t := _lab("PRISM\nBREAK", 118, disp); t.add_theme_constant_override("line_spacing", -34); v.add_child(t)
	v.add_child(_lab("The Achromat bleached the city. Shoot the color back in.", 23, fnum)); _gap(v, 16)
	v.add_child(_btn("PLAY", _select)); v.add_child(_btn("STUDIO   %d LIGHT" % Run.light, _studio, G.RAINBOW[5]))
	v.add_child(_btn("SETTINGS", func(): _settings(_title), G.RAINBOW[4]))
	if not G.web: v.add_child(_btn("QUIT", func(): get_tree().quit(), G.RAINBOW[1]))
	if Run.runs > 0: _gap(v, 6); v.add_child(_lab("Runs %d     Wins %d     Furthest room %d" % [Run.runs, Run.wins, Run.best], 20, fnum))
	_first(v)
func _veil() -> void: var r := ColorRect.new(); r.color = Color(0.95, 0.94, 1, 0.55); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; menu.add_child(r); menu.move_child(r, 0)
func _gap(v: Node, h: float) -> void: var g := Control.new(); g.custom_minimum_size.y = h; v.add_child(g)
func _panel(c := Color(1, 1, 1, 0.93), m := 26) -> PanelContainer: var b := PanelContainer.new(); var sb := _sb(c, 0.0); sb.set_content_margin_all(m); sb.set_corner_radius_all(8); b.add_theme_stylebox_override("panel", sb); return b
func _wrap(t: String, s: int, f: Font, w: float, c := INK) -> Label: var l := _lab(t, s, f, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = w; return l

# hero select ---------------------------------------------------------------
func _select(i := -1) -> void:
	if i < 0: i = clampi(Run.last_hero, 0, 3)
	mode = "select"; sel = i; lineup_on = true; G.level.show_heroes(true); var h: Dictionary = Run.HEROES[i]; var open: bool = h.id in Run.unlocked
	var v := _col(70); v.offset_right = 600; v.add_child(_lab(h.name, 82, disp)); var box := _panel(); v.add_child(box); var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 5); box.add_child(g)
	g.add_child(_lab(h.role, 24, disp, h.col.darkened(0.35))); g.add_child(_lab("%s     Health %d     Speed %d%%     Dashes %d" % [G.level.G_DATA[h.gun].name, h.hp, h.speed * 100, h.dash], 19, fnum)); _gap(g, 8)
	for x in [[h.passive, h.pdesc], [h.ult + "   Q", h.udesc]]: g.add_child(_lab(x[0], 19, disp, h.col.darkened(0.35))); g.add_child(_wrap(x[1], 20, fnum, 460)); _gap(g, 6)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row)
	for k in 4:
		var u: Dictionary = Run.HEROES[k]; var b := _btn(u.name, func(): _select(k), u.col); b.custom_minimum_size = Vector2(112, 50); b.add_theme_font_size_override("font_size", 17); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; for q in ["normal", "hover", "focus", "pressed"]: var sb: StyleBoxFlat = _sb(u.col.darkened(0.25) if k == i else (u.col if q != "normal" else INK), 0.1); sb.content_margin_left = 8; sb.content_margin_right = 8; b.add_theme_stylebox_override(q, sb)
		if not u.id in Run.unlocked: b.text = u.name + "\n%d" % u.cost; b.add_theme_font_size_override("font_size", 13)
		row.add_child(b)
	var go: Button
	if open: go = _btn("START RUN", func(): menu.visible = false; G.level.start_run(i), G.RAINBOW[0])
	elif Run.light >= h.cost: go = _btn("UNLOCK   %d LIGHT" % h.cost, func(): Run.buy_hero(i); Sfx.play("weapon_get", 3); _select(i), G.RAINBOW[2])
	else: go = _btn("LOCKED   %d / %d LIGHT" % [Run.light, h.cost], func(): Sfx.play("empty"), Color(0.45, 0.45, 0.55))
	v.add_child(go); v.add_child(_btn("BACK", _title, G.RAINBOW[4])); go.grab_focus.call_deferred()

# permanent upgrades ----------------------------------------------------------
func _studio() -> void:
	mode = "title"; var v := _col(); v.offset_right = 860; v.add_child(_lab("STUDIO", 72, disp)); v.add_child(_lab("%d LIGHT.  Every run earns some, win or lose. These last forever." % Run.light, 22, fnum)); _gap(v, 6)
	for i in Run.PERKS.size():
		var p: Dictionary = Run.PERKS[i]; var l: int = Run.perks.get(p.id, 0); var can: bool = l < 3 and Run.light >= p.cost[l]
		var b := _btn("", _buy.bind(i), G.RAINBOW[i + 1] if can else Color(0.45, 0.45, 0.55)); b.custom_minimum_size = Vector2(740, 62); v.add_child(b)
		var h := HBoxContainer.new(); h.set_anchors_preset(Control.PRESET_FULL_RECT); h.offset_left = 34; h.offset_right = -30; h.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(h)
		for x in [[p.n, disp, 20, 250], [p.d, fnum, 20, 300], ["%d/3" % l, fnum, 20, 50], ["MAX" if l >= 3 else str(p.cost[l]), disp, 20, 60]]: var q := _lab(x[0], x[2], x[1], Color.WHITE); q.custom_minimum_size.x = x[3]; q.size_flags_vertical = Control.SIZE_SHRINK_CENTER; q.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(q)
	_gap(v, 6); v.add_child(_btn("BACK", _title, G.RAINBOW[4])); _first(v)

func _buy(i: int) -> void:
	if Run.buy_perk(i): Sfx.play("weapon_get", 0); _studio()
	else: Sfx.play("empty")

# upgrade cards ---------------------------------------------------------------
func pick(title: String, ids: Array) -> void:
	picking = true; picked = ""; _ids = ids; _ptitle = title; mode = "pick"
	if G.bot: return
	get_tree().paused = true; Sfx.muffle(true); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; Sfx.play("combo", 0, 1.2); _cards()
func _cards() -> void:
	for c in menu.get_children(): c.queue_free()
	menu.visible = true; var dim := ColorRect.new(); dim.color = Color(INK, 0.62); dim.set_anchors_preset(Control.PRESET_FULL_RECT); menu.add_child(dim)
	var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_FULL_RECT); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 26); menu.add_child(v)
	var t := _lab(_ptitle, 50, disp, Color.WHITE); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 26); v.add_child(row); var i := 0
	for id in _ids:
		var u: Dictionary = Run.info(id); var c: Color = u.col; var b := Button.new(); b.custom_minimum_size = Vector2(330, 400); row.add_child(b); b.pivot_offset = Vector2(165, 200)
		var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.97, 0.97, 1.0); sb.set_corner_radius_all(14); var hv := sb.duplicate(); hv.border_color = c; hv.set_border_width_all(9); b.add_theme_stylebox_override("normal", sb); for k in ["hover", "focus", "pressed"]: b.add_theme_stylebox_override(k, hv)
		b.focus_entered.connect(func(): var tw := b.create_tween(); tw.tween_property(b, "scale", Vector2.ONE * 1.06, 0.12)); b.focus_exited.connect(func(): var tw := b.create_tween(); tw.tween_property(b, "scale", Vector2.ONE, 0.12)); b.mouse_entered.connect(func(): Sfx.play("ui_hover", -4); b.grab_focus()); b.pressed.connect(_choose.bind(id))
		var top := Control.new(); top.set_anchors_preset(Control.PRESET_FULL_RECT); top.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(top); top.draw.connect(func(): var r := StyleBoxFlat.new(); r.bg_color = c; r.set_corner_radius_all(10); r.draw(top.get_canvas_item(), Rect2(12, 12, 306, 158)); _icon(top, Vector2(165, 91), u.i, u.get("gun", u.get("gi", int(id.substr(4)) if id.begins_with("gun:") else 0))))
		var x := VBoxContainer.new(); x.position = Vector2(24, 182); x.size = Vector2(282, 200); x.mouse_filter = Control.MOUSE_FILTER_IGNORE; x.add_theme_constant_override("separation", 5); b.add_child(x)
		var lv: int = Run.got.get(id, 0); for l in [_lab(u.tier + ("     LEVEL %d" % (lv + 1) if lv > 0 else ""), 16, fnum, c.darkened(0.4)), _wrap(u.n, 23, disp, 282), _wrap(u.d, 21, fnum, 282)]: l.mouse_filter = Control.MOUSE_FILTER_IGNORE; x.add_child(l)
		var hi := Run.hint(id) if Run.UP.has(id) else ""
		if hi: var hl := _wrap(hi, 15, fnum, 262, G.RAINBOW[5].darkened(0.1) if not hi.begins_with("COMP") else Color("e0148a")); hl.position = Vector2(24, 336); hl.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(hl)
		var kl := _lab(str(i + 1), 18, disp, Color(INK, 0.4)); kl.position = Vector2(294, 366); kl.mouse_filter = Control.MOUSE_FILTER_IGNORE; b.add_child(kl)
		b.scale = Vector2(0.01, 1); var tw := b.create_tween(); tw.tween_interval(i * 0.07); tw.tween_property(b, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT); if i == 0: b.grab_focus.call_deferred()
		i += 1
	var rr := HBoxContainer.new(); rr.alignment = BoxContainer.ALIGNMENT_CENTER; rr.add_theme_constant_override("separation", 20); v.add_child(rr)
	if Run.UP.has(_ids[0]) and not Run.UP[_ids[0]].has("pact") and Run.rerolls > 0: rr.add_child(_btn("REROLL   %d LEFT" % Run.rerolls, func(): Run.rerolls -= 1; _ids = Run.reoffer(); _cards(), G.RAINBOW[4]))
	rr.add_child(_btn("SKIP   +20 SHARDS", func(): Run.add_shards(20); _choose(""), G.RAINBOW[2].darkened(0.25)))
func _choose(id: String) -> void:
	if not picking: return
	picked = id; picking = false; mode = "play"
	if not G.bot: get_tree().paused = false; Sfx.muffle(false); menu.visible = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; Sfx.play("ui_click")

## Flat white glyphs, drawn so they stay sharp at any size.
func _icon(n: Control, c: Vector2, k: String, gun := 0, s := 1.0, col := Color.WHITE) -> void:
	var P := func(a: Array):
		var o := PackedVector2Array(a.map(func(q): return c + Vector2(q[0], q[1]) * s)); _poly(n, o, col)
	match k:
		"star": for i in 4: var a := i * PI / 2; _poly(n, PackedVector2Array([c + Vector2(0, -56 * s).rotated(a), c + Vector2(13 * s, -13 * s).rotated(a), c, c + Vector2(-13 * s, -13 * s).rotated(a)]), col)
		"chev": for i in 3: P.call([[-50 + i * 34, -40], [-26 + i * 34, -40], [8 + i * 34, 0], [-26 + i * 34, 40], [-50 + i * 34, 40], [-16 + i * 34, 0]])
		"drop": _circ(n, c + Vector2(0, 16) * s, 33 * s, col); P.call([[0, -56], [28, 0], [-28, 0]])
		"heart":
			for x in [-1, 1]: _circ(n, c + Vector2(x * 21, -16) * s, 25 * s, col)
			P.call([[-43, -4], [0, -12], [43, -4], [0, 48]])
		"boom":
			for i in 8: var a := i * TAU / 8; _poly(n, PackedVector2Array([c + Vector2(0, (-58 if i % 2 == 0 else -46) * s).rotated(a), c + Vector2(15 * s, -20 * s).rotated(a), c + Vector2(-15 * s, -20 * s).rotated(a)]), col)
			_circ(n, c, 26 * s, col)
		"bolt": P.call([[14, -58], [-34, 8], [-4, 8]]); P.call([[-14, 58], [34, -8], [4, -8]]); P.call([[-4, 8], [-20, -8], [4, -8], [20, 8]])
		"flame": _circ(n, c + Vector2(0, 20) * s, 32 * s, col); P.call([[-32, 18], [-26, -20], [-10, -4], [4, -58], [22, -14], [30, -26], [32, 18]])
		"shield": P.call([[0, -54], [44, -36], [38, 14], [0, 54], [-38, 14], [-44, -36]])
		"shard": P.call([[0, -54], [32, -8], [0, 54], [-32, -8]])
		"duck": _circ(n, c + Vector2(12, -24) * s, 24 * s, col); P.call([[-52, -8], [-30, 4], [34, 0], [40, 22], [20, 46], [-24, 46], [-46, 24]]); P.call([[32, -34], [60, -22], [32, -12]])
		"gun":
			match gun:
				0: P.call([[-54, -20], [50, -20], [58, -8], [50, 6], [-54, 6]]); P.call([[-44, 6], [-16, 6], [-24, 42], [-50, 42]])
				1: P.call([[-54, -14], [8, -14], [8, 10], [-54, 10]]); P.call([[8, -14], [54, -34], [54, 30], [8, 10]]); P.call([[-46, 10], [-22, 10], [-30, 42], [-52, 42]])
				2: P.call([[-60, -4], [64, -8], [64, 0], [-60, 10]]); P.call([[-22, -22], [16, -22], [16, -12], [-22, -12]]); P.call([[-44, 8], [-24, 8], [-32, 38], [-50, 38]])
				4: _arc(n, c + Vector2(0, -6) * s, 34 * s, 0, TAU, 28, col, 14 * s); _circ(n, c + Vector2(0, -6) * s, 10 * s, col); P.call([[-14, 26], [10, 26], [2, 56], [-20, 56]])
				5: for i in 8: var a := i * TAU / 8; _poly(n, PackedVector2Array([c + Vector2(0, -56 * s).rotated(a), c + Vector2(11 * s, -26 * s).rotated(a), c + Vector2(-11 * s, -26 * s).rotated(a)]), col); if i == 0: _circ(n, c, 22 * s, col)
				6: P.call([[-54, -12], [2, -12], [2, 12], [-54, 12]]); P.call([[2, -26], [58, -20], [58, -12], [2, -14]]); P.call([[2, 14], [58, 12], [58, 20], [2, 26]]); _circ(n, c + Vector2(40, 0) * s, 9 * s, col); P.call([[-46, 12], [-24, 12], [-32, 42], [-52, 42]])
				7: P.call([[-54, -18], [14, -18], [14, 16], [-54, 16]]); P.call([[14, -20], [36, -34], [36, 32], [14, 18]]); for q in [[46, -26], [56, -4], [46, 20]]: _circ(n, c + Vector2(q[0], q[1]) * s, 6 * s, col); if q[1] == 20: P.call([[-46, 16], [-22, 16], [-30, 44], [-52, 44]])
				8: _circ(n, c + Vector2(-20, -24) * s, 22 * s, col); P.call([[-54, -6], [30, -6], [48, -18], [48, 28], [30, 16], [-54, 16]]); _circ(n, c + Vector2(48, 40) * s, 8 * s, col); P.call([[-46, 16], [-24, 16], [-32, 46], [-52, 46]])
				9: for q in [[-20, -18], [16, -18], [-38, 13], [-2, 13], [34, 13]]: _poly(n, PackedVector2Array(range(6).map(func(z): return c + (Vector2(q[0], q[1]) + Vector2(0, -19).rotated(z * TAU / 6)) * s)), col)
				10: P.call([[-30, 44], [-30, -14], [-16, -42], [16, -42], [30, -14], [30, 44], [15, 32], [0, 44], [-15, 32]]); for q in [-11, 11]: _circ(n, c + Vector2(q, -12) * s, 6 * s, Color(INK, col.a))
				11: _circ(n, c + Vector2(0, 6) * s, 36 * s, col); P.call([[-3, -58], [3, -58], [3, -28], [-3, -28]]); for q in [[-14, -8], [10, -12], [0, 10], [-18, 18], [18, 16]]: P.call([[q[0], q[1]], [q[0] + 2, q[1]], [q[0] + 2, q[1] + 2]]); _circ(n, c + Vector2(q[0], q[1]) * s, 4.5 * s, Color(INK, col.a * 0.8))
				12: P.call([[-54, 8], [-54, -8], [-14, -8], [-14, 8]]); P.call([[-18, -10], [8, -40], [52, -30], [50, -20], [12, -28], [-8, -4]]); P.call([[-18, 10], [8, 40], [52, 30], [50, 20], [12, 28], [-8, 4]]); P.call([[0, -4], [28, -12], [24, -1], [54, -3], [22, 13], [26, 3]])
				13: for q in [-26, 0, 26]: P.call([[-46, q - 9], [22, q - 9], [46, q], [22, q + 9], [-46, q + 9]])
				14: _circ(n, c + Vector2(0, -4) * s, 32 * s, col); for q in [-18, 18]: _circ(n, c + Vector2(q, 36) * s, 13 * s, col); _circ(n, c + Vector2(q * 0.6, -8) * s, 5.5 * s, Color(INK, col.a)); if q == 18: P.call([[-3, -58], [3, -58], [3, -34], [-3, -34]]); _circ(n, c + Vector2(0, -56) * s, 7 * s, col)
				3: _circ(n, c + Vector2(-6, -16) * s, 26 * s, col); P.call([[-54, -4], [54, -4], [54, 16], [-54, 16]]); P.call([[-46, 16], [-22, 16], [-30, 46], [-52, 46]])

func start() -> void: menu.visible = false; mode = "play"

func _settings(back: Callable) -> void:
	var v := _col(); v.add_child(_lab("SETTINGS", 54, disp)); var box := PanelContainer.new(); var sb := _sb(Color(1, 1, 1, 0.9), 0.0); sb.set_content_margin_all(26); box.add_theme_stylebox_override("panel", sb); v.add_child(box); var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 14); box.add_child(g)
	for s in [["Mouse sensitivity", "sens", 0.03, 0.8, 0.01], ["Field of view", "fov", 75, 120, 1], ["Master volume", "vol", 0, 1, 0.05], ["Music volume", "music_vol", 0, 1, 0.05]]:
		var h := HBoxContainer.new(); var l := _lab(s[0], 20, fnum); l.custom_minimum_size.x = 210; h.add_child(l); var sl := HSlider.new(); sl.min_value = s[2]; sl.max_value = s[3]; sl.step = s[4]; sl.value = G.get(s[1]); sl.custom_minimum_size = Vector2(230, 28); h.add_child(sl)
		var n := _lab(str(snappedf(G.get(s[1]), 0.01)), 20, fnum); n.custom_minimum_size.x = 60; h.add_child(n); sl.value_changed.connect(func(x): G.set(s[1], x); n.text = str(snappedf(x, 0.01)); G.apply()); g.add_child(h)
	if G.web:
		G.fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		var h := HBoxContainer.new(); var l := _lab("Graphics", 20, fnum); l.custom_minimum_size.x = 210; h.add_child(l); g.add_child(h); var o := OptionButton.new(); for n in ["Auto", "Fast", "Balanced", "Sharp"]: o.add_item(n)
		o.selected = G.quality; o.custom_minimum_size = Vector2(230, 34); o.add_theme_font_override("font", fnum); o.add_theme_font_size_override("font_size", 20); h.add_child(o); o.item_selected.connect(func(i): G.quality = i; G._res_start())
	for s in [["Screen shake", "shake_on"], ["Fullscreen", "fullscreen"]]:
		var c := CheckButton.new(); c.text = s[0]; c.button_pressed = G.get(s[1]); c.add_theme_font_override("font", fnum); c.add_theme_font_size_override("font_size", 20)
		for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]: c.add_theme_color_override(k, INK)
		c.toggled.connect(func(x): G.set(s[1], x); G.apply()); g.add_child(c)
	v.add_child(_btn("DONE", func(): G.save_settings(); back.call())); _first(v)

func _pause(on: bool) -> void:
	get_tree().paused = on; Sfx.muffle(on); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED; mode = "pause" if on else "play"
	if on: _pause_menu()
	else: menu.visible = false
## A browser refuses to grab the mouse again for about 1.3 s after Esc, so wait that out.
func _resume() -> void:
	var w := _lost + 1350 - Time.get_ticks_msec()
	if G.web and w > 0: await get_tree().create_timer(w / 1000.0, true, false, true).timeout; if mode != "pause": return
	_pause(false)
var _lost := -9999
var _had := false
var _wait := 0.0
func _lock_watch(rd: float) -> void:   # Esc in a browser only releases the mouse; treat that as pause
	if mode != "play" or not G.player or _res or G.bot or G.test: _had = false; _wait = 0.0; return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: _had = true; _wait = 0.0; return
	_wait += rd
	if _had or _wait > 1.5: _had = false; _wait = 0.0; _lost = Time.get_ticks_msec(); _pause(true)
func _pause_menu() -> void:
	mode = "pause"; var v := _col(); _veil(); v.add_child(_lab("PAUSED", 72, disp)); v.add_child(_btn("RESUME", _resume, G.RAINBOW[3])); v.add_child(_btn("SETTINGS", func(): _settings(_pause_menu), G.RAINBOW[5])); v.add_child(_btn("ABANDON RUN", func(): _pause(false); G.playing = false; G.level.gen += 1; results(false), G.RAINBOW[1]))
	var k := _lab(G.keys("WASD move   SPACE jump x2   SHIFT dash   CTRL slide, slam in air\nLMB fire   RMB alt fire   E grapple   F kick / parry   R reload   Q ultimate   number keys or wheel swap"), 18, fnum, Color.WHITE); k.add_theme_constant_override("outline_size", 8); k.add_theme_color_override("font_outline_color", INK); v.add_child(k); _first(v)
	if Run.order:
		var b := _panel(Color(1, 1, 1, 0.93), 22); menu.add_child(b); b.grow_horizontal = Control.GROW_DIRECTION_BEGIN; b.grow_vertical = Control.GROW_DIRECTION_BOTH; b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT); b.offset_right = -70; b.offset_left = -70; var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 5); b.add_child(g); g.add_child(_lab("UPGRADES", 24, disp))
		var gr := GridContainer.new(); gr.columns = 1 if Run.order.size() < 13 else 2; gr.add_theme_constant_override("h_separation", 26); g.add_child(gr)
		for id in Run.order: var u: Dictionary = Run.info(id); var c: int = Run.got.get(id, 1); var l := _lab("%s%s" % [u.n, "  x%d" % c if c > 1 else ""], 17, fnum, u.col.darkened(0.42)); l.tooltip_text = u.d; l.mouse_filter = Control.MOUSE_FILTER_STOP; gr.add_child(l)
		var half: Array = Run.FUSE.keys().filter(func(f): return not f in Run.fused and Run.FUSE[f].need.any(func(k): return Run.got.has(k)))
		if half:
			_gap(g, 6); g.add_child(_lab("FUSIONS IN REACH", 20, disp))
			for f in half.slice(0, 7): var x: Dictionary = Run.FUSE[f]; var miss: String = x.need.filter(func(k): return not Run.got.has(k))[0]; var l := _lab("%s   needs %s" % [x.n, Run.UP[miss].n], 16, fnum, G.RAINBOW[5].darkened(0.15)); l.tooltip_text = x.d; l.mouse_filter = Control.MOUSE_FILTER_STOP; g.add_child(l)
func _quit_title() -> void:
	get_tree().paused = false; Sfx.muffle(false); G.player = null; G.playing = false; Sfx.loop("rail", false); Sfx.loop("lance_charge", false); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; get_tree().reload_current_scene()

func results(win: bool) -> void:
	if _res: return
	_res = true; mode = "results"; get_tree().paused = false; Sfx.muffle(false); if not G.bot: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var e: int = Run.finish(win); G.player.locked = true; G.player.velocity = Vector3.ZERO; Sfx.music("calm"); var v := _col(); _veil(); v.add_child(_lab("PRISM BROKEN" if win else "BLEACHED", 72, disp)); v.add_child(_lab("%s cleared the city." % Run.hero.name if win else "%s fell in room %d of %d." % [Run.hero.name, maxi(1, Run.depth), Run.ROOMS], 24, fnum)); var box := _panel(); v.add_child(box); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 70); g.add_theme_constant_override("v_separation", 8); box.add_child(g)
	for r in [["Time", "%d:%02d" % [int(G.time) / 60, int(G.time) % 60]], ["Kills", str(G.kills)], ["Upgrades", str(Run.order.size())], ["Best rank", G.RANKS[G.best_rank]], ["Score", str(G.score)], ["Light earned", "+%d" % e]]: g.add_child(_lab(r[0], 24, fnum)); g.add_child(_lab(r[1], 24, disp, G.RAINBOW[5]))
	var nx := Run.HEROES.filter(func(h): return not h.id in Run.unlocked)
	if nx: v.add_child(_lab("%d Light saved.  %s costs %d." % [Run.light, nx[0].name, nx[0].cost], 21, fnum))
	v.add_child(_btn("RUN AGAIN", func(): G.again = Run.last_hero; _quit_title(), G.RAINBOW[0])); v.add_child(_btn("BACK TO TITLE", _quit_title, G.RAINBOW[3])); _first(v)

func _unhandled_input(e: InputEvent) -> void:
	if mode == "pick" and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode >= KEY_1 and e.physical_keycode < KEY_1 + _ids.size(): _choose(_ids[e.physical_keycode - KEY_1]); return
	if e.is_action_pressed("ui_cancel") and mode == "select": _title(); return
	if e.is_action_pressed("ui_cancel") and G.player and not _res:
		if mode == "play": _pause(true)
		elif mode == "pause" and not G.web: _pause(false)
func _notification(w: int) -> void:
	if w == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play" and G.player and not G.bot and not _res: _pause(true)

# ------------------------------------------------------------------ events
func toast(t: String, d := 3.0) -> void: toast_txt = t; toast_d = d; toast_t = 0.0
func card(a: String, b: String) -> void: card_a = a; card_b = b; card_t = 0.0001; card_i = -1
func weapon_card(i: int) -> void: var d: Dictionary = G.player.guns.DATA[i]; card(d.name, "RIGHT CLICK: " + d.alt); card_i = i
func hitmark(crit: bool, killed: bool) -> void:
	hit_t = 1.0; hit_crit = crit; if killed: kill_t = 1.0
func damaged(d: float, from: Vector3) -> void: _hurt = minf(0.8, _hurt + 0.2 + d * 0.015); hurts.append({p = from, t = 0.0}); if hurts.size() > 5: hurts.pop_front()
func ripple() -> void: _ripple = 0.0
func flash_white(d: float) -> void: _white = d
func wipe() -> void: _white = maxf(_white, 0.45)
func death() -> void: _dead = 0.001

func _process(d: float) -> void:
	var rd := d / maxf(Engine.time_scale, 0.01); if G.web: _lock_watch(rd)
	toast_t += rd; hit_t = move_toward(hit_t, 0, rd * 6); kill_t = move_toward(kill_t, 0, rd * 3.2); _hurt = move_toward(_hurt, 0, rd * 1.1); _ripple += rd * 1.7; _white = move_toward(_white, 0, rd * 1.1); _rank_pop = move_toward(_rank_pop, 0, rd * 3)
	if card_t > 0: card_t += rd; if card_t > 3.2: card_t = 0
	_ft = move_toward(_ft, 0, rd) if mode == "play" else _ft
	if _dead > 0: _dead += rd; if G.player and not G.player.dead: _dead = 0
	for h in hurts: h.t += rd
	hurts = hurts.filter(func(h): return h.t < 1.0)
	for f in feed: f.t += rd
	feed = feed.filter(func(f): return f.t < 2.6)
	var p = G.player
	if p:
		_hp = lerpf(_hp, p.hp, 1 - exp(-rd * 9)); post.set_shader_parameter("speed", clampf((p.velocity.length() - 17) / 22.0, 0, 1) if not p.dead else 0.0); _heartbeat(p, rd); post.set_shader_parameter("low", _low); post.set_shader_parameter("beat", exp(-_beat * 5.0)); post.set_shader_parameter("over", clampf(p.over_t, 0, 1))
		post.set_shader_parameter("aberr", clampf(Fx.trauma * 0.8 + p.fovk * 0.35 + _hurt, 0, 1.6))
	post.set_shader_parameter("hurt", _hurt); post.set_shader_parameter("ripple", _ripple); post.set_shader_parameter("white", clampf(_white, 0, 1)); view.queue_redraw()

## Below 35% health: colour drains, the screen edge throbs red in time with an audible heart, faster as it gets worse.
func _heartbeat(p, d: float) -> void:
	var on: bool = p.low() and not _res; var k: float = clampf(1.0 - p.hp / (p.maxhp * p.LOW), 0, 1)
	_low = move_toward(_low, 0.45 + 0.55 * k if on else 0.0, d * 2.5)
	if get_tree().paused: return
	_beat += d * lerpf(1.15, 2.1, k)
	if _beat >= 1.0: _beat = 0.0 if on else 1.0; if on: Sfx.play("heart", lerpf(1, 5, k), 1.0, 0.0)

# ------------------------------------------------------------------ drawing
## Everything below draws with rectangles, lines and 3-4 point primitives only. Those batch; polygons, circles and arcs each build
## their own GPU buffers every frame, which cost more than the whole 3D scene in a browser.
func _para(x: float, y: float, w: float, h: float, c: Color, k := 0.28) -> void:
	if w > 0.4 and h > 0.4: view.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-k, 1), Vector2(x + h * k, y))); view.draw_rect(Rect2(0, 0, w, h), c); view.draw_set_transform_matrix(Transform2D.IDENTITY)
func _poly(n: CanvasItem, q: PackedVector2Array, c: Color) -> void:
	var cs := PackedColorArray([c, c, c])
	if q.size() == 3: n.draw_primitive(q, cs, PackedVector2Array()); return
	var tr := Geometry2D.triangulate_polygon(q)
	for i in range(0, tr.size(), 3): n.draw_primitive(PackedVector2Array([q[tr[i]], q[tr[i + 1]], q[tr[i + 2]]]), cs, PackedVector2Array())
func _circ(n: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var m := 12 if r < 16 else 28; var cs := PackedColorArray([col, col, col, col])
	for i in m / 2: n.draw_primitive(PackedVector2Array([c, c + Vector2.from_angle(TAU * (2 * i) / m) * r, c + Vector2.from_angle(TAU * (2 * i + 1) / m) * r, c + Vector2.from_angle(TAU * (2 * i + 2) / m) * r]), cs, PackedVector2Array())
func _arc(n: CanvasItem, c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, w: float) -> void:
	var cs := PackedColorArray([col, col, col, col]); var p := Vector2.from_angle(a0)
	for i in range(1, seg): var q := Vector2.from_angle(lerpf(a0, a1, float(i) / (seg - 1))); n.draw_primitive(PackedVector2Array([c + p * (r - w / 2), c + p * (r + w / 2), c + q * (r + w / 2), c + q * (r - w / 2)]), cs, PackedVector2Array()); p = q
func _txt(f: Font, p: Vector2, t: String, s: int, c: Color, al := 0, w := -1.0, outline := 0) -> void:
	if outline > 0: view.draw_string_outline(f, p, t, al, w, s, outline, Color(INK, c.a))
	view.draw_string(f, p, t, al, w, s, c)

func _draw_hud() -> void:
	var p = G.player; var S := view.size; var c := S * 0.5
	if p == null or mode in ["title", "select", "pick", "pause"] or _res: 
		if card_t > 0 and _res == false and p: _card(S)
		return
	var gn = p.guns; var gd: Dictionary = gn.DATA[gn.cur]; var t := Time.get_ticks_msec() * 0.001
	# health, bottom left
	var bx := 44.0; var by := S.y - 92; _para(bx, by, 330, 48, Color(INK, 0.85)); var hc: Color = Color(0.2, 0.95, 0.5) if p.hp > p.maxhp * 0.6 else (Color(1, 0.75, 0.1) if not p.low() else Color(1, 0.12, 0.28).lerp(Color.WHITE, exp(-_beat * 5.0) * 0.6))
	_para(bx + 5, by + 5, 320 * clampf(_hp / p.maxhp, 0.0, 1), 38, Color.WHITE); _para(bx + 5, by + 5, 320 * clampf(p.hp / p.maxhp, 0.0, 1), 38, hc); _txt(disp, Vector2(bx + 20, by + 35), str(int(ceil(p.hp))), 29, Color.WHITE, 0, -1, 9); _txt(fnum, Vector2(bx + 262, by + 33), "/ %d" % p.maxhp, 19, Color.WHITE, 0, -1, 7)
	if _low > 0.02:
		var bt := exp(-_beat * 5.0); var lc := Color(1, 0.16, 0.32).lerp(Color.WHITE, bt * 0.5); for e in 3: _para(bx - 8 - e * 4, by - 6 - e * 4, 346 + e * 8, 3, Color(lc, _low * (0.9 - e * 0.28))); _para(bx - 22 - e * 4, by + 51 + e * 4, 346 + e * 8, 3, Color(lc, _low * (0.9 - e * 0.28)))
		_icon(view, Vector2(c.x - 128, S.y - 142), "heart", 0, 0.40 + bt * 0.12, Color(INK, _low)); _icon(view, Vector2(c.x - 128, S.y - 142), "heart", 0, 0.30 + bt * 0.12, Color(lc, _low)); _txt(disp, Vector2(c.x - 98, S.y - 142 + 10), "LOW HEALTH  %d" % ceili(p.hp), 24, Color(1, 1, 1, _low), 0, -1, 12)
	if p.plate: _para(bx - 5, by - 5, 340, 4, Color.WHITE); _para(bx - 19, by + 49, 340, 4, Color.WHITE)
	var nd: int = int(Run.dashes()); var dw := minf(72.0, 240.0 / nd)
	for i in nd: _para(bx + 12 + i * (dw + 8), by - 20, dw, 11, Color(INK, 0.7)); _para(bx + 12 + i * (dw + 8), by - 20, dw * clampf(p.dashes - i, 0, 1), 11, Color(0.3, 0.95, 1) if p.dashes >= i + 1 else Color(0.6, 0.75, 0.85))
	_txt(fnum, Vector2(bx + 22 + nd * (dw + 8), by - 9), "DASH", 17, Color.WHITE, 0, -1, 7)
	var gx := bx + 88 + nd * (dw + 8); var gk := clampf(1.0 - p.grap_cd / p.GRAP_CD, 0, 1); _para(gx, by - 20, 60, 11, Color(INK, 0.7)); _para(gx, by - 20, 60 * gk, 11, Color(1, 0.5, 1) if gk >= 1 else Color(0.7, 0.55, 0.75)); _txt(fnum, Vector2(gx + 68, by - 9), "HOOK", 17, Color.WHITE, 0, -1, 7)
	if p.shield > 0: _para(bx + 5, by + 5, 320 * clampf(p.shield / p.maxhp, 0, 1), 8, Color(0.4, 0.9, 1))
	# run progress and shards, top left
	for i in Run.ROOMS: var here: bool = i + 1 == Run.depth; var big: bool = Run.room_boss(i + 1); var cc: Color = G.RAINBOW[i % 7] if i + 1 <= Run.depth else Color(1, 1, 1, 0.35); var hh := 22.0 if big else 14.0; _para(44 + i * 20, 58 - hh, 17, hh + 4, INK); _para(47 + i * 20, 60 - hh, 11, hh, cc if not here or fmod(t, 0.8) < 0.55 else Color.WHITE)
	_icon(view, Vector2(58, 92), "shard", 0, 0.32, INK); _icon(view, Vector2(58, 92), "shard", 0, 0.24, Color(1, 0.84, 0.2)); _txt(disp, Vector2(80, 101), str(Run.shards), 25, Color.WHITE, 0, -1, 9)
	for i in Run.order.size(): var oi: String = Run.order[i]; var fu: bool = Run.FUSE.has(oi); var u: Dictionary = Run.FUSE[oi] if fu else Run.UP[oi]; var q := Vector2(58 + (i % 10) * 34, 132 + (i / 10) * 34); _circ(view, q, 14, INK); _circ(view, q, 12, G.rainbow(t * 0.4 + i * 0.1) if fu else (Run.hero.col if u.has("h") else Run.RCOL[u.r])); _icon(view, q, u.i, u.get("gun", u.get("gi", 0)), 0.13)
	# overdrive, bottom centre
	var ow := 300.0; var ox := c.x - ow / 2; var oy := S.y - 58; _para(ox, oy, ow, 18, Color(INK, 0.8)); var ok: float = p.charge / 100.0 if p.over_t <= 0 else clampf(p.over_t / p.over_max, 0, 1)
	for i in 30: if i < ok * 30: _para(ox + 3 + i * (ow - 6) / 30.0, oy + 3, (ow - 6) / 30.0 - 1.5, 12, G.rainbow(i / 30.0 + (t if ok >= 1 or p.over_t > 0 else 0.0)))
	if p.charge >= 100 and p.over_t <= 0: _txt(disp, Vector2(ox, oy - 9), "Q  " + Run.hero.ult, 19, G.rainbow(t), 1, ow, 8)
	# weapon, bottom right
	var wx := S.x - 400; var wy := S.y - 92; _para(wx, wy, 340, 48, Color(INK, 0.85)); var mg: float = gn.mag(gn.cur); var am: float = gn.ammo[gn.cur] / mg if p.over_t <= 0 else 1.0; var seg: int = 24 if mg > 24 else int(mg); var few: bool = am <= 0.25 and p.over_t <= 0; if gn.rel > 0: am = 1.0 - gn.rel / gn.rel_max
	for i in seg: var sw := 330.0 / seg; _para(wx + 5 + i * sw, wy + 5, sw - 3, 38, (Color(1, 1, 1, 0.55) if gn.rel > 0 else (Color(1, 0.25, 0.35) if few else gd.col)) if i < am * seg - 0.01 else Color(1, 1, 1, 0.1))
	_txt(disp, Vector2(wx + 4, wy - 14), "--" if p.over_t > 0 else str(int(gn.ammo[gn.cur])), 40, Color(1, 0.4, 0.45) if few else Color.WHITE, 0, -1, 11); _txt(fnum, Vector2(wx + 78, wy - 16), "/ %d" % mg, 22, Color.WHITE, 0, -1, 8); _txt(disp, Vector2(wx - 60, wy - 16), gd.name, 20 if gd.name.length() < 13 else 15, Color.WHITE, 2, 400, 9)
	if gn.rel > 0: _arc(view, c, 44, 0, TAU, 48, Color(INK, 0.6), 9); _arc(view, c, 44, -PI / 2, -PI / 2 + TAU * am, 48, gd.col, 5); _txt(fnum, c + Vector2(-100, 76), "RELOADING", 19, Color.WHITE, 1, 200, 8)
	elif few: _txt(fnum, c + Vector2(-100, 76), "R  RELOAD", 20, Color(1, 0.55, 0.55).lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 9)), 1, 200, 8) 
	var sw2 := minf(84.0, 336.0 / gn.slots.size())
	for k in gn.slots.size(): var i: int = gn.slots[k]; var sx: float = wx + 10 + k * sw2; _para(sx, wy + 54, sw2 - 6, 20, gn.DATA[i].col if i == gn.cur else Color(INK, 0.75)); _txt(fnum, Vector2(sx + 8, wy + 70), str(k + 1), 17, INK if i == gn.cur else Color.WHITE); _para(sx + 26, wy + 61, (sw2 - 40) * gn.ammo[i] / gn.mag(i), 6, INK if i == gn.cur else gn.DATA[i].col)
	if gn.altcd > 0.05: _para(wx + 5, wy - 8, 330 * clampf(gn.altcd / gn.alt_max, 0, 1), 5, gd.col); _txt(fnum, Vector2(wx - 74, wy + 2), "%.0f" % ceilf(gn.altcd), 18, Color(1, 1, 1, 0.9), 2, 64, 7)
	# style, right
	if G.style > 4:
		var r: int = G.rank; var rc: Color = [Color(0.55, 0.56, 0.68), G.RAINBOW[4], G.RAINBOW[3], G.RAINBOW[1], G.rainbow(t * 0.6)][r]; var sz := int(38 * (1 + _rank_pop * 0.35)); _txt(disp, Vector2(S.x - 540, 176), G.RANKS[r], sz, rc, 2, 496, 12)
		var lo: float = G.RANK_AT[r]; var hi: float = G.RANK_AT[r + 1] if r < 4 else 620.0; _para(S.x - 288, 188, 240, 9, Color(INK, 0.6)); _para(S.x - 288, 188, 240 * clampf((G.style - lo) / (hi - lo), 0, 1), 9, rc)
	for i in feed.size(): var f = feed[i]; _txt(fnum, Vector2(S.x - 440, 226 + i * 27), "%s  +%d" % [f.l, f.p], 21, Color(1, 1, 1, clampf((2.6 - f.t) * 2, 0, 1)), 2, 396, 7)
	# top: boss bar / waves
	var b = G.level.boss
	if b != null and is_instance_valid(b):
		var k: float = b.bar() if b.has_method("bar") else clampf(b.hp / b.maxhp, 0, 1); _bosshp = lerpf(_bosshp, k, 0.08); var bw := minf(820, S.x * 0.55); var x0 := c.x - bw / 2; _txt(disp, Vector2(x0, 50), boss_name, 24, Color.WHITE, 1, bw, 10); _para(x0 - 5, 62, bw + 10, 26, Color(INK, 0.88)); _para(x0, 66, bw * _bosshp, 18, Color.WHITE); var N := 28
		for i in N: var a0 := float(i) / N; if a0 < k: _para(x0 + bw * a0, 66, bw * minf(1.0 / N, k - a0) + 0.6, 18, G.RAINBOW[0].lerp(G.RAINBOW[1], a0))
	elif G.level.wave_txt != "":
		_bosshp = 0; _txt(disp, Vector2(0, 58), G.level.wave_txt, 26, Color.WHITE, 1, S.x, 10); var n: int = G.level.alive_count(); if n > 0: _txt(fnum, Vector2(0, 86), "%d HOSTILE" % n, 20, Color.WHITE, 1, S.x, 7)
	_marker(p, S); _cross(p, gn, c, t); _hurts(p, c); _targets(p)
	if toast_t < toast_d and toast_txt != "":
		var a := minf(1, toast_t * 6) * minf(1, (toast_d - toast_t) * 4); var w := fnum.get_string_size(toast_txt, 0, -1, 25).x; var ty := S.y * 0.70; _para(c.x - w / 2 - 34, ty - 32, w + 56, 46, Color(INK, 0.86 * a)); _txt(fnum, Vector2(c.x - w / 2, ty), toast_txt, 25, Color(1, 1, 1, a))
	if card_t > 0 and _dead <= 0 and _ft <= 0.0: _card(S)
	if _ft > 0 and _dead <= 0: _fuse_card(S, t)
	if _dead > 0: var a := minf(1, _dead * 3); view.draw_rect(Rect2(Vector2.ZERO, S), Color(0.93, 0.92, 0.97, a * 0.55)); _txt(disp, Vector2(0, c.y + 10), "BLEACHED", 88, Color(INK, a), 1, S.x); _txt(fnum, Vector2(0, c.y + 56), "The color drains out", 25, Color(INK, a), 1, S.x)

func _card(S: Vector2) -> void:
	var k := card_t; var i := 1 - pow(1 - minf(1, k / 0.4), 3); var o := clampf((k - 2.6) / 0.5, 0, 1); var y := S.y * 0.27; var x := lerpf(-S.x, 0, i) + o * o * S.x; var w := disp.get_string_size(card_a, 0, -1, 62).x
	for j in 7: _para(S.x / 2 - w / 2 - 70 + x * (1 + j * 0.12) + j * 5, y + 26 + j * 4, w + 130, 4, G.RAINBOW[j])
	_para(S.x / 2 - w / 2 - 60 + x, y - 62, w + 110, 86, INK); _txt(disp, Vector2(S.x / 2 - w / 2 + x, y + 4), card_a, 62, Color.WHITE); _txt(fnum, Vector2(x, y + 86), card_b, 27, Color(1, 1, 1, 1 - o), 1, S.x, 9)

## Two pieces slam together into a new icon.
func fusion(f: String) -> void: _fus = f; _ft = 3.6; Sfx.play("fusion", 4); Sfx.say("v_fusion"); if G.player: Fx.confetti(G.player.center() + G.player.look() * 3, Color.WHITE, 60, 11, 0.2, true); _ripple = 0.0
func _fuse_card(S: Vector2, t: float) -> void:
	var x: Dictionary = Run.FUSE[_fus]; var k := 3.6 - _ft; var m := pow(clampf(k / 0.55, 0, 1), 3); var o := clampf(_ft / 0.35, 0, 1); var c := Vector2(S.x / 2, S.y * 0.30); var w: float = maxf(maxf(disp.get_string_size(x.n, 0, -1, 44).x, fnum.get_string_size(x.d, 0, -1, 25).x) + 90, 460)
	if m < 1.0:
		for i in 2: var u: Dictionary = Run.UP[x.need[i]]; var q := c + Vector2((i * 2 - 1) * lerpf(330, 0, m), -70); _circ(view, q, 48, INK); _circ(view, q, 42, G.RAINBOW[i * 4]); _icon(view, q, u.i, u.get("gun", u.get("gi", 0)), 0.45)
		return
	_para(c.x - w / 2, c.y - 6, w, 104, Color(INK, 0.92 * o)); for j in 7: _para(c.x - w / 2 + j * w / 7, c.y + 98, w / 7, 5, Color(G.RAINBOW[j], o))
	var pop := 1.0 + 0.6 * exp(-(k - 0.55) * 7); _circ(view, c + Vector2(0, -70), 56 * pop, Color(INK, o)); _circ(view, c + Vector2(0, -70), 49 * pop, Color(G.rainbow(t * 0.5), o)); _icon(view, c + Vector2(0, -70), x.i, 0, 0.55 * pop, Color(1, 1, 1, o))
	_txt(disp, Vector2(c.x - w / 2, c.y + 45), x.n, 44, Color(1, 1, 1, o), 1, w); _txt(fnum, Vector2(c.x - w / 2, c.y + 82), x.d, 25, Color(1, 1, 1, o), 1, w); _txt(fnum, Vector2(c.x - w / 2, c.y - 134), "%s + %s" % [Run.UP[x.need[0]].n, Run.UP[x.need[1]].n], 21, Color(1, 1, 1, o), 1, w, 8)

func _marker(p, S: Vector2) -> void:
	var g = G.level.goal; if g == null: return
	var cam: Camera3D = p.cam; var d: float = p.global_position.distance_to(g); var q := cam.unproject_position(g); if cam.is_position_behind(g): q = Vector2(S.x - q.x, S.y - 90)
	q = q.clamp(Vector2(70, 110), S - Vector2(70, 150)); var r := 13 + sin(Time.get_ticks_msec() * 0.006) * 3; for k in [[r + 5, INK], [r, Color(1, 0.86, 0.1)]]: _poly(view, PackedVector2Array([q + Vector2(0, -k[0]), q + Vector2(k[0], 0), q + Vector2(0, k[0]), q + Vector2(-k[0], 0)]), k[1])
	_txt(fnum, q + Vector2(-50, 42), "%dm" % int(d), 19, Color.WHITE, 1, 100, 7)

func _targets(p) -> void: # grapple prompt on anchors in reach
	for x in G.level.doors: # gate names stay readable from across the arena
		if p.global_position.distance_to(x.p) < 24 or p.cam.is_position_behind(x.p): continue
		var g: Vector2 = p.cam.unproject_position(x.p + Vector3.UP * 3.4); g.y -= 26 * (G.level.doors.find(x) % 2); _txt(fnum, g + Vector2(-150, 0), x.d.t, 20, Color.WHITE, 1, 300, 8); _circ(view, g + Vector2(0, 12), 7, INK); _circ(view, g + Vector2(0, 12), 5, x.d.col)
	var st = G.level.stall()
	if st: toast_t = 99.0; var c := view.size * 0.5; var w := maxf(fnum.get_string_size(st.desc, 0, -1, 23).x, 300); _para(c.x - w / 2 - 34, c.y + 56, w + 56, 82, Color(INK, 0.9)); _txt(disp, Vector2(c.x - w / 2, c.y + 90), st.name, 20, st.col.lerp(Color.WHITE, 0.3), 1, w); _txt(fnum, Vector2(c.x - w / 2, c.y + 120), st.desc, 23, Color.WHITE, 1, w); _txt(fnum, Vector2(c.x - 200, c.y + 168), "E   BUY FOR %d" % st.cost, 23, Color.WHITE if Run.shards >= st.cost else Color(1, 0.5, 0.5), 1, 400, 8); return
	if p.grap: return
	var a = p.hook(); if a == null or not a.is_in_group("anchor") or p.cam.is_position_behind(a.global_position): return
	var q: Vector2 = p.cam.unproject_position(a.global_position); _arc(view, q, 30, 0, TAU, 32, INK, 8); _arc(view, q, 30, 0, TAU, 32, Color(1, 0.5, 1), 4); _txt(disp, q + Vector2(-20, 9), "E", 24, Color.WHITE, 1, 40, 9)

func _cross(p, gn, c: Vector2, t: float) -> void:
	var col: Color = gn.DATA[gn.cur].col; var sp: float = 7 + gn._rec * 12 + clampf(p.velocity.length() * 0.12, 0, 4)
	match gn.cur:
		0: for i in 4: var d := Vector2.RIGHT.rotated(i * PI / 2); view.draw_line(c + d * (sp - 1.5), c + d * (sp + 9.5), INK, 6); view.draw_line(c + d * sp, c + d * (sp + 8), Color.WHITE, 3)
		1: for i in 4: _arc(view, c, 24 + gn._rec * 12, i * PI / 2 + 0.35, i * PI / 2 + 1.22, 12, INK, 7); _arc(view, c, 24 + gn._rec * 12, i * PI / 2 + 0.4, i * PI / 2 + 1.17, 12, Color.WHITE, 3)
		2: _arc(view, c, 17, 0, TAU, 32, Color(INK, 0.7), 6); _arc(view, c, 17, 0, TAU, 32, Color(1, 1, 1, 0.6), 2); if gn.charge > 0: _arc(view, c, 17, -PI / 2, -PI / 2 + TAU * gn.charge, 32, col, 5)
		3: for i in 3: view.draw_line(c + Vector2(-12 + i * 3, 13 + i * 9), c + Vector2(12 - i * 3, 13 + i * 9), INK, 6); view.draw_line(c + Vector2(-11 + i * 3, 13 + i * 9), c + Vector2(11 - i * 3, 13 + i * 9), Color.WHITE, 3)
		4: _arc(view, c, 20 + gn._rec * 10, 0.5, PI - 0.5, 14, INK, 7); _arc(view, c, 20 + gn._rec * 10, 0.55, PI - 0.55, 14, Color.WHITE, 3); _arc(view, c, 20 + gn._rec * 10, PI + 0.5, TAU - 0.5, 14, INK, 7); _arc(view, c, 20 + gn._rec * 10, PI + 0.55, TAU - 0.55, 14, Color.WHITE, 3)
		5: for i in 8: var d := Vector2.RIGHT.rotated(i * PI / 4 + t); view.draw_line(c + d * 23, c + d * 32, INK, 6); view.draw_line(c + d * 24, c + d * 31, Color.WHITE, 3)
		6: for i in 2: var d := Vector2.UP * (1 - i * 2); _poly(view, PackedVector2Array([c + d * (sp + 3) - Vector2(8, 0), c + d * (sp + 3) + Vector2(8, 0), c + d * (sp + 17)]), INK); _poly(view, PackedVector2Array([c + d * (sp + 5) - Vector2(5, 0), c + d * (sp + 5) + Vector2(5, 0), c + d * (sp + 13)]), Color.WHITE)
		7: for i in 6: var q: Vector2 = c + Vector2.RIGHT.rotated(i * PI / 3) * (24 + gn._rec * 12); _circ(view, q, 5.5, INK); _circ(view, q, 3.5, Color.WHITE)
		8, 14: _arc(view, c, 22 + gn._rec * 8, 0.3, PI - 0.3, 18, INK, 7); _arc(view, c, 22 + gn._rec * 8, 0.35, PI - 0.35, 18, Color.WHITE, 3)
		9: for i in 6: var d := Vector2.UP.rotated(i * PI / 3); var e := Vector2.UP.rotated((i + 1) * PI / 3); view.draw_line(c + d * 20, c + e * 20, INK, 6); view.draw_line(c + d * 20, c + e * 20, col if gn.ars.tags else Color.WHITE, 2.5)
		10: _arc(view, c, 20, 0, TAU, 32, INK, 6); _arc(view, c, 20, 0, TAU, 32, Color.WHITE, 2.5); _seen(p, col)
		11: for i in 4: var d := Vector2.ONE.normalized().rotated(i * PI / 2 + t * 0.7); view.draw_line(c + d * (sp + 3), c + d * (sp + 14), INK, 6); view.draw_line(c + d * (sp + 4), c + d * (sp + 13), G.rainbow(t * 0.3 + i * 0.25), 3)
		12: for i in 3: var d := Vector2.UP.rotated(i * TAU / 3 + gn._rec); _arc(view, c, 24, d.angle() - 0.45, d.angle() + 0.45, 10, INK, 7); _arc(view, c, 24, d.angle() - 0.4, d.angle() + 0.4, 10, Color.WHITE, 3)
		13: var m: int = gn.ars.most(); for i in m: var q: Vector2 = c + Vector2.UP.rotated(i * TAU / m) * 24; _circ(view, q, 6.5, INK); _circ(view, q, 4.5, col if i < gn.ars.loaded else Color(1, 1, 1, 0.45))
	_circ(view, c, 4.2, INK); _circ(view, c, 2.5, col.lerp(Color.WHITE, 0.4))
	if hit_t > 0: var hc: Color = Color(1, 0.86, 0.15) if hit_crit else Color.WHITE; hc.a = hit_t; for i in 4: var d := Vector2.ONE.normalized().rotated(i * PI / 2); var o := 11 + (1 - hit_t) * 8; view.draw_line(c + d * (o - 1), c + d * (o + 12), Color(INK, hit_t), 6); view.draw_line(c + d * o, c + d * (o + 11), hc, 3)
	if kill_t > 0: _arc(view, c, 30 + (1 - kill_t) * 26, 0, TAU, 40, Color(G.rainbow(t), kill_t), 5 * kill_t + 1)

## Ghostlight: everyone hostile shows up, walls or not.
func _seen(p, col: Color) -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		var w: Vector3 = e.center(); if p.cam.is_position_behind(w): continue
		var q: Vector2 = p.cam.unproject_position(w); var r := clampf(320.0 / maxf(1.0, w.distance_to(p.eye())), 7, 40); for i in 4: var d := Vector2.UP.rotated(i * PI / 2); var f := Vector2.UP.rotated((i + 1) * PI / 2); view.draw_line(q + d * r, q + f * r, Color(INK, 0.6), 5); view.draw_line(q + d * r, q + f * r, Color(col, 0.85), 2)

func _hurts(p, c: Vector2) -> void:
	for h in hurts: var d: Vector3 = h.p - p.global_position; var a = -Vector2(-d.z, d.x).angle_to(Vector2.RIGHT) + p.yaw; _arc(view, c, 132, a - PI / 2 - 0.3, a - PI / 2 + 0.3, 16, Color(1, 0.12, 0.35, 1 - h.t), 12)
