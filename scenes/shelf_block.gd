class_name ShelfBlock
extends Node3D

const COLLISION_LAYER_SHELF: int = 1

const SHELF_WIDTH: float = 1.9
const SHELF_HEIGHT: float = ShelfBookGroup.DEFAULT_SHELF_HEIGHT
const SHELF_DEPTH: float = 0.42
const FRAME_THICKNESS: float = ShelfBookGroup.DEFAULT_FRAME_THICKNESS
const HIDDEN_Y_MARGIN: float = 0.6
const RISE_DURATION_SEC: float = 0.65
const SINK_DURATION_SEC: float = 0.35
const REPOSITION_SINK_SEC: float = 0.24
const REPOSITION_RISE_SEC: float = 0.42

const SHELF_LEVEL_COUNT: int = ShelfBookGroup.MIN_SHELF_ROWS
const BOOK_BASE_WIDTH: float = 0.105
const BOOK_MIN_WIDTH: float = 0.068
const BOOK_COMPACT_MIN_WIDTH: float = 0.032
const BOOK_MAX_WIDTH: float = 0.205
const BOOK_BASE_HEIGHT: float = 0.36
const BOOK_BASE_DEPTH: float = 0.28
const CLOSED_BOOK_MESH_BASE_SIZE: Vector3 = Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
const LOD_BOOK_MESH_BASE_SIZE: Vector3 = CLOSED_BOOK_MESH_BASE_SIZE
const BOOK_RIB_VARIANTS: Array[int] = [0, 3, 4, 5]
const BOOK_GAP_X: float = 0.024
const BOOK_TILT_CLEARANCE: float = 0.018
const BOOK_HOVER_PULL_Z: float = 0.055
const BOOK_HOVER_LIFT_Y: float = 0.032
const BOOK_HOVER_TWEEN_SEC: float = 0.12
const BOOK_HOVER_HIGHLIGHT_INTENSITY: float = 0.22
const BOOK_SEARCH_HIGHLIGHT_INTENSITY: float = 1.0
const BOOK_SEARCH_PULL_Z: float = 0.035
const BOOK_RETURN_SETTLE_Z: float = 0.045
const BOOK_RETURN_SETTLE_SEC: float = 0.14

const BOOK_SPINE_PALETTE: Array[Color] = [
	Color(0.46, 0.16, 0.18, 1.0), # bordô / vinho
	Color(0.16, 0.27, 0.42, 1.0), # azul-marinho profundo
	Color(0.18, 0.34, 0.22, 1.0), # verde-musgo
	Color(0.52, 0.34, 0.15, 1.0), # ocre queimado
	Color(0.42, 0.20, 0.14, 1.0), # mogno
	Color(0.24, 0.29, 0.35, 1.0), # ardósia
	Color(0.44, 0.27, 0.17, 1.0), # marrom-couro quente
	Color(0.36, 0.19, 0.31, 1.0), # ameixa escuro
	Color(0.33, 0.34, 0.18, 1.0), # oliva
	Color(0.49, 0.41, 0.29, 1.0), # linho-bege envelhecido
]
const BOOK_COVER_STYLES: Array[String] = [
	ProceduralTextureBakery.COVER_STYLE_LEATHER,
	ProceduralTextureBakery.COVER_STYLE_LINEN,
	ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
]

const BOOK_NUDGE_MIN_METERS: float = 0.045
const BOOK_NUDGE_MAX_METERS: float = 0.07
const BOOK_NUDGE_TWEEN_SEC: float = 0.42
const MATERIAL_TEX_SIZE: int = 256

const BOOK_FALL_TIP_SEC: float = 0.14
const BOOK_FALL_DROP_SEC: float = 0.30

const HITBOX_FRONT_EXPAND: float = 0.09

const FRAME_COLOR_HIGHLIGHT: Color = Color(0.18, 0.16, 0.13, 1.0)
const LABEL_COLOR_NORMAL: Color = Color(0.84, 0.79, 0.70, 1.0)
const LABEL_COLOR_HIGHLIGHT: Color = Color(1.0, 0.88, 0.62, 1.0)
const ROW_LABEL_COLOR_NORMAL: Color = Color(0.82, 0.76, 0.65, 0.90)
const ROW_LABEL_COLOR_HIGHLIGHT: Color = Color(0.94, 0.86, 0.70, 0.96)

const ROW_LABEL_VISIBILITY_END: float = 10.5
const ROW_LABEL_VISIBILITY_MARGIN: float = 1.5
const HEADER_LABEL_VISIBILITY_END: float = 19.0

const MAX_BOOK_POSTIT_TABS: int = PostitQuery.DEFAULT_MAX_SHELF_TABS
const EXTRA_CULL_MARGIN: float = 2.5

static var _postit_tab_mesh: BoxMesh = null
static var _postit_materials: Dictionary = {}
static var _fallback_material_factory: ProceduralMaterialFactory = null
static var _closed_book_meshes: Dictionary = {}
static var _shelf_book_lod_mesh: ArrayMesh = null
static var _shelf_wood_meshes: Dictionary = {}
static var _shared_spine_label_atlas: SpineLabelAtlas = null
static var _shared_frame_highlight_material: StandardMaterial3D = null
static var _shared_frame_highlight_source: StandardMaterial3D = null

var projection: ShelfProjection = null
var _material_factory: ProceduralMaterialFactory = null
var _spine_label_atlas: SpineLabelAtlas = null
var _shelf_ordinal: int = 0
var _badge_flags_by_source: Dictionary = {}
var _slot_descriptor: Dictionary = {}

var _active_tween: Tween = null
var _is_rising: bool = false
var _frame_material: StandardMaterial3D = null
var _frame_meshes: Array[MeshInstance3D] = []
var _header_label: Label3D = null
var _row_labels: Array[Label3D] = []
var _hitbox_shape: CollisionShape3D = null
var _books_root: Node3D = null
var _books_multimesh_instance: MultiMeshInstance3D = null
var _postit_tabs_multimesh_instance: MultiMeshInstance3D = null
var _book_entries: Array[Dictionary] = []
var _tab_slots_by_book: Array[Array] = []
var _tab_transforms: Array[Transform3D] = []
var _tab_colors: Array[Color] = []
var _is_highlighted: bool = false
var _hovered_book_index: int = -1
var _level_count: int = SHELF_LEVEL_COUNT
var _shelf_height: float = SHELF_HEIGHT
var _labeled_row_count: int = 0
var _shelf_group_count: int = 0
var _shelf_uniform_explicit_hex: String = ""


static func get_shared_spine_label_atlas() -> SpineLabelAtlas:
	if _shared_spine_label_atlas == null:
		_shared_spine_label_atlas = SpineLabelAtlas.new()
	return _shared_spine_label_atlas


static func reset_shared_spine_label_atlas() -> void:
	if _shared_spine_label_atlas != null:
		_shared_spine_label_atlas.clear()
	_shared_spine_label_atlas = null


static func preallocate_spine_atlas_for_projections(
	atlas: SpineLabelAtlas,
	projections: Array[ShelfProjection],
	badge_flags_by_source: Dictionary = {}
) -> void:
	if atlas == null or projections.is_empty():
		return
	var allocated_keys: Dictionary = {}
	for proj: ShelfProjection in projections:
		if proj == null:
			continue
		var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(proj)
		for group: ShelfBookGroup in groups:
			if group == null:
				continue
			var book_key: String = group.source_id
			if allocated_keys.has(book_key):
				continue
			if allocated_keys.size() >= SpineLabelAtlas.MAX_TILES:
				return
			allocated_keys[book_key] = true
			var style_name: String = _resolve_book_cover_style(book_key)
			var badge_flags: int = int(badge_flags_by_source.get(book_key, SpineLabelAtlas.BADGE_NONE))
			atlas.allocate_tile(book_key, group.title, style_name, badge_flags)


func set_spine_label_atlas(atlas: SpineLabelAtlas) -> void:
	_spine_label_atlas = atlas


func get_spine_label_atlas() -> SpineLabelAtlas:
	if _spine_label_atlas != null:
		return _spine_label_atlas
	return get_shared_spine_label_atlas()


func configure(
	p_projection: ShelfProjection,
	p_material_factory: ProceduralMaterialFactory = null,
	p_shelf_ordinal: int = 0,
	p_badge_flags_by_source: Dictionary = {}
) -> void:
	projection = p_projection
	_shelf_ordinal = maxi(p_shelf_ordinal, 0)
	_badge_flags_by_source = p_badge_flags_by_source.duplicate()
	if p_material_factory != null:
		_material_factory = p_material_factory
	elif _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	if projection != null:
		name = "Shelf_%s" % projection.shelf_id.replace(":", "_")
	_build_visuals()


func set_shelf_ordinal(ordinal: int) -> void:
	_shelf_ordinal = maxi(ordinal, 0)
	if _header_label != null and is_instance_valid(_header_label):
		_update_header_label_text()


static func format_roman_ordinal(ordinal: int) -> String:
	if ordinal <= 0:
		return ""
	var values: Array[int] = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
	var symbols: Array[String] = ["M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"]
	var remaining: int = ordinal
	var result: String = ""
	for i: int in range(values.size()):
		while remaining >= values[i]:
			result += symbols[i]
			remaining -= values[i]
	return result


static func _get_fallback_material_factory() -> ProceduralMaterialFactory:
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


func get_projection() -> ShelfProjection:
	return projection


func get_shelf_height() -> float:
	return _shelf_height


func get_level_count() -> int:
	return _level_count


func get_shelf_ordinal() -> int:
	return _shelf_ordinal


func set_slot_descriptor(desc: Dictionary) -> void:
	_slot_descriptor = desc.duplicate(true)


func get_slot_descriptor() -> Dictionary:
	return _slot_descriptor.duplicate(true)


func get_ring_index() -> int:
	return int(_slot_descriptor.get("ring_index", 0))


func get_elevation_tier() -> int:
	return int(_slot_descriptor.get("elevation_tier", 0))


func is_distant_or_elevated() -> bool:
	return bool(_slot_descriptor.get("summonable", get_elevation_tier() >= 1))


func reposition_to_slot(
	new_slot: Dictionary,
	animated: bool = true,
	on_finished: Callable = Callable()
) -> void:
	_kill_active_tween()
	_slot_descriptor = new_slot.duplicate(true)

	var fallback_xf: Transform3D = new_slot.get("transform", transform) as Transform3D
	var target_pos: Vector3 = new_slot.get("position", fallback_xf.origin) as Vector3
	var target_y: float = float(new_slot.get("target_y", new_slot.get("elevation_y", target_pos.y)))
	var target_yaw: float = float(new_slot.get("yaw", fallback_xf.basis.get_euler().y))
	var dest_hidden_y: float = target_y + get_hidden_y()

	if not animated or not _can_run_tween() or DisplayServer.get_name() == "headless":
		position = Vector3(target_pos.x, target_y, target_pos.z)
		rotation = Vector3(0.0, target_yaw, 0.0)
		_is_rising = false
		_set_all_colliders_disabled(false)
		if on_finished.is_valid():
			on_finished.call()
		return

	_is_rising = true
	_set_all_colliders_disabled(true)
	clear_book_highlights()
	set_highlighted(false)

	var start_hidden_y: float = position.y + get_hidden_y()
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(self, "position:y", start_hidden_y, REPOSITION_SINK_SEC)
	tween.tween_callback(
		func() -> void:
			position = Vector3(target_pos.x, dest_hidden_y, target_pos.z)
			rotation = Vector3(0.0, target_yaw, 0.0)
	)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:y", target_y, REPOSITION_RISE_SEC)
	tween.tween_callback(
		func() -> void:
			_is_rising = false
			_active_tween = null
			_set_all_colliders_disabled(false)
			if on_finished.is_valid():
				on_finished.call()
	)


func is_rising() -> bool:
	return _is_rising


func get_watcher_peek_y() -> float:
	return clampf(_shelf_height * 0.72, 1.65, 2.35)


func get_book_count() -> int:
	return _book_entries.size()


func get_books_multimesh_instance() -> MultiMeshInstance3D:
	return _books_multimesh_instance


func get_postit_tabs_multimesh_instance() -> MultiMeshInstance3D:
	return _postit_tabs_multimesh_instance


func get_book_custom_data(book_index: int) -> Color:
	if book_index < 0 or book_index >= _book_entries.size():
		return Color(0.0, 0.0, 0.0, 0.0)
	return _book_entries[book_index].get("custom_data", Color(0.0, 0.0, 0.0, 0.0)) as Color


func get_book_multimesh_transform(book_index: int) -> Transform3D:
	if book_index < 0 or book_index >= _book_entries.size():
		return Transform3D.IDENTITY
	return _book_entries[book_index].get("mm_transform", Transform3D.IDENTITY) as Transform3D


func get_postit_tab_transform(tab_slot: int) -> Transform3D:
	if tab_slot < 0 or tab_slot >= _tab_transforms.size():
		return Transform3D.IDENTITY
	return _tab_transforms[tab_slot]


func get_postit_tab_color(tab_slot: int) -> Color:
	if tab_slot < 0 or tab_slot >= _tab_colors.size():
		return Color(0.0, 0.0, 0.0, 0.0)
	return _tab_colors[tab_slot]


func get_book_local_position(book_index: int) -> Vector3:
	if book_index < 0 or book_index >= _book_entries.size():
		return Vector3.ZERO
	return _book_entries[book_index].get("current_pos", Vector3.ZERO) as Vector3


func get_book_level(book_index: int) -> int:
	if book_index < 0 or book_index >= _book_entries.size():
		return 0
	return int(_book_entries[book_index].get("level", 0))


static func get_postit_material(color: String) -> StandardMaterial3D:
	var key: String = PostitQuery.normalize_color(color)
	if _postit_materials.has(key):
		return _postit_materials[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Postit3DLayout.get_color_albedo(key)
	mat.roughness = Postit3DLayout.ROUGHNESS
	mat.emission_enabled = true
	mat.emission = Postit3DLayout.get_color_emission(key)
	mat.emission_energy_multiplier = Postit3DLayout.EMISSION_ENERGY
	_postit_materials[key] = mat
	return mat


static func get_postit_tab_mesh() -> BoxMesh:
	if _postit_tab_mesh == null:
		_postit_tab_mesh = BoxMesh.new()
		_postit_tab_mesh.size = Postit3DLayout.TAB_SIZE
	return _postit_tab_mesh


static func get_closed_book_mesh(_size: Vector3, rib_count: int) -> ArrayMesh:
	var safe_ribs: int = clampi(rib_count, 0, ProceduralMeshBakery.BOOK_MAX_RIBS)
	var cache_key: String = str(safe_ribs)
	if not _closed_book_meshes.has(cache_key):
		_closed_book_meshes[cache_key] = ProceduralMeshBakery.build_closed_book_mesh(
			CLOSED_BOOK_MESH_BASE_SIZE,
			safe_ribs,
			701
		)
	return _closed_book_meshes[cache_key] as ArrayMesh


static func get_closed_book_mesh_scale(size: Vector3) -> Vector3:
	return Vector3(
		size.x / CLOSED_BOOK_MESH_BASE_SIZE.x,
		size.y / CLOSED_BOOK_MESH_BASE_SIZE.y,
		size.z / CLOSED_BOOK_MESH_BASE_SIZE.z
	)


static func get_shelf_book_lod_mesh() -> ArrayMesh:
	if _shelf_book_lod_mesh == null:
		_shelf_book_lod_mesh = ProceduralMeshBakery.build_shelf_book_lod_mesh(
			LOD_BOOK_MESH_BASE_SIZE
		)
	return _shelf_book_lod_mesh


static func get_shelf_book_lod_mesh_scale(size: Vector3) -> Vector3:
	return Vector3(
		size.x / LOD_BOOK_MESH_BASE_SIZE.x,
		size.y / LOD_BOOK_MESH_BASE_SIZE.y,
		size.z / LOD_BOOK_MESH_BASE_SIZE.z
	)


static func resolve_book_rib_count(book_key: String) -> int:
	var stable_hash: int = book_key.strip_edges().hash()
	return BOOK_RIB_VARIANTS[posmod(stable_hash, BOOK_RIB_VARIANTS.size())]


static func _resolve_style_index(style_name: String) -> int:
	var resolved: String = ProceduralTextureBakery.normalize_book_cover_style(style_name)
	if resolved == ProceduralTextureBakery.COVER_STYLE_LINEN:
		return 1
	if resolved == ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD:
		return 2
	return 0


func set_book_badge_flags(book_index: int, badge_flags: int) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["badge_flags"] = badge_flags
	var atlas: SpineLabelAtlas = get_spine_label_atlas()
	var tile: Vector2i = atlas.allocate_tile(
		str(entry.get("book_key", "")),
		str(entry.get("title", "")),
		str(entry.get("style_name", ProceduralTextureBakery.COVER_STYLE_LEATHER)),
		badge_flags
	)
	entry["atlas_tile"] = tile
	var atlas_tex: ImageTexture = atlas.get_atlas_texture()
	if _books_multimesh_instance != null and _material_factory != null:
		_books_multimesh_instance.material_override = _material_factory.get_shelf_books_multimesh_material(
			atlas_tex,
			MATERIAL_TEX_SIZE
		)
	_sync_book_custom_data(book_index)


func refresh_book_postit_tabs(book_index: int, tabs: Array[Dictionary]) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var clamped_tabs: Array[Dictionary] = []
	var limit: int = mini(tabs.size(), MAX_BOOK_POSTIT_TABS)
	for tab_idx: int in range(limit):
		clamped_tabs.append(tabs[tab_idx].duplicate())
	_book_entries[book_index]["postit_tabs"] = clamped_tabs
	_rebuild_postit_tabs_multimesh()


func refresh_shelf_postit_tabs_batch(tabs_by_book_index: Dictionary) -> void:
	for book_index: int in range(_book_entries.size()):
		var raw_tabs: Variant = tabs_by_book_index.get(book_index, [])
		var clamped_tabs: Array[Dictionary] = []
		if raw_tabs is Array:
			var arr: Array = raw_tabs as Array
			var limit: int = mini(arr.size(), MAX_BOOK_POSTIT_TABS)
			for tab_idx: int in range(limit):
				var t_var: Variant = arr[tab_idx]
				if t_var is Dictionary:
					clamped_tabs.append((t_var as Dictionary).duplicate())
		_book_entries[book_index]["postit_tabs"] = clamped_tabs
	_rebuild_postit_tabs_multimesh()


func get_book_postit_tab_slots(book_index: int) -> Array[int]:
	var result: Array[int] = []
	if book_index < 0 or book_index >= _tab_slots_by_book.size():
		return result
	for slot_var: Variant in _tab_slots_by_book[book_index]:
		result.append(int(slot_var))
	return result


func get_book_group(book_index: int) -> ShelfBookGroup:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[book_index]
	var group_variant: Variant = entry.get("group", null)
	if group_variant is ShelfBookGroup:
		return group_variant as ShelfBookGroup
	return null


func get_book_item(book_index: int) -> ShelfItem:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[book_index]
	var item_variant: Variant = entry.get("preview_item", null)
	if item_variant is ShelfItem:
		return item_variant as ShelfItem
	return null


func get_book_size(book_index: int) -> Vector3:
	if book_index < 0 or book_index >= _book_entries.size():
		return Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
	return _book_entries[book_index].get(
		"size",
		Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
	) as Vector3


func get_book_rib_count(book_index: int) -> int:
	if book_index < 0 or book_index >= _book_entries.size():
		return resolve_book_rib_count("")
	return int(_book_entries[book_index].get("rib_count", resolve_book_rib_count("")))


func get_book_world_transform(item_index: int) -> Transform3D:
	var parent_xf: Transform3D = _get_safe_global_transform()
	if item_index < 0 or item_index >= _book_entries.size():
		return parent_xf
	var entry: Dictionary = _book_entries[item_index]
	var book_size: Vector3 = entry.get("size", CLOSED_BOOK_MESH_BASE_SIZE) as Vector3
	var pos: Vector3 = entry.get("current_pos", Vector3.ZERO) as Vector3
	var rot: Vector3 = entry.get("current_rot", Vector3.ZERO) as Vector3
	var local_xf: Transform3D = _compose_mesh_transform(
		pos,
		rot,
		get_closed_book_mesh_scale(book_size)
	)
	return parent_xf * local_xf


func get_book_world_position(item_index: int) -> Vector3:
	var parent_xf: Transform3D = _get_safe_global_transform()
	if item_index < 0 or item_index >= _book_entries.size():
		return parent_xf.origin
	var pos: Vector3 = _book_entries[item_index].get("current_pos", Vector3.ZERO) as Vector3
	return parent_xf * pos


func is_book_fallen(book_index: int) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	return bool(_book_entries[book_index].get("fallen", false))


func is_book_falling(book_index: int) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	return bool(_book_entries[book_index].get("falling", false))


func get_book_active_tween(book_index: int) -> Tween:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var tween_var: Variant = _book_entries[book_index].get("tween", null)
	if tween_var is Tween:
		return tween_var as Tween
	return null


func pick_book_local(
	local_origin: Vector3,
	local_dir: Vector3,
	max_dist: float = ShelfPicking.DEFAULT_MAX_DIST
) -> Dictionary:
	return ShelfPicking.pick_book_in_local_space(
		local_origin,
		local_dir,
		_book_entries,
		max_dist
	)


func pick_book_world(
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float = ShelfPicking.DEFAULT_MAX_DIST
) -> Dictionary:
	return _pick_entries_world(_book_entries, world_origin, world_dir, max_dist)


func pick_fallen_book_world(
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float = ShelfPicking.DEFAULT_MAX_DIST
) -> Dictionary:
	var fallen_entries: Array[Dictionary] = []
	for entry: Dictionary in _book_entries:
		if bool(entry.get("fallen", false)) and not bool(entry.get("carried", false)):
			fallen_entries.append(entry)
	if fallen_entries.is_empty():
		return {
			"hit": false,
			"item_index": -1,
			"distance": -1.0,
		}
	return _pick_entries_world(fallen_entries, world_origin, world_dir, max_dist)


func _pick_entries_world(
	entries: Array,
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float
) -> Dictionary:
	if max_dist <= 0.0 or world_dir.length_squared() <= ShelfPicking.EPSILON * ShelfPicking.EPSILON:
		return {
			"hit": false,
			"item_index": -1,
			"distance": -1.0,
		}
	var inv_xf: Transform3D = _get_safe_global_transform().affine_inverse()
	var norm_world_dir: Vector3 = world_dir.normalized()
	var local_origin: Vector3 = inv_xf * world_origin
	var local_dir: Vector3 = inv_xf.basis * norm_world_dir
	var dir_scale: float = local_dir.length()
	if dir_scale <= ShelfPicking.EPSILON:
		return {
			"hit": false,
			"item_index": -1,
			"distance": -1.0,
		}
	var result: Dictionary = ShelfPicking.pick_book_in_local_space(
		local_origin,
		local_dir,
		entries,
		max_dist * dir_scale
	)
	if bool(result.get("hit", false)):
		result["distance"] = float(result.get("distance", -1.0)) / dir_scale
	return result


func get_fall_candidate_indices() -> Array[int]:
	var candidates: Array[int] = []
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)) or bool(entry.get("falling", false)):
			continue
		if idx == _hovered_book_index:
			continue
		candidates.append(idx)
	return candidates


func get_nudge_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)) or bool(entry.get("falling", false)):
			continue
		if bool(entry.get("nudged", false)) or idx == _hovered_book_index:
			continue
		if get_book_group(idx) == null or get_book_item(idx) == null:
			continue
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		var cur_pos: Vector3 = entry.get("current_pos", base_pos) as Vector3
		if not is_equal_approx(cur_pos.z, base_pos.z):
			continue

		candidates.append({
			"key": get_book_nudge_key(idx),
			"world_pos": get_book_world_position(idx),
			"item_index": idx,
			"level": int(entry.get("level", 0)),
		})
	return candidates


func get_book_nudge_key(book_index: int) -> String:
	if book_index < 0 or book_index >= _book_entries.size():
		return ""
	var shelf_id: String = projection.shelf_id if projection != null else name
	return "%s:%d:%d" % [shelf_id, get_instance_id(), book_index]


func nudge_book(book_index: int, distance: float) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)) or bool(entry.get("falling", false)):
		return false
	if bool(entry.get("nudged", false)):
		return false

	var offset: float = clampf(distance, BOOK_NUDGE_MIN_METERS, BOOK_NUDGE_MAX_METERS)
	_kill_book_tween(entry)
	entry["nudged"] = true
	entry["nudge_offset"] = offset

	var start_pos: Vector3 = entry.get("current_pos", entry.get("base_pos", Vector3.ZERO)) as Vector3
	var start_rot: Vector3 = entry.get("current_rot", entry.get("base_rotation", Vector3.ZERO)) as Vector3
	var target_z: float = _compute_resting_z(entry)
	var target_pos: Vector3 = Vector3(start_pos.x, start_pos.y, target_z)

	if not _can_run_tween():
		_set_book_pose(book_index, target_pos, start_rot)
		return true

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(
		func(z_val: float) -> void:
			_set_book_pose(book_index, Vector3(start_pos.x, start_pos.y, z_val), start_rot),
		start_pos.z,
		target_z,
		BOOK_NUDGE_TWEEN_SEC
	)
	tween.tween_callback(
		func() -> void:
			if book_index >= 0 and book_index < _book_entries.size():
				_book_entries[book_index]["tween"] = null
	)
	entry["tween"] = tween
	return true


func drop_book(book_index: int, on_impact: Callable = Callable()) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)) or bool(entry.get("falling", false)):
		return false

	if _hovered_book_index == book_index:
		_hovered_book_index = -1

	_kill_book_tween(entry)
	entry["fallen"] = true
	entry["falling"] = true
	entry["hovered"] = false
	entry["hover_pull"] = 0.0
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0
	entry["search_offset"] = 0.0
	entry["search_highlighted"] = false

	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var start_pos: Vector3 = entry.get("current_pos", base_pos) as Vector3
	var start_rot: Vector3 = entry.get("current_rot", entry.get("base_rotation", Vector3.ZERO)) as Vector3
	var book_size: Vector3 = entry.get("size", CLOSED_BOOK_MESH_BASE_SIZE) as Vector3
	var yaw_offset: float = deg_to_rad(float(((book_index * 29) % 36) - 18))
	var z_offset: float = -0.44 - float((book_index * 13) % 7) * 0.025
	var x_jitter: float = float(((book_index * 17) % 9) - 4) * 0.015

	var tip_pos: Vector3 = Vector3(base_pos.x, base_pos.y - 0.02, -0.26)
	var tip_rot: Vector3 = Vector3(deg_to_rad(-24.0), yaw_offset * 0.35, deg_to_rad(14.0))

	var floor_pos: Vector3 = Vector3(
		clampf(base_pos.x + x_jitter, -SHELF_WIDTH * 0.45, SHELF_WIDTH * 0.45),
		book_size.x * 0.5 + 0.005,
		z_offset
	)
	var floor_rot: Vector3 = Vector3(0.0, yaw_offset, PI * 0.5)
	entry["fallen_pos"] = floor_pos
	entry["fallen_rot"] = floor_rot
	_sync_book_custom_data(book_index)

	if not _can_run_tween():
		entry["falling"] = false
		_set_book_pose(book_index, floor_pos, floor_rot)
		if on_impact.is_valid():
			on_impact.call()
		return true

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_method(
		func(t: float) -> void:
			_set_book_pose(book_index, start_pos.lerp(tip_pos, t), start_rot.lerp(tip_rot, t)),
		0.0,
		1.0,
		BOOK_FALL_TIP_SEC
	)
	tween.tween_method(
		func(t: float) -> void:
			_set_book_pose(book_index, tip_pos.lerp(floor_pos, t), tip_rot.lerp(floor_rot, t)),
		0.0,
		1.0,
		BOOK_FALL_DROP_SEC
	)
	tween.tween_callback(
		func() -> void:
			if book_index >= 0 and book_index < _book_entries.size():
				var e: Dictionary = _book_entries[book_index]
				e["falling"] = false
				e["tween"] = null
				_set_book_pose(book_index, floor_pos, floor_rot)
			if on_impact.is_valid():
				on_impact.call()
	)
	entry["tween"] = tween
	return true


func restore_fallen_book(book_index: int) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["fallen"] = false
	entry["falling"] = false
	entry["hovered"] = false
	entry["hover_pull"] = 0.0
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0
	_kill_book_tween(entry)
	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var target_pos: Vector3 = Vector3(base_pos.x, base_pos.y, _compute_resting_z(entry))
	var base_rot: Vector3 = entry.get("base_rotation", Vector3.ZERO) as Vector3
	_set_book_pose(book_index, target_pos, base_rot)
	_sync_book_custom_data(book_index)


func apply_search_highlight(matching_source_ids: Dictionary) -> void:
	var has_filter: bool = not matching_source_ids.is_empty()
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		var src_id: String = str(entry.get("source_id", ""))
		var matched: bool = has_filter and matching_source_ids.has(src_id)
		entry["search_highlighted"] = matched
		entry["search_offset"] = BOOK_SEARCH_PULL_Z if matched else 0.0

		if not bool(entry.get("carried", false)) and not bool(entry.get("fallen", false)) and not bool(entry.get("falling", false)):
			_kill_book_tween(entry)
			var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
			var base_rot: Vector3 = entry.get("base_rotation", Vector3.ZERO) as Vector3
			var target_pos: Vector3 = Vector3(base_pos.x, base_pos.y, _compute_resting_z(entry))
			_set_book_pose(idx, target_pos, base_rot)
		_sync_book_custom_data(idx)


func set_highlighted(enabled: bool) -> void:
	if _is_highlighted == enabled:
		return
	_is_highlighted = enabled
	var highlight_mat: StandardMaterial3D = _get_shared_frame_highlight_material() if enabled else _frame_material
	for frame_mesh: MeshInstance3D in _frame_meshes:
		if is_instance_valid(frame_mesh):
			frame_mesh.material_override = highlight_mat
	if _header_label != null and is_instance_valid(_header_label):
		_header_label.modulate = LABEL_COLOR_HIGHLIGHT if enabled else LABEL_COLOR_NORMAL
	for row_lbl: Label3D in _row_labels:
		if is_instance_valid(row_lbl):
			row_lbl.modulate = ROW_LABEL_COLOR_HIGHLIGHT if enabled else ROW_LABEL_COLOR_NORMAL


func _get_shared_frame_highlight_material() -> StandardMaterial3D:
	if _frame_material == null:
		return null
	if _shared_frame_highlight_material == null or _shared_frame_highlight_source != _frame_material:
		_shared_frame_highlight_source = _frame_material
		_shared_frame_highlight_material = _frame_material.duplicate() as StandardMaterial3D
		_shared_frame_highlight_material.albedo_color = FRAME_COLOR_HIGHLIGHT
	return _shared_frame_highlight_material


func set_book_highlighted(book_index: int, enabled: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	# BUG-14: hover durante queda não pode cancelar o tween nem congelar o livro no ar.
	if bool(entry.get("falling", false)):
		return
	if enabled and bool(entry.get("carried", false)):
		return
	if enabled and _hovered_book_index != -1 and _hovered_book_index != book_index:
		_apply_book_hover_state(_hovered_book_index, false)
	_apply_book_hover_state(book_index, enabled)
	if enabled:
		_hovered_book_index = book_index
	elif _hovered_book_index == book_index:
		_hovered_book_index = -1


func clear_book_highlights() -> void:
	if _hovered_book_index != -1:
		_apply_book_hover_state(_hovered_book_index, false)
		_hovered_book_index = -1


func set_book_carried(book_index: int, carried: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["carried"] = carried
	entry["fallen"] = false
	entry["falling"] = false
	entry["hovered"] = false
	entry["hover_pull"] = 0.0
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0

	if carried and _hovered_book_index == book_index:
		_hovered_book_index = -1

	_kill_book_tween(entry)

	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var target_pos: Vector3 = Vector3(base_pos.x, base_pos.y, _compute_resting_z(entry))
	var base_rot: Vector3 = entry.get("base_rotation", Vector3.ZERO) as Vector3
	entry["current_pos"] = target_pos
	entry["current_rot"] = base_rot
	entry["current_transform"] = Transform3D(Basis.from_euler(base_rot), target_pos)

	if carried:
		_hide_book_in_multimesh(book_index)
		_sync_book_postit_tabs(book_index)
	elif _can_run_tween():
		var start_pos: Vector3 = Vector3(target_pos.x, target_pos.y, target_pos.z - BOOK_RETURN_SETTLE_Z)
		_set_book_pose(book_index, start_pos, base_rot)
		var settle_tween: Tween = create_tween()
		settle_tween.set_trans(Tween.TRANS_CUBIC)
		settle_tween.set_ease(Tween.EASE_OUT)
		settle_tween.tween_method(
			func(z_val: float) -> void:
				_set_book_pose(book_index, Vector3(target_pos.x, target_pos.y, z_val), base_rot),
			start_pos.z,
			target_pos.z,
			BOOK_RETURN_SETTLE_SEC
		)
		settle_tween.tween_callback(
			func() -> void:
				if book_index >= 0 and book_index < _book_entries.size():
					_book_entries[book_index]["tween"] = null
		)
		entry["tween"] = settle_tween
	else:
		_set_book_pose(book_index, target_pos, base_rot)
	_sync_book_custom_data(book_index)


func get_hidden_y() -> float:
	return -_shelf_height - HIDDEN_Y_MARGIN


func rise_to(target_y: float = 0.0, delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	_set_all_colliders_disabled(false)
	if not _can_run_tween():
		position.y = target_y
		_is_rising = false
		return
	_is_rising = true
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", target_y, RISE_DURATION_SEC)
	tween.tween_callback(
		func() -> void:
			_is_rising = false
			_active_tween = null
	)


func sink_and_free(delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	_kill_all_book_tweens()
	_is_rising = false
	clear_book_highlights()
	set_highlighted(false)
	_set_all_colliders_disabled(true)
	if not _can_run_tween():
		queue_free()
		return
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", get_hidden_y(), SINK_DURATION_SEC)
	tween.tween_callback(queue_free)


func cancel_and_free_immediately() -> void:
	_kill_active_tween()
	_kill_all_book_tweens()
	_is_rising = false
	_set_all_colliders_disabled(true)
	queue_free()


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	_is_rising = false


func _kill_book_tween(entry: Dictionary) -> void:
	var tween_variant: Variant = entry.get("tween", null)
	if tween_variant is Tween:
		var book_tween: Tween = tween_variant as Tween
		if book_tween.is_valid():
			book_tween.kill()
	entry["tween"] = null


func _kill_all_book_tweens() -> void:
	for entry: Dictionary in _book_entries:
		_kill_book_tween(entry)


func _set_all_colliders_disabled(disabled: bool) -> void:
	if _hitbox_shape != null and is_instance_valid(_hitbox_shape):
		_hitbox_shape.disabled = disabled


func _apply_book_hover_state(book_index: int, enabled: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("falling", false)):
		return
	if enabled and bool(entry.get("carried", false)):
		return

	var is_fallen: bool = bool(entry.get("fallen", false))
	entry["hovered"] = enabled
	entry["hover_pull"] = 0.0 if (is_fallen or not enabled) else BOOK_HOVER_PULL_Z
	_kill_book_tween(entry)
	_sync_book_custom_data(book_index)

	var start_pos: Vector3 = entry.get("current_pos", entry.get("base_pos", Vector3.ZERO)) as Vector3
	var start_rot: Vector3 = entry.get("current_rot", entry.get("base_rotation", Vector3.ZERO)) as Vector3

	var target_pos: Vector3 = start_pos
	if is_fallen:
		var fallen_pos: Vector3 = entry.get("fallen_pos", start_pos) as Vector3
		target_pos = Vector3(
			fallen_pos.x,
			fallen_pos.y + (BOOK_HOVER_LIFT_Y if enabled else 0.0),
			fallen_pos.z
		)
	else:
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		target_pos = Vector3(base_pos.x, base_pos.y, _compute_resting_z(entry))

	if not _can_run_tween():
		_set_book_pose(book_index, target_pos, start_rot)
		return

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if is_fallen:
		tween.tween_method(
			func(y_val: float) -> void:
				_set_book_pose(book_index, Vector3(target_pos.x, y_val, target_pos.z), start_rot),
			start_pos.y,
			target_pos.y,
			BOOK_HOVER_TWEEN_SEC
		)
	else:
		tween.tween_method(
			func(z_val: float) -> void:
				_set_book_pose(book_index, Vector3(target_pos.x, target_pos.y, z_val), start_rot),
			start_pos.z,
			target_pos.z,
			BOOK_HOVER_TWEEN_SEC
		)
	tween.tween_callback(
		func() -> void:
			if book_index >= 0 and book_index < _book_entries.size():
				_book_entries[book_index]["tween"] = null
	)
	entry["tween"] = tween


func _compute_resting_z(entry: Dictionary) -> float:
	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var nudge_off: float = float(entry.get("nudge_offset", 0.0))
	var search_off: float = float(entry.get("search_offset", 0.0))
	var hover_off: float = float(entry.get("hover_pull", 0.0))
	return base_pos.z - nudge_off - search_off - hover_off


func _can_run_tween() -> bool:
	if is_inside_tree():
		return true
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var cur: Node = self
	while cur != null:
		if cur == tree.root:
			return true
		cur = cur.get_parent()
	return false


func _get_safe_global_transform() -> Transform3D:
	return global_transform if is_inside_tree() else transform


func _compose_mesh_transform(pos: Vector3, rot_euler: Vector3, mesh_scale: Vector3) -> Transform3D:
	# build_shelf_book_lod_mesh e build_closed_book_mesh têm lombada em +Z e UV.y=0 no topo (+Y).
	# Girar PI em Y aponta a lombada para a frente da estante (-Z) mantendo o texto em pé.
	var basis: Basis = Basis.from_euler(rot_euler) * Basis(Vector3.UP, PI) * Basis.from_scale(mesh_scale)
	return Transform3D(basis, pos)


func _set_book_pose(book_index: int, pos: Vector3, rot_euler: Vector3) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["current_pos"] = pos
	entry["current_rot"] = rot_euler
	entry["current_transform"] = Transform3D(Basis.from_euler(rot_euler), pos)

	if bool(entry.get("carried", false)):
		_hide_book_in_multimesh(book_index)
	else:
		_update_book_in_multimesh(book_index)

	_sync_book_postit_tabs(book_index)


func _update_book_in_multimesh(book_index: int) -> void:
	if _books_multimesh_instance == null or _books_multimesh_instance.multimesh == null:
		return
	var mm: MultiMesh = _books_multimesh_instance.multimesh
	if book_index < 0 or book_index >= mm.instance_count:
		return
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("carried", false)):
		_hide_book_in_multimesh(book_index)
		return
	var pos: Vector3 = entry.get("current_pos", entry.get("base_pos", Vector3.ZERO)) as Vector3
	var rot_euler: Vector3 = entry.get("current_rot", entry.get("base_rotation", Vector3.ZERO)) as Vector3
	var book_size: Vector3 = entry.get("size", LOD_BOOK_MESH_BASE_SIZE) as Vector3
	var xf: Transform3D = _compose_mesh_transform(pos, rot_euler, get_shelf_book_lod_mesh_scale(book_size))
	entry["mm_transform"] = xf
	mm.set_instance_transform(book_index, xf)


func _hide_book_in_multimesh(book_index: int) -> void:
	if _books_multimesh_instance == null or _books_multimesh_instance.multimesh == null:
		return
	var mm: MultiMesh = _books_multimesh_instance.multimesh
	if book_index < 0 or book_index >= mm.instance_count:
		return
	var pos: Vector3 = _book_entries[book_index].get("current_pos", Vector3.ZERO) as Vector3
	var hidden_xf: Transform3D = Transform3D(Basis.from_scale(Vector3.ZERO), pos)
	_book_entries[book_index]["mm_transform"] = hidden_xf
	mm.set_instance_transform(book_index, hidden_xf)


func _sync_book_custom_data(book_index: int) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	var tile: Vector2i = entry.get("atlas_tile", Vector2i.ZERO) as Vector2i
	var style_index: int = int(entry.get("style_index", 0))
	var cover_tint: Color = entry.get("cover_tint", Color(0.24, 0.16, 0.12, 1.0)) as Color
	var highlight_val: float = 0.0
	if bool(entry.get("search_highlighted", false)):
		highlight_val = BOOK_SEARCH_HIGHLIGHT_INTENSITY
	elif bool(entry.get("hovered", false)):
		highlight_val = BOOK_HOVER_HIGHLIGHT_INTENSITY
	var packed: Color = ProceduralMaterialFactory.pack_shelf_book_custom_data(
		tile.x,
		tile.y,
		style_index,
		highlight_val,
		cover_tint
	)
	entry["custom_data"] = packed
	if _books_multimesh_instance != null and _books_multimesh_instance.multimesh != null:
		if book_index < _books_multimesh_instance.multimesh.instance_count:
			_books_multimesh_instance.multimesh.set_instance_custom_data(book_index, packed)


func _build_visuals() -> void:
	_kill_all_book_tweens()
	_book_entries.clear()
	_tab_slots_by_book.clear()
	_tab_transforms.clear()
	_tab_colors.clear()
	_row_labels.clear()
	_hovered_book_index = -1
	_frame_meshes.clear()
	_books_multimesh_instance = null
	_postit_tabs_multimesh_instance = null
	_books_root = null
	_header_label = null
	_hitbox_shape = null

	# BUG-33: remover da árvore antes de queue_free() para evitar colisão de nomes.
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_is_highlighted = false

	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(projection)
	_shelf_group_count = groups.size()
	_shelf_uniform_explicit_hex = _detect_uniform_explicit_color_hex(groups)
	var row_layout: Dictionary = ShelfBookGroup.build_shelf_rows(groups, ShelfBookGroup.MAX_SHELF_ROWS)
	var has_labeled_rows: bool = bool(row_layout.get("has_labeled_rows", false))

	_level_count = clampi(
		int(row_layout.get("level_count", SHELF_LEVEL_COUNT)),
		ShelfBookGroup.MIN_SHELF_ROWS,
		ShelfBookGroup.MAX_SHELF_ROWS
	)
	_shelf_height = ShelfBookGroup.compute_shelf_height(_level_count, SHELF_HEIGHT, FRAME_THICKNESS)
	var rows: Array = row_layout.get("rows", []) as Array
	_labeled_row_count = rows.size() if has_labeled_rows else 0

	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_frame_material = _material_factory.get_wood_material("shelf_wood", MATERIAL_TEX_SIZE)

	_build_frame()
	if has_labeled_rows:
		_build_labeled_row_books(rows)
	else:
		_build_sequential_books(groups)
	_build_books_multimesh()
	_build_postit_tabs_multimesh()
	_build_header_label()
	_build_hitbox()


func _build_frame() -> void:
	var frame_root: Node3D = Node3D.new()
	frame_root.name = "Frame"
	add_child(frame_root)

	# BUG-09: passa alturas exatas do topo superior de cada prateleira (positions_are_top_surface = true).
	var shelf_y_positions: PackedFloat32Array = PackedFloat32Array()
	for level: int in range(1, _level_count):
		shelf_y_positions.append(_get_level_surface_y(level))

	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "ShelfWoodMesh"
	var mesh_cache_key: String = "%s:%s:%s:top" % [
		str(SHELF_WIDTH),
		str(_shelf_height),
		str(SHELF_DEPTH),
	]
	for shelf_y: float in shelf_y_positions:
		mesh_cache_key += ":%s" % str(shelf_y)
	if not _shelf_wood_meshes.has(mesh_cache_key):
		_shelf_wood_meshes[mesh_cache_key] = ProceduralMeshBakery.build_shelf_wood_mesh(
			SHELF_WIDTH,
			_shelf_height,
			SHELF_DEPTH,
			shelf_y_positions,
			FRAME_THICKNESS * 0.75,
			FRAME_THICKNESS,
			0.03,
			0.004,
			true
		)
	mesh_instance.mesh = _shelf_wood_meshes[mesh_cache_key] as ArrayMesh
	mesh_instance.material_override = _frame_material
	frame_root.add_child(mesh_instance)
	_frame_meshes.append(mesh_instance)


func _build_sequential_books(groups: Array[ShelfBookGroup]) -> void:
	_books_root = Node3D.new()
	_books_root.name = "BooksRoot"
	add_child(_books_root)

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0 - 0.14
	var left_edge_x: float = inner_width * 0.5
	var right_edge_x: float = -inner_width * 0.5

	var level: int = 0
	var cursor_x: float = left_edge_x

	for idx: int in range(groups.size()):
		var group: ShelfBookGroup = groups[idx]
		var thickness_factor: float = ShelfBookGroup.compute_thickness_factor(group.page_count)
		var book_width: float = clampf(BOOK_BASE_WIDTH * thickness_factor, BOOK_MIN_WIDTH, BOOK_MAX_WIDTH)
		var height_factor: float = 0.90 + float((idx * 7) % 5) * 0.05
		var book_height: float = BOOK_BASE_HEIGHT * height_factor

		if cursor_x - book_width < right_edge_x and cursor_x < left_edge_x:
			level += 1
			cursor_x = left_edge_x
		if level >= _level_count:
			break

		var pos_x: float = cursor_x - book_width * 0.5
		var remaining_width: float = cursor_x - book_width - right_edge_x
		var last_in_row: bool = idx == groups.size() - 1
		if not last_in_row:
			var next_group: ShelfBookGroup = groups[idx + 1]
			var next_width: float = clampf(
				BOOK_BASE_WIDTH * ShelfBookGroup.compute_thickness_factor(next_group.page_count),
				BOOK_MIN_WIDTH,
				BOOK_MAX_WIDTH
			)
			last_in_row = cursor_x - book_width - BOOK_GAP_X - next_width < right_edge_x
		cursor_x -= book_width + BOOK_GAP_X
		_register_book_entry(
			group,
			level,
			pos_x,
			book_width,
			book_height,
			last_in_row and remaining_width >= BOOK_TILT_CLEARANCE
		)


func _build_labeled_row_books(rows: Array) -> void:
	_books_root = Node3D.new()
	_books_root.name = "BooksRoot"
	add_child(_books_root)

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0 - 0.14

	for row_idx: int in range(rows.size()):
		if row_idx >= _level_count:
			break
		var row_dict: Dictionary = rows[row_idx] as Dictionary
		var level: int = _level_count - 1 - row_idx
		var row_name: String = str(row_dict.get("row_name", ""))
		_build_row_label(level, row_name, row_idx)

		var raw_books_var: Variant = row_dict.get("books", [])
		if not (raw_books_var is Array):
			continue
		var row_books: Array[ShelfBookGroup] = []
		for b_var: Variant in (raw_books_var as Array):
			if b_var is ShelfBookGroup:
				row_books.append(b_var as ShelfBookGroup)
		if row_books.is_empty():
			continue

		var desired_widths: Array[float] = []
		var total_desired: float = 0.0
		for book: ShelfBookGroup in row_books:
			var w: float = clampf(
				BOOK_BASE_WIDTH * ShelfBookGroup.compute_thickness_factor(book.page_count),
				BOOK_MIN_WIDTH,
				BOOK_MAX_WIDTH
			)
			desired_widths.append(w)
			total_desired += w
		total_desired += BOOK_GAP_X * float(maxi(row_books.size() - 1, 0))

		var width_scale: float = 1.0
		if total_desired > inner_width and total_desired > 0.001:
			width_scale = inner_width / total_desired
		var row_gap: float = maxf(BOOK_GAP_X * width_scale, 0.006)

		var final_widths: Array[float] = []
		for desired_w: float in desired_widths:
			final_widths.append(maxf(desired_w * width_scale, BOOK_COMPACT_MIN_WIDTH))

		var x_positions: Array[float] = ShelfBookGroup.compute_row_book_x_positions(
			final_widths,
			inner_width,
			row_gap
		)

		for local_idx: int in range(x_positions.size()):
			var group: ShelfBookGroup = row_books[local_idx]
			var book_width: float = final_widths[local_idx]
			var book_idx_seed: int = _book_entries.size()
			var height_factor: float = 0.90 + float((book_idx_seed * 7) % 5) * 0.05
			var book_height: float = BOOK_BASE_HEIGHT * height_factor
			var right_edge_x: float = -inner_width * 0.5
			var remaining_width: float = (
				x_positions[local_idx] - book_width * 0.5 - right_edge_x
			)
			var allow_tilt: bool = (
				local_idx == x_positions.size() - 1
				and remaining_width >= BOOK_TILT_CLEARANCE
			)
			_register_book_entry(
				group,
				level,
				x_positions[local_idx],
				book_width,
				book_height,
				allow_tilt
			)


func _register_book_entry(
	group: ShelfBookGroup,
	level: int,
	pos_x: float,
	book_width: float,
	book_height: float,
	allow_tilt: bool = false
) -> void:
	var idx: int = _book_entries.size()
	var jitter: Dictionary = ProceduralAtmosphereProfile.compute_shelf_book_jitter(
		group.source_id,
		allow_tilt
	)
	var height_scale: float = float(jitter.get("height_scale", 1.0))
	var depth_offset: float = float(jitter.get("depth_offset", 0.0))
	var tilt_rad: float = deg_to_rad(float(jitter.get("tilt_deg", 0.0)))
	var book_size: Vector3 = Vector3(book_width, book_height * height_scale, BOOK_BASE_DEPTH)
	var surface_y: float = _get_level_surface_y(level)
	var base_pos: Vector3 = Vector3(
		pos_x,
		surface_y + book_size.y * 0.5 * cos(tilt_rad)
			+ book_size.x * 0.5 * absf(sin(tilt_rad)),
		-0.02 + depth_offset
	)
	var base_rot: Vector3 = Vector3(0.0, 0.0, tilt_rad)

	var book_key: String = group.source_id
	var cover_tint: Color = _resolve_book_cover_tint(group, book_key)
	var style_name: String = _resolve_book_cover_style(book_key)
	var style_index: int = _resolve_style_index(style_name)
	var rib_count: int = resolve_book_rib_count(book_key)
	var badge_flags: int = int(_badge_flags_by_source.get(book_key, SpineLabelAtlas.BADGE_NONE))

	_book_entries.append({
		"group": group,
		"preview_item": group.build_cover_preview_item(),
		"source_id": group.source_id,
		"title": group.title,
		"item_index": idx,
		"level": level,
		"size": book_size,
		"rib_count": rib_count,
		"base_pos": base_pos,
		"base_rotation": base_rot,
		"current_pos": base_pos,
		"current_rot": base_rot,
		"current_transform": Transform3D(Basis.from_euler(base_rot), base_pos),
		"mm_transform": Transform3D.IDENTITY,
		"fallen_pos": base_pos,
		"fallen_rot": Vector3.ZERO,
		"cover_tint": cover_tint,
		"style_name": style_name,
		"style_index": style_index,
		"badge_flags": badge_flags,
		"atlas_tile": Vector2i.ZERO,
		"custom_data": Color(0.0, 0.0, 0.0, 0.0),
		"book_key": book_key,
		"tween": null,
		"carried": false,
		"fallen": false,
		"falling": false,
		"hovered": false,
		"hover_pull": 0.0,
		"nudged": false,
		"nudge_offset": 0.0,
		"search_highlighted": false,
		"search_offset": 0.0,
		"postit_tabs": [],
	})


func _build_books_multimesh() -> void:
	if _books_root == null:
		return

	var atlas: SpineLabelAtlas = get_spine_label_atlas()
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		var tile: Vector2i = atlas.allocate_tile(
			str(entry.get("book_key", "")),
			str(entry.get("title", "")),
			str(entry.get("style_name", ProceduralTextureBakery.COVER_STYLE_LEATHER)),
			int(entry.get("badge_flags", SpineLabelAtlas.BADGE_NONE))
		)
		entry["atlas_tile"] = tile

	# 1 único upload lazy após alocar todas as lombadas da estante.
	var atlas_tex: ImageTexture = atlas.get_atlas_texture()

	var mm_inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mm_inst.name = "BooksMultiMesh"
	mm_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm_inst.extra_cull_margin = EXTRA_CULL_MARGIN

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.use_custom_data = true
	mm.mesh = get_shelf_book_lod_mesh()
	mm.instance_count = _book_entries.size()

	mm_inst.multimesh = mm
	mm_inst.material_override = _material_factory.get_shelf_books_multimesh_material(
		atlas_tex,
		MATERIAL_TEX_SIZE
	)
	_books_root.add_child(mm_inst)
	_books_multimesh_instance = mm_inst

	for idx: int in range(_book_entries.size()):
		_update_book_in_multimesh(idx)
		_sync_book_custom_data(idx)


func _build_postit_tabs_multimesh() -> void:
	if _books_root == null:
		return
	var tabs_inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	tabs_inst.name = "PostitTabsMultiMesh"
	tabs_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tabs_inst.extra_cull_margin = EXTRA_CULL_MARGIN
	tabs_inst.visible = false

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = false
	mm.mesh = get_postit_tab_mesh()
	mm.instance_count = 0

	tabs_inst.multimesh = mm
	tabs_inst.material_override = _material_factory.get_postit_tabs_multimesh_material()
	_books_root.add_child(tabs_inst)
	_postit_tabs_multimesh_instance = tabs_inst

	_tab_slots_by_book.clear()
	_tab_slots_by_book.resize(_book_entries.size())
	for i: int in range(_book_entries.size()):
		_tab_slots_by_book[i] = []


func _rebuild_postit_tabs_multimesh() -> void:
	if _postit_tabs_multimesh_instance == null or _postit_tabs_multimesh_instance.multimesh == null:
		return
	var mm: MultiMesh = _postit_tabs_multimesh_instance.multimesh
	_tab_slots_by_book.clear()
	_tab_slots_by_book.resize(_book_entries.size())

	var total_tabs: int = 0
	for book_index: int in range(_book_entries.size()):
		var raw_tabs: Variant = _book_entries[book_index].get("postit_tabs", [])
		var count: int = (raw_tabs as Array).size() if raw_tabs is Array else 0
		var slots: Array = []
		for _t: int in range(count):
			slots.append(total_tabs)
			total_tabs += 1
		_tab_slots_by_book[book_index] = slots

	mm.instance_count = total_tabs
	_tab_transforms.resize(total_tabs)
	_tab_colors.resize(total_tabs)
	_postit_tabs_multimesh_instance.visible = total_tabs > 0
	if total_tabs == 0:
		return

	for book_index: int in range(_book_entries.size()):
		_sync_book_postit_tabs(book_index)


func _sync_book_postit_tabs(book_index: int) -> void:
	if _postit_tabs_multimesh_instance == null or _postit_tabs_multimesh_instance.multimesh == null:
		return
	if book_index < 0 or book_index >= _book_entries.size() or book_index >= _tab_slots_by_book.size():
		return
	var slots: Array = _tab_slots_by_book[book_index]
	if slots.is_empty():
		return

	var mm: MultiMesh = _postit_tabs_multimesh_instance.multimesh
	var entry: Dictionary = _book_entries[book_index]
	var carried: bool = bool(entry.get("carried", false))
	var tabs: Array = entry.get("postit_tabs", []) as Array
	var book_size: Vector3 = entry.get("size", CLOSED_BOOK_MESH_BASE_SIZE) as Vector3
	var book_xform: Transform3D = entry.get(
		"current_transform",
		Transform3D(Basis.IDENTITY, entry.get("base_pos", Vector3.ZERO) as Vector3)
	) as Transform3D

	var limit: int = mini(slots.size(), tabs.size())
	for tab_idx: int in range(limit):
		var mm_idx: int = int(slots[tab_idx])
		if mm_idx < 0 or mm_idx >= mm.instance_count:
			continue
		var tab: Dictionary = tabs[tab_idx] as Dictionary
		var color_albedo: Color = Postit3DLayout.get_color_albedo(
			str(tab.get("color", PostitQuery.DEFAULT_COLOR))
		)
		if mm_idx < _tab_colors.size():
			_tab_colors[mm_idx] = color_albedo
		mm.set_instance_color(mm_idx, color_albedo)
		var tab_xf: Transform3D
		if carried:
			tab_xf = Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
		else:
			var edge: String = str(tab.get("edge", "none"))
			var tab_local_pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(
				book_size,
				float(tab.get("page_ratio", 0.5)),
				edge,
				tab_idx
			)
			var tab_local_rot: Vector3 = Postit3DLayout.compute_shelf_tab_local_rotation(edge)
			var tab_local_xform: Transform3D = Transform3D(Basis.from_euler(tab_local_rot), tab_local_pos)
			tab_xf = book_xform * tab_local_xform
		if mm_idx < _tab_transforms.size():
			_tab_transforms[mm_idx] = tab_xf
		mm.set_instance_transform(mm_idx, tab_xf)


static func _stable_book_hash(text: String) -> int:
	var h: int = 2166136261
	var clean: String = text.strip_edges()
	for idx: int in range(clean.length()):
		h = ((h ^ clean.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h


static func _hash_unit_signed(book_key: String, salt: String) -> float:
	var h: int = _stable_book_hash(book_key + "|" + salt)
	return (float(posmod(h, 2001)) / 1000.0) - 1.0


static func _resolve_book_cover_style(book_key: String) -> String:
	var idx: int = posmod(_stable_book_hash(book_key + "|style"), BOOK_COVER_STYLES.size())
	return BOOK_COVER_STYLES[idx]


static func _detect_uniform_explicit_color_hex(groups: Array[ShelfBookGroup]) -> String:
	if groups.size() <= 1:
		return ""
	var found_hex: String = ""
	for group: ShelfBookGroup in groups:
		if group == null or group.source == null:
			continue
		var raw_hex: String = group.source.dominant_color.strip_edges()
		if raw_hex.is_empty() or not Color.html_is_valid(raw_hex):
			continue
		var upper_hex: String = raw_hex.to_upper()
		if found_hex.is_empty():
			found_hex = upper_hex
		elif found_hex != upper_hex:
			return ""
	return found_hex


static func _pick_palette_color(book_key: String) -> Color:
	var base: Color = BOOK_SPINE_PALETTE[posmod(_stable_book_hash(book_key), BOOK_SPINE_PALETTE.size())]
	var h: float = fposmod(base.h + _hash_unit_signed(book_key, "h") * 0.015, 1.0)
	var s: float = clampf(base.s + _hash_unit_signed(book_key, "s") * 0.04, 0.16, 0.66)
	var v: float = clampf(base.v + _hash_unit_signed(book_key, "v") * 0.035, 0.30, 0.58)
	var varied: Color = Color.from_hsv(h, s, v, 1.0)
	return Color(
		clampf(varied.r, 0.08, 0.85),
		clampf(varied.g, 0.08, 0.85),
		clampf(varied.b, 0.08, 0.85),
		1.0
	)


func _resolve_book_cover_tint(group: ShelfBookGroup, book_key: String) -> Color:
	var explicit_hex: String = ""
	if group != null and group.source != null:
		var candidate_hex: String = group.source.dominant_color.strip_edges()
		if not candidate_hex.is_empty() and Color.html_is_valid(candidate_hex):
			explicit_hex = candidate_hex

	# Caso 1: sem dominant_color explícito -> paleta rica determinística por book_key
	if explicit_hex.is_empty():
		return _pick_palette_color(book_key)

	var fallback: Color = group.spine_color if group != null else SourceRecord.DEFAULT_SPINE_COLOR
	var raw_explicit: Color = Color.from_string(explicit_hex, fallback)

	# Caso 2: fonte com 1 único livro -> respeita exatamente dominant_color calibrado
	if _shelf_group_count <= 1:
		return _calibrate_cover_tint(raw_explicit)

	# Caso 3: pasta-estante com múltiplos livros -> evita blocos monocromáticos idênticos
	if not _shelf_uniform_explicit_hex.is_empty():
		var def_col: Color = SourceRecord.DEFAULT_SPINE_COLOR
		var dist_default: float = Vector3(
			raw_explicit.r - def_col.r,
			raw_explicit.g - def_col.g,
			raw_explicit.b - def_col.b
		).length()
		if raw_explicit.s < 0.14 or dist_default <= 0.08:
			return _pick_palette_color(book_key)

		var cal_base: Color = _calibrate_cover_tint(raw_explicit)
		var pal_col: Color = _pick_palette_color(book_key)
		var blended: Color = cal_base.lerp(pal_col, 0.55)
		var h: float = fposmod(blended.h + _hash_unit_signed(book_key, "bh") * 0.06, 1.0)
		var s: float = clampf(blended.s + _hash_unit_signed(book_key, "bs") * 0.09, 0.18, 0.66)
		var v: float = clampf(blended.v + _hash_unit_signed(book_key, "bv") * 0.08, 0.30, 0.58)
		var varied: Color = Color.from_hsv(h, s, v, 1.0)
		return Color(
			clampf(varied.r, 0.08, 0.85),
			clampf(varied.g, 0.08, 0.85),
			clampf(varied.b, 0.08, 0.85),
			1.0
		)

	return _calibrate_cover_tint(raw_explicit)


func _calibrate_cover_tint(raw_color: Color) -> Color:
	var h: float = raw_color.h
	var s: float = minf(raw_color.s, 0.64)
	var v: float = clampf(raw_color.v, 0.30, 0.56)
	var cal: Color = Color.from_hsv(h, s, v, 1.0)
	return Color(
		clampf(cal.r, 0.08, 0.85),
		clampf(cal.g, 0.08, 0.85),
		clampf(cal.b, 0.08, 0.85),
		1.0
	)


func _build_row_label(level: int, raw_row_name: String, row_idx: int) -> void:
	var truncated: String = ShelfBookGroup.truncate_row_label(raw_row_name)
	if truncated.is_empty():
		return

	var row_label: Label3D = Label3D.new()
	row_label.name = "RowLabel_%02d" % row_idx
	row_label.text = truncated
	row_label.double_sided = false
	row_label.font_size = 24
	row_label.pixel_size = 0.00235
	row_label.modulate = ROW_LABEL_COLOR_NORMAL
	row_label.outline_size = 0
	row_label.visibility_range_end = ROW_LABEL_VISIBILITY_END
	row_label.visibility_range_end_margin = ROW_LABEL_VISIBILITY_MARGIN
	row_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	row_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var board_t: float = FRAME_THICKNESS if level == 0 else FRAME_THICKNESS * 0.75
	var lip_y: float = _get_level_surface_y(level) - board_t * 0.5
	row_label.position = Vector3(0.0, lip_y, -SHELF_DEPTH * 0.5 - 0.035)
	row_label.rotation = Vector3(0.0, PI, 0.0)
	add_child(row_label)
	_row_labels.append(row_label)


func _build_header_label() -> void:
	_header_label = Label3D.new()
	_header_label.name = "HeaderLabel"
	_update_header_label_text()
	_header_label.double_sided = false
	_header_label.font_size = 34
	_header_label.pixel_size = 0.0042
	_header_label.modulate = LABEL_COLOR_NORMAL
	_header_label.outline_size = 6
	_header_label.outline_modulate = Color(0.02, 0.02, 0.03, 1.0)
	_header_label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	_header_label.no_depth_test = false
	_header_label.visibility_range_end = HEADER_LABEL_VISIBILITY_END
	_header_label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var header_y: float = ShelfBookGroup.compute_header_label_y(_shelf_height, _level_count)
	_header_label.position = Vector3(0.0, header_y, -0.02)
	_header_label.rotation = Vector3(0.0, PI, 0.0)
	add_child(_header_label)


func refresh_localization() -> void:
	if projection != null and projection.query_kind == "apocrypha":
		projection.title = ApocryphaCatalog.get_category_label(projection.query_value)
		var atlas: SpineLabelAtlas = get_spine_label_atlas()
		var any_spine_updated: bool = false
		for idx: int in range(_book_entries.size()):
			var entry: Dictionary = _book_entries[idx]
			var source_id: String = str(entry.get("source_id", ""))
			if not ApocryphaCatalog.is_apocryphal_source_id(source_id):
				continue
			var book_id: String = ApocryphaCatalog.extract_book_id_from_source_id(source_id)
			var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(book_id)
			if book_def.is_empty():
				continue
			var new_title: String = str(book_def.get("title", entry.get("title", "")))
			if new_title == str(entry.get("title", "")):
				continue
			entry["title"] = new_title
			var group_var: Variant = entry.get("group", null)
			if group_var is ShelfBookGroup:
				var group: ShelfBookGroup = group_var as ShelfBookGroup
				group.title = new_title
				if group.source != null:
					group.source.title = new_title
				entry["preview_item"] = group.build_cover_preview_item()
			var tile: Vector2i = atlas.allocate_tile(
				str(entry.get("book_key", "")),
				new_title,
				str(entry.get("style_name", ProceduralTextureBakery.COVER_STYLE_LEATHER)),
				int(entry.get("badge_flags", SpineLabelAtlas.BADGE_NONE))
			)
			entry["atlas_tile"] = tile
			_sync_book_custom_data(idx)
			any_spine_updated = true
		if any_spine_updated:
			var atlas_tex: ImageTexture = atlas.get_atlas_texture()
			if _books_multimesh_instance != null and _material_factory != null:
				_books_multimesh_instance.material_override = _material_factory.get_shelf_books_multimesh_material(
					atlas_tex,
					MATERIAL_TEX_SIZE
				)
	_update_header_label_text()


func _update_header_label_text() -> void:
	if _header_label == null:
		return
	var raw_title: String = Localization.t("shelf.default_title")
	var item_count: int = 0
	if projection != null:
		raw_title = projection.title
		item_count = projection.items.size()

	var title_text: String = ShelfBookGroup.truncate_header_title(raw_title)
	if _shelf_ordinal > 0:
		var roman: String = format_roman_ordinal(_shelf_ordinal)
		if not roman.is_empty():
			title_text = "%s · %s" % [roman, title_text]

	var book_count: int = _book_entries.size()
	var book_word: String = Localization.t("shelf.book_singular" if book_count == 1 else "shelf.book_plural")
	var item_word: String = Localization.t("shelf.item_singular" if item_count == 1 else "shelf.item_plural")
	if _labeled_row_count > 0:
		var row_word: String = Localization.t("shelf.row_singular" if _labeled_row_count == 1 else "shelf.row_plural")
		_header_label.text = Localization.t("shelf.header_rows", {
			"title": title_text,
			"books": book_count,
			"book_word": book_word,
			"rows": _labeled_row_count,
			"row_word": row_word,
		})
	elif book_count == item_count:
		_header_label.text = Localization.t("shelf.header_books", {
			"title": title_text,
			"books": book_count,
			"book_word": book_word,
		})
	else:
		_header_label.text = Localization.t("shelf.header_books_items", {
			"title": title_text,
			"books": book_count,
			"book_word": book_word,
			"items": item_count,
			"item_word": item_word,
		})


func _build_hitbox() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ShelfHitbox"
	body.collision_layer = COLLISION_LAYER_SHELF
	body.collision_mask = 0
	add_child(body)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "BoxShape"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(SHELF_WIDTH, _shelf_height, SHELF_DEPTH + HITBOX_FRONT_EXPAND)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, _shelf_height * 0.5, -HITBOX_FRONT_EXPAND * 0.5)
	body.add_child(shape_node)
	_hitbox_shape = shape_node


func _get_level_surface_y(level_index: int) -> float:
	return ProceduralMeshBakery.compute_shelf_level_surface_y(
		level_index,
		_level_count,
		_shelf_height,
		FRAME_THICKNESS
	)
