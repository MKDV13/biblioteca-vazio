class_name ProceduralMaterialFactory
extends RefCounted

const DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_TEX_SIZE
const DESK_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const FLOOR_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const DEFAULT_DUST_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_DUST_TEX_SIZE
const DEFAULT_CONTACT_SHADOW_SIZE: int = ProceduralTextureBakery.DEFAULT_CONTACT_SHADOW_SIZE
const BOOK_VARIANT_COUNT: int = 8

const SEED_DESK_WOOD: int = 101
const SEED_SHELF_WOOD: int = 131
const SEED_FLOOR_WOOD: int = 163
const SEED_OPEN_PAGE: int = 303
const SEED_PAGE_EDGES: int = 337
const SEED_LAMP_METAL: int = 404
const SEED_BOOK_COVER_BASE: int = 202

const LAMP_METAL_BASE_COLOR: Color = Color(0.24, 0.20, 0.15, 1.0)
const FLOOR_TRIPLANAR_SCALE: Vector3 = Vector3(0.76, 0.76, 0.76)
const FLOOR_NORMAL_SCALE: float = 1.05
const DUST_PARTICLE_TINT: Color = Color(1.0, 0.90, 0.72, 0.24)

const LAMP_CONE_COLOR: Color = Color(1.0, 0.78, 0.44, 1.0)
const LAMP_CONE_INTENSITY: float = 0.11
const LAMP_CONE_FLICKER_MULTIPLIER: float = 1.0
const LAMP_CONE_FRESNEL_POWER: float = 2.2
const LAMP_CONE_EDGE_SOFTNESS: float = 0.15

const LAMP_LIGHT_CONE_SHADER_CODE: String = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 cone_color : source_color = vec4(1.0, 0.78, 0.44, 1.0);
uniform float cone_intensity : hint_range(0.0, 1.0) = 0.11;
uniform float flicker_multiplier : hint_range(0.0, 2.0) = 1.0;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.2;
uniform float edge_softness : hint_range(0.01, 0.5) = 0.15;

void fragment() {
	float top_fade = smoothstep(0.0, max(edge_softness, 0.01), UV.y);
	float bottom_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.85);
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(ndotv, 0.0, 1.0), fresnel_power);
	float drift_a = sin(UV.x * 12.56637 + UV.y * 5.0 - TIME * 0.42);
	float drift_b = cos(UV.x * 18.84955 - UV.y * 7.5 + TIME * 0.27);
	float air_density = 0.90 + 0.10 * (0.5 + 0.25 * drift_a + 0.25 * drift_b);
	float v_grad = clamp(COLOR.a, 0.0, 1.0);
	float alpha = top_fade * bottom_fade * fresnel * air_density * mix(0.65, 1.0, v_grad) * cone_intensity * flicker_multiplier;
	ALBEDO = cone_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
"""

const PREWARM_KIND_WOOD: String = "wood"
const PREWARM_KIND_BOOK_COVER: String = "book_cover"
const PREWARM_KIND_PAPER: String = "paper"

# Paleta sóbria de biblioteca escura (8 variantes fixas no pool compartilhado)
const BOOK_COVER_VARIANTS: Array[Dictionary] = [
	{
		"variant_index": 0,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.25, 0.145, 0.095, 1.0),
	},
	{
		"variant_index": 1,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.28, 0.115, 0.125, 1.0),
	},
	{
		"variant_index": 2,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.135, 0.215, 0.155, 1.0),
	},
	{
		"variant_index": 3,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.115, 0.185, 0.235, 1.0),
	},
	{
		"variant_index": 4,
		"style": ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
		"base_color": Color(0.165, 0.175, 0.195, 1.0),
	},
	{
		"variant_index": 5,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.31, 0.195, 0.115, 1.0),
	},
	{
		"variant_index": 6,
		"style": ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
		"base_color": Color(0.275, 0.225, 0.155, 1.0),
	},
	{
		"variant_index": 7,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.215, 0.135, 0.195, 1.0),
	},
]

var _material_cache: Dictionary = {}

var _prewarm_mutex: Mutex = Mutex.new()
var _prewarm_cancel_requested: bool = false
var _prewarm_active: bool = false
var _prewarm_completed: bool = false
var _prewarm_target_keys: Array[String] = []
var _prewarm_tasks: Array[Dictionary] = []
var _prewarm_upload_queue: Array[Dictionary] = []
var _prewarm_pending_maps: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _prewarm_mutex is Mutex:
			_prewarm_mutex.lock()
			_prewarm_cancel_requested = true
			_prewarm_mutex.unlock()
		else:
			_prewarm_cancel_requested = true
		for task_entry: Dictionary in _prewarm_tasks:
			var task_id: int = int(task_entry.get("task_id", -1))
			if task_id >= 0:
				WorkerThreadPool.wait_for_task_completion(task_id)
		_prewarm_tasks.clear()
		_prewarm_upload_queue.clear()
		_prewarm_pending_maps.clear()
		_prewarm_target_keys.clear()
		_prewarm_active = false
		_prewarm_completed = false


func clear_cache() -> void:
	shutdown_prewarm()
	_material_cache.clear()


func get_cache_size() -> int:
	return _material_cache.size()


func start_prewarm_library_assets(
	shelf_wood_size: int = 512,
	cover_tex_size: int = 256,
	paper_tex_size: int = 256
) -> void:
	if _prewarm_active or _prewarm_completed:
		return

	var safe_shelf_size: int = ProceduralTextureBakery.clamp_tex_size(shelf_wood_size)
	var safe_cover_size: int = ProceduralTextureBakery.clamp_tex_size(cover_tex_size)
	var safe_paper_size: int = ProceduralTextureBakery.clamp_tex_size(paper_tex_size)

	var planned_jobs: Array[Dictionary] = []

	# 1. Madeira das estantes (shelf_wood)
	var shelf_key: String = "wood:%s:%d" % [ProceduralTextureBakery.WOOD_PRESET_SHELF, safe_shelf_size]
	planned_jobs.append({
		"kind": PREWARM_KIND_WOOD,
		"cache_key": shelf_key,
		"preset": ProceduralTextureBakery.WOOD_PRESET_SHELF,
		"seed_val": SEED_SHELF_WOOD,
		"tex_size": safe_shelf_size,
		"maps": {},
		"baked": false,
	})

	# 2. Pool finito completo de capas de livros (0 .. BOOK_VARIANT_COUNT - 1)
	for variant_idx: int in range(BOOK_VARIANT_COUNT):
		var template: Dictionary = BOOK_COVER_VARIANTS[variant_idx]
		var cover_key: String = "book_cover:%d:%d" % [variant_idx, safe_cover_size]
		planned_jobs.append({
			"kind": PREWARM_KIND_BOOK_COVER,
			"cache_key": cover_key,
			"variant_index": variant_idx,
			"style": str(template["style"]),
			"base_color": template["base_color"] as Color,
			"seed_val": SEED_BOOK_COVER_BASE + variant_idx * 19,
			"tex_size": safe_cover_size,
			"maps": {},
			"baked": false,
		})

	# 3. Papéis de corte (page_edges) e página aberta (paper_page -> open_page)
	var paper_kinds: Array[String] = [
		ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES,
		ProceduralTextureBakery.PAPER_KIND_PAPER_PAGE,
	]
	for raw_paper_kind: String in paper_kinds:
		var resolved_paper: String = ProceduralTextureBakery.normalize_paper_kind(raw_paper_kind)
		var is_edges: bool = resolved_paper == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
		var paper_key: String = "paper:%s:%d" % [resolved_paper, safe_paper_size]
		planned_jobs.append({
			"kind": PREWARM_KIND_PAPER,
			"cache_key": paper_key,
			"paper_kind": resolved_paper,
			"seed_val": SEED_PAGE_EDGES if is_edges else SEED_OPEN_PAGE,
			"tex_size": safe_paper_size,
			"maps": {},
			"baked": false,
		})

	_prewarm_target_keys.clear()
	_prewarm_tasks.clear()
	_prewarm_upload_queue.clear()
	_prewarm_pending_maps.clear()

	_set_prewarm_cancelled(false)

	var seen_keys: Dictionary = {}
	for job: Dictionary in planned_jobs:
		var cache_key: String = str(job["cache_key"])
		if seen_keys.has(cache_key):
			continue
		seen_keys[cache_key] = true
		_prewarm_target_keys.append(cache_key)
		if _material_cache.has(cache_key):
			continue
		var task_id: int = WorkerThreadPool.add_task(
			Callable(self, "_prewarm_worker_task").bind(job),
			false,
			"Prewarm_" + cache_key
		)
		_prewarm_tasks.append({
			"task_id": task_id,
			"job": job,
		})

	if _prewarm_tasks.is_empty():
		_prewarm_active = false
		_prewarm_completed = true
	else:
		_prewarm_active = true
		_prewarm_completed = false


func poll_prewarm_step(max_uploads: int = 1) -> bool:
	if _prewarm_completed:
		return true
	if not _prewarm_active and _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty():
		return false

	# 1. Recolhe tasks concluídas no WorkerThreadPool (sempre com wait_for_task_completion)
	var remaining_tasks: Array[Dictionary] = []
	for task_entry: Dictionary in _prewarm_tasks:
		var task_id: int = int(task_entry["task_id"])
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			var job: Dictionary = task_entry["job"] as Dictionary
			var cache_key: String = str(job["cache_key"])
			if bool(job.get("baked", false)) and not _material_cache.has(cache_key) and not _prewarm_pending_maps.has(cache_key):
				_prewarm_pending_maps[cache_key] = job["maps"]
				_prewarm_upload_queue.append(job)
		else:
			remaining_tasks.append(task_entry)
	_prewarm_tasks = remaining_tasks

	# 2. Faz upload fatiado de ImageTexture + StandardMaterial3D na main thread
	var safe_max_uploads: int = maxi(max_uploads, 1)
	var uploads_done: int = 0
	while uploads_done < safe_max_uploads and not _prewarm_upload_queue.is_empty():
		var job: Dictionary = _prewarm_upload_queue.pop_front() as Dictionary
		var cache_key: String = str(job["cache_key"])
		if _material_cache.has(cache_key):
			_prewarm_pending_maps.erase(cache_key)
			continue

		var maps: Dictionary = {}
		if _prewarm_pending_maps.has(cache_key):
			maps = _prewarm_pending_maps[cache_key] as Dictionary
			_prewarm_pending_maps.erase(cache_key)
		elif job.get("maps", null) is Dictionary:
			maps = job["maps"] as Dictionary

		if maps.is_empty():
			continue

		var mat: StandardMaterial3D = _materialize_prewarm_job(job, maps)
		if mat != null:
			_material_cache[cache_key] = mat
			uploads_done += 1

	# 3. Atualiza conclusão quando não restam tasks nem uploads pendentes
	if _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty():
		_prewarm_pending_maps.clear()
		_prewarm_active = false
		_prewarm_completed = true
		return true

	return false


func is_prewarm_ready() -> bool:
	return _prewarm_completed and _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty()


func get_prewarm_progress() -> float:
	if _prewarm_completed:
		return 1.0
	if _prewarm_target_keys.is_empty():
		return 0.0

	var cached_count: int = 0
	var baked_pending_count: int = 0
	for cache_key: String in _prewarm_target_keys:
		if _material_cache.has(cache_key):
			cached_count += 1
		elif _prewarm_pending_maps.has(cache_key):
			baked_pending_count += 1

	var weighted_done: float = float(cached_count) + float(baked_pending_count) * 0.5
	var ratio: float = weighted_done / float(_prewarm_target_keys.size())
	return clampf(ratio, 0.0, 0.99)


func shutdown_prewarm() -> void:
	_set_prewarm_cancelled(true)

	for task_entry: Dictionary in _prewarm_tasks:
		var task_id: int = int(task_entry["task_id"])
		WorkerThreadPool.wait_for_task_completion(task_id)

	_prewarm_tasks.clear()
	_prewarm_upload_queue.clear()
	_prewarm_pending_maps.clear()
	_prewarm_target_keys.clear()
	_prewarm_active = false
	_prewarm_completed = false

	_set_prewarm_cancelled(false)


func get_wood_material(
	preset: String,
	tex_size: int = -1
) -> StandardMaterial3D:
	var resolved_preset: String = ProceduralTextureBakery.normalize_wood_preset(preset)
	var is_desk: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_DESK
	var is_floor: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_FLOOR

	var requested_size: int = tex_size
	if requested_size == -1:
		requested_size = FLOOR_DEFAULT_TEX_SIZE if is_floor else (DESK_DEFAULT_TEX_SIZE if is_desk else DEFAULT_TEX_SIZE)
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(requested_size)

	var cache_key: String = "wood:%s:%d" % [resolved_preset, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var seed_val: int = SEED_DESK_WOOD if is_desk else (SEED_FLOOR_WOOD if is_floor else SEED_SHELF_WOOD)
		maps = ProceduralTextureBakery.bake_wood_maps(resolved_preset, seed_val, safe_size)

	var mat: StandardMaterial3D = _finalize_wood_material(resolved_preset, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func get_paper_material(
	kind: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var resolved_kind: String = ProceduralTextureBakery.normalize_paper_kind(kind)
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "paper:%s:%d" % [resolved_kind, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var is_edges: bool = resolved_kind == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
		var seed_val: int = SEED_PAGE_EDGES if is_edges else SEED_OPEN_PAGE
		maps = ProceduralTextureBakery.bake_paper_maps(resolved_kind, seed_val, safe_size)

	var mat: StandardMaterial3D = _finalize_paper_material(resolved_kind, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func create_live_page_material(
	page_image: Image,
	base_paper_tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var base_mat: StandardMaterial3D = get_paper_material(
		ProceduralTextureBakery.PAPER_KIND_OPEN_PAGE,
		base_paper_tex_size
	)
	if page_image == null or page_image.is_empty():
		return base_mat

	var live_mat: StandardMaterial3D = base_mat.duplicate() as StandardMaterial3D
	var upload_img: Image = page_image
	if upload_img.is_compressed() or not upload_img.has_mipmaps():
		upload_img = page_image.duplicate() as Image
		if upload_img.is_compressed():
			upload_img.decompress()
		if not upload_img.has_mipmaps():
			upload_img.generate_mipmaps(false)

	live_mat.albedo_color = Color.WHITE
	live_mat.albedo_texture = ImageTexture.create_from_image(upload_img)
	live_mat.vertex_color_use_as_albedo = true
	live_mat.vertex_color_is_srgb = false
	live_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return live_mat


func get_lamp_metal_material(tex_size: int = DEFAULT_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "lamp_metal:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(
		LAMP_METAL_BASE_COLOR,
		SEED_LAMP_METAL,
		safe_size
	)
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.32, 0.78, false)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


func get_lamp_light_cone_material() -> ShaderMaterial:
	var cache_key: String = "lamp_light_cone"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = LAMP_LIGHT_CONE_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("cone_color", LAMP_CONE_COLOR)
	mat.set_shader_parameter("cone_intensity", LAMP_CONE_INTENSITY)
	mat.set_shader_parameter("flicker_multiplier", LAMP_CONE_FLICKER_MULTIPLIER)
	mat.set_shader_parameter("fresnel_power", LAMP_CONE_FRESNEL_POWER)
	mat.set_shader_parameter("edge_softness", LAMP_CONE_EDGE_SOFTNESS)

	_material_cache[cache_key] = mat
	return mat


func get_lamp_inner_glow_material() -> StandardMaterial3D:
	var cache_key: String = "lamp_inner_glow"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.46, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.74, 0.36, 1.0)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.42
	mat.metallic = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	_material_cache[cache_key] = mat
	return mat


func get_contact_shadow_material(
	shape: String = "radial",
	opacity: float = 0.58,
	tex_size: int = DEFAULT_CONTACT_SHADOW_SIZE
) -> StandardMaterial3D:
	var resolved_shape: String = ProceduralTextureBakery.normalize_contact_shadow_shape(shape)
	var safe_opacity: float = clampf(opacity, 0.05, 0.95)
	var opacity_key: int = roundi(safe_opacity * 100.0)
	var safe_size: int = ProceduralTextureBakery.clamp_contact_shadow_size(tex_size)

	var cache_key: String = "contact_shadow:%s:%d:%d" % [resolved_shape, opacity_key, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var shadow_img: Image = ProceduralTextureBakery.bake_contact_shadow_image(resolved_shape, safe_size)
	if shadow_img != null and not shadow_img.is_empty():
		shadow_img.generate_mipmaps(false)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = Color(1.0, 1.0, 1.0, safe_opacity)
	if shadow_img != null and not shadow_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(shadow_img)

	_material_cache[cache_key] = mat
	return mat


func get_dust_particle_material(tex_size: int = DEFAULT_DUST_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "dust_particle:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var dust_img: Image = ProceduralTextureBakery.bake_dust_particle_image(safe_size)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = DUST_PARTICLE_TINT
	mat.vertex_color_use_as_albedo = true
	if dust_img != null and not dust_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(dust_img)

	_material_cache[cache_key] = mat
	return mat


static func resolve_book_cover_variant(book_key: String) -> Dictionary:
	var clean_key: String = book_key.strip_edges()
	var hash_val: int = _stable_hash_fnv1a(clean_key)
	var variant_idx: int = posmod(hash_val, BOOK_VARIANT_COUNT)
	var template: Dictionary = BOOK_COVER_VARIANTS[variant_idx]
	return {
		"variant_index": int(template["variant_index"]),
		"style": str(template["style"]),
		"base_color": template["base_color"] as Color,
	}


func get_book_cover_material(
	book_key: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var variant: Dictionary = resolve_book_cover_variant(book_key)
	var variant_idx: int = int(variant["variant_index"])
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "book_cover:%d:%d" % [variant_idx, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var style: String = str(variant["style"])
	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var base_color: Color = variant["base_color"] as Color
		var seed_val: int = SEED_BOOK_COVER_BASE + variant_idx * 19
		maps = ProceduralTextureBakery.bake_book_cover_maps(
			style,
			base_color,
			seed_val,
			safe_size
		)

	var mat: StandardMaterial3D = _finalize_book_cover_material(style, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func _prewarm_worker_task(job: Dictionary) -> void:
	# Executado em WorkerThreadPool: APENAS CPU (Image + generate_mipmaps), zero RenderingServer/ImageTexture
	if _is_prewarm_cancelled():
		return

	var kind: String = str(job["kind"])
	var seed_val: int = int(job["seed_val"])
	var tex_size: int = int(job["tex_size"])
	var maps: Dictionary = {}

	if kind == PREWARM_KIND_WOOD:
		maps = ProceduralTextureBakery.bake_wood_maps(str(job["preset"]), seed_val, tex_size)
	elif kind == PREWARM_KIND_BOOK_COVER:
		maps = ProceduralTextureBakery.bake_book_cover_maps(
			str(job["style"]),
			job["base_color"] as Color,
			seed_val,
			tex_size
		)
	elif kind == PREWARM_KIND_PAPER:
		maps = ProceduralTextureBakery.bake_paper_maps(str(job["paper_kind"]), seed_val, tex_size)
	else:
		return

	if _is_prewarm_cancelled() or maps.is_empty():
		return

	_generate_maps_mipmaps(maps)

	if _is_prewarm_cancelled():
		return

	job["maps"] = maps
	job["baked"] = true


func _is_prewarm_cancelled() -> bool:
	_prewarm_mutex.lock()
	var cancelled: bool = _prewarm_cancel_requested
	_prewarm_mutex.unlock()
	return cancelled


func _set_prewarm_cancelled(cancelled: bool) -> void:
	_prewarm_mutex.lock()
	_prewarm_cancel_requested = cancelled
	_prewarm_mutex.unlock()


func _consume_prewarmed_maps(cache_key: String) -> Dictionary:
	if _prewarm_pending_maps.has(cache_key):
		var ready_maps: Dictionary = _prewarm_pending_maps[cache_key] as Dictionary
		_prewarm_pending_maps.erase(cache_key)
		return ready_maps

	for idx: int in range(_prewarm_tasks.size()):
		var task_entry: Dictionary = _prewarm_tasks[idx]
		var job: Dictionary = task_entry["job"] as Dictionary
		if str(job["cache_key"]) != cache_key:
			continue
		var task_id: int = int(task_entry["task_id"])
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			_prewarm_tasks.remove_at(idx)
			if bool(job.get("baked", false)) and job.get("maps", null) is Dictionary:
				return job["maps"] as Dictionary
		break

	return {}


func _materialize_prewarm_job(job: Dictionary, maps: Dictionary) -> StandardMaterial3D:
	var kind: String = str(job["kind"])
	if kind == PREWARM_KIND_WOOD:
		return _finalize_wood_material(str(job["preset"]), maps, true)
	if kind == PREWARM_KIND_BOOK_COVER:
		return _finalize_book_cover_material(str(job["style"]), maps, true)
	if kind == PREWARM_KIND_PAPER:
		return _finalize_paper_material(str(job["paper_kind"]), maps, true)
	return null


static func _finalize_wood_material(
	resolved_preset: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var is_desk: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_DESK
	var is_floor: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_FLOOR
	var normal_scale: float = 0.54 if is_desk else (FLOOR_NORMAL_SCALE if is_floor else 0.54)

	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, not already_mipmapped)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if is_floor:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = FLOOR_TRIPLANAR_SCALE
	else:
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false
	return mat


static func _finalize_paper_material(
	resolved_kind: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var is_edges: bool = resolved_kind == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
	var mat: StandardMaterial3D = _build_pbr_material(
		maps,
		0.48 if is_edges else 0.30,
		0.0,
		not already_mipmapped
	)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	return mat


static func _finalize_book_cover_material(
	style: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var normal_scale: float = 0.36
	if style == ProceduralTextureBakery.COVER_STYLE_LEATHER:
		normal_scale = 0.52
	elif style == ProceduralTextureBakery.COVER_STYLE_LINEN:
		normal_scale = 0.46

	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, not already_mipmapped)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	return mat


static func _generate_maps_mipmaps(maps: Dictionary) -> void:
	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty() and not albedo_img.has_mipmaps():
		albedo_img.generate_mipmaps(false)

	var rough_img: Image = maps.get("roughness", null) as Image
	if rough_img != null and not rough_img.is_empty() and not rough_img.has_mipmaps():
		rough_img.generate_mipmaps(false)

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty() and not normal_img.has_mipmaps():
		normal_img.generate_mipmaps(true)

	var metallic_img: Image = maps.get("metallic", null) as Image
	if metallic_img != null and not metallic_img.is_empty() and not metallic_img.has_mipmaps():
		metallic_img.generate_mipmaps(false)


static func _build_pbr_material(
	maps: Dictionary,
	normal_scale: float,
	metallic: float,
	with_mipmaps: bool = false
) -> StandardMaterial3D:
	if with_mipmaps:
		_generate_maps_mipmaps(maps)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = 1.0
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_scale = clampf(normal_scale, 0.25, 1.50)

	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(albedo_img)

	var rough_img: Image = maps.get("roughness", null) as Image
	if rough_img != null and not rough_img.is_empty():
		mat.roughness_texture = ImageTexture.create_from_image(rough_img)

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty():
		mat.normal_texture = ImageTexture.create_from_image(normal_img)

	var metallic_img: Image = maps.get("metallic", null) as Image
	if metallic_img != null and not metallic_img.is_empty():
		mat.metallic = 1.0
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.metallic_texture = ImageTexture.create_from_image(metallic_img)

	return mat


static func _stable_hash_fnv1a(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h