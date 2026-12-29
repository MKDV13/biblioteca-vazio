class_name DeskClockRig
extends Node3D

signal second_ticked(second: int)

const DRUM_RADIUS: float = 0.044
const DRUM_HEIGHT: float = 0.106
const BASE_HEIGHT: float = 0.010
const CAP_HEIGHT: float = 0.009
const DIAL_CENTER_Y: float = 0.061

const SCROLL_OPEN_LENGTH: float = 0.170
const SCROLL_HEIGHT: float = 0.095
const SCROLL_THICKNESS: float = 0.0018
const SCROLL_MARGIN_X: float = 0.011
const SCROLL_MARGIN_Y: float = 0.008
const SCROLL_ANIM_DURATION_SEC: float = 0.30

const LABEL_FONT_SIZE: int = 18
const LABEL_LINE_SPACING: float = 2.2
const LABEL_BASE_PX: float = 0.00032
const LABEL_MIN_PX: float = 0.00010

static var _shared_label_font: SystemFont = null

var _initialized: bool = false
var _manual_time_override: bool = false
var _time_frozen: bool = false
var _last_unix_second: int = -1
var _last_hour: int = 0
var _last_minute: int = 0
var _last_second: int = 0

var _scroll_open: bool = false
var _scroll_progress: float = 0.0
var _scroll_tween: Tween = null
var _last_stats_sig: String = ""

var _hour_hand_pivot: Node3D = null
var _minute_hand_pivot: Node3D = null
var _second_hand_pivot: Node3D = null
var _scroll_root: Node3D = null
var _scroll_paper_pivot: Node3D = null
var _scroll_pull_bar: Node3D = null
var _stats_label: Label3D = null


func _ready() -> void:
	ensure_initialized()
	if not _manual_time_override:
		sync_system_time()


func _process(_delta: float) -> void:
	if not _initialized or _manual_time_override or _time_frozen:
		return
	var now_unix_sec: int = int(Time.get_unix_time_from_system())
	if now_unix_sec == _last_unix_second:
		return
	_last_unix_second = now_unix_sec
	var td: Dictionary = Time.get_time_dict_from_system()
	_apply_clock_hands(
		int(td.get("hour", 0)),
		int(td.get("minute", 0)),
		int(td.get("second", 0))
	)
	second_ticked.emit(_last_second)


func _exit_tree() -> void:
	kill_scroll_tween()


func ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_build_geometry()
	_set_scroll_progress(_scroll_progress)
	if _stats_label != null:
		_stats_label.visible = _scroll_open and _scroll_progress >= 0.72


static func _get_label_font() -> SystemFont:
	if _shared_label_font == null:
		_shared_label_font = SystemFont.new()
		_shared_label_font.font_names = PackedStringArray([
			"Georgia",
			"Cambria",
			"Times New Roman",
			"DejaVu Serif",
			"Liberation Serif",
			"Noto Serif",
			"Segoe UI",
			"Serif",
		])
	return _shared_label_font


func _make_std_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _build_geometry() -> void:
	var brass_mat: StandardMaterial3D = _make_std_material(Color(0.64, 0.49, 0.24, 1.0), 0.34, 0.76)
	var bronze_mat: StandardMaterial3D = _make_std_material(Color(0.32, 0.24, 0.14, 1.0), 0.48, 0.65)
	var dial_mat: StandardMaterial3D = _make_std_material(Color(0.91, 0.85, 0.72, 1.0), 0.82, 0.0)
	var hand_dark_mat: StandardMaterial3D = _make_std_material(Color(0.11, 0.09, 0.07, 1.0), 0.45, 0.35)
	var second_hand_mat: StandardMaterial3D = _make_std_material(Color(0.56, 0.16, 0.11, 1.0), 0.40, 0.30)
	var slit_mat: StandardMaterial3D = _make_std_material(Color(0.05, 0.04, 0.03, 1.0), 0.95, 0.0)
	var paper_mat: StandardMaterial3D = _make_std_material(Color(0.89, 0.82, 0.68, 1.0), 0.90, 0.0)

	# Corpo cilíndrico em latão envelhecido
	var body_node: MeshInstance3D = MeshInstance3D.new()
	body_node.name = "DrumBodyMesh"
	var body_mesh: CylinderMesh = CylinderMesh.new()
	body_mesh.top_radius = DRUM_RADIUS
	body_mesh.bottom_radius = DRUM_RADIUS
	body_mesh.height = DRUM_HEIGHT
	body_mesh.radial_segments = 24
	body_node.mesh = body_mesh
	body_node.material_override = brass_mat
	body_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_node.position = Vector3(0.0, DIAL_CENTER_Y, 0.0)
	add_child(body_node)

	# Aro chanfrado inferior
	var base_node: MeshInstance3D = MeshInstance3D.new()
	base_node.name = "DrumBaseMesh"
	var base_mesh: CylinderMesh = CylinderMesh.new()
	base_mesh.bottom_radius = 0.050
	base_mesh.top_radius = 0.046
	base_mesh.height = BASE_HEIGHT
	base_mesh.radial_segments = 24
	base_node.mesh = base_mesh
	base_node.material_override = bronze_mat
	base_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base_node.position = Vector3(0.0, BASE_HEIGHT * 0.5, 0.0)
	add_child(base_node)

	# Aro chanfrado superior
	var cap_node: MeshInstance3D = MeshInstance3D.new()
	cap_node.name = "DrumCapMesh"
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.bottom_radius = 0.047
	cap_mesh.top_radius = 0.042
	cap_mesh.height = CAP_HEIGHT
	cap_mesh.radial_segments = 24
	cap_node.mesh = cap_mesh
	cap_node.material_override = bronze_mat
	cap_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap_node.position = Vector3(0.0, 0.1155, 0.0)
	add_child(cap_node)

	# Colar frontal do mostrador
	var housing_node: MeshInstance3D = MeshInstance3D.new()
	housing_node.name = "DialHousingMesh"
	var housing_mesh: CylinderMesh = CylinderMesh.new()
	housing_mesh.top_radius = 0.039
	housing_mesh.bottom_radius = 0.039
	housing_mesh.height = 0.014
	housing_mesh.radial_segments = 24
	housing_node.mesh = housing_mesh
	housing_node.material_override = brass_mat
	housing_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	housing_node.position = Vector3(0.0, DIAL_CENTER_Y, 0.041)
	housing_node.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(housing_node)

	# Moldura/bezel frontal
	var bezel_node: MeshInstance3D = MeshInstance3D.new()
	bezel_node.name = "DialBezelMesh"
	var bezel_mesh: TorusMesh = TorusMesh.new()
	bezel_mesh.inner_radius = 0.034
	bezel_mesh.outer_radius = 0.040
	bezel_mesh.rings = 24
	bezel_mesh.ring_segments = 8
	bezel_node.mesh = bezel_mesh
	bezel_node.material_override = brass_mat
	bezel_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bezel_node.position = Vector3(0.0, DIAL_CENTER_Y, 0.048)
	bezel_node.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(bezel_node)

	# Face do mostrador marfim
	var dial_node: MeshInstance3D = MeshInstance3D.new()
	dial_node.name = "DialFaceMesh"
	var dial_mesh: CylinderMesh = CylinderMesh.new()
	dial_mesh.top_radius = 0.0355
	dial_mesh.bottom_radius = 0.0355
	dial_mesh.height = 0.002
	dial_mesh.radial_segments = 24
	dial_node.mesh = dial_mesh
	dial_node.material_override = dial_mat
	dial_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dial_node.position = Vector3(0.0, DIAL_CENTER_Y, 0.0475)
	dial_node.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(dial_node)

	# Marcações das 12 horas em uma única malha leve
	var ticks_node: MeshInstance3D = MeshInstance3D.new()
	ticks_node.name = "DialTicksMesh"
	ticks_node.mesh = _build_dial_ticks_mesh()
	ticks_node.material_override = hand_dark_mat
	ticks_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ticks_node.position = Vector3(0.0, DIAL_CENTER_Y, 0.0492)
	add_child(ticks_node)

	# Pino central de latão
	var center_cap: MeshInstance3D = MeshInstance3D.new()
	center_cap.name = "DialCenterCapMesh"
	var center_cap_mesh: CylinderMesh = CylinderMesh.new()
	center_cap_mesh.top_radius = 0.0024
	center_cap_mesh.bottom_radius = 0.0024
	center_cap_mesh.height = 0.003
	center_cap_mesh.radial_segments = 10
	center_cap.mesh = center_cap_mesh
	center_cap.material_override = brass_mat
	center_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	center_cap.position = Vector3(0.0, DIAL_CENTER_Y, 0.0518)
	center_cap.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	add_child(center_cap)

	# Ponteiro das horas
	_hour_hand_pivot = Node3D.new()
	_hour_hand_pivot.name = "HourHandPivot"
	_hour_hand_pivot.position = Vector3(0.0, DIAL_CENTER_Y, 0.0498)
	add_child(_hour_hand_pivot)
	var hour_mesh_node: MeshInstance3D = MeshInstance3D.new()
	hour_mesh_node.name = "HourHandMesh"
	var hour_mesh: BoxMesh = BoxMesh.new()
	hour_mesh.size = Vector3(0.0024, 0.019, 0.0008)
	hour_mesh_node.mesh = hour_mesh
	hour_mesh_node.material_override = hand_dark_mat
	hour_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hour_mesh_node.position = Vector3(0.0, 0.0075, 0.0)
	_hour_hand_pivot.add_child(hour_mesh_node)

	# Ponteiro dos minutos
	_minute_hand_pivot = Node3D.new()
	_minute_hand_pivot.name = "MinuteHandPivot"
	_minute_hand_pivot.position = Vector3(0.0, DIAL_CENTER_Y, 0.0505)
	add_child(_minute_hand_pivot)
	var minute_mesh_node: MeshInstance3D = MeshInstance3D.new()
	minute_mesh_node.name = "MinuteHandMesh"
	var minute_mesh: BoxMesh = BoxMesh.new()
	minute_mesh.size = Vector3(0.0018, 0.027, 0.0008)
	minute_mesh_node.mesh = minute_mesh
	minute_mesh_node.material_override = hand_dark_mat
	minute_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	minute_mesh_node.position = Vector3(0.0, 0.011, 0.0)
	_minute_hand_pivot.add_child(minute_mesh_node)

	# Ponteiro dos segundos
	_second_hand_pivot = Node3D.new()
	_second_hand_pivot.name = "SecondHandPivot"
	_second_hand_pivot.position = Vector3(0.0, DIAL_CENTER_Y, 0.0512)
	add_child(_second_hand_pivot)
	var second_mesh_node: MeshInstance3D = MeshInstance3D.new()
	second_mesh_node.name = "SecondHandMesh"
	var second_mesh: BoxMesh = BoxMesh.new()
	second_mesh.size = Vector3(0.0009, 0.030, 0.0006)
	second_mesh_node.mesh = second_mesh
	second_mesh_node.material_override = second_hand_mat
	second_mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	second_mesh_node.position = Vector3(0.0, 0.010, 0.0)
	_second_hand_pivot.add_child(second_mesh_node)

	# Fenda lateral escura de onde sai o pergaminho
	var slit_node: MeshInstance3D = MeshInstance3D.new()
	slit_node.name = "ScrollSlitMesh"
	var slit_mesh: BoxMesh = BoxMesh.new()
	slit_mesh.size = Vector3(0.005, 0.098, 0.008)
	slit_node.mesh = slit_mesh
	slit_node.material_override = slit_mat
	slit_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slit_node.position = Vector3(DRUM_RADIUS - 0.001, DIAL_CENTER_Y, 0.0)
	add_child(slit_node)

	# Mecanismo retrátil lateral do pergaminho
	_scroll_root = Node3D.new()
	_scroll_root.name = "ScrollRoot"
	_scroll_root.position = Vector3(DRUM_RADIUS, DIAL_CENTER_Y, 0.0)
	add_child(_scroll_root)

	_scroll_paper_pivot = Node3D.new()
	_scroll_paper_pivot.name = "ScrollPaperPivot"
	_scroll_root.add_child(_scroll_paper_pivot)

	var paper_node: MeshInstance3D = MeshInstance3D.new()
	paper_node.name = "ScrollPaperMesh"
	var paper_mesh: BoxMesh = BoxMesh.new()
	paper_mesh.size = Vector3(SCROLL_OPEN_LENGTH, SCROLL_HEIGHT, SCROLL_THICKNESS)
	paper_node.mesh = paper_mesh
	paper_node.material_override = paper_mat
	paper_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper_node.position = Vector3(SCROLL_OPEN_LENGTH * 0.5, 0.0, 0.0)
	_scroll_paper_pivot.add_child(paper_node)

	# Haste vertical de latão na ponta do pergaminho
	_scroll_pull_bar = Node3D.new()
	_scroll_pull_bar.name = "ScrollPullBar"
	_scroll_root.add_child(_scroll_pull_bar)

	var bar_node: MeshInstance3D = MeshInstance3D.new()
	bar_node.name = "ScrollPullBarShaft"
	var bar_mesh: CylinderMesh = CylinderMesh.new()
	bar_mesh.top_radius = 0.0042
	bar_mesh.bottom_radius = 0.0042
	bar_mesh.height = 0.102
	bar_mesh.radial_segments = 12
	bar_node.mesh = bar_mesh
	bar_node.material_override = brass_mat
	bar_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scroll_pull_bar.add_child(bar_node)

	var finial_mesh: CylinderMesh = CylinderMesh.new()
	finial_mesh.top_radius = 0.006
	finial_mesh.bottom_radius = 0.006
	finial_mesh.height = 0.006
	finial_mesh.radial_segments = 12
	for y_sign: float in [-1.0, 1.0]:
		var finial: MeshInstance3D = MeshInstance3D.new()
		finial.name = "ScrollPullBarFinialTop" if y_sign > 0.0 else "ScrollPullBarFinialBottom"
		finial.mesh = finial_mesh
		finial.material_override = bronze_mat
		finial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		finial.position = Vector3(0.0, y_sign * 0.052, 0.0)
		_scroll_pull_bar.add_child(finial)

	# Texto 3D das estatísticas sobre a face externa (+Z) do pergaminho
	_stats_label = Label3D.new()
	_stats_label.name = "ScrollStatsLabel"
	_stats_label.shaded = true
	_stats_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stats_label.double_sided = false
	_stats_label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	_stats_label.modulate = Color(0.14, 0.09, 0.05, 0.92)
	_stats_label.outline_size = 0
	_stats_label.font = _get_label_font()
	_stats_label.font_size = LABEL_FONT_SIZE
	_stats_label.line_spacing = LABEL_LINE_SPACING
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_stats_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_stats_label.position = Vector3(
		SCROLL_MARGIN_X,
		SCROLL_HEIGHT * 0.5 - SCROLL_MARGIN_Y,
		SCROLL_THICKNESS * 0.5 + 0.0007
	)
	_stats_label.visible = false
	_scroll_root.add_child(_stats_label)


func _build_dial_ticks_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tick_radius: float = 0.0295
	for i: int in range(12):
		var angle: float = -TAU * (float(i) / 12.0)
		var is_major: bool = (i % 3) == 0
		var w: float = 0.0020 if is_major else 0.0012
		var h: float = 0.0056 if is_major else 0.0036
		var d: float = 0.0008
		var center: Vector3 = Vector3(-sin(angle) * tick_radius, cos(angle) * tick_radius, 0.0)
		var basis: Basis = Basis(Vector3.BACK, angle)
		_append_oriented_box(st, center, basis, Vector3(w, h, d))
	return st.commit()


static func _append_oriented_box(st: SurfaceTool, center: Vector3, basis: Basis, size: Vector3) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var local_pts: Array[Vector3] = [
		Vector3(-hx, -hy, -hz),
		Vector3(hx, -hy, -hz),
		Vector3(hx, hy, -hz),
		Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, hz),
		Vector3(hx, -hy, hz),
		Vector3(hx, hy, hz),
		Vector3(-hx, hy, hz),
	]
	var pts: Array[Vector3] = []
	for lp: Vector3 in local_pts:
		pts.append(center + basis * lp)
	var quads: Array = [
		[4, 5, 6, 7, Vector3.BACK],
		[1, 0, 3, 2, Vector3.FORWARD],
		[0, 4, 7, 3, Vector3.LEFT],
		[5, 1, 2, 6, Vector3.RIGHT],
		[7, 6, 2, 3, Vector3.UP],
		[0, 1, 5, 4, Vector3.DOWN],
	]
	for q_var: Variant in quads:
		var q: Array = q_var as Array
		var a: Vector3 = pts[int(q[0])]
		var b: Vector3 = pts[int(q[1])]
		var c: Vector3 = pts[int(q[2])]
		var d: Vector3 = pts[int(q[3])]
		var n: Vector3 = (basis * (q[4] as Vector3)).normalized()
		if (c - a).cross(b - a).dot(n) >= 0.0:
			for v: Vector3 in [a, b, c, a, c, d]:
				st.set_normal(n)
				st.add_vertex(v)
		else:
			for v: Vector3 in [a, d, c, a, c, b]:
				st.set_normal(n)
				st.add_vertex(v)


func sync_system_time() -> void:
	ensure_initialized()
	_manual_time_override = false
	_last_unix_second = int(Time.get_unix_time_from_system())
	var td: Dictionary = Time.get_time_dict_from_system()
	_apply_clock_hands(
		int(td.get("hour", 0)),
		int(td.get("minute", 0)),
		int(td.get("second", 0))
	)


func set_clock_time(hour: int, minute: int, second: int) -> void:
	ensure_initialized()
	_manual_time_override = true
	_apply_clock_hands(hour, minute, second)


func set_time_frozen(frozen: bool) -> void:
	if _time_frozen == frozen:
		return
	_time_frozen = frozen
	if not _time_frozen and not _manual_time_override:
		sync_system_time()


func is_time_frozen() -> bool:
	return _time_frozen


func _apply_clock_hands(hour: int, minute: int, second: int) -> void:
	var h: int = posmod(hour, 12)
	var m: int = posmod(minute, 60)
	var s: int = posmod(second, 60)
	_last_hour = posmod(hour, 24)
	_last_minute = m
	_last_second = s
	if _second_hand_pivot != null:
		_second_hand_pivot.rotation = Vector3(0.0, 0.0, -TAU * (float(s) / 60.0))
	if _minute_hand_pivot != null:
		_minute_hand_pivot.rotation = Vector3(0.0, 0.0, -TAU * ((float(m) + float(s) / 60.0) / 60.0))
	if _hour_hand_pivot != null:
		_hour_hand_pivot.rotation = Vector3(0.0, 0.0, -TAU * ((float(h) + float(m) / 60.0 + float(s) / 3600.0) / 12.0))


func toggle_scroll(animated: bool = true) -> bool:
	set_scroll_open(not _scroll_open, animated)
	return _scroll_open


func set_scroll_open(open: bool, animated: bool = true) -> void:
	ensure_initialized()
	_scroll_open = open
	kill_scroll_tween()
	var target: float = 1.0 if open else 0.0
	if not animated or not is_inside_tree():
		_set_scroll_progress(target)
		if _stats_label != null:
			_stats_label.visible = open
		return
	if not open and _stats_label != null:
		_stats_label.visible = false
	_scroll_tween = create_tween()
	_scroll_tween.set_trans(Tween.TRANS_CUBIC)
	_scroll_tween.set_ease(Tween.EASE_OUT)
	_scroll_tween.tween_method(
		Callable(self, "_set_scroll_progress"),
		_scroll_progress,
		target,
		SCROLL_ANIM_DURATION_SEC
	)
	_scroll_tween.finished.connect(Callable(self, "_on_scroll_tween_finished"))


func _on_scroll_tween_finished() -> void:
	_scroll_tween = null
	if _stats_label != null:
		_stats_label.visible = _scroll_open


func _set_scroll_progress(progress: float) -> void:
	var p: float = clampf(progress, 0.0, 1.0)
	_scroll_progress = p
	if _scroll_paper_pivot != null:
		_scroll_paper_pivot.visible = p > 0.002
		_scroll_paper_pivot.scale = Vector3(maxf(p, 0.001), 1.0, 1.0)
	if _scroll_pull_bar != null:
		_scroll_pull_bar.position = Vector3(p * SCROLL_OPEN_LENGTH + 0.003, 0.0, 0.0)
	if _stats_label != null:
		_stats_label.visible = _scroll_open and p >= 0.72


func kill_scroll_tween() -> void:
	if _scroll_tween != null and is_instance_valid(_scroll_tween):
		_scroll_tween.kill()
	_scroll_tween = null


func set_stats_snapshot(snapshot: Dictionary, force: bool = false) -> void:
	ensure_initialized()
	if _stats_label == null:
		return
	var duration_text: String = str(snapshot.get("duration_text", "00h 00m"))
	var first_date: String = str(snapshot.get("first_opened_date", ""))
	if first_date.is_empty():
		first_date = "—"
	var docs_total: int = int(snapshot.get("documents_opened_total", 0))
	var docs_unique: int = int(snapshot.get("unique_documents_count", 0))
	var pages_total: int = int(snapshot.get("pages_turned_total", 0))
	var postits_total: int = int(snapshot.get("postits_created_total", 0))
	var exp_total: int = int(snapshot.get("menger_expeditions", 0))
	var relics: int = int(snapshot.get("menger_relics", 0))
	var relics_max: int = int(snapshot.get("menger_relics_max", MengerRelicCatalog.RELIC_COUNT))
	var anomalies: int = int(snapshot.get("menger_anomalies", 0))

	var locale: String = Localization.get_locale()
	var sig: String = "%s|%s|%s|%d|%d|%d|%d|%d|%d|%d|%d" % [
		locale,
		duration_text,
		first_date,
		docs_total,
		docs_unique,
		pages_total,
		postits_total,
		exp_total,
		relics,
		relics_max,
		anomalies,
	]
	if not force and sig == _last_stats_sig:
		return
	_last_stats_sig = sig

	var lines: Array[String] = [
		Localization.t("clock.scroll.title"),
		Localization.t("clock.scroll.time_line", {"duration": duration_text, "since": first_date}),
		Localization.t("clock.scroll.docs_line", {"total": docs_total, "unique": docs_unique}),
		Localization.t("clock.scroll.activity_line", {"pages": pages_total, "postits": postits_total}),
		Localization.t("clock.scroll.menger_line", {
			"expeditions": exp_total,
			"relics": relics,
			"relics_max": relics_max,
			"anomalies": anomalies,
		}),
	]
	var full_text: String = "\n".join(lines)
	var usable_w: float = SCROLL_OPEN_LENGTH - 2.0 * SCROLL_MARGIN_X
	var usable_h: float = SCROLL_HEIGHT - 2.0 * SCROLL_MARGIN_Y
	_fit_label_3d(
		_stats_label,
		full_text,
		usable_w,
		usable_h,
		LABEL_FONT_SIZE,
		LABEL_LINE_SPACING,
		LABEL_BASE_PX,
		LABEL_MIN_PX
	)


static func _fit_label_3d(
	lbl: Label3D,
	raw_text: String,
	usable_w: float,
	usable_h: float,
	font_size: int,
	line_spacing: float,
	base_px: float,
	min_px: float
) -> void:
	if lbl == null:
		return
	lbl.text = raw_text
	var max_word_len: int = 0
	for raw_line: String in raw_text.split("\n"):
		for word: String in raw_line.split(" ", false):
			if word.length() > max_word_len:
				max_word_len = word.length()

	var px_size: float = base_px
	while true:
		var width_px: float = usable_w / px_size
		var chars_per_line: float = maxf(floorf(width_px / (float(font_size) * 0.56)) - 1.0, 8.0)
		var est_lines: int = 0
		for raw_line: String in raw_text.split("\n"):
			if raw_line.is_empty():
				est_lines += 1
				continue
			var line_len: int = 0
			var line_rows: int = 1
			for word: String in raw_line.split(" ", false):
				var wlen: int = word.length()
				if line_len == 0:
					line_len = wlen
				elif float(line_len + 1 + wlen) <= chars_per_line:
					line_len += 1 + wlen
				else:
					line_rows += 1
					line_len = wlen
			est_lines += line_rows
		est_lines = maxi(est_lines, 1)
		var est_height: float = float(est_lines) * (float(font_size) * 1.28 + line_spacing) * px_size
		var longest_word_overflow: bool = float(max_word_len) * float(font_size) * 0.62 > width_px
		if px_size <= min_px or (est_height <= usable_h and not longest_word_overflow):
			break
		px_size = maxf(px_size * 0.90, min_px)

	lbl.pixel_size = px_size
	lbl.width = usable_w / px_size


func pick_world(ray_origin: Vector3, ray_dir: Vector3, max_distance: float = 60.0) -> float:
	ensure_initialized()
	var world_xf: Transform3D = global_transform if is_inside_tree() else transform
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * ray_origin
	var local_dir_raw: Vector3 = inv_xf.basis * ray_dir
	var local_len: float = local_dir_raw.length()
	if local_len <= ShelfPicking.EPSILON:
		return -1.0
	var local_dir: Vector3 = local_dir_raw / local_len
	var local_max: float = max_distance * local_len

	var best_t: float = ShelfPicking.intersect_ray_aabb(
		local_origin,
		local_dir,
		Vector3(-0.055, 0.0, -0.055),
		Vector3(0.055, 0.125, 0.055),
		local_max
	)
	if _scroll_open or _scroll_progress > 0.05:
		var open_x: float = DRUM_RADIUS + _scroll_progress * SCROLL_OPEN_LENGTH + 0.015
		var scroll_t: float = ShelfPicking.intersect_ray_aabb(
			local_origin,
			local_dir,
			Vector3(0.040, 0.008, -0.015),
			Vector3(open_x, 0.114, 0.015),
			local_max
		)
		if scroll_t >= 0.0 and (best_t < 0.0 or scroll_t < best_t):
			best_t = scroll_t
	if best_t < 0.0:
		return -1.0
	return best_t / local_len


func get_shadow_caster_box() -> Dictionary:
	return {
		"center": position + Vector3(0.0, 0.060, 0.0),
		"half_extents": Vector3(0.048, 0.060, 0.048),
		"yaw": rotation.y,
	}


func is_scroll_open() -> bool:
	return _scroll_open


func get_scroll_progress() -> float:
	return _scroll_progress


func get_stats_label() -> Label3D:
	ensure_initialized()
	return _stats_label


func get_hour_hand_pivot() -> Node3D:
	ensure_initialized()
	return _hour_hand_pivot


func get_minute_hand_pivot() -> Node3D:
	ensure_initialized()
	return _minute_hand_pivot


func get_second_hand_pivot() -> Node3D:
	ensure_initialized()
	return _second_hand_pivot


func get_displayed_time() -> Dictionary:
	return {
		"hour": _last_hour,
		"minute": _last_minute,
		"second": _last_second,
	}
