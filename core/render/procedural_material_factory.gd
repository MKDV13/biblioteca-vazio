class_name ProceduralMaterialFactory
extends RefCounted

const DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_TEX_SIZE
const DESK_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const FLOOR_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const DEFAULT_DUST_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_DUST_TEX_SIZE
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


func clear_cache() -> void:
	_material_cache.clear()


func get_cache_size() -> int:
	return _material_cache.size()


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

	var seed_val: int = SEED_DESK_WOOD if is_desk else (SEED_FLOOR_WOOD if is_floor else SEED_SHELF_WOOD)
	var normal_scale: float = 0.54 if is_desk else (FLOOR_NORMAL_SCALE if is_floor else 0.54)

	var maps: Dictionary = ProceduralTextureBakery.bake_wood_maps(resolved_preset, seed_val, safe_size)
	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, true)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if is_floor:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = FLOOR_TRIPLANAR_SCALE
	else:
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false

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

	var is_edges: bool = resolved_kind == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
	var seed_val: int = SEED_PAGE_EDGES if is_edges else SEED_OPEN_PAGE
	var maps: Dictionary = ProceduralTextureBakery.bake_paper_maps(resolved_kind, seed_val, safe_size)
	var mat: StandardMaterial3D = _build_pbr_material(
		maps,
		0.48 if is_edges else 0.30,
		0.0,
		true
	)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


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
	var base_color: Color = variant["base_color"] as Color
	var seed_val: int = SEED_BOOK_COVER_BASE + variant_idx * 19
	var maps: Dictionary = ProceduralTextureBakery.bake_book_cover_maps(
		style,
		base_color,
		seed_val,
		safe_size
	)

	var normal_scale: float = 0.36
	if style == ProceduralTextureBakery.COVER_STYLE_LEATHER:
		normal_scale = 0.52
	elif style == ProceduralTextureBakery.COVER_STYLE_LINEN:
		normal_scale = 0.46

	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, true)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


static func _build_pbr_material(
	maps: Dictionary,
	normal_scale: float,
	metallic: float,
	with_mipmaps: bool = false
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = 1.0
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_scale = clampf(normal_scale, 0.25, 1.50)

	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty():
		if with_mipmaps:
			albedo_img.generate_mipmaps(false)
		mat.albedo_texture = ImageTexture.create_from_image(albedo_img)

	var rough_img: Image = maps.get("roughness", null) as Image
	if rough_img != null and not rough_img.is_empty():
		if with_mipmaps:
			rough_img.generate_mipmaps(false)
		mat.roughness_texture = ImageTexture.create_from_image(rough_img)

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty():
		if with_mipmaps:
			normal_img.generate_mipmaps(true)
		mat.normal_texture = ImageTexture.create_from_image(normal_img)

	return mat


static func _stable_hash_fnv1a(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h