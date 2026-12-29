class_name LibraryVoidScene
extends Node3D

const COLLISION_LAYER_FLOOR: int = 4
const COLLISION_LAYER_DESK: int = 8

const VOID_BG_COLOR: Color = Color(0.018, 0.019, 0.024, 1.0)
const BASE_AMBIENT_ENERGY: float = 0.36
const BASE_FOG_DENSITY: float = 0.068
const WARM_LAMP_COLOR: Color = Color(1.0, 0.72, 0.41, 1.0)
const WARM_LAMP_BASE_ENERGY: float = 2.75
const BULB_BASE_COLOR: Color = Color(1.0, 0.87, 0.60, 1.0)
const DESK_WOOD_HIGHLIGHT: Color = Color(0.24, 0.17, 0.11, 1.0)
const DESK_BOUNCE_STRENGTH_NORMAL: float = 0.16
const DESK_BOUNCE_STRENGTH_HOVER: float = 0.25
const DUST_PARTICLE_COUNT: int = 42
const DUST_TURBULENCE_DECAY_SPEED: float = 1.45
const DUST_DESK_CLEARANCE_Y: float = 0.012
const DESK_CONTACT_SHADOW_COUNT: int = 12
const CONTACT_SHADOW_IDX_FOOT_BASE: int = 0
const CONTACT_SHADOW_IDX_LECTERN: int = 4
const CONTACT_SHADOW_IDX_MODE_SWITCH: int = 5
const CONTACT_SHADOW_IDX_LAMP: int = 6
const CONTACT_SHADOW_IDX_POSTIT_BASE: int = 7
const SHELF_SHADOW_Y: float = 0.0014
const SHELF_SHADOW_QUAD_WIDTH: float = 5.8
const SHELF_SHADOW_QUAD_DEPTH: float = 5.8
const DESK_LAMP_BASE_RADIUS: float = 0.135
const DESK_LAMP_BASE_CONTACT_STRENGTH: float = 0.30
const PSYCH_GPU_DUST_SHADER_CODE: String = """shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;

uniform vec4 dust_color : source_color = vec4(1.0, 0.90, 0.72, 0.28);
uniform float flicker_multiplier : hint_range(0.0, 2.0) = 1.0;
uniform float turbulence_impulse : hint_range(0.0, 2.0) = 0.0;
uniform float dust_time = 0.0;
uniform float cone_height = 0.443;
uniform float cone_top_radius = 0.16;
uniform float cone_bottom_radius = 0.52;

varying float v_alpha;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float radius_seed = clamp(INSTANCE_CUSTOM.y, 0.05, 1.0);
	float speed = max(INSTANCE_CUSTOM.z, 0.08);
	float y_offset = INSTANCE_CUSTOM.w;

	float t = dust_time * speed + phase;
	float turb_amp = 1.0 + turbulence_impulse * 1.35;
	float y_norm = fract(y_offset + dust_time * speed * 0.045 + sin(t * 0.37) * 0.025);
	float local_y = -y_norm * max(cone_height, 0.05);

	float max_r = mix(cone_top_radius, cone_bottom_radius, y_norm);
	float orbit_r = max_r * sqrt(radius_seed);
	float lx = sin(t * 1.31 + phase * 1.7) * orbit_r * turb_amp + cos(t * 0.53) * 0.02 * turb_amp;
	float lz = cos(t * 1.13 + phase * 2.3) * orbit_r * turb_amp + sin(t * 0.41) * 0.02 * turb_amp;
	vec3 drift = vec3(lx, local_y, lz);

	float radial_ratio = length(vec2(lx, lz)) / max(max_r, 0.001);
	float radial_mask = 1.0 - smoothstep(0.62, 1.02, radial_ratio);
	float vertical_mask = smoothstep(0.0, 0.16, y_norm) * (1.0 - smoothstep(0.76, 1.0, y_norm));
	float twinkle = 0.65 + 0.35 * sin(t * 3.1 + phase * 5.3);
	v_alpha = clamp(radial_mask * vertical_mask * twinkle * flicker_multiplier * (1.0 + turbulence_impulse * 0.35), 0.0, 1.5);

	float sx = length(MODELVIEW_MATRIX[0].xyz);
	float sy = length(MODELVIEW_MATRIX[1].xyz);
	float sz = length(MODELVIEW_MATRIX[2].xyz);
	vec3 center_view = (MODELVIEW_MATRIX * vec4(drift, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, sz, 0.0),
		vec4(center_view, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r2 = dot(p, p);
	float soft_disk = pow(max(1.0 - r2, 0.0), 2.0);
	ALBEDO = dust_color.rgb;
	ALPHA = clamp(soft_disk * dust_color.a * v_alpha, 0.0, 1.0);
}
"""
static var _psych_dust_shader: Shader = null
const HAND_BOOK_BASE_POS: Vector3 = Vector3(0.30, -0.25, -0.54)
const MATERIAL_TEX_SIZE: int = 256
const MAX_LIVE_PAGE_CACHE: int = 16
const MAX_LIVE_PAGE_MEDIA_CACHE: int = 4
const LIVE_PAGE_MAX_UPLOADS_PER_FRAME: int = 1
const MAX_APOCRYPHA_PAGE_CACHE: int = 32
const APOCRYPHA_MAX_UPLOADS_PER_FRAME: int = 2
const LIVE_PAGE_MAX_BODY_CHARS: int = 2400
const LIVE_PAGE_TEX_WIDTH: int = 384
const LIVE_PAGE_TEX_HEIGHT: int = 512
const LIVE_PAGE_MEDIA_MAX_SIDE: int = 1024

const LAMP_POS_XZ: Vector2 = Vector2(0.88, -0.30)
const LAMP_BASE_HEIGHT: float = 0.04
const LAMP_STEM_HEIGHT: float = 0.442
const LAMP_SHADE_HEIGHT: float = 0.15
const LAMP_SHADE_BOTTOM_RADIUS: float = 0.19
const LAMP_SWITCH_DURATION_SEC: float = 0.12
const LAMP_BOOT_WARMUP_DURATION_SEC: float = 0.65
const LAMP_FILAMENT_HEAT_UP_SEC: float = 0.22
const LAMP_FILAMENT_COOL_DOWN_SEC: float = 0.85
const LAMP_FILAMENT_EMBER_COLOR: Color = Color(0.78, 0.20, 0.04, 1.0)
const LAMP_LEAN_MAX_PITCH_RAD: float = deg_to_rad(3.2)
const LAMP_LEAN_MAX_ROLL_RAD: float = deg_to_rad(2.2)
const RECENT_BOOK_POS_XZ: Vector2 = Vector2(-0.70, -0.02)
const RECENT_BOOK_MIN_VISIBLE_VOLUMES: int = 2
const RECENT_BOOK_MAX_VISIBLE_VOLUMES: int = 4
const RECENT_BOOK_STACK_GAP_Y: float = 0.001
const RECENT_BOOK_LAYER_WIDTHS: Array[float] = [0.206, 0.192, 0.178, 0.166]
const RECENT_BOOK_LAYER_LENGTHS: Array[float] = [0.276, 0.258, 0.240, 0.224]
const RECENT_BOOK_LAYER_BASE_THICKNESS: Array[float] = [0.034, 0.030, 0.027, 0.024]
const RECENT_BOOK_LAYER_MIN_THICKNESS: Array[float] = [0.028, 0.025, 0.022, 0.020]
const RECENT_BOOK_LAYER_MAX_THICKNESS: Array[float] = [0.042, 0.037, 0.033, 0.030]
const RECENT_BOOK_LAYER_YAW_DEG: Array[float] = [-4.0, 3.5, -6.5, 5.0]
const RECENT_BOOK_LAYER_OFFSETS_XZ: Array[Vector2] = [
	Vector2(0.0, 0.0),
	Vector2(0.005, -0.004),
	Vector2(-0.004, 0.005),
	Vector2(0.006, 0.002),
]
const RECENT_BOOK_MESH_CACHE_LIMIT: int = 32
const RECENT_BOOK_FALLBACK_SPECS: Array[Dictionary] = [
	{
		"source_id": "",
		"title": "",
		"book_key": "desk_stack_fallback_base",
		"page_count": 26,
		"dominant_color": "#4A2B1D",
		"cover_style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"is_fallback": true,
	},
	{
		"source_id": "",
		"title": "",
		"book_key": "desk_stack_fallback_top",
		"page_count": 16,
		"dominant_color": "#263B4C",
		"cover_style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"is_fallback": true,
	},
]
const PAGE_LAMP_BOUNCE_FLAT: float = 0.18
const PAGE_LAMP_BOUNCE_LECTERN: float = 0.42

const LECTERN_WIDTH: float = 0.44
const LECTERN_DEPTH: float = 0.28
const LECTERN_BOARD_HEIGHT: float = 0.28
const LECTERN_TILT_DEG: float = DeskTactileMath.DEFAULT_LECTERN_TILT_DEG
const LECTERN_SLIDE_DURATION_SEC: float = 0.24
const DESK_BOOK_FLAT_POS: Vector3 = Vector3(0.04, 0.82, 0.05)
const DESK_BOOK_FLAT_YAW_DEG: float = -5.0

const DESK_3D_MODE_TEXT: String = "text"
const DESK_3D_MODE_IMAGE: String = "image"
const DESK_MODE_SWITCH_POS_XZ: Vector2 = Vector2(0.44, -0.28)
const DESK_MODE_SWITCH_YAW_DEG: float = -12.0
const DESK_MODE_SWITCH_TEXT_TILT_RAD: float = deg_to_rad(28.0)
const DESK_MODE_SWITCH_IMAGE_TILT_RAD: float = deg_to_rad(-28.0)
const DESK_MODE_SWITCH_ANIM_SEC: float = 0.14
const DESK_CLOCK_POS_XZ: Vector2 = Vector2(0.65, -0.21)
const DESK_CLOCK_YAW_DEG: float = -24.0
const DESK_CLOCK_KEEPOUT_RADIUS: float = 0.068
const DESK_CLOCK_TICK_MAX_DIST_SQ: float = 3.5 * 3.5
const LIVE_PAGE_IMAGE_TEX_WIDTH: int = 512
const LIVE_PAGE_IMAGE_TEX_HEIGHT: int = 680

const POSTIT_PAD_DRAG_HOLD_SEC: float = 0.18
const POSTIT_PAD_DRAG_THRESHOLD_PX: float = 6.0
const POSTIT_PAD_DRAG_LIFT_Y: float = 0.016
const POSTIT_PAD_DRAG_TILT_RAD: float = deg_to_rad(5.0)
const POSTIT_PAD_RADIUS: float = 0.040
const DESK_TOP_MIN_XZ: Vector2 = Vector2(-1.06, -0.49)
const DESK_TOP_MAX_XZ: Vector2 = Vector2(1.06, 0.49)

const ZOOM_SMOOTH_SPEED: float = 10.0
const ZOOM_MAX_MAGNIFICATION: float = DeskTactileMath.DEFAULT_MAX_ZOOM_MAGNIFICATION
const ZOOM_MIN_FOV_DEG: float = DeskTactileMath.DEFAULT_MIN_FOV_DEG
const ZOOM_SAFE_MIN_FOV_DEG: float = DeskTactileMath.MIN_SAFE_ZOOM_FOV_DEG
const ZOOM_EFFECTIVE_MIN_FOV_DEG: float = 13.0
const ZOOM_SCROLL_STEP: float = DeskTactileMath.DEFAULT_SCROLL_STEP
const ZOOM_HOLD_TARGET: float = DeskTactileMath.DEFAULT_HOLD_TARGET

const LAYOUT_SEED: int = ShelfQuery.DEFAULT_LAYOUT_SEED
const MAX_SHELVES: int = ShelfQuery.DEFAULT_SHELVES_PER_SECTOR
const DESK_CLEARANCE_RADIUS: float = 4.6
const SHELF_CASCADE_INTERVAL_SEC: float = 0.18

const PLAYER_START_POS: Vector3 = Vector3(0.0, 0.0, 1.42)
const PLAYER_EYE_HEIGHT: float = 1.48
const PLAYER_COLLIDER_RADIUS: float = 0.34
const PLAYER_COLLIDER_HEIGHT: float = 1.65
const WALK_SPEED: float = WalkController.DEFAULT_MOVE_SPEED
const ARENA_RADIUS: float = WalkController.DEFAULT_ARENA_RADIUS

const CAMERA_INITIAL_PITCH_RAD: float = deg_to_rad(-11.0)
const CAMERA_PITCH_MIN_RAD: float = deg_to_rad(-72.0)
const CAMERA_PITCH_MAX_RAD: float = deg_to_rad(72.0)
const CAMERA_LOOK_SENSITIVITY: float = 0.0032
const CAMERA_SMOOTH_SPEED: float = 14.0

const CLICK_DRAG_THRESHOLD_PX: float = 8.0
const RAYCAST_MAX_DISTANCE: float = 60.0
const WATCHER_CONE_ANGLE_DEG: float = 25.0
const WATCHER_CONE_DISTANCE: float = 26.0

const COLLISION_LAYER_POSTIT_PAD: int = 16
const DESK_SURFACE_Y: float = 0.82
const POSTIT_PAD_SIZE: Vector3 = Vector3(0.062, 0.016, 0.062)
const POSTIT_PAD_HOVER_LIFT_Y: float = 0.004
const POSTIT_PAD_ORIGIN_XZ: Vector2 = Vector2(0.52, 0.14)
const POSTIT_PAD_STEP_XZ: Vector2 = Vector2(0.075, -0.04)
const POSTIT_PAD_YAWS_DEG: Array[float] = [-8.0, 5.0, -3.0, 9.0, -6.0]
const POSTIT_COLOR_NAMES: Dictionary = {
	"yellow": "amarelo",
	"pink": "rosa",
	"blue": "azul",
	"green": "verde",
	"white": "branco",
}
const DEFAULT_IDLE_STATUS: String = "WASD anda · Tab alterna mira · clique em um livro para pegar"

signal apocrypha_last_page_action_triggered(book_id: String, action_id: String)

const APOCRYPHA_AUTO_SPAWN_INITIAL_COOLDOWN_SEC: float = 90.0
const APOCRYPHA_AUTO_SPAWN_COOLDOWN_SEC: float = 240.0
const APOCRYPHA_AUTO_SPAWN_MIN_TENSION: float = 0.52
const APOCRYPHA_DROP_OFFSET_FROM_DESK: Vector3 = Vector3(-1.38, 0.0, 0.22)
const MENGER_EDGE_PUSH_TRIGGER_SEC: float = 3.5
const MENGER_EDGE_REENTRY_COOLDOWN_SEC: float = 300.0
const MENGER_EDGE_MARGIN_METERS: float = 0.15
const MENGER_BEACON_INTERACT_MAX_DIST: float = 5.5
const MENGER_BEACON_PROXIMITY_DIST: float = 1.35
const MENGER_RELIC_INTERACT_MAX_DIST: float = 4.5
const MENGER_RELIC_PROXIMITY_DIST: float = 1.45
const MENGER_PEDESTAL_NOTE_INTERACT_MAX_DIST: float = 4.2
const MENGER_PEDESTAL_NOTE_TEMP_PATH: String = "user://tmp_menger_pedestal_note.txt"
const MENGER_DESK_RELIC_BOOK_SIZE: Vector3 = Vector3(0.034, 0.26, 0.19)

const USER_SETTINGS_SAVE_DEBOUNCE_SEC: float = 1.5

var _repository: CatalogRepository = CatalogRepository.new()
var _snapshot: CatalogSnapshot = null
var _origin_label: String = ""
var _user_settings: UserSettings = UserSettings.new()
var _reading_state: ReadingStateStore = ReadingStateStore.new()
var _apocrypha_store: ApocryphaStateStore = ApocryphaStateStore.new()
var _settings_path: String = UserSettings.DEFAULT_PATH
var _reading_state_path: String = ReadingStateStore.DEFAULT_PATH
var _apocrypha_state_path: String = ApocryphaStateStore.DEFAULT_PATH
var _auto_save_enabled: bool = true
var _apocrypha_auto_spawn_cooldown_remaining: float = APOCRYPHA_AUTO_SPAWN_INITIAL_COOLDOWN_SEC
var _active_apocrypha_drop_node: Node3D = null
var _active_apocrypha_drop_book_id: String = ""
var _active_apocrypha_drop_size: Vector3 = Vector3(
	ShelfBlock.BOOK_BASE_WIDTH,
	ShelfBlock.BOOK_BASE_HEIGHT,
	ShelfBlock.BOOK_BASE_DEPTH
)
var _hovered_apocrypha_drop: bool = false
const APOC_PROFILE_DISSOCIATION_DRIFT: String = "dissociation_drift"
const APOC_PROFILE_WATCHER_HUSH: String = "watcher_hush"
const APOC_PROFILE_SPATIAL_COMPRESSION: String = "spatial_compression"
const APOC_PROFILE_ASH_STILLNESS: String = "ash_stillness"
const APOC_PROFILE_EXAM_PRESSURE: String = "exam_pressure"
const APOC_DISSOCIATION_LAMP_COLOR: Color = Color(1.0, 0.84, 0.42, 1.0)
const APOC_DISSOCIATION_OVERLAY_TINT: Color = Color(0.11, 0.075, 0.020, 1.0)
const APOC_ASH_STILLNESS_LAMP_COLOR: Color = Color(0.92, 0.88, 0.78, 1.0)
const APOC_ASH_STILLNESS_FOG_COLOR: Color = Color(0.11, 0.105, 0.095, 1.0)
const APOC_ASH_STILLNESS_OVERLAY_TINT: Color = Color(0.065, 0.062, 0.054, 1.0)

var _active_apocryphal_book_id: String = ""
var _apocrypha_last_page_triggered_in_open: bool = false
var _last_apocrypha_action: String = ""
var _active_apocrypha_reading_profile: String = ""
var _active_apocrypha_reading_progress: float = 0.0
var _apoc_read_lamp_color: Color = WARM_LAMP_COLOR
var _apoc_read_lamp_color_target: Color = WARM_LAMP_COLOR
var _apoc_read_fog_color: Color = VOID_BG_COLOR
var _apoc_read_fog_color_target: Color = VOID_BG_COLOR
var _apoc_read_base_mood_tint: Color = AtmosphereOverlay.DEFAULT_MOOD_TINT
var _apoc_read_mood_tint: Color = AtmosphereOverlay.DEFAULT_MOOD_TINT
var _apoc_read_mood_tint_target: Color = AtmosphereOverlay.DEFAULT_MOOD_TINT
var _apoc_read_fog_scale: float = 1.0
var _apoc_read_fog_scale_target: float = 1.0
var _apoc_read_fov_offset: float = 0.0
var _apoc_read_fov_offset_target: float = 0.0
var _apoc_read_roll_rad: float = 0.0
var _apoc_read_roll_rad_target: float = 0.0
var _apoc_read_dust_time_scale: float = 1.0
var _apoc_read_dust_time_scale_target: float = 1.0
var _apoc_read_osc_time: float = 0.0
var _apoc_read_postit_color: String = ""
var _apoc_read_postit_orig_rot: Vector3 = Vector3.ZERO
var _apoc_page_material_cache: Dictionary = {}
var _apoc_page_cache_order: Array[String] = []
var _apoc_worker_mutex: Mutex = Mutex.new()
var _apoc_worker_generation: int = 0
var _apoc_worker_shutdown: bool = false
var _apoc_worker_tasks: Array[Dictionary] = []
var _apoc_in_flight_keys: Dictionary = {}
var _apoc_ready_images: Dictionary = {}
var _apoc_cache_hits: int = 0
var _apoc_cache_misses: int = 0
var _apoc_last_spread_was_cache_hit: bool = false
var _apoc_last_spread_apply_ms: float = 0.0
var _user_settings_dirty: bool = false
var _user_settings_save_debounce_sec: float = 0.0
var _mood_vignette_scale: float = 1.0
var _search_highlight_source_ids: Dictionary = {}
var _async_import_worker: AsyncImportWorker = AsyncImportWorker.new()
var _async_import_active: bool = false

var _shelves_root: Node3D = null
var _floor_body: StaticBody3D = null
var _desk_root: StaticBody3D = null
var _taygeta_rig: TaygetaArchitectureRig = null
var _menger_rig: MengerSpongeRig = null
var _menger_store_path: String = MengerExpeditionStore.DEFAULT_STORE_PATH
var _menger_store: MengerExpeditionStore = null
var _stats_store_path: String = LibraryStatsStore.DEFAULT_STORE_PATH
var _stats_store: LibraryStatsStore = LibraryStatsStore.new()
var _stats_autosave_accum_sec: float = 0.0
var _stats_last_minute_bucket: int = -1
var _desk_clock_rig: DeskClockRig = null
var _hovered_desk_clock: bool = false
var _hover_last_clock_open: bool = false
var _menger_expedition: MengerExpeditionState = MengerExpeditionState.new()
var _in_menger_noclip: bool = false
var _pre_menger_walking: bool = false
var _pre_menger_lamp_on: bool = true
const MENGER_ABORT_CONFIRM_WINDOW_SEC: float = 3.0
const MENGER_NICHE_HINT_DURATION_SEC: float = 4.5
const RECENT_BOOK_HOVER_LIFT_Y: float = 0.004
const RECENT_BOOK_HOVER_SLIDE_Z: float = 0.004
const RECENT_BOOK_HOVER_TWEEN_SEC: float = 0.12

var _menger_pedestal_note_open: bool = false
var _loose_sheet_reader_return_to_desk: bool = false
var _menger_edge_push_sec: float = 0.0
var _menger_edge_cooldown_sec: float = 0.0
var _menger_abort_confirm_remaining: float = 0.0
var _menger_niche_hint_dir: Vector2i = Vector2i.ZERO
var _menger_niche_hint_remaining: float = 0.0
var _menger_last_cooldown_tenths: int = -1
var _hovered_menger_beacon: bool = false
var _hovered_menger_relic_niche: bool = false
var _hovered_desk_relic_id: String = ""
static var _diegetic_label_font: SystemFont = null

var _menger_desk_relics_root: Node3D = null
var _menger_desk_slip_nodes: Array[MeshInstance3D] = []
var _menger_desk_slip_labels: Array[Label3D] = []
var _menger_desk_codex_node: MeshInstance3D = null
var _menger_desk_fork_node: MeshInstance3D = null
var _menger_desk_letter_node: MeshInstance3D = null
var _menger_desk_letter_top_label: Label3D = null
var _menger_desk_letter_bottom_label: Label3D = null
var _desk_relic_labels_sig: String = ""
var _menger_desk_loupe_node: MeshInstance3D = null
var _menger_slip_cycle_index: int = 0
var _current_architecture_tier_info: Dictionary = {}
var _active_arena_radius: float = TaygetaArchitecture.TIER_0_ARENA_RADIUS
var _active_shelves: Array[ShelfBlock] = []
var _retiring_shelves: Array[ShelfBlock] = []
var _shelf_cascade_token: int = 0
var _shelf_cascade_active_token: int = 0
var _shelf_cascade_projections: Array[ShelfProjection] = []
var _shelf_cascade_slots: Array[Transform3D] = []
var _shelf_cascade_slot_descriptors: Array[Dictionary] = []
var _shelf_cascade_context: Dictionary = {}
var _shelf_cascade_badge_flags: Dictionary = {}
var _shelf_cascade_detail: String = ""
var _shelf_cascade_next_index: int = 0
var _shelf_cascade_elapsed: float = 0.0
var _shelf_cascade_waiting_for_prewarm: bool = false
const HOVER_IDLE_RECHECK_INTERVAL_SEC: float = 0.067
var _hover_dirty: bool = true
var _hover_idle_recheck_accum: float = 0.0
var _hover_last_cam_pos: Vector3 = Vector3(INF, INF, INF)
var _hover_last_cam_basis: Basis = Basis.IDENTITY
var _hover_last_screen_pos: Vector2 = Vector2(-1.0, -1.0)
var _hover_last_book_state: int = -1
var _hover_last_shelf_count: int = -1
var _hover_last_lamp_on: bool = false
var _hover_last_lectern_pulled: bool = false
var _hover_last_menger: bool = false
var _hover_last_menger_sector: Vector2i = Vector2i(999999, 999999)
var _hovered_shelf: ShelfBlock = null
var _hovered_book_shelf: ShelfBlock = null
var _hovered_book_index: int = -1
var _preview_showing_shelf_hover: bool = false
var _hover_ray_override_active: bool = false
var _hover_ray_override_origin: Vector3 = Vector3.ZERO
var _hover_ray_override_dir: Vector3 = Vector3.FORWARD
var _hovered_desk: bool = false
var _hovered_lamp: bool = false
var _hovered_lectern: bool = false
var _hovered_mode_switch: bool = false
var _hovered_recent_book: bool = false
var _hovered_recent_book_index: int = -1
var _recent_book_hover_tweens: Dictionary = {}
var _hovered_postit_color: String = ""
var _postit_pads: Dictionary = {}
var _postit_pad_shadow_indices: Dictionary = {}
var _contact_shadows_multimesh: MultiMeshInstance3D = null
var _contact_shadow_transforms: Array[Transform3D] = []
var _shelf_shadows_multimesh: MultiMeshInstance3D = null
var _shelf_shadows_material: ShaderMaterial = null
var _shelf_shadow_transforms: Array[Transform3D] = []
var _last_shelf_ray_hit_dist: float = RAYCAST_MAX_DISTANCE + 1.0
var _pending_postit_color: String = ""
var _pending_postit_press_pos: Vector2 = Vector2.ZERO
var _pending_postit_hold_sec: float = 0.0
var _dragging_postit_color: String = ""
var _dragging_postit_pointer_pos: Vector2 = Vector2.ZERO

# Cor escolhida no bloquinho da mesa; consumida ao abrir o leitor (entra armado com a cor).
var pending_postit_color: String = ""

var _book_anim_state: BookAnimationState = BookAnimationState.new()
var _carried_shelf: ShelfBlock = null
var _carried_slot_index: int = -1
var _carried_book_group: ShelfBookGroup = null
var _carried_item: ShelfItem = null
var _carried_projection: ShelfProjection = null
var _carried_book_size: Vector3 = Vector3(
	ShelfBlock.BOOK_BASE_WIDTH,
	ShelfBlock.BOOK_BASE_HEIGHT,
	ShelfBlock.BOOK_BASE_DEPTH
)
var _carried_book_rib_count: int = 4
var _hand_book_pivot: Node3D = null
var _hand_book_mesh_node: MeshInstance3D = null
var _hand_postit_nodes: Array[MeshInstance3D] = []
var _hand_page_edges_material: StandardMaterial3D = null
var _material_factory: ProceduralMaterialFactory = null
var _spine_label_atlas: SpineLabelAtlas = SpineLabelAtlas.new()
var _media_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
var _live_page_base_paper: Image = null
var _live_page_material_cache: Dictionary = {}
var _live_page_cache_order: Array[String] = []
var _live_page_mutex: Mutex = Mutex.new()
var _live_page_generation: int = 0
var _live_page_shutdown: bool = false
var _live_page_paper_task_id: int = -1
var _live_page_paper_job: Dictionary = {}
var _live_page_tasks: Array[Dictionary] = []
var _live_page_in_flight_keys: Dictionary = {}
var _live_page_upload_queue: Array[Dictionary] = []
var _live_page_media_cache: Dictionary = {}
var _live_page_media_cache_order: Array[String] = []
var _live_page_applied_left_key: String = ""
var _live_page_applied_right_key: String = ""
var _desk_book_rig: DeskBookRig = null
var _desk_lectern_root: Node3D = null
var _lectern_pulled: bool = false
var _lectern_tween: Tween = null
var _desk_3d_page_mode: String = DESK_3D_MODE_TEXT
var _desk_mode_switch_root: Node3D = null
var _desk_mode_switch_body: StaticBody3D = null
var _desk_mode_switch_lever_pivot: Node3D = null
var _desk_mode_switch_lever_mesh: MeshInstance3D = null
var _desk_mode_switch_tween: Tween = null
var _recent_books_stack: DeskRecentBooksStack = null
var _recent_books_craft_root: Node3D = null
var _recent_books_craft_shadow: MeshInstance3D = null
var _recent_books_craft_entries: Array[Dictionary] = []
var _recent_books_craft_nodes: Array[MeshInstance3D] = []
var _recent_book_mesh_cache: Dictionary = {}
var _last_recent_books_craft_sig: String = ""
var _floor_compass_ring: MeshInstance3D = null
var _desk_top_material: StandardMaterial3D = null
var _floor_shadow_material: ShaderMaterial = null
var _desk_bounce_material: ShaderMaterial = null
var _desk_small_shadow_material: ShaderMaterial = null
var _last_small_shadow_count: int = -1
var _last_small_shadow_pos_yaw: PackedVector4Array = PackedVector4Array()
var _last_small_shadow_ext_op: PackedVector4Array = PackedVector4Array()
var _last_small_shadow_rot_reach: PackedVector4Array = PackedVector4Array()
var _lectern_bounce_material: ShaderMaterial = null
var _lamp_brass_fresnel_material: ShaderMaterial = null
var _lamp_metal_fresnel_material: ShaderMaterial = null
var _shader_sync_initialized: bool = false
var _last_synced_lamp_world_pos: Vector3 = Vector3.ZERO
var _last_synced_book_bounce_pos: Vector3 = Vector3.ZERO
var _last_synced_book_open_factor: float = -1.0
var _last_synced_lamp_lit_factor: float = -1.0
var _last_synced_book_caster_xz: Vector4 = Vector4.ZERO
var _last_synced_book_caster_height: float = -1.0
var _last_synced_book_caster_active: float = -1.0
var _last_synced_stack_caster_xz: Vector4 = Vector4.ZERO
var _last_synced_stack_caster_height: float = -1.0
var _last_synced_stack_caster_active: float = -1.0
var _shader_uniform_sync_writes: int = 0
var _desk_top_hover_material: StandardMaterial3D = null
var _desk_wood_node: MeshInstance3D = null
var _desk_light: OmniLight3D = null
var _lamp_root: Node3D = null
var _lamp_lean_pivot: Node3D = null
var _lamp_brass_node: MeshInstance3D = null
var _lamp_shade_outer_node: MeshInstance3D = null
var _lamp_shade_outer_material: StandardMaterial3D = null
var _lamp_shade_outer_base_emission_energy: float = 0.22
var _lamp_shade_inner_node: MeshInstance3D = null
var _lamp_shade_inner_material: StandardMaterial3D = null
var _lamp_shade_inner_base_albedo: Color = Color.WHITE
var _lamp_shade_inner_base_emission_energy: float = 1.05
var _lamp_lean_current_rot: Vector3 = Vector3.ZERO
var _lamp_lean_target_rot: Vector3 = Vector3.ZERO
var _lamp_inner_glow_node: MeshInstance3D = null
var _lamp_inner_glow_material: StandardMaterial3D = null
var _lamp_inner_glow_base_albedo: Color = Color.WHITE
var _lamp_inner_glow_base_emission_energy: float = 0.85
var _lamp_light_cone_node: MeshInstance3D = null
var _bulb_material: StandardMaterial3D = null
var _lamp_light_cone_material: ShaderMaterial = null
var _dust_multimesh_node: MultiMeshInstance3D = null
var _dust_material: ShaderMaterial = null
var _dust_turbulence_impulse: float = 0.0
var _void_environment: Environment = null
var _lamp_base_energy: float = WARM_LAMP_BASE_ENERGY
var _lamp_on: bool = true
var _lamp_switch_factor: float = 1.0
var _lamp_target_switch_factor: float = 1.0
var _lamp_filament_heat: float = 1.0
var _lamp_boot_warmup_active: bool = false
var _lamp_allow_headless_transition: bool = false
var _last_reader_page_index: int = -1
var _lamp_flicker_factor: float = 1.0
var _bulb_base_albedo: Color = BULB_BASE_COLOR
var _bulb_base_emission_enabled: bool = false
var _bulb_base_emission: Color = Color.BLACK
var _bulb_base_emission_energy: float = 1.0

var _view_mode: String = "none"
var _current_filter_tag: String = ""
var _open_shelf_id: String = ""

var _player_body: CharacterBody3D = null
var _camera_pivot: Node3D = null
var _camera: Camera3D = null
var _mouse_captured: bool = false
var _preferred_aim_locked: bool = false
var _window_focused: bool = true
var _preparing_modal: bool = false
var _is_looking: bool = false
var _walk_latched: bool = false
var _left_pressing: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _target_yaw: float = 0.0
var _target_pitch: float = CAMERA_INITIAL_PITCH_RAD
var _current_yaw: float = 0.0
var _current_pitch: float = CAMERA_INITIAL_PITCH_RAD
var _prev_camera_yaw: float = 0.0
var _walk_velocity: Vector3 = Vector3.ZERO
var _last_planar_speed: float = 0.0
var _camera_micro_physics: CameraMicroPhysics = CameraMicroPhysics.new()
const DESK_PREVIEW_HIDE_ZOOM_THRESHOLD: float = 0.18
const DESK_PREVIEW_SHOW_ZOOM_THRESHOLD: float = 0.10

var _scroll_zoom_level: float = 0.0
var _hold_zoom_key_active: bool = false
var _hold_zoom_rmb_active: bool = false
var _current_zoom_level: float = 0.0
var _desk_preview_hidden_by_zoom: bool = false
var _last_hud_zoom_mag: float = 1.0
var _last_applied_camera_fov: float = -1.0
var _last_applied_zoom_level: float = -1.0
var _last_applied_base_fov: float = -1.0
var _last_applied_fov_offset: float = 0.0
var _last_applied_overlay_intensity: float = -1.0

var _event_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _scheduler: AtmosphereScheduler = AtmosphereScheduler.new()
var _lamp_flicker_active: bool = false
var _lamp_flicker_elapsed: float = 0.0
var _lamp_flicker_duration: float = 0.0
var _lamp_flicker_seed: int = 0
var _active_watcher: ShelfWatcher = null
var _audio_player: VoidAudioPlayer = null
var _atmosphere_overlay: AtmosphereOverlay = null

var _idle_elapsed_sec: float = 0.0
var _lamp_off_elapsed_sec: float = 0.0
var _last_psych_event_id: String = ""
var _psych_context_cache: Dictionary = {}

var _dread_off_camera_accum_sec: float = 0.0
var _dread_mutated_shelf: ShelfBlock = null
var _dread_mutated_shelf_canonical_xf: Transform3D = Transform3D.IDENTITY
var _dread_mutated_shelf_has_canonical: bool = false
var _dread_shelf_candidate_ref: ShelfBlock = null
var _dread_base_window_title: String = ""
var _dread_base_window_title_captured: bool = false
var _dread_window_title_dirty: bool = false
var _dread_last_window_title_anomaly: Dictionary = {}
var _active_page_dissonance_footnote: String = ""

var _psych_lamp_override_factor: float = 1.0
var _psych_lamp_mode: String = ""
var _psych_lamp_elapsed: float = 0.0
var _psych_lamp_duration: float = 0.0
var _psych_lamp_magnitude: float = 0.0

var _psych_fog_scale: float = 1.0
var _psych_fog_target_scale: float = 1.0
var _psych_fog_remaining: float = 0.0

var _psych_camera_fov_offset: float = 0.0
var _psych_camera_fov_target: float = 0.0
var _psych_camera_roll_rad: float = 0.0
var _psych_camera_roll_target: float = 0.0
var _psych_camera_remaining: float = 0.0

var _psych_dust_time: float = 0.0
var _psych_dust_time_scale: float = 1.0
var _psych_dust_scale_target: float = 1.0
var _psych_dust_scale_remaining: float = 0.0

var _psych_taygeta_dim_factor: float = 1.0
var _psych_taygeta_dim_target: float = 1.0
var _psych_taygeta_dim_remaining: float = 0.0

var _psych_rain_override_active: bool = false
var _psych_rain_override_remaining: float = 0.0
var _psych_rain_restore_intensity: float = 0.0

var _psych_watcher_zoom_vanish: bool = false
var _psych_postit_curl_color: String = ""
var _psych_postit_curl_remaining: float = 0.0
var _psych_lectern_creep_offset: Vector3 = Vector3.ZERO
var _psych_lectern_creep_remaining: float = 0.0

var _hud: DeskHud = null
var _preview_panel: BookPreviewPanel = null
var _reader_panel: BookReaderPanel = null
var _import_panel: ImportDialogPanel = null
var _library_manager: LibraryManagerPanel = null
var _command_palette: CommandPalettePanel = null
var _settings_panel: SettingsPanel = null
var _help_overlay: HelpOverlay = null
var _pause_menu: PauseMenuPanel = null
var _admin_layer: CanvasLayer = null
var _admin_panel: AdminDebugPanel = null
var _debug_pacing_multiplier: float = 1.0

const DEBUG_PACING_MIN: float = 1.0
const DEBUG_PACING_MAX: float = 20.0


static func map_mood_preset_to_atmosphere_id(mood_preset: String) -> String:
	var clean: String = mood_preset.strip_edges().to_lower()
	match clean:
		"amber_vigil":
			return ProceduralAtmosphereProfile.MOOD_LIMINAL
		"cold_rain":
			return ProceduralAtmosphereProfile.MOOD_RAINY
		"pure_silence":
			return ProceduralAtmosphereProfile.MOOD_CALM
		_:
			return ProceduralAtmosphereProfile.DEFAULT_MOOD


static func map_event_profile_to_scheduler_id(event_profile: String) -> String:
	var clean: String = event_profile.strip_edges().to_lower()
	match clean:
		"off":
			return AtmosphereScheduler.PROFILE_OFF
		"contemplative":
			return AtmosphereScheduler.PROFILE_CONTEMPLATIVE
		"full_liminal":
			return AtmosphereScheduler.PROFILE_LIMINAL
		_:
			return AtmosphereScheduler.PROFILE_LIMINAL


static func map_reader_theme_to_panel_id(reader_theme: String) -> String:
	var clean: String = reader_theme.strip_edges().to_lower()
	match clean:
		"ivory_paper":
			return BookReaderPanel.THEME_PAPER
		"sepia_night":
			return BookReaderPanel.THEME_SEPIA
		"high_contrast":
			return BookReaderPanel.THEME_HIGH_CONTRAST
		_:
			return BookReaderPanel.THEME_PAPER


func configure_persistence_paths(
	settings_path: String,
	reading_state_path: String,
	auto_save: bool = false,
	apocrypha_state_path: String = ""
) -> void:
	_settings_path = settings_path.strip_edges()
	_reading_state_path = reading_state_path.strip_edges()
	_auto_save_enabled = auto_save
	var clean_apoc: String = apocrypha_state_path.strip_edges()
	if not clean_apoc.is_empty():
		_apocrypha_state_path = clean_apoc
	elif not auto_save:
		_apocrypha_state_path = ""
	if not _reading_state_path.is_empty():
		if _reading_state_path.to_lower().ends_with(".json"):
			_menger_store_path = _reading_state_path.substr(0, _reading_state_path.length() - 5) + "_menger.json"
			_stats_store_path = _reading_state_path.substr(0, _reading_state_path.length() - 5) + "_stats.json"
		else:
			_menger_store_path = _reading_state_path + "_menger.json"
			_stats_store_path = _reading_state_path + "_stats.json"
	elif not auto_save:
		_menger_store_path = ""
		_stats_store_path = ""


func configure_stats_store_path(path: String) -> void:
	_stats_store_path = path.strip_edges()


func get_stats_store() -> LibraryStatsStore:
	return _stats_store


func get_desk_clock_rig() -> DeskClockRig:
	return _desk_clock_rig


func configure_apocrypha_state_path(path: String) -> void:
	_apocrypha_state_path = path.strip_edges()
	if _apocrypha_store != null:
		_apocrypha_store.set_storage_path(_apocrypha_state_path)


func get_apocrypha_store() -> ApocryphaStateStore:
	return _apocrypha_store


func has_active_apocryphal_drop() -> bool:
	return (
		_active_apocrypha_drop_node != null
		and is_instance_valid(_active_apocrypha_drop_node)
		and not _active_apocrypha_drop_book_id.is_empty()
	)


func get_active_apocryphal_drop_book_id() -> String:
	return _active_apocrypha_drop_book_id


func get_active_apocryphal_book_id() -> String:
	return _active_apocryphal_book_id


func get_last_apocrypha_action() -> String:
	return _last_apocrypha_action


func get_active_apocrypha_reading_profile() -> String:
	return _active_apocrypha_reading_profile


func get_active_apocrypha_reading_progress() -> float:
	return _active_apocrypha_reading_progress


func get_apocryphal_shelf_count() -> int:
	var count: int = 0
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			count += 1
	return count


func get_user_settings() -> UserSettings:
	return _user_settings


func get_reading_state() -> ReadingStateStore:
	return _reading_state


func get_pause_menu_panel() -> PauseMenuPanel:
	return _pause_menu


func get_taygeta_architecture_rig() -> TaygetaArchitectureRig:
	return _taygeta_rig


func get_current_architecture_tier() -> int:
	return int(_current_architecture_tier_info.get("tier", 0))


func get_active_arena_radius() -> float:
	return _active_arena_radius


static func is_admin_panel_allowed(
	debug_build: bool = OS.is_debug_build(),
	editor_feature: bool = OS.has_feature("editor"),
	cmdline_user_args: PackedStringArray = OS.get_cmdline_user_args()
) -> bool:
	if debug_build or editor_feature:
		return true
	for raw_arg: String in cmdline_user_args:
		if raw_arg.strip_edges() == "--admin-panel":
			return true
	return false


func _ready() -> void:
	SidecarRunner.cleanup_stale_temp_files()
	_event_rng.randomize()
	if DisplayServer.get_name() != "headless":
		_scheduler.randomize_seed()
	_user_settings = UserSettings.new()
	var loaded_settings_err: int = ERR_FILE_NOT_FOUND
	if not _settings_path.is_empty():
		loaded_settings_err = _user_settings.load_from_path(_settings_path)
	if loaded_settings_err != OK and _auto_save_enabled:
		_user_settings.language = UserSettings.resolve_initial_locale_from_os()
	Localization.set_locale(_user_settings.language)
	_origin_label = Localization.t("status.origin_unavailable")
	_reading_state = ReadingStateStore.new()
	if not _reading_state_path.is_empty():
		_reading_state.load_from_path(_reading_state_path)
	_apocrypha_store = ApocryphaStateStore.new()
	_apocrypha_store.set_storage_path(_apocrypha_state_path)
	if not _apocrypha_state_path.is_empty():
		_apocrypha_store.load_from_file(_apocrypha_state_path)
	_menger_store = MengerExpeditionStore.new()
	if not _menger_store_path.is_empty():
		_menger_store.load_from_path(_menger_store_path)
	_stats_store = LibraryStatsStore.new()
	if not _stats_store_path.is_empty():
		_stats_store.load_from_path(_stats_store_path)
	_stats_store.record_session_start()
	_stats_last_minute_bucket = int(floor(_stats_store.total_playtime_seconds / 60.0))
	_stats_autosave_accum_sec = 0.0
	_material_factory = ProceduralMaterialFactory.new()
	if DisplayServer.get_name() != "headless":
		_lamp_switch_factor = 0.0
		_lamp_filament_heat = 0.0
		_lamp_target_switch_factor = 1.0
		_lamp_boot_warmup_active = true
	_build_environment()
	_build_floor()
	_build_desk_and_warm_light()
	_build_menger_desk_relics()
	_refresh_menger_desk_relics_visuals()
	_build_player_and_camera()

	_shelves_root = Node3D.new()
	_shelves_root.name = "ShelvesRoot"
	add_child(_shelves_root)
	_build_shelf_shadows_multimesh()

	_taygeta_rig = TaygetaArchitectureRig.new()
	_taygeta_rig.name = "TaygetaArchitectureRig"
	_taygeta_rig.set_material_factory(_material_factory)
	add_child(_taygeta_rig)
	_taygeta_rig.set_lamp_factor(clampf(_lamp_switch_factor, 0.0, 1.0) * clampf(_lamp_flicker_factor, 0.0, 2.0))
	_shader_sync_initialized = false
	_sync_desk_visual_shader_uniforms()

	_menger_rig = MengerSpongeRig.new()
	_menger_rig.name = "MengerSpongeRig"
	_menger_rig.set_active(false)
	add_child(_menger_rig)

	if not apocrypha_last_page_action_triggered.is_connected(_on_apocrypha_last_page_action_triggered):
		apocrypha_last_page_action_triggered.connect(_on_apocrypha_last_page_action_triggered)

	_build_audio()
	_build_atmosphere_overlay()
	_build_hud()
	_build_preview_overlay()
	_build_reader_overlay()
	_build_import_overlay()
	_build_library_manager_overlay()
	_build_command_palette_overlay()
	_build_settings_overlay()
	_build_help_overlay()
	_build_pause_menu_overlay()
	_apply_user_settings()
	_restore_desk_tactile_state()
	_load_initial_catalog()
	_capture_base_window_title_once()
	_material_factory.start_prewarm_library_assets(
		MATERIAL_TEX_SIZE,
		MATERIAL_TEX_SIZE,
		MATERIAL_TEX_SIZE,
		true
	)
	_start_live_page_base_paper_prewarm()
	print("[BOOT_OK]")


func _flush_dirty_stores() -> void:
	if not _auto_save_enabled:
		return
	if _reading_state != null and _reading_state.is_dirty() and not _reading_state_path.is_empty():
		_reading_state.save_to_path(_reading_state_path)
	if _apocrypha_store != null and _apocrypha_store.is_dirty() and not _apocrypha_state_path.is_empty():
		_apocrypha_store.save_to_file(_apocrypha_state_path)
	if _user_settings != null and _user_settings_dirty and not _settings_path.is_empty():
		_user_settings.save_to_path(_settings_path)
		_user_settings_dirty = false
		_user_settings_save_debounce_sec = 0.0
	if _stats_store != null and _stats_store.is_dirty() and not _stats_store_path.is_empty():
		_stats_store.save_to_path(_stats_store_path)


func _exit_tree() -> void:
	_restore_base_window_title()
	if _scheduler != null:
		_scheduler.get_dread_state().end_window_title_anomaly()
		_scheduler.get_dread_state().clear_all_mutations()
	_dread_mutated_shelf = null
	_dread_mutated_shelf_has_canonical = false
	_dread_shelf_candidate_ref = null
	_active_page_dissonance_footnote = ""
	_clear_active_apocrypha_drop()
	_clear_active_watcher()
	_reset_psychological_transients()
	_kill_lectern_tween()
	_kill_mode_switch_tween()
	_kill_recent_book_hover_tweens()
	if _desk_clock_rig != null and is_instance_valid(_desk_clock_rig):
		_desk_clock_rig.kill_scroll_tween()
	if _async_import_worker != null:
		_async_import_worker.wait_and_cleanup()
	_async_import_active = false
	_flush_dirty_stores()
	SidecarRunner.shutdown_daemon()
	_clear_recent_books_craft(true)
	if _recent_books_stack != null and is_instance_valid(_recent_books_stack):
		_recent_books_stack.clear_stack()
	_shutdown_live_page_workers()
	_shutdown_apocrypha_page_workers()
	if _material_factory != null:
		_material_factory.shutdown_prewarm()
	_clear_live_page_cache()
	clear_apocrypha_page_cache()
	_live_page_base_paper = null
	if _media_loader != null:
		_media_loader.clear_cache()
	if _spine_label_atlas != null:
		_spine_label_atlas.clear()


func _mark_input_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.keycode == KEY_Z and not key_event.pressed:
			_hold_zoom_key_active = false
			return
		if key_event.pressed and not key_event.echo:
			if not _is_modal_open():
				_idle_elapsed_sec = 0.0
			if key_event.keycode == KEY_F9:
				if OS.is_debug_build() and is_admin_panel_allowed():
					toggle_admin_panel()
					_mark_input_handled()
				return
			if key_event.keycode == KEY_F1:
				if not _async_import_active and not _is_text_input_focused():
					_on_help_toggle_requested()
					_mark_input_handled()
				return

			if key_event.ctrl_pressed and key_event.keycode == KEY_K:
				if not _in_menger_noclip and not _async_import_active and not _is_text_input_focused():
					_on_search_palette_toggle_requested()
					_mark_input_handled()
				return

			if key_event.keycode == KEY_ESCAPE:
				if _close_topmost_modal():
					_mark_input_handled()
				else:
					_open_pause_menu()
					_mark_input_handled()
				return

			if key_event.keycode == KEY_Q and _in_menger_noclip:
				_mark_input_handled()
				return

			if _is_modal_open() or _is_text_input_focused():
				return

			if key_event.keycode == KEY_Z:
				_hold_zoom_key_active = true
				_mark_input_handled()
				return

			if key_event.keycode == KEY_L:
				if not _in_menger_noclip:
					toggle_lamp(true)
					_mark_input_handled()
				return

			if key_event.keycode == KEY_T:
				if not _in_menger_noclip and not _book_anim_state.is_animating():
					toggle_lectern()
				_mark_input_handled()
				return

			if key_event.keycode == KEY_Q:
				if not _in_menger_noclip and not _book_anim_state.is_animating():
					_on_shelf_toggle_requested()
				_mark_input_handled()
				return

			if key_event.keycode == KEY_M:
				if not _in_menger_noclip:
					_on_open_library_manager_requested()
				_mark_input_handled()
				return
			if key_event.keycode == KEY_E:
				_handle_primary_interact(_get_viewport_center())
				_mark_input_handled()
				return
			if key_event.keycode == KEY_F:
				if _in_menger_noclip:
					_trigger_menger_acoustic_pulse()
					_mark_input_handled()
					return
			if key_event.keycode == KEY_TAB:
				_set_mouse_captured(not _preferred_aim_locked)
				_mark_input_handled()
				return
			if key_event.keycode == KEY_R:
				_return_to_desk()
				_mark_input_handled()
				return
			if _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK:
				if key_event.keycode == KEY_LEFT:
					_on_desk_page_turn_requested(-1)
					_mark_input_handled()
					return
				if key_event.keycode == KEY_RIGHT:
					_on_desk_page_turn_requested(1)
					_mark_input_handled()
					return
		return

	if _is_modal_open():
		return

	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.pressed:
			_idle_elapsed_sec = 0.0
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_zoom_level = DeskTactileMath.step_scroll_zoom(_scroll_zoom_level, 1, ZOOM_SCROLL_STEP)
			_mark_input_handled()
			return
		if mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_zoom_level = DeskTactileMath.step_scroll_zoom(_scroll_zoom_level, -1, ZOOM_SCROLL_STEP)
			_mark_input_handled()
			return
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT:
			if _mouse_captured:
				_hold_zoom_rmb_active = mouse_button.pressed
			else:
				_hold_zoom_rmb_active = false
				_is_looking = mouse_button.pressed
				if _is_looking:
					_cancel_postit_pad_drag(true)
					_clear_hover_highlight()
		elif mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if _mouse_captured:
				if mouse_button.pressed:
					_handle_primary_interact(_get_viewport_center())
			else:
				if mouse_button.pressed:
					_left_pressing = true
					_left_press_pos = mouse_button.position
					_pending_postit_color = ""
					_pending_postit_hold_sec = 0.0
					if (
						not _in_menger_noclip
						and not _book_anim_state.is_animating()
						and _book_anim_state.state != BookAnimationState.State.CARRYING
					):
						var pressed_pad: String = _pick_postit_pad_at(mouse_button.position)
						if not pressed_pad.is_empty():
							_pending_postit_color = pressed_pad
							_pending_postit_press_pos = mouse_button.position
							_dragging_postit_pointer_pos = mouse_button.position
				elif _left_pressing:
					_left_pressing = false
					if not _dragging_postit_color.is_empty():
						_finish_postit_pad_drag()
					elif not _pending_postit_color.is_empty():
						var clicked_color: String = _pending_postit_color
						var click_dist: float = mouse_button.position.distance_to(_pending_postit_press_pos)
						_pending_postit_color = ""
						_pending_postit_hold_sec = 0.0
						if click_dist < POSTIT_PAD_DRAG_THRESHOLD_PX:
							_activate_postit_pad(clicked_color)
					elif mouse_button.position.distance_to(_left_press_pos) <= CLICK_DRAG_THRESHOLD_PX:
						_handle_primary_interact(mouse_button.position)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if motion.relative.length_squared() > 4.0:
			_idle_elapsed_sec = 0.0
		if _mouse_captured or _is_looking:
			var base_sens: float = _user_settings.mouse_sensitivity if _user_settings != null else CAMERA_LOOK_SENSITIVITY
			var base_fov: float = _get_base_fov_deg()
			var cur_fov: float = _camera.fov if _camera != null else base_fov
			var sens: float = base_sens * DeskTactileMath.compute_zoom_sensitivity_scale(base_fov, cur_fov)
			var y_sign: float = 1.0 if (_user_settings != null and _user_settings.invert_y) else -1.0
			_target_yaw -= motion.relative.x * sens
			_target_pitch = clampf(
				_target_pitch + motion.relative.y * sens * y_sign,
				CAMERA_PITCH_MIN_RAD,
				CAMERA_PITCH_MAX_RAD
			)
		elif not _dragging_postit_color.is_empty():
			_dragging_postit_pointer_pos = motion.position
			_update_postit_pad_drag(motion.position)
		elif not _pending_postit_color.is_empty():
			_dragging_postit_pointer_pos = motion.position
			if motion.position.distance_to(_pending_postit_press_pos) >= POSTIT_PAD_DRAG_THRESHOLD_PX:
				_begin_postit_pad_drag(_pending_postit_color, motion.position)
		else:
			_update_hover_at(motion.position)


func _process(delta: float) -> void:
	if _material_factory != null and not _material_factory.is_prewarm_ready():
		_material_factory.poll_prewarm_step(1)
	_poll_live_page_jobs()
	_poll_apocrypha_page_jobs()
	_poll_async_import_worker()
	_tick_shelf_cascade(delta)
	_update_lamp_switch_transition(delta)
	_update_lamp_flicker(delta)
	_update_dust_turbulence(delta)
	_update_postit_pad_hold_drag(delta)

	if _camera_pivot != null:
		var weight: float = DeskTactileMath.compute_exp_damp_alpha(CAMERA_SMOOTH_SPEED, delta)
		_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
		_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
		_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)

	_update_optical_zoom(delta)
	_update_camera_micro_physics(delta)
	_step_user_settings_save_debounce(delta)
	if _stats_store != null:
		var safe_dt: float = clampf(delta, 0.0, 5.0)
		_stats_store.add_playtime(safe_dt)
		_stats_autosave_accum_sec += safe_dt
		if _auto_save_enabled and _stats_autosave_accum_sec >= LibraryStatsStore.AUTO_SAVE_INTERVAL_SEC:
			_stats_autosave_accum_sec = 0.0
			if _stats_store.is_dirty() and not _stats_store_path.is_empty():
				_stats_store.save_to_path(_stats_store_path)
		var cur_min: int = int(floor(_stats_store.total_playtime_seconds / 60.0))
		if cur_min != _stats_last_minute_bucket:
			_stats_last_minute_bucket = cur_min
			if _desk_clock_rig != null and _desk_clock_rig.is_scroll_open():
				_refresh_desk_clock_stats(false)
	_step_psychological_transients(delta)
	_update_temporal_events(delta)
	if _in_menger_noclip:
		_menger_expedition.tick(delta)
		if _menger_abort_confirm_remaining > 0.0:
			_menger_abort_confirm_remaining = maxf(0.0, _menger_abort_confirm_remaining - maxf(delta, 0.0))
		var hud_dirty: bool = false
		if _menger_niche_hint_remaining > 0.0:
			_menger_niche_hint_remaining = maxf(0.0, _menger_niche_hint_remaining - maxf(delta, 0.0))
			if _menger_niche_hint_remaining <= 0.0:
				_menger_niche_hint_dir = Vector2i.ZERO
				hud_dirty = true
		var cd_rem: float = _menger_expedition.pulse_cooldown_remaining
		var cd_tenths: int = int(ceil(cd_rem * 10.0)) if cd_rem > 0.05 else 0
		if cd_tenths != _menger_last_cooldown_tenths:
			_menger_last_cooldown_tenths = cd_tenths
			hud_dirty = true
		if hud_dirty:
			_update_menger_hud_status()
		if _menger_rig != null:
			_menger_rig.tick_effects(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_window_focused = false
		_reset_walk_state()
		_sync_mouse_capture()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_window_focused = true
		_sync_mouse_capture()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_restore_base_window_title()
		if _scheduler != null:
			_scheduler.get_dread_state().end_window_title_anomaly()
		_flush_dirty_stores()
		SidecarRunner.shutdown_daemon()
	elif what == NOTIFICATION_PREDELETE:
		if _async_import_worker != null:
			_async_import_worker.wait_and_cleanup()
		_shutdown_live_page_workers()
		_shutdown_apocrypha_page_workers()


func _reset_walk_state() -> void:
	_walk_latched = true
	_is_looking = false
	_left_pressing = false
	_hold_zoom_key_active = false
	_hold_zoom_rmb_active = false
	_cancel_postit_pad_drag(true)
	_walk_velocity = Vector3.ZERO
	_last_planar_speed = 0.0
	if _player_body != null:
		_player_body.velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _player_body == null:
		return

	var raw_input: Vector2 = _read_wasd_input()
	var blocked: bool = _is_modal_open() or _is_text_input_focused()
	var gated_input: Vector2 = WalkController.gate_move_input(raw_input, blocked, _walk_latched)
	_walk_latched = WalkController.next_latch(raw_input, blocked, _walk_latched)

	if _is_modal_open():
		_player_body.velocity = Vector3.ZERO
		_walk_velocity = Vector3.ZERO
		_last_planar_speed = 0.0
		_menger_edge_push_sec = 0.0
		return

	if not _is_text_input_focused():
		_update_walk_movement(delta, gated_input)
	else:
		_player_body.velocity = Vector3.ZERO
		_walk_velocity = Vector3.ZERO
		_last_planar_speed = 0.0
		_menger_edge_push_sec = 0.0

	if _mouse_captured:
		_update_captured_hover_if_needed(delta)


func _mark_hover_dirty() -> void:
	_hover_dirty = true


func _is_any_hover_target_animating() -> bool:
	if _book_anim_state != null and _book_anim_state.is_animating():
		return true
	if not _shelf_cascade_projections.is_empty():
		return true
	if not _dragging_postit_color.is_empty() or not _pending_postit_color.is_empty():
		return true
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.is_rising():
			return true
	return false


func _update_captured_hover_if_needed(delta: float) -> void:
	var center: Vector2 = _get_viewport_center()
	var cam_pos: Vector3 = _get_safe_camera_world_pos()
	var cam_basis: Basis = _get_safe_camera_world_basis()
	var book_state: int = int(_book_anim_state.state) if _book_anim_state != null else -1
	var shelf_count: int = _active_shelves.size()
	var menger_sector: Vector2i = _menger_expedition.sector if (_in_menger_noclip and _menger_expedition != null) else Vector2i(999999, 999999)

	var cam_changed: bool = (
		cam_pos.distance_squared_to(_hover_last_cam_pos) > 0.000001
		or cam_basis.x.distance_squared_to(_hover_last_cam_basis.x) > 0.000001
		or cam_basis.y.distance_squared_to(_hover_last_cam_basis.y) > 0.000001
		or cam_basis.z.distance_squared_to(_hover_last_cam_basis.z) > 0.000001
	)
	var clock_open: bool = _desk_clock_rig != null and _desk_clock_rig.is_scroll_open()
	var state_changed: bool = (
		center.distance_squared_to(_hover_last_screen_pos) > 0.25
		or book_state != _hover_last_book_state
		or shelf_count != _hover_last_shelf_count
		or _lamp_on != _hover_last_lamp_on
		or _lectern_pulled != _hover_last_lectern_pulled
		or clock_open != _hover_last_clock_open
		or _in_menger_noclip != _hover_last_menger
		or menger_sector != _hover_last_menger_sector
	)

	var should_recheck: bool = _hover_dirty or cam_changed or state_changed or _is_any_hover_target_animating()
	if not should_recheck:
		_hover_idle_recheck_accum += maxf(delta, 0.0)
		if _hover_idle_recheck_accum < HOVER_IDLE_RECHECK_INTERVAL_SEC:
			return

	_hover_dirty = false
	_hover_idle_recheck_accum = 0.0
	_hover_last_cam_pos = cam_pos
	_hover_last_cam_basis = cam_basis
	_hover_last_screen_pos = center
	_hover_last_book_state = book_state
	_hover_last_shelf_count = shelf_count
	_hover_last_lamp_on = _lamp_on
	_hover_last_lectern_pulled = _lectern_pulled
	_hover_last_clock_open = clock_open
	_hover_last_menger = _in_menger_noclip
	_hover_last_menger_sector = menger_sector
	_update_hover_at(center)


func _update_walk_movement(delta: float, move_input: Vector2) -> void:
	if _player_body == null:
		return
	var safe_delta: float = maxf(delta, 0.0)
	var target_vel: Vector3 = WalkController.compute_horizontal_velocity(
		move_input,
		_current_yaw,
		WALK_SPEED
	)
	var vel: Vector3 = WalkController.smooth_horizontal_velocity(
		_walk_velocity,
		target_vel,
		safe_delta
	)
	_walk_velocity = vel
	_player_body.velocity = vel

	if _in_menger_noclip:
		var cur_pos: Vector3 = _player_body.position
		var step_wrapped: bool = false
		var step_dx: int = 0
		var step_dz: int = 0
		if not vel.is_zero_approx():
			var proposed_pos: Vector3 = cur_pos + vel * safe_delta
			var step_res: Dictionary = MengerSpongeMath.resolve_walk_step_with_sector_delta(
				cur_pos,
				proposed_pos,
				MengerSpongeMath.PLAYER_RADIUS
			)
			_player_body.position = step_res.get("position", cur_pos) as Vector3
			step_wrapped = bool(step_res.get("wrapped", false))
			step_dx = int(step_res.get("delta_x", 0))
			step_dz = int(step_res.get("delta_z", 0))
		_last_planar_speed = Vector2(vel.x, vel.z).length()
		if step_wrapped:
			_handle_menger_sector_step(step_dx, step_dz)
		if _menger_rig != null:
			_menger_rig.update_shader_focus(_get_safe_camera_world_pos())
		return

	if not vel.is_zero_approx():
		if _player_body.is_inside_tree():
			_player_body.move_and_slide()
		else:
			_player_body.position += vel * safe_delta
		var clamped_pos: Vector3 = WalkController.clamp_position_to_arena(
			_player_body.position,
			_active_arena_radius,
			0.0
		)
		clamped_pos.y = 0.0
		_player_body.position = clamped_pos
	_last_planar_speed = Vector2(_player_body.velocity.x, _player_body.velocity.z).length()

	var planar_pos: Vector2 = Vector2(_player_body.position.x, _player_body.position.z)
	var planar_vel: Vector2 = Vector2(vel.x, vel.z)
	var horror_lvl: int = _user_settings.horror_intensity if _user_settings != null else 0
	var at_dark_edge: bool = (
		not _lamp_on
		and horror_lvl >= 3
		and _scheduler.is_enabled()
		and _menger_edge_cooldown_sec <= 0.0
		and not _is_modal_open()
		and not vel.is_zero_approx()
		and planar_pos.length() >= (_active_arena_radius - MENGER_EDGE_MARGIN_METERS)
		and planar_pos.dot(planar_vel) > 0.05
	)
	if at_dark_edge:
		_menger_edge_push_sec += safe_delta
		if _menger_edge_push_sec >= MENGER_EDGE_PUSH_TRIGGER_SEC:
			enter_menger_noclip("edge_noclip")
	else:
		_menger_edge_push_sec = 0.0


func is_lamp_on() -> bool:
	return _lamp_on


func get_lamp_filament_heat() -> float:
	return _lamp_filament_heat


func _get_lamp_audio_world_pos() -> Vector3:
	return Vector3(LAMP_POS_XZ.x, DESK_SURFACE_Y + 0.34, LAMP_POS_XZ.y)


func set_lamp_on(enabled: bool, play_sound: bool = true, immediate: bool = false) -> void:
	var changed: bool = (_lamp_on != enabled)
	_lamp_on = enabled
	_lamp_boot_warmup_active = false
	_lamp_target_switch_factor = 1.0 if enabled else 0.0
	var snap_immediately: bool = (
		immediate
		or (not _lamp_allow_headless_transition and (not is_inside_tree() or DisplayServer.get_name() == "headless"))
	)
	if snap_immediately:
		_lamp_switch_factor = _lamp_target_switch_factor
		_lamp_filament_heat = _lamp_target_switch_factor
	if not enabled:
		_restore_lamp_flicker()
	else:
		_menger_edge_push_sec = 0.0
		_apply_effective_lamp_lighting()
	_sync_desk_small_analytical_shadows()
	_mark_hover_dirty()
	if play_sound and changed and _audio_player != null:
		_audio_player.play_lamp_switch_3d(_get_lamp_audio_world_pos(), enabled)


func toggle_lamp(play_sound: bool = true) -> void:
	set_lamp_on(not _lamp_on, play_sound, false)


func _update_lamp_switch_transition(delta: float) -> void:
	if (
		is_equal_approx(_lamp_switch_factor, _lamp_target_switch_factor)
		and is_equal_approx(_lamp_filament_heat, _lamp_target_switch_factor)
	):
		_lamp_boot_warmup_active = false
		return
	var safe_dt: float = maxf(delta, 0.0)
	var switch_dur: float = LAMP_BOOT_WARMUP_DURATION_SEC if _lamp_boot_warmup_active else LAMP_SWITCH_DURATION_SEC
	var heat_dur: float = LAMP_FILAMENT_COOL_DOWN_SEC
	if _lamp_target_switch_factor > _lamp_filament_heat:
		heat_dur = LAMP_BOOT_WARMUP_DURATION_SEC if _lamp_boot_warmup_active else LAMP_FILAMENT_HEAT_UP_SEC
	_lamp_switch_factor = move_toward(
		_lamp_switch_factor,
		_lamp_target_switch_factor,
		safe_dt / maxf(switch_dur, 0.01)
	)
	_lamp_filament_heat = move_toward(
		_lamp_filament_heat,
		_lamp_target_switch_factor,
		safe_dt / maxf(heat_dur, 0.01)
	)
	if (
		is_equal_approx(_lamp_switch_factor, _lamp_target_switch_factor)
		and is_equal_approx(_lamp_filament_heat, _lamp_target_switch_factor)
	):
		_lamp_switch_factor = _lamp_target_switch_factor
		_lamp_filament_heat = _lamp_target_switch_factor
		_lamp_boot_warmup_active = false
	_apply_effective_lamp_lighting()


func _update_lamp_flicker(delta: float) -> void:
	if not _lamp_flicker_active:
		return
	if not _lamp_on or not _scheduler.is_enabled() or _is_modal_open():
		_restore_lamp_flicker()
		return

	_lamp_flicker_elapsed += delta
	if _lamp_flicker_elapsed >= _lamp_flicker_duration:
		_restore_lamp_flicker()
		return

	var factor: float = AtmosphereEventFx.sample_lamp_flicker(
		_lamp_flicker_elapsed,
		_lamp_flicker_duration,
		_lamp_flicker_seed
	)
	_apply_lamp_flicker_factor(maxf(factor, AtmosphereEventFx.FLICKER_MIN_FACTOR))


func _start_lamp_flicker(sound_enabled: bool) -> void:
	if _desk_light == null or not _lamp_on:
		return
	_restore_lamp_flicker()
	_lamp_flicker_duration = AtmosphereEventFx.pick_lamp_flicker_duration(_scheduler.get_rng())
	_lamp_flicker_seed = _scheduler.pick_next_seed()
	_lamp_flicker_elapsed = 0.0
	_lamp_flicker_active = true
	if sound_enabled and _audio_player != null:
		_audio_player.play_lamp_flicker_3d(_get_lamp_audio_world_pos(), 0.95)


func _apply_effective_lamp_lighting() -> void:
	var eff: float = (
		clampf(_lamp_switch_factor, 0.0, 1.0)
		* clampf(_lamp_flicker_factor, 0.0, 2.0)
		* clampf(_psych_lamp_override_factor, 0.0, 2.0)
	)
	var heat: float = clampf(_lamp_filament_heat, 0.0, 1.0)
	var eff_heat: float = clampf(heat * clampf(_psych_lamp_override_factor, 0.0, 2.0), 0.0, 1.0)
	var lit: bool = eff > 0.005
	var cold_off: bool = eff <= 0.0001 and heat <= 0.0001
	var blackbody_t: float = pow(eff_heat, 0.75) if eff_heat > 0.0001 else 0.0
	var ember_light: float = pow(eff_heat, 2.4) * 0.12 if (not lit and eff_heat > 0.005) else 0.0
	var light_eff: float = 0.0 if cold_off else maxf(eff, ember_light)
	var shade_eff: float = 0.0 if cold_off else maxf(eff, pow(eff_heat, 2.4) * 0.10 if eff_heat > 0.005 else 0.0)
	var glow_eff: float = 0.0 if cold_off else maxf(eff, pow(eff_heat, 1.8) * 0.42 if eff_heat > 0.005 else 0.0)
	if _desk_light != null:
		_desk_light.light_energy = _lamp_base_energy * light_eff
		var base_light_col: Color = _apoc_read_lamp_color if _lamp_on else WARM_LAMP_COLOR
		_desk_light.light_color = base_light_col if (eff_heat >= 0.999 or cold_off) else LAMP_FILAMENT_EMBER_COLOR.lerp(base_light_col, blackbody_t)
	if _lamp_light_cone_material != null:
		_lamp_light_cone_material.set_shader_parameter("flicker_multiplier", eff)
	if _lamp_light_cone_node != null:
		_lamp_light_cone_node.visible = lit
	if _desk_bounce_material != null:
		_desk_bounce_material.set_shader_parameter("lamp_flicker", eff)
	if _dust_material != null:
		_dust_material.set_shader_parameter("flicker_multiplier", eff)
	if _dust_multimesh_node != null:
		_dust_multimesh_node.visible = lit
	if _lamp_shade_outer_material != null:
		_lamp_shade_outer_material.emission_energy_multiplier = _lamp_shade_outer_base_emission_energy * shade_eff
	if _lamp_shade_inner_material != null:
		var shade_lit_t: float = clampf(shade_eff, 0.0, 1.0)
		var dim_scale: float = lerpf(0.22, 1.0, shade_lit_t)
		_lamp_shade_inner_material.albedo_color = Color(
			_lamp_shade_inner_base_albedo.r * dim_scale,
			_lamp_shade_inner_base_albedo.g * dim_scale,
			_lamp_shade_inner_base_albedo.b * dim_scale,
			_lamp_shade_inner_base_albedo.a
		)
		_lamp_shade_inner_material.emission_energy_multiplier = _lamp_shade_inner_base_emission_energy * shade_eff
	if _lamp_inner_glow_node != null:
		_lamp_inner_glow_node.visible = glow_eff > 0.005
	if _lamp_inner_glow_material != null:
		var inner_glow_col: Color = (
			_lamp_inner_glow_base_albedo
			if (eff_heat >= 0.999 or cold_off)
			else LAMP_FILAMENT_EMBER_COLOR.lerp(_lamp_inner_glow_base_albedo, blackbody_t)
		)
		_lamp_inner_glow_material.albedo_color = Color(
			inner_glow_col.r * glow_eff,
			inner_glow_col.g * glow_eff,
			inner_glow_col.b * glow_eff,
			_lamp_inner_glow_base_albedo.a
		)
		_lamp_inner_glow_material.emission = inner_glow_col
		_lamp_inner_glow_material.emission_energy_multiplier = _lamp_inner_glow_base_emission_energy * glow_eff
	if _bulb_material != null:
		var bulb_col: Color = (
			_bulb_base_albedo
			if (eff_heat >= 0.999 or cold_off)
			else LAMP_FILAMENT_EMBER_COLOR.lerp(_bulb_base_albedo, blackbody_t)
		)
		var bulb_glow: float = 0.0 if cold_off else maxf(eff, pow(eff_heat, 1.4) * 0.78 if eff_heat > 0.0001 else 0.0)
		var bulb_scale: float = maxf(bulb_glow, 0.08 if not _lamp_on else 0.0)
		_bulb_material.albedo_color = Color(
			bulb_col.r * bulb_scale,
			bulb_col.g * bulb_scale,
			bulb_col.b * bulb_scale,
			_bulb_base_albedo.a
		)
		if _bulb_base_emission_enabled:
			_bulb_material.emission = bulb_col
			_bulb_material.emission_energy_multiplier = _bulb_base_emission_energy * bulb_glow
	if _taygeta_rig != null:
		_taygeta_rig.set_lamp_factor(eff * clampf(_psych_taygeta_dim_factor, 0.0, 2.0))
	_sync_desk_page_lamp_bounce()
	_sync_desk_visual_shader_uniforms()
	_sync_desk_small_analytical_shadows()


func get_shader_uniform_sync_write_count() -> int:
	return _shader_uniform_sync_writes


func _compute_lamp_world_pos() -> Vector3:
	if _desk_light != null and is_instance_valid(_desk_light):
		return _desk_light.global_position if _desk_light.is_inside_tree() else _desk_light.position
	return Vector3(LAMP_POS_XZ.x - 0.34, 1.34, LAMP_POS_XZ.y + 0.34)


func _compute_book_bounce_world_pos() -> Vector3:
	if _desk_book_rig != null and is_instance_valid(_desk_book_rig):
		var base_pos: Vector3 = _desk_book_rig.global_position if _desk_book_rig.is_inside_tree() else _desk_book_rig.position
		return base_pos + Vector3(0.0, 0.05, 0.0)
	return DESK_BOOK_FLAT_POS + Vector3(0.0, 0.05, 0.0)


func _compute_desk_caster_book(is_book_open: bool) -> Dictionary:
	var is_loose_sheet: bool = (
		_desk_book_rig != null
		and is_instance_valid(_desk_book_rig)
		and _desk_book_rig.is_loose_sheet_mode()
	)
	if is_book_open and not _lectern_pulled:
		var book_pos: Vector3 = DESK_BOOK_FLAT_POS
		if _desk_book_rig != null and is_instance_valid(_desk_book_rig):
			book_pos = _desk_book_rig.position
		if is_loose_sheet:
			var sbox: Dictionary = _desk_book_rig.get_desk_shadow_box()
			return {
				"xz": Vector4(book_pos.x, book_pos.z, float(sbox["half_x"]), float(sbox["half_z"])),
				"height": float(sbox["height"]),
				"active": 1.0,
			}
		return {
			"xz": Vector4(book_pos.x, book_pos.z, 0.22, 0.15),
			"height": 0.055,
			"active": 1.0,
		}
	if _desk_lectern_root != null and is_instance_valid(_desk_lectern_root):
		var lec_pos: Vector3 = _desk_lectern_root.position
		var half_x: float = LECTERN_WIDTH * 0.5 if (not is_book_open or is_loose_sheet) else 0.23
		var half_z: float = LECTERN_DEPTH * 0.5 if (not is_book_open or is_loose_sheet) else 0.15
		var caster_h: float = 0.14 if not is_book_open else (0.145 if is_loose_sheet else 0.165)
		return {
			"xz": Vector4(lec_pos.x, lec_pos.z, half_x, half_z),
			"height": caster_h,
			"active": 1.0,
		}
	return {
		"xz": Vector4(DeskTactileMath.LECTERN_REST_XZ.x, DeskTactileMath.LECTERN_REST_XZ.y, LECTERN_WIDTH * 0.5, LECTERN_DEPTH * 0.5),
		"height": 0.0,
		"active": 0.0,
	}


func _compute_desk_caster_stack() -> Dictionary:
	if _recent_books_craft_entries.is_empty() or _recent_books_craft_root == null or not is_instance_valid(_recent_books_craft_root):
		return {
			"xz": Vector4(RECENT_BOOK_POS_XZ.x, RECENT_BOOK_POS_XZ.y, 0.103, 0.138),
			"height": 0.0,
			"active": 0.0,
		}
	var max_h: float = 0.0
	for entry: Dictionary in _recent_books_craft_entries:
		max_h = maxf(max_h, float(entry.get("y_max_local", 0.0)))
	var root_pos: Vector3 = _recent_books_craft_root.position
	return {
		"xz": Vector4(root_pos.x, root_pos.z, 0.103, 0.138),
		"height": maxf(max_h, 0.028),
		"active": 1.0,
	}


func _sync_desk_visual_shader_uniforms() -> void:
	var eff: float = (
		clampf(_lamp_switch_factor, 0.0, 1.0)
		* clampf(_lamp_flicker_factor, 0.0, 2.0)
		* clampf(_psych_lamp_override_factor, 0.0, 2.0)
	)
	var is_book_open: bool = (
		_book_anim_state.is_open_on_desk()
		or _book_anim_state.state == BookAnimationState.State.OPENING
		or _book_anim_state.state == BookAnimationState.State.READER_2D
	)
	var target_book_open: float = clampf(eff, 0.0, 1.0) if (is_book_open and eff > 0.005) else 0.0
	var lamp_pos: Vector3 = _compute_lamp_world_pos()
	var book_pos: Vector3 = _compute_book_bounce_world_pos()
	var book_caster: Dictionary = _compute_desk_caster_book(is_book_open)
	var stack_caster: Dictionary = _compute_desk_caster_stack()
	var book_caster_xz: Vector4 = book_caster["xz"] as Vector4
	var book_caster_h: float = float(book_caster["height"])
	var book_caster_active: float = float(book_caster["active"])
	var stack_caster_xz: Vector4 = stack_caster["xz"] as Vector4
	var stack_caster_h: float = float(stack_caster["height"])
	var stack_caster_active: float = float(stack_caster["active"])

	var lamp_pos_changed: bool = (not _shader_sync_initialized) or (lamp_pos.distance_squared_to(_last_synced_lamp_world_pos) > 0.000001)
	var book_pos_changed: bool = (not _shader_sync_initialized) or (book_pos.distance_squared_to(_last_synced_book_bounce_pos) > 0.000001)
	var book_open_changed: bool = (not _shader_sync_initialized) or (absf(target_book_open - _last_synced_book_open_factor) > 0.0005)
	var lamp_lit_changed: bool = (not _shader_sync_initialized) or (absf(eff - _last_synced_lamp_lit_factor) > 0.0005)
	var book_caster_changed: bool = (
		(not _shader_sync_initialized)
		or (book_caster_xz.distance_squared_to(_last_synced_book_caster_xz) > 0.000001)
		or (absf(book_caster_h - _last_synced_book_caster_height) > 0.0005)
		or (absf(book_caster_active - _last_synced_book_caster_active) > 0.0005)
	)
	var stack_caster_changed: bool = (
		(not _shader_sync_initialized)
		or (stack_caster_xz.distance_squared_to(_last_synced_stack_caster_xz) > 0.000001)
		or (absf(stack_caster_h - _last_synced_stack_caster_height) > 0.0005)
		or (absf(stack_caster_active - _last_synced_stack_caster_active) > 0.0005)
	)

	if not (lamp_pos_changed or book_pos_changed or book_open_changed or lamp_lit_changed or book_caster_changed or stack_caster_changed):
		return

	_shader_sync_initialized = true
	if lamp_pos_changed:
		_last_synced_lamp_world_pos = lamp_pos
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _lectern_bounce_material != null:
			_lectern_bounce_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _lamp_brass_fresnel_material != null:
			_lamp_brass_fresnel_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _lamp_metal_fresnel_material != null:
			_lamp_metal_fresnel_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _floor_shadow_material != null:
			_floor_shadow_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _desk_small_shadow_material != null:
			_desk_small_shadow_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _shelf_shadows_material != null:
			_shelf_shadows_material.set_shader_parameter("lamp_world_pos", lamp_pos)
		if _taygeta_rig != null:
			_taygeta_rig.set_lamp_world_pos(lamp_pos)
		_sync_desk_small_analytical_shadows()
		_shader_uniform_sync_writes += 1

	if book_pos_changed:
		_last_synced_book_bounce_pos = book_pos
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("book_bounce_pos", book_pos)
		if _lectern_bounce_material != null:
			_lectern_bounce_material.set_shader_parameter("book_bounce_pos", book_pos)
		_shader_uniform_sync_writes += 1

	if book_open_changed:
		_last_synced_book_open_factor = target_book_open
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("book_open_factor", target_book_open)
		if _lectern_bounce_material != null:
			_lectern_bounce_material.set_shader_parameter("book_open_factor", target_book_open)
		_shader_uniform_sync_writes += 1

	if lamp_lit_changed:
		_last_synced_lamp_lit_factor = eff
		var eff_clamped: float = clampf(eff, 0.0, 1.0)
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("lamp_lit_factor", eff)
		if _lectern_bounce_material != null:
			_lectern_bounce_material.set_shader_parameter("lamp_lit_factor", eff)
			_lectern_bounce_material.set_shader_parameter("lamp_flicker", eff)
		if _lamp_brass_fresnel_material != null:
			_lamp_brass_fresnel_material.set_shader_parameter("lamp_lit_factor", eff)
		if _lamp_metal_fresnel_material != null:
			_lamp_metal_fresnel_material.set_shader_parameter("lamp_lit_factor", eff)
		if _floor_shadow_material != null:
			_floor_shadow_material.set_shader_parameter("lamp_lit_factor", eff_clamped)
		if _desk_small_shadow_material != null:
			_desk_small_shadow_material.set_shader_parameter("lamp_lit_factor", eff_clamped)
		if _shelf_shadows_material != null:
			_shelf_shadows_material.set_shader_parameter("lamp_lit_factor", eff_clamped)
		_shader_uniform_sync_writes += 1

	if book_caster_changed:
		_last_synced_book_caster_xz = book_caster_xz
		_last_synced_book_caster_height = book_caster_h
		_last_synced_book_caster_active = book_caster_active
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("desk_caster_book_xz", book_caster_xz)
			_desk_bounce_material.set_shader_parameter("desk_caster_book_height", book_caster_h)
			_desk_bounce_material.set_shader_parameter("desk_caster_book_active", book_caster_active)
		_shader_uniform_sync_writes += 1

	if stack_caster_changed:
		_last_synced_stack_caster_xz = stack_caster_xz
		_last_synced_stack_caster_height = stack_caster_h
		_last_synced_stack_caster_active = stack_caster_active
		if _desk_bounce_material != null:
			_desk_bounce_material.set_shader_parameter("desk_caster_stack_xz", stack_caster_xz)
			_desk_bounce_material.set_shader_parameter("desk_caster_stack_height", stack_caster_h)
			_desk_bounce_material.set_shader_parameter("desk_caster_stack_active", stack_caster_active)
		_shader_uniform_sync_writes += 1


func _sync_desk_page_lamp_bounce() -> void:
	if _desk_book_rig == null:
		return
	var eff: float = (
		clampf(_lamp_switch_factor, 0.0, 1.0)
		* clampf(_lamp_flicker_factor, 0.0, 2.0)
		* clampf(_psych_lamp_override_factor, 0.0, 2.0)
	)
	if eff <= 0.001:
		_desk_book_rig.set_page_lamp_bounce(0.0)
		return
	var base_bounce: float = PAGE_LAMP_BOUNCE_LECTERN if _lectern_pulled else PAGE_LAMP_BOUNCE_FLAT
	_desk_book_rig.set_page_lamp_bounce(eff * base_bounce)


func _apply_lamp_flicker_factor(factor: float) -> void:
	_lamp_flicker_factor = clampf(factor, 0.0, 2.0)
	_apply_effective_lamp_lighting()


func _restore_lamp_flicker() -> void:
	_lamp_flicker_active = false
	_lamp_flicker_elapsed = 0.0
	_lamp_flicker_duration = 0.0
	_lamp_flicker_seed = 0
	_lamp_flicker_factor = 1.0
	_apply_effective_lamp_lighting()


func get_zoom_factor() -> float:
	var base_fov: float = _get_base_fov_deg()
	var cur_fov: float = _camera.fov if _camera != null else base_fov
	return DeskTactileMath.compute_zoom_magnification(base_fov, cur_fov)


func get_zoom_level() -> float:
	return _current_zoom_level


func set_scroll_zoom_level(level: float) -> void:
	_scroll_zoom_level = clampf(level, DeskTactileMath.MIN_ZOOM_LEVEL, DeskTactileMath.MAX_ZOOM_LEVEL)


func _get_base_fov_deg() -> float:
	if _user_settings != null:
		return _user_settings.fov_deg
	return 58.0


func _apply_camera_zoom_fov() -> void:
	var base_fov: float = _get_base_fov_deg()
	var fov_offset: float = _psych_camera_fov_offset + _apoc_read_fov_offset
	var target_min_fov: float = DeskTactileMath.compute_target_min_fov_deg(
		base_fov,
		ZOOM_MAX_MAGNIFICATION,
		ZOOM_SAFE_MIN_FOV_DEG
	)
	var zoom_fov: float = DeskTactileMath.compute_zoom_fov(base_fov, _current_zoom_level, target_min_fov)
	var final_fov: float = clampf(
		zoom_fov + fov_offset,
		ZOOM_EFFECTIVE_MIN_FOV_DEG,
		90.0
	)
	if _camera != null and (absf(final_fov - _last_applied_camera_fov) > 0.0005 or absf(_camera.fov - final_fov) > 0.0005):
		_camera.fov = final_fov
		_last_applied_camera_fov = final_fov
	_last_applied_zoom_level = _current_zoom_level
	_last_applied_base_fov = base_fov
	_last_applied_fov_offset = fov_offset
	var mag: float = DeskTactileMath.compute_zoom_magnification(base_fov, zoom_fov)
	if absf(mag - _last_hud_zoom_mag) > 0.02 or (mag <= 1.05 and _last_hud_zoom_mag > 1.05):
		_last_hud_zoom_mag = mag
		if _hud != null:
			_hud.set_zoom_magnification(mag)


func _update_optical_zoom(delta: float) -> void:
	var hold_active: bool = (
		not _is_modal_open()
		and not _is_text_input_focused()
		and (_hold_zoom_key_active or (_mouse_captured and _hold_zoom_rmb_active))
	)
	var target_zoom: float = DeskTactileMath.resolve_target_zoom(
		_scroll_zoom_level,
		hold_active,
		ZOOM_HOLD_TARGET
	)
	if not is_equal_approx(_current_zoom_level, target_zoom):
		var weight: float = DeskTactileMath.compute_exp_damp_alpha(ZOOM_SMOOTH_SPEED, delta)
		_current_zoom_level = lerpf(_current_zoom_level, target_zoom, weight)
		if absf(_current_zoom_level - target_zoom) < 0.001:
			_current_zoom_level = target_zoom
	var base_fov: float = _get_base_fov_deg()
	var fov_offset: float = _psych_camera_fov_offset + _apoc_read_fov_offset
	if (
		_last_applied_camera_fov < 0.0
		or not is_equal_approx(_current_zoom_level, _last_applied_zoom_level)
		or not is_equal_approx(base_fov, _last_applied_base_fov)
		or not is_equal_approx(fov_offset, _last_applied_fov_offset)
	):
		_apply_camera_zoom_fov()
	if _book_anim_state.is_open_on_desk() and _active_apocryphal_book_id.is_empty() and not _is_modal_open() and not _preview_showing_shelf_hover:
		if not _desk_preview_hidden_by_zoom and _current_zoom_level > DESK_PREVIEW_HIDE_ZOOM_THRESHOLD:
			_desk_preview_hidden_by_zoom = true
			if _preview_panel != null:
				_preview_panel.hide_preview(true)
		elif _desk_preview_hidden_by_zoom and _current_zoom_level < DESK_PREVIEW_SHOW_ZOOM_THRESHOLD:
			_desk_preview_hidden_by_zoom = false
			_show_desk_book_preview(_refresh_desk_postits(false))


func _pulse_dust_turbulence(strength: float) -> void:
	_dust_turbulence_impulse = clampf(maxf(_dust_turbulence_impulse, strength), 0.0, 2.0)
	if _dust_material != null:
		_dust_material.set_shader_parameter("turbulence_impulse", _dust_turbulence_impulse)


func _update_dust_turbulence(delta: float) -> void:
	if _dust_turbulence_impulse <= 0.0:
		return
	_dust_turbulence_impulse = move_toward(_dust_turbulence_impulse, 0.0, maxf(delta, 0.0) * DUST_TURBULENCE_DECAY_SPEED)
	if _dust_material != null:
		_dust_material.set_shader_parameter("turbulence_impulse", _dust_turbulence_impulse)


func _update_camera_micro_physics(delta: float) -> void:
	if _camera_micro_physics == null:
		return
	var yaw_delta: float = _current_yaw - _prev_camera_yaw
	_prev_camera_yaw = _current_yaw
	var modal_open: bool = _is_modal_open()
	var effective_speed: float = 0.0 if (modal_open or _is_text_input_focused()) else _last_planar_speed
	var mp: Dictionary = _camera_micro_physics.step(
		delta,
		effective_speed,
		WALK_SPEED,
		true,
		0.0 if modal_open else yaw_delta,
		_current_zoom_level
	)
	if _camera != null:
		_camera.position = mp.get("camera_offset", Vector3.ZERO) as Vector3
		_camera.rotation = Vector3(0.0, 0.0, float(mp.get("camera_roll_rad", 0.0)) + _psych_camera_roll_rad + _apoc_read_roll_rad)
	if _hand_book_pivot != null:
		_hand_book_pivot.position = HAND_BOOK_BASE_POS + (mp.get("hand_sway_offset", Vector3.ZERO) as Vector3)
	if (
		bool(mp.get("footstep_triggered", false))
		and not modal_open
		and _audio_player != null
		and _user_settings != null
		and _user_settings.footsteps_enabled
		and _player_body != null
	):
		var step_pos: Vector3 = _player_body.global_position if _player_body.is_inside_tree() else _player_body.position
		_audio_player.play_footstep_3d(step_pos, int(mp.get("step_index", 0)))


func _sync_atmosphere_overlay_intensity() -> void:
	if _atmosphere_overlay == null:
		return
	var user_grain: float = _user_settings.grain_intensity if _user_settings != null else 1.0
	var modal_scale: float = 0.0 if _is_modal_open() else 1.0
	var effective: float = clampf(user_grain * _mood_vignette_scale * modal_scale, 0.0, 1.2)
	if absf(effective - _last_applied_overlay_intensity) <= 0.0005:
		return
	_last_applied_overlay_intensity = effective
	_atmosphere_overlay.set_grain_vignette_enabled(user_grain > 0.001)
	_atmosphere_overlay.set_intensity_scale(effective)


func _get_safe_camera_world_pos() -> Vector3:
	if _camera != null and is_instance_valid(_camera):
		if _camera.is_inside_tree():
			return _camera.global_position
		var cam_pos: Vector3 = _camera.position
		if _camera_pivot != null and is_instance_valid(_camera_pivot):
			cam_pos += _camera_pivot.position
		if _player_body != null and is_instance_valid(_player_body):
			cam_pos += _player_body.position
		return cam_pos
	return PLAYER_START_POS + Vector3(0.0, PLAYER_EYE_HEIGHT, 0.0)


func _get_safe_camera_world_basis() -> Basis:
	if _camera != null and is_instance_valid(_camera):
		if _camera.is_inside_tree():
			return _camera.global_transform.basis
		var basis: Basis = Basis.IDENTITY
		if _camera_pivot != null and is_instance_valid(_camera_pivot):
			basis = Basis.from_euler(_camera_pivot.rotation)
		return basis * Basis.from_euler(_camera.rotation)
	return Basis.from_euler(Vector3(CAMERA_INITIAL_PITCH_RAD, 0.0, 0.0))


func _get_safe_node_world_pos(node: Node3D) -> Vector3:
	if node == null or not is_instance_valid(node):
		return Vector3.ZERO
	if node.is_inside_tree():
		return node.global_position
	return node.position


func _is_taygeta_active() -> bool:
	if _taygeta_rig == null or not is_instance_valid(_taygeta_rig):
		return false
	return _taygeta_rig.get_current_tier() >= 1 and _taygeta_rig.is_emerged()


func _update_behavioral_telemetry(delta: float) -> void:
	if _is_modal_open():
		return
	var safe_delta: float = maxf(delta, 0.0)
	if _last_planar_speed > 0.15:
		_idle_elapsed_sec = 0.0
	else:
		_idle_elapsed_sec += safe_delta
	if _lamp_on:
		_lamp_off_elapsed_sec = 0.0
	else:
		_lamp_off_elapsed_sec += safe_delta


func _update_psychological_context(include_shelf_scans: bool) -> Dictionary:
	var modal_open: bool = _is_modal_open()
	var events_enabled: bool = _scheduler.is_enabled()
	var sound_enabled: bool = _audio_player != null and not _audio_player.is_muted()
	var shelf_count: int = _active_shelves.size()
	var has_shelves: bool = _has_live_shelves()
	var has_fall_cand: bool = false
	var has_nudge_cand: bool = false
	if include_shelf_scans and has_shelves:
		has_fall_cand = _has_any_fall_candidate()
		var nudge_candidates: Array[Dictionary] = _collect_nudge_candidates()
		has_nudge_cand = _has_out_of_view_nudge_candidate(nudge_candidates)
	var taygeta_tier: int = get_current_architecture_tier()
	var taygeta_active: bool = _is_taygeta_active()
	var cam_fwd: Vector3 = -_get_safe_camera_world_basis().z
	var looking_up: bool = cam_fwd.y > 0.28

	_psych_context_cache["events_enabled"] = events_enabled
	_psych_context_cache["sound_enabled"] = sound_enabled
	_psych_context_cache["modal_open"] = modal_open
	_psych_context_cache["lamp_on"] = _lamp_on
	_psych_context_cache["lamp_off"] = not _lamp_on
	_psych_context_cache["lamp_off_sec"] = _lamp_off_elapsed_sec
	_psych_context_cache["has_shelves"] = has_shelves
	_psych_context_cache["shelf_count"] = shelf_count
	_psych_context_cache["active_shelf_count"] = shelf_count
	_psych_context_cache["has_fall_candidate"] = has_fall_cand
	_psych_context_cache["has_fall_candidates"] = has_fall_cand
	_psych_context_cache["has_nudge_candidate"] = has_nudge_cand
	_psych_context_cache["taygeta_active"] = taygeta_active
	_psych_context_cache["taygeta_tier"] = taygeta_tier
	_psych_context_cache["zooming"] = _current_zoom_level > 0.08
	_psych_context_cache["desk_book_open"] = _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
	_psych_context_cache["has_postits"] = not _postit_pads.is_empty()
	_psych_context_cache["lectern_pulled"] = _lectern_pulled
	_psych_context_cache["idle_sec"] = _idle_elapsed_sec
	_psych_context_cache["walking"] = _last_planar_speed > 0.15
	_psych_context_cache["looking_up"] = looking_up
	return _psych_context_cache


func _build_psychological_context() -> Dictionary:
	return _update_psychological_context(true).duplicate(true)


func get_psychological_context_snapshot() -> Dictionary:
	return _build_psychological_context()


func get_last_triggered_psychological_event_id() -> String:
	return _last_psych_event_id


func get_psychological_tension() -> float:
	return _scheduler.get_tension()


func get_active_psychological_transients() -> Dictionary:
	return {
		"fog_scale": _psych_fog_scale * _apoc_read_fog_scale,
		"camera_roll_rad": _psych_camera_roll_rad + _apoc_read_roll_rad,
		"camera_fov_offset": _psych_camera_fov_offset + _apoc_read_fov_offset,
		"dust_time_scale": _get_effective_dust_time_scale(),
		"lamp_override_factor": _psych_lamp_override_factor,
		"taygeta_dim_factor": _psych_taygeta_dim_factor,
	}


func _get_effective_dust_time_scale() -> float:
	if not _active_apocrypha_reading_profile.is_empty() and not is_equal_approx(_apoc_read_dust_time_scale, 1.0):
		if _psych_dust_scale_remaining > 0.0:
			return minf(_psych_dust_time_scale, _apoc_read_dust_time_scale)
		return _apoc_read_dust_time_scale
	return _psych_dust_time_scale


func trigger_psychological_event_by_id(event_id: String) -> bool:
	var event_def: Dictionary = PsychologicalEventCatalog.get_event_by_id(event_id)
	if event_def.is_empty():
		return false
	if not event_def.has("seed"):
		event_def["seed"] = _scheduler.pick_next_seed()
	if not event_def.has("tension_at_trigger"):
		event_def["tension_at_trigger"] = _scheduler.get_tension()
	if not event_def.has("effective_intensity"):
		event_def["effective_intensity"] = int(event_def.get("intensity", 1))
	_execute_psychological_event(event_def)
	return true


func _start_psych_lamp_override(mode: String, duration_sec: float, magnitude: float) -> void:
	_psych_lamp_mode = mode
	_psych_lamp_elapsed = 0.0
	_psych_lamp_duration = maxf(duration_sec, 0.15)
	_psych_lamp_magnitude = clampf(magnitude, 0.0, 1.0)
	if mode == "blackout_blink":
		_psych_lamp_override_factor = 0.02
	elif mode == "lean_dim":
		_psych_lamp_override_factor = clampf(1.0 - _psych_lamp_magnitude * 0.45, 0.42, 1.0)
		_lamp_lean_target_rot = Vector3(
			LAMP_LEAN_MAX_PITCH_RAD * _psych_lamp_magnitude,
			0.0,
			LAMP_LEAN_MAX_ROLL_RAD * _psych_lamp_magnitude
		)
		_lamp_lean_current_rot = _lamp_lean_target_rot * 0.35
		if _lamp_lean_pivot != null and is_instance_valid(_lamp_lean_pivot):
			_lamp_lean_pivot.rotation = _lamp_lean_current_rot
	else:
		_psych_lamp_override_factor = clampf(1.0 - _psych_lamp_magnitude * 0.28, 0.55, 1.0)
	_apply_effective_lamp_lighting()


func _trigger_psych_fog_scale(target_scale: float, duration_sec: float) -> void:
	_psych_fog_target_scale = clampf(target_scale, 0.45, 2.2)
	_psych_fog_scale = _psych_fog_target_scale
	_psych_fog_remaining = maxf(duration_sec, 0.2)
	_apply_environment_atmosphere()


func _trigger_psych_camera_offset(fov_deg_offset: float, roll_rad: float, duration_sec: float) -> void:
	_psych_camera_fov_target = clampf(fov_deg_offset, -4.5, 4.5)
	_psych_camera_fov_offset = _psych_camera_fov_target
	_psych_camera_roll_target = clampf(roll_rad, -deg_to_rad(1.4), deg_to_rad(1.4))
	_psych_camera_roll_rad = _psych_camera_roll_target
	_psych_camera_remaining = maxf(duration_sec, 0.2)
	_apply_camera_zoom_fov()
	if _camera != null:
		_camera.rotation = Vector3(0.0, 0.0, _camera.rotation.z + _psych_camera_roll_rad)


func _trigger_psych_dust_time_scale(scale: float, duration_sec: float) -> void:
	_psych_dust_scale_target = clampf(scale, -1.5, 2.0)
	_psych_dust_time_scale = _psych_dust_scale_target
	_psych_dust_scale_remaining = maxf(duration_sec, 0.2)


func _trigger_psych_taygeta_dim(target_factor: float, duration_sec: float) -> void:
	_psych_taygeta_dim_target = clampf(target_factor, 0.25, 1.0)
	_psych_taygeta_dim_factor = _psych_taygeta_dim_target
	_psych_taygeta_dim_remaining = maxf(duration_sec, 0.2)
	_apply_effective_lamp_lighting()


func _trigger_psych_phantom_rain(intensity: float, duration_sec: float) -> void:
	if _audio_player == null:
		return
	if not _psych_rain_override_active:
		_psych_rain_restore_intensity = _audio_player.get_rain_intensity()
	_psych_rain_override_active = true
	_psych_rain_override_remaining = maxf(duration_sec, 0.5)
	_audio_player.set_rain_intensity(clampf(maxf(_psych_rain_restore_intensity, intensity), 0.0, 0.85))


func _reset_psychological_transients() -> void:
	var lamp_changed: bool = (not is_equal_approx(_psych_lamp_override_factor, 1.0) or not _psych_lamp_mode.is_empty())
	var taygeta_changed: bool = not is_equal_approx(_psych_taygeta_dim_factor, 1.0)
	_psych_lamp_override_factor = 1.0
	_psych_lamp_mode = ""
	_psych_lamp_elapsed = 0.0
	_psych_lamp_duration = 0.0
	_psych_lamp_magnitude = 0.0
	_lamp_lean_target_rot = Vector3.ZERO
	_lamp_lean_current_rot = Vector3.ZERO
	if _lamp_lean_pivot != null and is_instance_valid(_lamp_lean_pivot):
		_lamp_lean_pivot.rotation = Vector3.ZERO
	_psych_taygeta_dim_factor = 1.0
	_psych_taygeta_dim_target = 1.0
	_psych_taygeta_dim_remaining = 0.0
	if lamp_changed or taygeta_changed:
		_apply_effective_lamp_lighting()

	var fog_changed: bool = not is_equal_approx(_psych_fog_scale, 1.0)
	_psych_fog_scale = 1.0
	_psych_fog_target_scale = 1.0
	_psych_fog_remaining = 0.0
	if fog_changed:
		_apply_environment_atmosphere()

	var cam_changed: bool = (
		not is_equal_approx(_psych_camera_fov_offset, 0.0)
		or not is_equal_approx(_psych_camera_roll_rad, 0.0)
	)
	_psych_camera_fov_offset = 0.0
	_psych_camera_fov_target = 0.0
	_psych_camera_roll_rad = 0.0
	_psych_camera_roll_target = 0.0
	_psych_camera_remaining = 0.0
	if cam_changed:
		_apply_camera_zoom_fov()
		if _camera != null:
			_camera.rotation = Vector3(0.0, 0.0, 0.0)

	_psych_dust_time_scale = 1.0
	_psych_dust_scale_target = 1.0
	_psych_dust_scale_remaining = 0.0
	if _desk_clock_rig != null and is_instance_valid(_desk_clock_rig):
		_desk_clock_rig.set_time_frozen(false)

	if _psych_rain_override_active:
		_psych_rain_override_active = false
		_psych_rain_override_remaining = 0.0
		if _audio_player != null:
			_audio_player.set_rain_intensity(_psych_rain_restore_intensity)

	if not _psych_postit_curl_color.is_empty():
		_restore_psych_postit_curl()
	if _psych_lectern_creep_remaining > 0.0 or not _psych_lectern_creep_offset.is_zero_approx():
		_restore_psych_lectern_creep()

	_psych_watcher_zoom_vanish = false
	_clear_apocrypha_reading_modulation()
	if _atmosphere_overlay != null:
		_atmosphere_overlay.clear_visual_pulses()
	if _hud != null:
		_hud.clear_psychological_glitches()


func _restore_psych_postit_curl() -> void:
	var color_key: String = _psych_postit_curl_color
	_psych_postit_curl_color = ""
	_psych_postit_curl_remaining = 0.0
	if color_key.is_empty() or _dragging_postit_color == color_key:
		return
	var pad_var: Variant = _postit_pads.get(color_key, null)
	if pad_var is StaticBody3D and is_instance_valid(pad_var):
		var pad: StaticBody3D = pad_var as StaticBody3D
		var base_y: float = float(pad.get_meta("base_y", pad.position.y))
		var base_yaw: float = float(pad.get_meta("base_yaw", pad.rotation.y))
		pad.position.y = base_y + (POSTIT_PAD_HOVER_LIFT_Y if _hovered_postit_color == color_key else 0.0)
		pad.rotation = Vector3(0.0, base_yaw, 0.0)
		_sync_desk_small_analytical_shadows()


func _restore_psych_lectern_creep() -> void:
	_psych_lectern_creep_offset = Vector3.ZERO
	_psych_lectern_creep_remaining = 0.0
	if _desk_lectern_root != null and is_instance_valid(_desk_lectern_root) and (_lectern_tween == null or not _lectern_tween.is_valid()):
		_desk_lectern_root.transform = DeskTactileMath.compute_lectern_pose(_lectern_pulled, DESK_SURFACE_Y)
		_sync_lectern_contact_shadow()


func _step_psychological_transients(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)
	if safe_delta <= 0.0:
		return

	var needs_lamp_refresh: bool = false

	# 1. Abajur transitório
	if not _psych_lamp_mode.is_empty():
		_psych_lamp_elapsed += safe_delta
		if _psych_lamp_elapsed >= _psych_lamp_duration:
			_psych_lamp_mode = ""
			_psych_lamp_elapsed = 0.0
			_psych_lamp_duration = 0.0
			_psych_lamp_override_factor = 1.0
			needs_lamp_refresh = true
		elif _psych_lamp_mode == "blackout_blink":
			var p: float = clampf(_psych_lamp_elapsed / maxf(_psych_lamp_duration, 0.05), 0.0, 1.0)
			_psych_lamp_override_factor = 0.02 if p < 0.72 else lerpf(0.02, 1.0, (p - 0.72) / 0.28)
			needs_lamp_refresh = true
		elif _psych_lamp_mode == "lean_dim":
			var p_lean: float = clampf(_psych_lamp_elapsed / maxf(_psych_lamp_duration, 0.05), 0.0, 1.0)
			_psych_lamp_override_factor = lerpf(1.0 - _psych_lamp_magnitude * 0.45, 1.0, p_lean)
			var lean_wave: float = sin(p_lean * PI)
			_lamp_lean_current_rot = _lamp_lean_target_rot * lean_wave
			if _lamp_lean_pivot != null and is_instance_valid(_lamp_lean_pivot):
				_lamp_lean_pivot.rotation = _lamp_lean_current_rot
			needs_lamp_refresh = true
		else:
			var p_br: float = clampf(_psych_lamp_elapsed / maxf(_psych_lamp_duration, 0.05), 0.0, 1.0)
			var wave: float = sin(p_br * PI)
			_psych_lamp_override_factor = clampf(1.0 - wave * _psych_lamp_magnitude * 0.30, 0.50, 1.0)
			needs_lamp_refresh = true

	if _psych_lamp_mode != "lean_dim" and (not _lamp_lean_current_rot.is_zero_approx() or not _lamp_lean_target_rot.is_zero_approx()):
		_lamp_lean_target_rot = Vector3.ZERO
		_lamp_lean_current_rot = _lamp_lean_current_rot.move_toward(Vector3.ZERO, safe_delta * deg_to_rad(8.0))
		if _lamp_lean_pivot != null and is_instance_valid(_lamp_lean_pivot):
			_lamp_lean_pivot.rotation = _lamp_lean_current_rot

	# 2. Dimming transitório das galerias de Taygeta
	if _psych_taygeta_dim_remaining > 0.0:
		_psych_taygeta_dim_remaining = maxf(_psych_taygeta_dim_remaining - safe_delta, 0.0)
		if _psych_taygeta_dim_remaining <= 0.0:
			_psych_taygeta_dim_target = 1.0
	if not is_equal_approx(_psych_taygeta_dim_factor, _psych_taygeta_dim_target):
		_psych_taygeta_dim_factor = move_toward(_psych_taygeta_dim_factor, _psych_taygeta_dim_target, safe_delta * 1.4)
		needs_lamp_refresh = true
	if needs_lamp_refresh:
		_apply_effective_lamp_lighting()

	# 3. Névoa transitória
	if _psych_fog_remaining > 0.0:
		_psych_fog_remaining = maxf(_psych_fog_remaining - safe_delta, 0.0)
		if _psych_fog_remaining <= 0.0:
			_psych_fog_target_scale = 1.0
	if not is_equal_approx(_psych_fog_scale, _psych_fog_target_scale):
		_psych_fog_scale = move_toward(_psych_fog_scale, _psych_fog_target_scale, safe_delta * 1.35)
		_apply_environment_atmosphere()

	# 4. Micro-vertigem de câmera (FOV + roll)
	if _psych_camera_remaining > 0.0:
		_psych_camera_remaining = maxf(_psych_camera_remaining - safe_delta, 0.0)
		if _psych_camera_remaining <= 0.0:
			_psych_camera_fov_target = 0.0
			_psych_camera_roll_target = 0.0
	var cam_dirty: bool = false
	if not is_equal_approx(_psych_camera_fov_offset, _psych_camera_fov_target):
		_psych_camera_fov_offset = move_toward(_psych_camera_fov_offset, _psych_camera_fov_target, safe_delta * 5.2)
		cam_dirty = true
	if not is_equal_approx(_psych_camera_roll_rad, _psych_camera_roll_target):
		_psych_camera_roll_rad = move_toward(_psych_camera_roll_rad, _psych_camera_roll_target, safe_delta * deg_to_rad(2.2))
		cam_dirty = true
	_step_apocrypha_reading_modulation(safe_delta)

	if cam_dirty:
		_apply_camera_zoom_fov()
		if _camera != null and (_camera_micro_physics == null or not is_inside_tree()):
			_camera.rotation = Vector3(0.0, 0.0, _psych_camera_roll_rad + _apoc_read_roll_rad)

	# 5. Poeira GPU controlada por dust_time
	if _psych_dust_scale_remaining > 0.0:
		_psych_dust_scale_remaining = maxf(_psych_dust_scale_remaining - safe_delta, 0.0)
		if _psych_dust_scale_remaining <= 0.0:
			_psych_dust_scale_target = 1.0
	if not is_equal_approx(_psych_dust_time_scale, _psych_dust_scale_target):
		_psych_dust_time_scale = move_toward(_psych_dust_time_scale, _psych_dust_scale_target, safe_delta * 2.2)
	if _desk_clock_rig != null and is_instance_valid(_desk_clock_rig):
		_desk_clock_rig.set_time_frozen(_get_effective_dust_time_scale() <= 0.05)
	var dust_visible: bool = (
		_dust_multimesh_node != null
		and (
			_dust_multimesh_node.is_visible_in_tree()
			if _dust_multimesh_node.is_inside_tree()
			else (_dust_multimesh_node.visible and not _in_menger_noclip and (_desk_root == null or _desk_root.visible))
		)
	)
	if dust_visible:
		_psych_dust_time += safe_delta * _get_effective_dust_time_scale()
		if _dust_material != null:
			_dust_material.set_shader_parameter("dust_time", _psych_dust_time)

	# 6. Chuva fantasma temporária
	if _psych_rain_override_active:
		_psych_rain_override_remaining -= safe_delta
		if _psych_rain_override_remaining <= 0.0:
			_psych_rain_override_active = false
			_psych_rain_override_remaining = 0.0
			if _audio_player != null:
				_audio_player.set_rain_intensity(_psych_rain_restore_intensity)

	# 7. Curl temporário de bloquinho e micro-creep do atril
	if _psych_postit_curl_remaining > 0.0:
		_psych_postit_curl_remaining -= safe_delta
		if _psych_postit_curl_remaining <= 0.0:
			_restore_psych_postit_curl()
	if _psych_lectern_creep_remaining > 0.0:
		_psych_lectern_creep_remaining -= safe_delta
		if _psych_lectern_creep_remaining <= 0.0:
			_restore_psych_lectern_creep()

	# Em testes headless fora da SceneTree, avança overlay e HUD manualmente para convergência determinística
	if _atmosphere_overlay != null and not _atmosphere_overlay.is_inside_tree():
		_atmosphere_overlay.step_visual_pulses(safe_delta)
	if _hud != null and not _hud.is_inside_tree():
		_hud.step_psychological_glitches(safe_delta)


func _compute_psychological_sfx_position(ev_id: String, channel: String, ev_seed: int) -> Vector3:
	var cam_pos: Vector3 = _get_safe_camera_world_pos()
	var cam_basis: Basis = _get_safe_camera_world_basis()
	var side_sign: float = -1.0 if (ev_seed & 1) == 0 else 1.0
	if ev_id == "phono_knock_under_desk":
		return Vector3(0.0, DESK_SURFACE_Y - 0.36, 0.0)
	if ev_id == "phono_close_ear_exhale" or ev_id == "scopo_behind_breath" or ev_id == "scopo_silent_neck_chill":
		return cam_pos + cam_basis.x * (side_sign * 0.65) + cam_basis.z * 0.75
	if channel == "taygeta":
		return Vector3(side_sign * 3.5, 16.0 + float(posmod(ev_seed, 9)), -4.0)
	if channel == "desk":
		return Vector3(side_sign * 0.32, DESK_SURFACE_Y + 0.10, 0.04)
	if channel == "lamp":
		return _get_lamp_audio_world_pos()
	if channel == "shelf" or channel == "watcher":
		return cam_pos + cam_basis.x * (side_sign * 5.2) - cam_basis.z * 4.5
	if ev_id == "mega_distant_vault_hum" or ev_id == "mega_pendulum_void_echo" or ev_id == "mega_infinite_bell_toll" or ev_id == "chrono_midnight_bell_loop":
		return cam_pos + cam_basis.x * (side_sign * 6.5) - cam_basis.z * 9.0 + Vector3(0.0, 5.0, 0.0)
	return cam_pos + cam_basis.x * (side_sign * 3.2) + cam_basis.z * 2.8


func _execute_psychological_event(event_def: Dictionary) -> void:
	if event_def.is_empty():
		return
	var ev_id: String = str(event_def.get("id", "")).strip_edges()
	var channel: String = str(event_def.get("channel", "")).strip_edges().to_lower()
	var intensity: int = clampi(int(event_def.get("intensity", 1)), 1, 3)
	var ev_seed: int = int(event_def.get("seed", 0))
	var side_sign: float = -1.0 if (ev_seed & 1) == 0 else 1.0
	var params: Dictionary = event_def.get("params", {}) as Dictionary
	var duration_sec: float = maxf(float(params.get("duration_sec", 1.5)), 0.15)
	var magnitude: float = clampf(float(params.get("magnitude", 0.45)), 0.05, 1.0)
	var legacy_type: String = str(params.get("legacy_type", ""))
	var sound_enabled: bool = _audio_player != null and not _audio_player.is_muted()

	_last_psych_event_id = ev_id

	# 1. Parâmetros secundários universais
	var overlay_effect: String = str(params.get("overlay_effect", "")).strip_edges().to_lower()
	if not overlay_effect.is_empty() and _atmosphere_overlay != null:
		_atmosphere_overlay.trigger_visual_pulse(
			overlay_effect,
			clampf(magnitude * 0.85, 0.18, 0.95),
			duration_sec
		)

	var duck_sec: float = float(params.get("duck_ambient_sec", 0.0))
	if duck_sec > 0.0 and _audio_player != null:
		_audio_player.duck_ambient(duck_sec, 0.0)

	if params.has("dust_time_scale"):
		_trigger_psych_dust_time_scale(float(params["dust_time_scale"]), duration_sec)

	var text_pool_var: Variant = params.get("text_pool", null)
	if text_pool_var is Array and _hud != null:
		var pool: Array = text_pool_var as Array
		if not pool.is_empty():
			var idx: int = posmod(ev_seed, pool.size())
			var whisper_key: String = "whisper.%s.%d" % [ev_id, idx]
			var phrase: String = Localization.t(whisper_key)
			if phrase == whisper_key:
				phrase = str(pool[idx])
			if ev_id == "cog_false_save_timestamp" and _scheduler.is_dread_enabled():
				var clock_phrase: String = ArchivalDreadState.resolve_false_save_timestamp_text(
					_scheduler.get_dread_stage(),
					Time.get_time_dict_from_system()
				)
				if not clock_phrase.is_empty():
					phrase = clock_phrase
			_hud.trigger_subliminal_whisper(phrase, duration_sec)

	var sfx_cue: String = str(params.get("sfx_cue", "")).strip_edges().to_lower()
	if not sfx_cue.is_empty() and sound_enabled and ev_id != "phono_distant_rustle":
		if sfx_cue == "heartbeat":
			_audio_player.play_psychological_sfx_2d(sfx_cue, clampf(0.55 + magnitude * 0.50, 0.35, 1.15))
		else:
			var sfx_pos: Vector3 = _compute_psychological_sfx_position(ev_id, channel, ev_seed)
			_audio_player.play_psychological_sfx_3d(sfx_cue, sfx_pos, clampf(0.55 + magnitude * 0.45, 0.35, 1.10))

	# 2. Dispatch específico dos 10 canais
	if channel == "lamp":
		if ev_id == "nycto_blackout_blink":
			_start_psych_lamp_override("blackout_blink", clampf(duration_sec * 0.16, 0.18, 0.35), magnitude)
			if sound_enabled:
				_audio_player.play_lamp_power_cut_3d(_get_lamp_audio_world_pos(), true)
		elif ev_id == "nycto_cold_halo_flash":
			_start_psych_lamp_override("breathe", duration_sec, magnitude)
			if sound_enabled:
				_audio_player.play_lamp_power_cut_3d(_get_lamp_audio_world_pos(), false)
		elif ev_id == "nycto_amber_chill_shift":
			_start_psych_lamp_override("breathe", duration_sec, magnitude)
		elif ev_id == "nycto_unlit_switch_click":
			if not _lamp_on and (ev_seed & 1) == 1:
				set_lamp_on(true, sound_enabled, false)
			else:
				if sound_enabled:
					_audio_player.play_lamp_switch_3d(_get_lamp_audio_world_pos(), true)
				if _lamp_on:
					_start_psych_lamp_override("breathe", duration_sec, magnitude * 0.5)
		elif ev_id == "auto_living_lamp_lean":
			_start_psych_lamp_override("lean_dim", duration_sec, magnitude)
			if sound_enabled:
				_audio_player.play_lamp_flicker_3d(_get_lamp_audio_world_pos(), 0.72)
			if _lamp_on and intensity >= 3 and posmod(ev_seed, 3) == 0:
				set_lamp_on(false, sound_enabled, false)
		else:
			if legacy_type == "lamp_flicker":
				_start_lamp_flicker(sound_enabled)
			_start_psych_lamp_override("breathe", duration_sec, magnitude)

	elif channel == "watcher":
		if ev_id == "scopo_zoom_vanish":
			_trigger_shelf_watcher_event(true, false)
		elif ev_id == "scopo_twin_aisle_gaze":
			_trigger_shelf_watcher_event(false, _is_taygeta_active())
		else:
			_trigger_shelf_watcher_event(false, false)

	elif channel == "shelf":
		if legacy_type == "book_fall":
			_trigger_book_fall_event()
		elif ev_id == "auto_shelf_chorus_nudge":
			_trigger_book_nudge_event()
			_trigger_book_nudge_event()
			_pulse_dust_turbulence(0.55)
		elif legacy_type == "book_nudge":
			_trigger_book_nudge_event()
		elif ev_id == "mega_monolith_shift_groan":
			if sound_enabled:
				_audio_player.play_shelf_rumble_3d(_compute_psychological_sfx_position(ev_id, channel, ev_seed), false)
			_pulse_dust_turbulence(0.45)
			_trigger_psych_camera_offset(0.0, deg_to_rad(0.55) * side_sign, duration_sec * 0.7)
		elif ev_id == "claustro_shelves_lean_illusion":
			if sound_enabled:
				_audio_player.play_shelf_rumble_3d(_compute_psychological_sfx_position(ev_id, channel, ev_seed), true)
			_trigger_psych_fog_scale(1.18, duration_sec)
			_trigger_psych_camera_offset(-2.2, deg_to_rad(0.60) * side_sign, duration_sec)

	elif channel == "desk":
		if ev_id == "auto_postit_relocate":
			_perform_non_destructive_postit_relocate(ev_seed)
		elif ev_id == "auto_postit_corner_curl":
			_perform_reversible_postit_curl(ev_seed, duration_sec)
		elif ev_id == "auto_lectern_micro_creep":
			_perform_reversible_lectern_creep(side_sign, duration_sec, sound_enabled)
		elif ev_id == "auto_page_flutter_draft":
			_pulse_dust_turbulence(0.35)
			if sound_enabled:
				_audio_player.play_page_turn_foley(1)
		elif ev_id == "auto_ghost_page_turn":
			var dir: int = 1 if (ev_seed & 1) == 0 else -1
			if _desk_book_rig != null and _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK:
				_desk_book_rig.play_page_turn(dir)
			if sound_enabled:
				_audio_player.play_page_turn_foley(dir)
			if _hud != null:
				_hud.trigger_page_label_flicker(0.70)
		elif ev_id == "scopo_desk_shoulder_shadow":
			_start_psych_lamp_override("breathe", duration_sec, magnitude * 0.65)
			_pulse_dust_turbulence(0.45)
			_trigger_psych_camera_offset(0.0, deg_to_rad(0.75) * side_sign, duration_sec * 0.8)
		elif ev_id == "phono_knock_under_desk":
			_pulse_dust_turbulence(0.65)
			_trigger_psych_camera_offset(0.0, deg_to_rad(0.65) * side_sign, minf(duration_sec, 1.1))

	elif channel == "audio":
		if ev_id == "phono_distant_rustle":
			_trigger_distant_sound_event()
		elif ev_id == "phono_single_water_drop":
			_trigger_psych_phantom_rain(0.18, duration_sec + 1.6)
		elif ev_id == "phono_phantom_extra_step" and sound_enabled:
			var behind_pos: Vector3 = _get_safe_camera_world_pos() + _get_safe_camera_world_basis().z * 1.4
			_audio_player.play_footstep_3d(behind_pos, posmod(ev_seed, 4))
		elif ev_id == "claustro_aisle_hush":
			if _audio_player != null:
				_audio_player.duck_ambient(duration_sec * 0.7, 0.25)
			_trigger_psych_fog_scale(1.12, duration_sec)
		elif ev_id == "chrono_pendulum_stutter":
			_trigger_psych_dust_time_scale(0.35, duration_sec * 0.5)
		elif ev_id == "chrono_midnight_bell_loop" and _audio_player != null:
			_audio_player.duck_ambient(1.6, 0.30)

	elif channel == "environment":
		if ev_id.begins_with("mega_"):
			_trigger_psych_fog_scale(clampf(0.82 - magnitude * 0.24, 0.58, 0.80), duration_sec)
		elif ev_id == "nycto_abyss_swallow" or ev_id == "claustro_walls_closing_pulse":
			_trigger_psych_fog_scale(1.72, duration_sec)
		elif ev_id == "claustro_fog_crush":
			_trigger_psych_fog_scale(1.52, duration_sec)
		else:
			_trigger_psych_fog_scale(clampf(1.12 + magnitude * 0.32, 1.18, 1.60), duration_sec)

	elif channel == "camera":
		if ev_id == "scopo_silent_neck_chill":
			_trigger_psych_camera_offset(1.8, deg_to_rad(0.65) * side_sign, duration_sec)
		elif ev_id == "scopo_mirror_stare_freeze":
			_trigger_psych_camera_offset(-2.6, deg_to_rad(0.95) * side_sign, duration_sec)
		elif ev_id == "mega_vertigo_fov_stretch":
			_trigger_psych_camera_offset(4.2, deg_to_rad(1.2) * side_sign, duration_sec)
		elif ev_id == "claustro_zoom_tunnel_lock":
			_trigger_psych_camera_offset(-3.2, deg_to_rad(0.8) * side_sign, duration_sec)
		elif ev_id == "claustro_heartbeat_suffocation":
			_trigger_psych_camera_offset(-2.5, deg_to_rad(1.0) * side_sign, duration_sec)
		elif ev_id == "chrono_idle_time_dilation":
			_trigger_psych_camera_offset(2.8, deg_to_rad(0.75) * side_sign, duration_sec)
			_trigger_psych_dust_time_scale(0.35, duration_sec)
		else:
			_trigger_psych_camera_offset(2.4 * side_sign, deg_to_rad(0.75) * side_sign, duration_sec)

	elif channel == "hud":
		if _hud != null:
			if ev_id == "cog_wrong_page_number_blink" or ev_id == "cog_whisper_margin_note":
				_hud.trigger_page_label_flicker(minf(duration_sec, 0.95))
			else:
				_hud.trigger_reticle_glitch(clampf(0.45 + magnitude * 0.45, 0.45, 0.90))

	elif channel == "dust":
		if ev_id == "chrono_reverse_dust_vortex":
			_pulse_dust_turbulence(1.45)

	elif channel == "taygeta":
		if ev_id == "scopo_gallery_silhouette":
			_trigger_shelf_watcher_event(false, true)
			_trigger_psych_taygeta_dim(0.72, duration_sec)
		elif ev_id == "mega_tower_creak_high":
			_trigger_psych_taygeta_dim(0.78, duration_sec)
		elif ev_id == "mega_abyss_infrasound":
			_trigger_psych_taygeta_dim(0.58, duration_sec)
			_trigger_psych_camera_offset(2.6, deg_to_rad(0.7) * side_sign, duration_sec)
		elif ev_id == "mega_drum_tremor_descent":
			_trigger_psych_taygeta_dim(0.42, duration_sec)
			_pulse_dust_turbulence(0.95)
			_trigger_psych_camera_offset(3.6, deg_to_rad(1.1) * side_sign, duration_sec)
		elif ev_id == "claustro_ceiling_drop_dread":
			_trigger_psych_taygeta_dim(0.45, duration_sec)
			_trigger_psych_fog_scale(1.38, duration_sec)
			_trigger_psych_camera_offset(-3.0, deg_to_rad(0.9) * side_sign, duration_sec)


func _perform_non_destructive_postit_relocate(ev_seed: int) -> void:
	if _postit_pads.is_empty():
		return
	var colors: Array = _postit_pads.keys()
	colors.sort()
	var start_idx: int = posmod(ev_seed, colors.size())
	var target_color: String = ""
	for offset: int in range(colors.size()):
		var candidate_color: String = str(colors[(start_idx + offset) % colors.size()])
		if candidate_color != _dragging_postit_color and candidate_color != _hovered_postit_color:
			target_color = candidate_color
			break
	if target_color.is_empty():
		return
	var pad_var: Variant = _postit_pads.get(target_color, null)
	if not (pad_var is StaticBody3D) or not is_instance_valid(pad_var):
		return
	var pad: StaticBody3D = pad_var as StaticBody3D
	var cur_xz: Vector2 = Vector2(pad.position.x, pad.position.z)
	var base_angle: float = float(posmod(ev_seed, 8)) * (TAU / 8.0)
	for step_idx: int in range(4):
		var angle: float = base_angle + float(step_idx) * (PI * 0.5)
		var candidate_xz: Vector2 = cur_xz + Vector2(cos(angle), sin(angle)) * 0.11
		# persist = false: apenas visual em memória, nunca grava em ReadingStateStore
		_apply_postit_pad_position_internal(target_color, candidate_xz, false)
		var after_xz: Vector2 = Vector2(pad.position.x, pad.position.z)
		if after_xz.distance_to(cur_xz) >= 0.025:
			return


func _perform_reversible_postit_curl(ev_seed: int, duration_sec: float) -> void:
	if _postit_pads.is_empty():
		return
	if not _psych_postit_curl_color.is_empty():
		_restore_psych_postit_curl()
	if not _apoc_read_postit_color.is_empty():
		_restore_apocrypha_reading_postit()
	var colors: Array = _postit_pads.keys()
	colors.sort()
	var start_idx: int = posmod(ev_seed, colors.size())
	for offset: int in range(colors.size()):
		var candidate_color: String = str(colors[(start_idx + offset) % colors.size()])
		if candidate_color == _dragging_postit_color:
			continue
		var pad_var: Variant = _postit_pads.get(candidate_color, null)
		if pad_var is StaticBody3D and is_instance_valid(pad_var):
			var pad: StaticBody3D = pad_var as StaticBody3D
			var base_y: float = float(pad.get_meta("base_y", pad.position.y))
			var base_yaw: float = float(pad.get_meta("base_yaw", pad.rotation.y))
			pad.position.y = base_y + 0.004
			pad.rotation = Vector3(deg_to_rad(6.5), base_yaw, 0.0)
			_sync_desk_small_analytical_shadows()
			_psych_postit_curl_color = candidate_color
			_psych_postit_curl_remaining = maxf(duration_sec, 0.35)
			return


func _perform_reversible_lectern_creep(side_sign: float, duration_sec: float, sound_enabled: bool) -> void:
	if _desk_lectern_root == null or not is_instance_valid(_desk_lectern_root):
		return
	if _lectern_tween != null and _lectern_tween.is_valid():
		return
	var base_pose: Transform3D = DeskTactileMath.compute_lectern_pose(_lectern_pulled, DESK_SURFACE_Y)
	_psych_lectern_creep_offset = Vector3(side_sign * 0.018, 0.0, 0.022)
	_desk_lectern_root.position = base_pose.origin + _psych_lectern_creep_offset
	_sync_lectern_contact_shadow()
	_psych_lectern_creep_remaining = maxf(duration_sec, 0.45)
	if sound_enabled and _audio_player != null:
		_audio_player.play_lectern_slide_3d(_desk_lectern_root.position, true)


func _can_auto_spawn_apocrypha_for_event(event_def: Dictionary, modal_open: bool) -> bool:
	if modal_open or event_def.is_empty():
		return false
	var ev_intensity: int = int(event_def.get("intensity", 1))
	if ev_intensity < 2:
		return false
	var tension_at_trigger: float = float(event_def.get("tension_at_trigger", _scheduler.get_tension()))
	if tension_at_trigger < APOCRYPHA_AUTO_SPAWN_MIN_TENSION:
		return false
	if _apocrypha_auto_spawn_cooldown_remaining > 0.0:
		return false
	if has_active_apocryphal_drop():
		return false
	if _apocrypha_store == null or _apocrypha_store.get_undiscovered_book_ids().is_empty():
		return false
	return true


func _get_watcher_world_position(watcher: ShelfWatcher) -> Vector3:
	if watcher == null or not is_instance_valid(watcher):
		return Vector3.ZERO
	if watcher.is_inside_tree():
		return watcher.get_peek_world_position()
	var local_peek: Vector3 = watcher.get_peek_world_position()
	var parent_node: Node = watcher.get_parent()
	if parent_node is Node3D:
		var parent_3d: Node3D = parent_node as Node3D
		return parent_3d.position + (Basis.from_euler(parent_3d.rotation) * local_peek)
	return local_peek


func _update_temporal_events(delta: float) -> void:
	_menger_edge_cooldown_sec = maxf(0.0, _menger_edge_cooldown_sec - maxf(delta, 0.0))
	if _in_menger_noclip:
		_sync_atmosphere_overlay_intensity()
		return
	_update_behavioral_telemetry(delta)
	var modal_open: bool = _is_modal_open()
	var non_admin_modal_open: bool = modal_open and not is_admin_panel_open()
	if modal_open or not _scheduler.is_enabled():
		_restore_lamp_flicker()
		if non_admin_modal_open:
			_reset_psychological_transients()
	_sync_atmosphere_overlay_intensity()

	if _active_watcher != null:
		if not is_instance_valid(_active_watcher):
			_active_watcher = null
		elif modal_open or not _scheduler.is_enabled():
			_clear_active_watcher()
		elif not _active_watcher.is_retreating():
			var was_staring: bool = _active_watcher.is_spotted_staring()
			var expired: bool = _active_watcher.advance_lifetime(delta)
			if _active_watcher.is_retreating():
				_psych_watcher_zoom_vanish = false
				if _audio_player != null:
					_audio_player.play_watcher_retreat()
				if not _active_watcher.is_inside_tree() or DisplayServer.get_name() == "headless":
					_clear_active_watcher()
			else:
				var spotted: bool = false
				if _camera != null and not was_staring:
					var cam_forward: Vector3 = -_get_safe_camera_world_basis().z
					var cone_angle: float = WATCHER_CONE_ANGLE_DEG + (18.0 if (_psych_watcher_zoom_vanish and _current_zoom_level > 0.08) else 0.0)
					var cone_dist: float = WATCHER_CONE_DISTANCE + (8.0 if (_psych_watcher_zoom_vanish and _current_zoom_level > 0.08) else 0.0)
					spotted = AtmosphereScheduler.is_point_in_camera_cone(
						_get_safe_camera_world_pos(),
						cam_forward,
						_get_watcher_world_position(_active_watcher),
						cone_angle,
						cone_dist
					)
				if spotted:
					var immediate: bool = _psych_watcher_zoom_vanish or DisplayServer.get_name() == "headless"
					_active_watcher.notify_spotted(immediate)
					if _active_watcher.is_retreating():
						_psych_watcher_zoom_vanish = false
						if _audio_player != null:
							_audio_player.play_watcher_retreat()
						if not _active_watcher.is_inside_tree() or DisplayServer.get_name() == "headless":
							_clear_active_watcher()
				elif expired:
					_psych_watcher_zoom_vanish = false
					if _audio_player != null:
						_audio_player.play_watcher_retreat()
					if _active_watcher.is_inside_tree() and DisplayServer.get_name() != "headless":
						_active_watcher.retreat_and_free()
					else:
						_clear_active_watcher()
		return

	var pacing_delta: float = maxf(delta, 0.0) * _debug_pacing_multiplier
	_apocrypha_auto_spawn_cooldown_remaining = maxf(0.0, _apocrypha_auto_spawn_cooldown_remaining - pacing_delta)
	var need_shelf_scan: bool = _scheduler._psych_cooldown_remaining <= pacing_delta + 0.1
	var context: Dictionary = _update_psychological_context(need_shelf_scan)
	var event_def: Dictionary = _scheduler.step_psychological(pacing_delta, context)
	if not event_def.is_empty():
		_execute_psychological_event(event_def)
		if _can_auto_spawn_apocrypha_for_event(event_def, modal_open) and _event_rng.randf() < 0.25:
			spawn_apocryphal_book()
	_step_archival_dread(pacing_delta, modal_open)


func get_archival_dread_state() -> ArchivalDreadState:
	return _scheduler.get_dread_state()


func get_archival_dread_debug_snapshot() -> Dictionary:
	var snap: Dictionary = _scheduler.get_dread_debug_snapshot()
	snap["mutated_shelf_name"] = (
		_dread_mutated_shelf.name
		if (_dread_mutated_shelf != null and is_instance_valid(_dread_mutated_shelf))
		else ""
	)
	snap["window_title_dirty"] = _dread_window_title_dirty
	snap["active_page_dissonance_footnote"] = _active_page_dissonance_footnote
	snap["last_window_title_anomaly"] = _dread_last_window_title_anomaly.duplicate(true)
	return snap


func get_active_page_dissonance_footnote() -> String:
	return _active_page_dissonance_footnote


func get_last_window_title_anomaly() -> Dictionary:
	return _dread_last_window_title_anomaly.duplicate(true)


func get_mutated_shelf() -> ShelfBlock:
	if _dread_mutated_shelf != null and is_instance_valid(_dread_mutated_shelf):
		return _dread_mutated_shelf
	return null


func _can_touch_window_title() -> bool:
	if OS.has_feature("headless"):
		return false
	if DisplayServer.get_name().to_lower() == "headless":
		return false
	return is_inside_tree()


func _capture_base_window_title_once() -> void:
	if _dread_base_window_title_captured:
		return
	_dread_base_window_title_captured = true
	if _can_touch_window_title():
		var win: Window = get_window()
		if win != null:
			_dread_base_window_title = win.title.strip_edges()
	if _dread_base_window_title.is_empty():
		_dread_base_window_title = str(ProjectSettings.get_setting("application/config/name", "Biblioteca")).strip_edges()
	if _dread_base_window_title.is_empty():
		_dread_base_window_title = "Biblioteca"


func _restore_base_window_title() -> void:
	if _dread_window_title_dirty and _can_touch_window_title() and not _dread_base_window_title.is_empty():
		DisplayServer.window_set_title(_dread_base_window_title)
	_dread_window_title_dirty = false


func _revert_all_archival_dread_effects() -> void:
	_restore_base_window_title()
	_dread_last_window_title_anomaly = {}
	_dread_off_camera_accum_sec = 0.0
	_dread_shelf_candidate_ref = null
	_active_page_dissonance_footnote = ""
	if _desk_book_rig != null:
		_desk_book_rig.clear_dissonance_footnote_override()
	_clear_shelf_misalignment_mutation(true)
	var had_stack_mut: bool = _scheduler.get_dread_state().has_active_mutation(
		ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN
	)
	_scheduler.get_dread_state().end_window_title_anomaly()
	_scheduler.get_dread_state().clear_all_mutations()
	if had_stack_mut:
		_refresh_recent_books_stack()


func _is_world_point_safely_off_camera(target_pos: Vector3) -> bool:
	if _camera == null or not is_instance_valid(_camera):
		return false
	var cam_pos: Vector3 = _get_safe_camera_world_pos()
	var cam_fwd: Vector3 = -_get_safe_camera_world_basis().z
	if not ArchivalDreadState.is_target_safely_off_camera(cam_pos, cam_fwd, target_pos):
		return false
	if _camera.is_inside_tree() and _camera.is_position_in_frustum(target_pos):
		return false
	return true


func _clear_desk_stack_zero_align_mutation(rebuild_stack: bool = true) -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN)
	if dread.clear_mutation(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN) and rebuild_stack:
		_refresh_recent_books_stack()


func _clear_shelf_misalignment_mutation(restore_transform: bool = true) -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
	_dread_shelf_candidate_ref = null
	var mutated_ref: ShelfBlock = _dread_mutated_shelf
	var had_canonical: bool = _dread_mutated_shelf_has_canonical
	var canonical_xf: Transform3D = _dread_mutated_shelf_canonical_xf
	_dread_mutated_shelf = null
	_dread_mutated_shelf_canonical_xf = Transform3D.IDENTITY
	_dread_mutated_shelf_has_canonical = false
	var cleared: bool = dread.clear_mutation(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
	if restore_transform and had_canonical and mutated_ref != null and is_instance_valid(mutated_ref):
		mutated_ref.transform = canonical_xf
		_rebuild_shelf_shadows_multimesh()
	elif cleared and restore_transform:
		_rebuild_shelf_shadows_multimesh()


func _get_recent_stack_world_center() -> Vector3:
	if _recent_books_craft_root != null and is_instance_valid(_recent_books_craft_root):
		return _get_safe_node_world_pos(_recent_books_craft_root) + Vector3(0.0, 0.05, 0.0)
	return Vector3(RECENT_BOOK_POS_XZ.x, DESK_SURFACE_Y + 0.05, RECENT_BOOK_POS_XZ.y)


func _is_shelf_transition_active() -> bool:
	if not _shelf_cascade_projections.is_empty():
		return true
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.is_rising():
			return true
	return false


func _shelf_has_back_to_back_twin(target_shelf: ShelfBlock) -> bool:
	if target_shelf == null or not is_instance_valid(target_shelf):
		return false
	var target_desc: Dictionary = target_shelf.get_slot_descriptor()
	var target_corner: String = str(target_desc.get("apocrypha_corner", "")).strip_edges()
	if target_corner.is_empty():
		return false
	for other: ShelfBlock in _active_shelves:
		if other == target_shelf or not is_instance_valid(other):
			continue
		var other_desc: Dictionary = other.get_slot_descriptor()
		if str(other_desc.get("apocrypha_corner", "")).strip_edges() == target_corner:
			return true
	return false


func _try_apply_desk_stack_zero_align_mutation(step_dt: float) -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	if dread.has_active_mutation(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN):
		return
	var eligible_state: bool = (
		dread.can_activate_mutation(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN)
		and not _book_anim_state.is_animating()
		and not _hovered_recent_book
		and not _recent_books_craft_entries.is_empty()
	)
	if not eligible_state:
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN)
		return
	var stack_center: Vector3 = _get_recent_stack_world_center()
	var off_cam: bool = _is_world_point_safely_off_camera(stack_center)
	dread.update_off_camera_dwell(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN, off_cam, step_dt)
	if dread.is_off_camera_dwell_ready(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN):
		if dread.activate_mutation(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN):
			dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN)
			_refresh_recent_books_stack()


func _try_apply_shelf_misalignment_mutation(step_dt: float) -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	if dread.has_active_mutation(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT):
		return
	if not dread.can_activate_mutation(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT):
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
		_dread_shelf_candidate_ref = null
		return
	if not _has_raised_shelves() or _is_shelf_transition_active():
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
		_dread_shelf_candidate_ref = null
		return

	var chosen_shelf: ShelfBlock = null
	var chosen_index: int = -1
	var fallback_apoc_shelf: ShelfBlock = null
	var fallback_apoc_index: int = -1
	for i: int in range(_active_shelves.size()):
		var shelf: ShelfBlock = _active_shelves[i]
		if not is_instance_valid(shelf) or shelf.is_rising():
			continue
		if shelf.get_elevation_tier() != 0 or shelf.is_distant_or_elevated():
			continue
		if shelf == _hovered_shelf or shelf == _hovered_book_shelf or shelf == _carried_shelf:
			continue
		var center_pos: Vector3 = _get_safe_node_world_pos(shelf) + Vector3(0.0, shelf.get_shelf_height() * 0.5, 0.0)
		if not _is_world_point_safely_off_camera(center_pos):
			continue
		var is_apoc: bool = shelf.projection != null and shelf.projection.query_kind == "apocrypha"
		if not is_apoc:
			chosen_shelf = shelf
			chosen_index = i
			break
		elif fallback_apoc_shelf == null:
			fallback_apoc_shelf = shelf
			fallback_apoc_index = i

	if chosen_shelf == null:
		chosen_shelf = fallback_apoc_shelf
		chosen_index = fallback_apoc_index

	if chosen_shelf == null:
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
		_dread_shelf_candidate_ref = null
		return

	if _dread_shelf_candidate_ref != chosen_shelf:
		_dread_shelf_candidate_ref = chosen_shelf
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)

	dread.update_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT, true, step_dt)
	if not dread.is_off_camera_dwell_ready(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT):
		return

	var slot_desc: Dictionary = chosen_shelf.get_slot_descriptor()
	var canonical_xf: Transform3D = chosen_shelf.transform
	if not slot_desc.is_empty():
		var fallback_xf: Transform3D = slot_desc.get("transform", chosen_shelf.transform) as Transform3D
		var c_pos: Vector3 = slot_desc.get("position", fallback_xf.origin) as Vector3
		var c_y: float = float(slot_desc.get("target_y", slot_desc.get("elevation_y", c_pos.y)))
		var c_yaw: float = float(slot_desc.get("yaw", fallback_xf.basis.get_euler().y))
		canonical_xf = Transform3D(Basis(Vector3.UP, c_yaw), Vector3(c_pos.x, c_y, c_pos.z))

	var has_twin: bool = _shelf_has_back_to_back_twin(chosen_shelf)
	var yaw_sign: float = -1.0 if (chosen_index % 2 == 1) else 1.0
	var yaw_mag: float = lerpf(
		ArchivalDreadState.SHELF_MISALIGNMENT_MIN_DEG,
		ArchivalDreadState.SHELF_MISALIGNMENT_MAX_DEG,
		float(posmod(chosen_index, 4)) / 3.0
	)
	var mutated_xf: Transform3D = ArchivalDreadState.compute_shelf_misalignment_transform(
		canonical_xf,
		yaw_mag * yaw_sign,
		has_twin,
		ShelfBlock.SHELF_WIDTH
	)
	if dread.activate_mutation(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT, {"shelf_index": chosen_index}):
		_dread_mutated_shelf = chosen_shelf
		_dread_mutated_shelf_canonical_xf = canonical_xf
		_dread_mutated_shelf_has_canonical = true
		_dread_shelf_candidate_ref = null
		dread.reset_off_camera_dwell(ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT)
		chosen_shelf.transform = mutated_xf
		_rebuild_shelf_shadows_multimesh()


func _try_trigger_window_title_anomaly() -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	if not dread.can_trigger_window_title_anomaly():
		return
	if not _dread_base_window_title_captured:
		_capture_base_window_title_once()
	var hold_sec: float = _event_rng.randf_range(
		ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC,
		ArchivalDreadState.WINDOW_TITLE_HOLD_MAX_SEC
	)
	var variant_idx: int = dread.begin_window_title_anomaly(hold_sec)
	var catalog_count: int = _snapshot.sources.size() if _snapshot != null else 0
	var anomaly: Dictionary = ArchivalDreadState.build_window_title_anomaly(
		_dread_base_window_title,
		catalog_count,
		dread.get_stage(),
		Time.get_time_dict_from_system(),
		variant_idx
	)
	_dread_last_window_title_anomaly = anomaly.duplicate(true)
	if bool(anomaly.get("active", false)) and _can_touch_window_title():
		DisplayServer.window_set_title(str(anomaly.get("title", _dread_base_window_title)))
		_dread_window_title_dirty = true


func _step_archival_dread(pacing_delta: float, modal_open: bool) -> void:
	var dread: ArchivalDreadState = _scheduler.get_dread_state()
	if not _scheduler.is_dread_enabled():
		if (
			dread.get_active_mutation_count() > 0
			or dread.is_window_title_anomaly_active()
			or _dread_window_title_dirty
			or not _active_page_dissonance_footnote.is_empty()
		):
			_revert_all_archival_dread_effects()
		return

	_scheduler.step_dread(pacing_delta, modal_open)
	if dread.is_window_title_anomaly_expired():
		_restore_base_window_title()
		dread.end_window_title_anomaly()

	if modal_open or _in_menger_noclip:
		_dread_off_camera_accum_sec = 0.0
		dread.reset_off_camera_dwell()
		_dread_shelf_candidate_ref = null
		return

	_try_trigger_window_title_anomaly()

	_dread_off_camera_accum_sec += maxf(pacing_delta, 0.0)
	if _dread_off_camera_accum_sec < ArchivalDreadState.OFF_CAMERA_CHECK_INTERVAL_SEC:
		return
	var step_dt: float = _dread_off_camera_accum_sec
	_dread_off_camera_accum_sec = 0.0

	_try_apply_desk_stack_zero_align_mutation(step_dt)
	_try_apply_shelf_misalignment_mutation(step_dt)


func _has_live_shelves() -> bool:
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and not shelf.is_rising():
			return true
	return false


func _collect_nudge_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for shelf_index: int in range(_active_shelves.size()):
		var shelf: ShelfBlock = _active_shelves[shelf_index]
		if not is_instance_valid(shelf) or shelf.is_rising():
			continue
		for candidate: Dictionary in shelf.get_nudge_candidates():
			candidate["shelf_index"] = shelf_index
			candidates.append(candidate)
	return candidates


func _get_carried_nudge_key() -> String:
	if not _book_anim_state.has_active_book() or _carried_shelf == null:
		return ""
	if not is_instance_valid(_carried_shelf) or _carried_slot_index < 0:
		return ""
	return _carried_shelf.get_book_nudge_key(_carried_slot_index)


func _has_out_of_view_nudge_candidate(candidates: Array[Dictionary]) -> bool:
	if _camera == null or candidates.is_empty():
		return false
	var picked: Dictionary = AtmosphereEventFx.pick_out_of_view_book(
		candidates,
		_get_safe_camera_world_pos(),
		-_get_safe_camera_world_basis().z,
		_get_carried_nudge_key()
	)
	return not picked.is_empty()


func _trigger_distant_sound_event() -> void:
	if _audio_player == null or _audio_player.is_muted():
		return
	var cue: Dictionary = AtmosphereEventFx.pick_distant_sound_cue(_scheduler.get_rng())
	var pan: float = clampf(float(cue.get("pan", 0.0)), -0.85, 0.85)
	var cue_world_pos: Vector3 = Vector3(pan * 7.5, 1.5, -5.5)
	if _camera != null:
		var cam_basis: Basis = _get_safe_camera_world_basis()
		cue_world_pos = _get_safe_camera_world_pos() + cam_basis.x * (pan * 7.0) - cam_basis.z * 6.5
	_audio_player.play_distant_sound_cue_3d(cue, cue_world_pos)


func _trigger_book_nudge_event() -> void:
	if _camera == null:
		return
	var candidates: Array[Dictionary] = _collect_nudge_candidates()
	var chosen: Dictionary = AtmosphereEventFx.pick_out_of_view_book(
		candidates,
		_get_safe_camera_world_pos(),
		-_get_safe_camera_world_basis().z,
		_get_carried_nudge_key(),
		AtmosphereEventFx.DEFAULT_NUDGE_MAX_DOT,
		_scheduler.get_rng()
	)
	if chosen.is_empty():
		return

	var shelf_index: int = int(chosen.get("shelf_index", -1))
	var book_index: int = int(chosen.get("item_index", -1))
	if shelf_index < 0 or shelf_index >= _active_shelves.size():
		return
	var shelf: ShelfBlock = _active_shelves[shelf_index]
	if is_instance_valid(shelf):
		shelf.nudge_book(book_index, _event_rng.randf_range(
			ShelfBlock.BOOK_NUDGE_MIN_METERS,
			ShelfBlock.BOOK_NUDGE_MAX_METERS
		))


func _has_any_fall_candidate() -> bool:
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf) or shelf.is_rising() or shelf.get_elevation_tier() != 0:
			continue
		if shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			continue
		if not shelf.get_fall_candidate_indices().is_empty():
			return true
	return false


func _trigger_book_fall_event() -> void:
	var pool: Array[Dictionary] = []
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf) or shelf.is_rising() or shelf.get_elevation_tier() != 0:
			continue
		if shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			continue
		var indices: Array[int] = shelf.get_fall_candidate_indices()
		for idx: int in indices:
			pool.append({"shelf": shelf, "index": idx})

	if pool.is_empty():
		return

	var chosen: Dictionary = pool[_event_rng.randi_range(0, pool.size() - 1)]
	var target_shelf: ShelfBlock = chosen["shelf"] as ShelfBlock
	var target_idx: int = int(chosen["index"])
	var target_group: ShelfBookGroup = target_shelf.get_book_group(target_idx)
	var thickness_factor: float = ShelfBookGroup.compute_thickness_factor(
		target_group.page_count if target_group != null else 1
	)
	var impact_pos: Vector3 = target_shelf.get_book_world_position(target_idx)
	impact_pos.y = 0.08
	target_shelf.drop_book(
		target_idx,
		Callable(self, "_on_book_fall_impact").bind(thickness_factor, impact_pos)
	)


func _on_book_fall_impact(thickness_factor: float = 1.0, world_pos: Vector3 = Vector3.ZERO) -> void:
	_pulse_dust_turbulence(0.60)
	if _audio_player != null:
		_audio_player.play_book_thud_3d(world_pos, thickness_factor)


func _trigger_shelf_watcher_event(zoom_vanish: bool = false, elevated_gallery: bool = false) -> void:
	_clear_active_watcher()
	if _camera == null:
		return

	_psych_watcher_zoom_vanish = zoom_vanish
	if elevated_gallery and _is_taygeta_active() and _shelves_root != null:
		var drum_radius: float = float(_current_architecture_tier_info.get("drum_radius", 13.4))
		var gallery_radius: float = maxf(drum_radius - TaygetaArchitecture.BALCONY_DECK_DEPTH - 0.35, 4.0)
		var angle: float = _event_rng.randf_range(-PI, PI)
		var side_sign_g: float = -1.0 if _event_rng.randi_range(0, 1) == 0 else 1.0
		var gallery_watcher: ShelfWatcher = ShelfWatcher.new()
		gallery_watcher.name = "TaygetaGalleryWatcher"
		gallery_watcher.configure(side_sign_g, 0.35, 0.20, 3.65)
		gallery_watcher.position = Vector3(sin(angle) * gallery_radius, 3.65, -cos(angle) * gallery_radius)
		gallery_watcher.rotation = Vector3(0.0, atan2(-gallery_watcher.position.x, -gallery_watcher.position.z), 0.0)
		_shelves_root.add_child(gallery_watcher)
		if gallery_watcher.is_inside_tree() and DisplayServer.get_name() != "headless":
			gallery_watcher.appear()
		_active_watcher = gallery_watcher
		if _audio_player != null and not _audio_player.is_muted():
			_audio_player.play_psychological_sfx_3d("wood_creak", _get_watcher_world_position(_active_watcher), 0.35)
		return

	if _active_shelves.is_empty():
		return

	var cam_pos: Vector3 = _get_safe_camera_world_pos()
	var cam_fwd: Vector3 = -_get_safe_camera_world_basis().z
	var peripheral_candidates: Array[ShelfBlock] = []
	var most_peripheral: ShelfBlock = null
	var lowest_dot: float = 2.0

	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf) or shelf.is_rising():
			continue
		var shelf_mid: Vector3 = _get_safe_node_world_pos(shelf) + Vector3(0.0, shelf.get_watcher_peek_y(), 0.0)
		var to_shelf: Vector3 = shelf_mid - cam_pos
		if to_shelf.is_zero_approx():
			continue
		var dot_val: float = cam_fwd.normalized().dot(to_shelf.normalized())
		if dot_val < lowest_dot:
			lowest_dot = dot_val
			most_peripheral = shelf
		if not AtmosphereScheduler.is_point_in_camera_cone(
			cam_pos,
			cam_fwd,
			shelf_mid,
			WATCHER_CONE_ANGLE_DEG + 4.0,
			WATCHER_CONE_DISTANCE
		):
			peripheral_candidates.append(shelf)

	var host_shelf: ShelfBlock = most_peripheral
	if not peripheral_candidates.is_empty():
		host_shelf = peripheral_candidates[_event_rng.randi_range(0, peripheral_candidates.size() - 1)]
	if host_shelf == null or not is_instance_valid(host_shelf):
		return

	var side_sign: float = -1.0 if _event_rng.randi_range(0, 1) == 0 else 1.0
	var watcher: ShelfWatcher = ShelfWatcher.new()
	watcher.name = "ShelfWatcher"
	watcher.configure(
		side_sign,
		ShelfBlock.SHELF_WIDTH * 0.5,
		ShelfBlock.SHELF_DEPTH,
		host_shelf.get_watcher_peek_y()
	)
	host_shelf.add_child(watcher)
	if watcher.is_inside_tree() and DisplayServer.get_name() != "headless":
		watcher.appear()
	_active_watcher = watcher
	if _audio_player != null and not _audio_player.is_muted():
		_audio_player.play_psychological_sfx_3d("wood_creak", _get_watcher_world_position(_active_watcher), 0.35)


func _clear_active_watcher() -> void:
	_psych_watcher_zoom_vanish = false
	if _active_watcher != null and is_instance_valid(_active_watcher):
		if _active_watcher.is_inside_tree():
			_active_watcher.cancel_immediately()
		else:
			var parent_node: Node = _active_watcher.get_parent()
			if parent_node != null:
				parent_node.remove_child(_active_watcher)
			_active_watcher.free()
	_active_watcher = null


func _read_wasd_input() -> Vector2:
	var x_axis: float = 0.0
	var y_axis: float = 0.0
	if Input.is_physical_key_pressed(KEY_D):
		x_axis += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		x_axis -= 1.0
	if Input.is_physical_key_pressed(KEY_W):
		y_axis += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		y_axis -= 1.0
	return Vector2(x_axis, y_axis)


func _is_text_input_focused() -> bool:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return false
	var owner_control: Control = viewport.gui_get_focus_owner()
	if owner_control == null:
		return false
	return owner_control is LineEdit or owner_control is TextEdit


func _is_modal_open() -> bool:
	var reader_open: bool = _reader_panel != null and _reader_panel.visible
	var import_open: bool = _import_panel != null and _import_panel.visible
	var manager_open: bool = _library_manager != null and _library_manager.visible
	var palette_open: bool = _command_palette != null and _command_palette.visible
	var settings_open: bool = _settings_panel != null and _settings_panel.visible
	var help_open: bool = _help_overlay != null and _help_overlay.visible
	var pause_open: bool = _pause_menu != null and _pause_menu.visible
	var admin_open: bool = _admin_panel != null and _admin_panel.is_panel_open()
	return reader_open or import_open or manager_open or palette_open or settings_open or help_open or pause_open or admin_open


func _sync_modal_ui_state() -> void:
	var modal_open: bool = _is_modal_open()
	if _hud != null:
		_hud.set_gameplay_hud_visible(not modal_open)
	_sync_atmosphere_overlay_intensity()
	_sync_mouse_capture()
	_mark_hover_dirty()


func _close_topmost_modal() -> bool:
	if _admin_panel != null and _admin_panel.is_panel_open():
		_admin_panel.close_panel()
		return true
	if _help_overlay != null and _help_overlay.visible:
		_help_overlay.close_help()
		return true
	if _settings_panel != null and _settings_panel.visible:
		_settings_panel.close_settings()
		return true
	if _command_palette != null and _command_palette.visible:
		_command_palette.close_palette()
		return true
	if _library_manager != null and _library_manager.visible:
		_library_manager.close_manager()
		return true
	if _import_panel != null and _import_panel.visible:
		_import_panel.close_dialog()
		return true
	if _reader_panel != null and _reader_panel.visible:
		if _reader_panel._has_active_postit_interaction():
			_reader_panel._cancel_active_postit_interaction()
			return true
		_reader_panel.close_reader()
		return true
	if _pause_menu != null and _pause_menu.visible:
		_close_pause_menu()
		return true
	return false


func _prepare_for_modal(target_modal: Control = null) -> void:
	var prev_preparing: bool = _preparing_modal
	_preparing_modal = (target_modal != null)
	if _reader_panel != null and _reader_panel != target_modal and _reader_panel.visible:
		_reader_panel.close_reader()
	if _import_panel != null and _import_panel != target_modal and _import_panel.visible:
		_import_panel.close_dialog()
	if _library_manager != null and _library_manager != target_modal and _library_manager.visible:
		_library_manager.close_manager()
	if _command_palette != null and _command_palette != target_modal and _command_palette.visible:
		_command_palette.close_palette()
	if _settings_panel != null and _settings_panel != target_modal and _settings_panel.visible:
		_settings_panel.close_settings()
	if _help_overlay != null and _help_overlay != target_modal and _help_overlay.visible:
		_help_overlay.close_help()
	if _pause_menu != null and _pause_menu != target_modal and _pause_menu.visible:
		_pause_menu.close_menu()
	if _admin_panel != null and _admin_panel != target_modal and _admin_panel.is_panel_open():
		_admin_panel.close_panel()
	var is_admin_target: bool = (_admin_panel != null and target_modal == _admin_panel)
	if not is_admin_target:
		_clear_active_watcher()
	_sync_mouse_capture(target_modal != null)
	_is_looking = false
	_left_pressing = false
	_hold_zoom_key_active = false
	_hold_zoom_rmb_active = false
	_cancel_postit_pad_drag(true)
	_clear_hover_highlight(true)
	_reset_walk_state()
	if not is_admin_target:
		_restore_lamp_flicker()
		_reset_psychological_transients()
	if _hud != null and target_modal != null:
		_hud.set_gameplay_hud_visible(false)
	_sync_atmosphere_overlay_intensity()
	_preparing_modal = prev_preparing


func _get_viewport_center() -> Vector2:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return Vector2.ZERO
	return viewport.get_visible_rect().size * 0.5


func is_preferred_aim_locked() -> bool:
	return _preferred_aim_locked


func is_mouse_captured() -> bool:
	return _mouse_captured


func is_window_focused() -> bool:
	return _window_focused


func _sync_mouse_capture(force_suspend: bool = false) -> void:
	var effective_captured: bool = (
		_preferred_aim_locked
		and (not force_suspend)
		and (not _preparing_modal)
		and (not _is_modal_open())
		and _window_focused
	)
	var changed: bool = effective_captured != _mouse_captured
	_mouse_captured = effective_captured
	if changed:
		_mark_hover_dirty()
		_is_looking = false
		_left_pressing = false
		_hold_zoom_key_active = false
		_hold_zoom_rmb_active = false
		_cancel_postit_pad_drag(true)
		if not effective_captured:
			_clear_hover_highlight()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if effective_captured else Input.MOUSE_MODE_VISIBLE
	if _hud != null:
		_hud.set_walk_mode_captured(effective_captured)


func _set_mouse_captured(captured: bool) -> void:
	if captured and _is_modal_open():
		return
	_preferred_aim_locked = captured
	_sync_mouse_capture()


func _return_to_desk() -> void:
	if _is_modal_open():
		return

	if _in_menger_noclip:
		if (
			_menger_expedition != null
			and not _menger_expedition.carried_relic_ids.is_empty()
			and _menger_abort_confirm_remaining <= 0.0
		):
			_menger_abort_confirm_remaining = MENGER_ABORT_CONFIRM_WINDOW_SEC
			if _audio_player != null:
				_audio_player.play_ui_click()
			var confirm_msg: String = Localization.t("menger.hint_abort_confirm")
			if _hud != null:
				_hud.trigger_subliminal_whisper(confirm_msg, MENGER_ABORT_CONFIRM_WINDOW_SEC)
				_update_menger_hud_status(confirm_msg)
			return
		_menger_abort_confirm_remaining = 0.0
		_menger_expedition.abort_expedition()
		exit_menger_noclip()
		return

	if _book_anim_state.state == BookAnimationState.State.PICKING_UP:
		if _desk_book_rig != null:
			_desk_book_rig.cancel_transit_tween()
		if _book_anim_state.finish_pickup() and _carried_book_group != null:
			_apply_book_in_hand_visuals(_carried_book_group)
	elif _book_anim_state.is_animating():
		_cancel_book_interaction(true)

	_reset_walk_state()
	_reset_psychological_transients()
	_idle_elapsed_sec = 0.0
	if _player_body != null:
		_player_body.position = PLAYER_START_POS
		_player_body.velocity = Vector3.ZERO
	_target_yaw = 0.0
	_target_pitch = CAMERA_INITIAL_PITCH_RAD
	_current_yaw = 0.0
	_prev_camera_yaw = _current_yaw
	_current_pitch = CAMERA_INITIAL_PITCH_RAD
	if _camera_pivot != null:
		_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)
	if _audio_player != null:
		_audio_player.play_ui_click()
	if _hud != null:
		var detail: String = Localization.t("status.returned_to_desk")
		if _book_anim_state.state == BookAnimationState.State.CARRYING:
			detail = Localization.t("status.returned_to_desk_carrying")
		elif _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK:
			detail = Localization.t("status.returned_to_desk_open")
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), detail)


func _build_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "VoidEnvironment"

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = VOID_BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.088, 0.084, 0.080, 1.0)
	env.ambient_light_energy = BASE_AMBIENT_ENERGY

	env.fog_enabled = true
	env.fog_light_color = VOID_BG_COLOR
	env.fog_light_energy = 1.0
	env.fog_density = BASE_FOG_DENSITY

	_void_environment = env
	world_env.environment = env
	add_child(world_env)


func _build_floor() -> void:
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "VoidFloorBody"
	floor_body.collision_layer = COLLISION_LAYER_FLOOR
	floor_body.collision_mask = 0
	_floor_body = floor_body
	add_child(floor_body)

	var floor_mesh_node: MeshInstance3D = MeshInstance3D.new()
	floor_mesh_node.name = "VoidFloor"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(140.0, 140.0)
	floor_mesh_node.mesh = plane
	var floor_base_mat: StandardMaterial3D = _material_factory.get_wood_material(
		"floor_wood",
		MATERIAL_TEX_SIZE
	)
	_floor_shadow_material = (
		_material_factory.get_floor_analytical_shadow_material(floor_base_mat).duplicate() as ShaderMaterial
	)
	floor_mesh_node.material_override = _floor_shadow_material
	floor_body.add_child(floor_mesh_node)

	_floor_compass_ring = MeshInstance3D.new()
	_floor_compass_ring.name = "FloorCompassRing"
	_floor_compass_ring.mesh = ProceduralMeshBakery.build_floor_compass_ring_mesh(
		1.65,
		1.71,
		0.003,
		48
	)
	_floor_compass_ring.material_override = _material_factory.get_lamp_metal_material(MATERIAL_TEX_SIZE)
	_floor_compass_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_compass_ring.position = Vector3(0.0, 0.0005, 0.0)
	floor_body.add_child(_floor_compass_ring)

	var floor_shape_node: CollisionShape3D = CollisionShape3D.new()
	floor_shape_node.name = "FloorCollider"
	var floor_box: BoxShape3D = BoxShape3D.new()
	floor_box.size = Vector3(140.0, 0.4, 140.0)
	floor_shape_node.shape = floor_box
	floor_shape_node.position = Vector3(0.0, -0.2, 0.0)
	floor_body.add_child(floor_shape_node)


func _build_desk_and_warm_light() -> void:
	var desk_root: StaticBody3D = StaticBody3D.new()
	desk_root.name = "LibrarianDesk"
	desk_root.collision_layer = COLLISION_LAYER_DESK
	desk_root.collision_mask = 0
	_desk_root = desk_root
	add_child(desk_root)

	var lamp_x: float = LAMP_POS_XZ.x
	var lamp_z: float = LAMP_POS_XZ.y
	var lamp_base_height: float = LAMP_BASE_HEIGHT
	var lamp_stem_height: float = LAMP_STEM_HEIGHT
	var lamp_shade_height: float = LAMP_SHADE_HEIGHT
	var lamp_shade_bottom_radius: float = LAMP_SHADE_BOTTOM_RADIUS
	var lamp_shade_bottom_y: float = (
		lamp_base_height + lamp_stem_height - lamp_shade_height * 0.18
	)

	_desk_top_material = _material_factory.get_wood_material("desk_wood")
	_desk_bounce_material = (
		_material_factory.get_faux_bounce_material(
			_desk_top_material,
			Vector3(lamp_x - 0.24, DESK_SURFACE_Y + 0.02, lamp_z + 0.16),
			DESK_BOUNCE_STRENGTH_NORMAL
		).duplicate() as ShaderMaterial
	)
	_desk_small_shadow_material = (
		_material_factory.get_desk_shadow_multiply_pass_material().duplicate() as ShaderMaterial
	)
	DeskShadowConfig.apply_to_dais_material(_desk_small_shadow_material)
	_desk_bounce_material.next_pass = _desk_small_shadow_material
	_desk_bounce_material.set_shader_parameter(
		"lamp_base_xz_radius",
		Vector3(lamp_x, lamp_z, DESK_LAMP_BASE_RADIUS)
	)
	_desk_bounce_material.set_shader_parameter(
		"lamp_base_contact_strength",
		DESK_LAMP_BASE_CONTACT_STRENGTH
	)
	_desk_wood_node = MeshInstance3D.new()
	_desk_wood_node.name = "DeskWoodMesh"
	var desk_top_size: Vector3 = Vector3(2.2, 0.08, 1.05)
	var desk_leg_height: float = 0.74
	var desk_leg_thickness: float = 0.08
	_desk_wood_node.mesh = ProceduralMeshBakery.build_desk_wood_mesh(
		desk_top_size,
		desk_leg_height,
		desk_leg_thickness,
		0.085,
		6,
		501
	)
	_desk_wood_node.material_override = _desk_bounce_material
	desk_root.add_child(_desk_wood_node)

	var desk_collider: CollisionShape3D = CollisionShape3D.new()
	desk_collider.name = "DeskCollider"
	var desk_shape: BoxShape3D = BoxShape3D.new()
	desk_shape.size = Vector3(2.26, 1.10, 1.12)
	desk_collider.shape = desk_shape
	desk_collider.position = Vector3(0.0, 0.55, 0.0)
	desk_root.add_child(desk_collider)

	var desk_leg_x: float = maxf(
		desk_top_size.x * 0.5 - minf(0.075, desk_top_size.x * 0.12) - desk_leg_thickness * 0.5,
		desk_leg_thickness * 0.6
	)
	var desk_leg_z: float = maxf(
		desk_top_size.z * 0.5 - minf(0.065, desk_top_size.z * 0.14) - desk_leg_thickness * 0.5,
		desk_leg_thickness * 0.6
	)
	var desk_foot_positions: Array[Vector2] = [
		Vector2(-desk_leg_x, -desk_leg_z),
		Vector2(desk_leg_x, -desk_leg_z),
		Vector2(-desk_leg_x, desk_leg_z),
		Vector2(desk_leg_x, desk_leg_z),
	]
	_build_desk_contact_shadows_multimesh(desk_root)
	for foot_idx: int in range(desk_foot_positions.size()):
		var foot_position: Vector2 = desk_foot_positions[foot_idx]
		_set_contact_shadow_instance(
			CONTACT_SHADOW_IDX_FOOT_BASE + foot_idx,
			Vector3(foot_position.x, 0.002, foot_position.y),
			Vector2(0.14, 0.14),
			"radial",
			0.56
		)

	_desk_book_rig = DeskBookRig.new()
	_desk_book_rig.name = "DeskBookRig"
	_desk_book_rig.set_material_factory(_material_factory)
	_desk_book_rig.transform = _get_desk_book_flat_transform()
	_desk_book_rig.set_rest_mount_transform(_get_desk_book_flat_transform())
	desk_root.add_child(_desk_book_rig)

	_recent_books_stack = DeskRecentBooksStack.new()
	_recent_books_stack.name = "DeskRecentBooksStack"
	_recent_books_stack.set_material_factory(_material_factory)
	_recent_books_stack.position = Vector3(RECENT_BOOK_POS_XZ.x, DESK_SURFACE_Y, RECENT_BOOK_POS_XZ.y)
	_recent_books_stack.visible = false
	desk_root.add_child(_recent_books_stack)

	_recent_books_craft_root = Node3D.new()
	_recent_books_craft_root.name = "DeskRecentBooksCraftRoot"
	_recent_books_craft_root.position = Vector3(RECENT_BOOK_POS_XZ.x, DESK_SURFACE_Y, RECENT_BOOK_POS_XZ.y)
	desk_root.add_child(_recent_books_craft_root)

	_recent_books_craft_shadow = MeshInstance3D.new()
	_recent_books_craft_shadow.name = "RecentBooksCraftContactShadow"
	var rec_shadow_plane: PlaneMesh = PlaneMesh.new()
	rec_shadow_plane.size = Vector2(0.29, 0.36)
	_recent_books_craft_shadow.mesh = rec_shadow_plane
	_recent_books_craft_shadow.material_override = _material_factory.get_contact_shadow_sdf_material(
		"rounded_rect",
		0.50
	)
	_recent_books_craft_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_recent_books_craft_shadow.position = Vector3(0.0, 0.0012, 0.0)
	_recent_books_craft_shadow.visible = false
	_recent_books_craft_root.add_child(_recent_books_craft_shadow)

	var lamp_metal_mat: StandardMaterial3D = _material_factory.get_lamp_metal_material(MATERIAL_TEX_SIZE)
	_lamp_metal_fresnel_material = lamp_metal_mat.next_pass as ShaderMaterial

	_desk_lectern_root = Node3D.new()
	_desk_lectern_root.name = "DeskLectern"
	_desk_lectern_root.transform = DeskTactileMath.compute_lectern_pose(_lectern_pulled, DESK_SURFACE_Y)
	var lectern_meshes: Dictionary = ProceduralMeshBakery.build_desk_lectern_mesh(
		LECTERN_WIDTH,
		LECTERN_DEPTH,
		LECTERN_BOARD_HEIGHT,
		LECTERN_TILT_DEG
	)
	_lectern_bounce_material = (
		_material_factory.get_faux_bounce_material(
			_desk_top_material,
			Vector3(lamp_x - 0.24, DESK_SURFACE_Y + 0.02, lamp_z + 0.16),
			DESK_BOUNCE_STRENGTH_NORMAL
		).duplicate() as ShaderMaterial
	)
	var lectern_wood: MeshInstance3D = MeshInstance3D.new()
	lectern_wood.name = "LecternWoodMesh"
	lectern_wood.mesh = lectern_meshes.get("wood_mesh", null) as ArrayMesh
	lectern_wood.material_override = _lectern_bounce_material
	lectern_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk_lectern_root.add_child(lectern_wood)

	var lectern_brass: MeshInstance3D = MeshInstance3D.new()
	lectern_brass.name = "LecternBrassMesh"
	lectern_brass.mesh = lectern_meshes.get("brass_mesh", null) as ArrayMesh
	lectern_brass.material_override = lamp_metal_mat
	lectern_brass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk_lectern_root.add_child(lectern_brass)

	desk_root.add_child(_desk_lectern_root)
	_sync_lectern_contact_shadow()

	_desk_mode_switch_root = Node3D.new()
	_desk_mode_switch_root.name = "DeskModeSwitch"
	_desk_mode_switch_root.position = Vector3(DESK_MODE_SWITCH_POS_XZ.x, DESK_SURFACE_Y, DESK_MODE_SWITCH_POS_XZ.y)
	_desk_mode_switch_root.rotation = Vector3(0.0, deg_to_rad(DESK_MODE_SWITCH_YAW_DEG), 0.0)
	var switch_meshes: Dictionary = ProceduralMeshBakery.build_desk_mode_switch_mesh()

	var switch_wood: MeshInstance3D = MeshInstance3D.new()
	switch_wood.name = "SwitchBaseWoodMesh"
	switch_wood.mesh = switch_meshes.get("base_wood_mesh", null) as ArrayMesh
	switch_wood.material_override = _desk_top_material
	switch_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk_mode_switch_root.add_child(switch_wood)

	var switch_brass: MeshInstance3D = MeshInstance3D.new()
	switch_brass.name = "SwitchBaseBrassMesh"
	switch_brass.mesh = switch_meshes.get("base_brass_mesh", null) as ArrayMesh
	switch_brass.material_override = lamp_metal_mat
	switch_brass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk_mode_switch_root.add_child(switch_brass)

	_desk_mode_switch_lever_pivot = Node3D.new()
	_desk_mode_switch_lever_pivot.name = "SwitchLeverPivot"
	_desk_mode_switch_lever_pivot.position = switch_meshes.get("lever_pivot_local", Vector3(0.0, 0.024, 0.0)) as Vector3
	_desk_mode_switch_lever_pivot.rotation = Vector3(0.0, 0.0, DESK_MODE_SWITCH_TEXT_TILT_RAD)
	_desk_mode_switch_root.add_child(_desk_mode_switch_lever_pivot)

	_desk_mode_switch_lever_mesh = MeshInstance3D.new()
	_desk_mode_switch_lever_mesh.name = "SwitchLeverMesh"
	_desk_mode_switch_lever_mesh.mesh = switch_meshes.get("lever_mesh", null) as ArrayMesh
	_desk_mode_switch_lever_mesh.material_override = lamp_metal_mat
	_desk_mode_switch_lever_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_desk_mode_switch_lever_pivot.add_child(_desk_mode_switch_lever_mesh)

	_desk_mode_switch_body = StaticBody3D.new()
	_desk_mode_switch_body.name = "DeskModeSwitchBody"
	_desk_mode_switch_body.collision_layer = COLLISION_LAYER_DESK
	_desk_mode_switch_body.collision_mask = 0
	var switch_collider: CollisionShape3D = CollisionShape3D.new()
	switch_collider.name = "DeskModeSwitchCollider"
	var switch_shape: BoxShape3D = BoxShape3D.new()
	switch_shape.size = Vector3(0.11, 0.08, 0.08)
	switch_collider.shape = switch_shape
	switch_collider.position = Vector3(0.0, 0.04, 0.0)
	_desk_mode_switch_body.add_child(switch_collider)
	_desk_mode_switch_root.add_child(_desk_mode_switch_body)

	desk_root.add_child(_desk_mode_switch_root)

	var lamp_parts: Dictionary = ProceduralMeshBakery.build_desk_lamp_parts(
		0.135,
		lamp_base_height,
		lamp_stem_height,
		lamp_shade_height,
		lamp_shade_bottom_radius,
		0.082,
		18
	)
	var crafted_shade_bottom_y: float = float(lamp_parts.get("shade_bottom_y", lamp_shade_bottom_y))
	var crafted_bulb_y: float = float(lamp_parts.get("bulb_y", crafted_shade_bottom_y + lamp_shade_height * 0.42))

	_lamp_root = Node3D.new()
	_lamp_root.name = "DeskLampRoot"
	_lamp_root.position = Vector3(lamp_x, DESK_SURFACE_Y, lamp_z)
	desk_root.add_child(_lamp_root)

	_lamp_lean_pivot = Node3D.new()
	_lamp_lean_pivot.name = "LampLeanPivot"
	_lamp_lean_pivot.position = Vector3.ZERO
	_lamp_root.add_child(_lamp_lean_pivot)

	var lamp_brass_mat: StandardMaterial3D = _material_factory.get_lamp_brass_material(MATERIAL_TEX_SIZE)
	_lamp_brass_fresnel_material = lamp_brass_mat.next_pass as ShaderMaterial
	_lamp_brass_node = MeshInstance3D.new()
	_lamp_brass_node.name = "LampBrassMesh"
	_lamp_brass_node.mesh = lamp_parts.get("brass_mesh", null) as ArrayMesh
	_lamp_brass_node.material_override = lamp_brass_mat
	_lamp_lean_pivot.add_child(_lamp_brass_node)

	_lamp_shade_outer_node = MeshInstance3D.new()
	_lamp_shade_outer_node.name = "LampShadeOuterMesh"
	_lamp_shade_outer_node.mesh = lamp_parts.get("shade_outer_mesh", null) as ArrayMesh
	_lamp_shade_outer_material = (
		_material_factory.get_lamp_shade_outer_material(MATERIAL_TEX_SIZE).duplicate() as StandardMaterial3D
	)
	_lamp_shade_outer_base_emission_energy = _lamp_shade_outer_material.emission_energy_multiplier
	_lamp_shade_outer_node.material_override = _lamp_shade_outer_material
	_lamp_lean_pivot.add_child(_lamp_shade_outer_node)

	_lamp_shade_inner_node = MeshInstance3D.new()
	_lamp_shade_inner_node.name = "LampShadeInnerMesh"
	_lamp_shade_inner_node.mesh = lamp_parts.get("shade_inner_mesh", null) as ArrayMesh
	_lamp_shade_inner_material = (
		_material_factory.get_lamp_shade_inner_material(MATERIAL_TEX_SIZE).duplicate() as StandardMaterial3D
	)
	_lamp_shade_inner_base_albedo = _lamp_shade_inner_material.albedo_color
	_lamp_shade_inner_base_emission_energy = _lamp_shade_inner_material.emission_energy_multiplier
	_lamp_shade_inner_node.material_override = _lamp_shade_inner_material
	_lamp_shade_inner_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_lean_pivot.add_child(_lamp_shade_inner_node)

	_lamp_inner_glow_node = MeshInstance3D.new()
	_lamp_inner_glow_node.name = "LampInnerGlow"
	_lamp_inner_glow_node.mesh = ProceduralMeshBakery.build_lamp_inner_glow_mesh(0.064, 0.158, 0.132, 24)
	_lamp_inner_glow_material = (
		_material_factory.get_lamp_inner_glow_material().duplicate() as StandardMaterial3D
	)
	_lamp_inner_glow_base_albedo = _lamp_inner_glow_material.albedo_color
	_lamp_inner_glow_base_emission_energy = _lamp_inner_glow_material.emission_energy_multiplier
	_lamp_inner_glow_node.material_override = _lamp_inner_glow_material
	_lamp_inner_glow_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_inner_glow_node.position = Vector3(0.0, crafted_shade_bottom_y, 0.0)
	_lamp_lean_pivot.add_child(_lamp_inner_glow_node)

	_lamp_light_cone_node = MeshInstance3D.new()
	_lamp_light_cone_node.name = "LampLightCone"
	_lamp_light_cone_node.mesh = ProceduralMeshBakery.build_lamp_light_cone_mesh()
	_lamp_light_cone_material = (
		_material_factory.get_lamp_light_cone_material().duplicate() as ShaderMaterial
	)
	_lamp_light_cone_node.material_override = _lamp_light_cone_material
	_lamp_light_cone_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp_light_cone_node.position = Vector3(0.0, crafted_shade_bottom_y, 0.0)
	_lamp_lean_pivot.add_child(_lamp_light_cone_node)

	_set_contact_shadow_instance(
		CONTACT_SHADOW_IDX_LAMP,
		Vector3(lamp_x, DESK_SURFACE_Y + 0.0015, lamp_z),
		Vector2(0.36, 0.36),
		"radial",
		0.62
	)

	var bulb_node: MeshInstance3D = MeshInstance3D.new()
	bulb_node.name = "LampBulbVisual"
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.032
	bulb_mesh.height = 0.064
	bulb_mesh.radial_segments = 12
	bulb_mesh.rings = 8
	bulb_node.mesh = bulb_mesh
	_bulb_material = StandardMaterial3D.new()
	_bulb_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bulb_material.albedo_color = BULB_BASE_COLOR
	_bulb_base_albedo = _bulb_material.albedo_color
	_bulb_base_emission_enabled = _bulb_material.emission_enabled
	_bulb_base_emission = _bulb_material.emission
	_bulb_base_emission_energy = _bulb_material.emission_energy_multiplier
	bulb_node.material_override = _bulb_material
	bulb_node.position = Vector3(0.0, crafted_bulb_y, 0.0)
	_lamp_lean_pivot.add_child(bulb_node)

	# Única luz dinâmica ativa na cena
	_desk_light = OmniLight3D.new()
	_desk_light.name = "WarmDeskLight"
	_desk_light.position = Vector3(lamp_x - 0.34, 1.34, lamp_z + 0.34)
	_desk_light.light_color = WARM_LAMP_COLOR
	_desk_light.light_energy = WARM_LAMP_BASE_ENERGY
	_desk_light.omni_range = 15.5
	_desk_light.omni_attenuation = 1.45
	_desk_light.shadow_enabled = false
	_lamp_base_energy = _desk_light.light_energy
	desk_root.add_child(_desk_light)

	var dust_cone_height: float = maxf(crafted_shade_bottom_y - DUST_DESK_CLEARANCE_Y, 0.08)
	_build_gpu_dust_multimesh(
		_lamp_lean_pivot,
		Vector3(0.0, crafted_shade_bottom_y, 0.0),
		dust_cone_height
	)

	_desk_clock_rig = DeskClockRig.new()
	_desk_clock_rig.name = "DeskClockRig"
	_desk_clock_rig.position = Vector3(DESK_CLOCK_POS_XZ.x, DESK_SURFACE_Y, DESK_CLOCK_POS_XZ.y)
	_desk_clock_rig.rotation = Vector3(0.0, deg_to_rad(DESK_CLOCK_YAW_DEG), 0.0)
	desk_root.add_child(_desk_clock_rig)
	_desk_clock_rig.ensure_initialized()
	if not _desk_clock_rig.second_ticked.is_connected(_on_desk_clock_second_ticked):
		_desk_clock_rig.second_ticked.connect(_on_desk_clock_second_ticked)
	_refresh_desk_clock_stats(true)

	_build_postit_pads(desk_root)
	_sync_desk_small_analytical_shadows()
	_apply_effective_lamp_lighting()


func _build_gpu_dust_multimesh(parent_node: Node3D, local_origin: Vector3, cone_height: float) -> void:
	_dust_multimesh_node = MultiMeshInstance3D.new()
	_dust_multimesh_node.name = "LampDustMultiMesh"
	_dust_multimesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_multimesh_node.extra_cull_margin = 1.0
	_dust_multimesh_node.position = local_origin

	var dust_quad: QuadMesh = QuadMesh.new()
	dust_quad.size = Vector2(0.014, 0.014)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.use_custom_data = true
	mm.mesh = dust_quad
	mm.instance_count = DUST_PARTICLE_COUNT

	var dust_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	dust_rng.seed = 9025
	for idx: int in range(DUST_PARTICLE_COUNT):
		var scale_factor: float = dust_rng.randf_range(0.65, 1.35)
		mm.set_instance_transform(
			idx,
			Transform3D(Basis.from_scale(Vector3(scale_factor, scale_factor, scale_factor)), Vector3.ZERO)
		)
		mm.set_instance_custom_data(
			idx,
			Color(
				dust_rng.randf_range(0.0, TAU),
				dust_rng.randf_range(0.08, 1.0),
				dust_rng.randf_range(0.18, 0.52),
				dust_rng.randf_range(0.0, 1.0)
			)
		)

	if _psych_dust_shader == null:
		_psych_dust_shader = Shader.new()
		_psych_dust_shader.code = PSYCH_GPU_DUST_SHADER_CODE
	_dust_material = ShaderMaterial.new()
	_dust_material.shader = _psych_dust_shader
	_dust_material.render_priority = 1
	_dust_material.set_shader_parameter("dust_color", Color(1.0, 0.90, 0.72, 0.28))
	_dust_material.set_shader_parameter("flicker_multiplier", 1.0)
	_dust_material.set_shader_parameter("turbulence_impulse", 0.0)
	_dust_material.set_shader_parameter("dust_time", _psych_dust_time)
	_dust_material.set_shader_parameter("cone_height", cone_height)
	_dust_material.set_shader_parameter("cone_top_radius", 0.16)
	_dust_material.set_shader_parameter("cone_bottom_radius", 0.52)
	_dust_multimesh_node.multimesh = mm
	_dust_multimesh_node.material_override = _dust_material
	parent_node.add_child(_dust_multimesh_node)


func get_contact_shadow_multimesh() -> MultiMeshInstance3D:
	return _contact_shadows_multimesh


func get_contact_shadow_transform(idx: int) -> Transform3D:
	if idx < 0 or idx >= _contact_shadow_transforms.size():
		return Transform3D.IDENTITY
	return _contact_shadow_transforms[idx]


func get_shelf_shadow_multimesh() -> MultiMeshInstance3D:
	return _shelf_shadows_multimesh


func get_shelf_shadow_count() -> int:
	return _shelf_shadow_transforms.size()


func get_shelf_shadow_transform(idx: int) -> Transform3D:
	if idx < 0 or idx >= _shelf_shadow_transforms.size():
		return Transform3D.IDENTITY
	return _shelf_shadow_transforms[idx]


func _build_shelf_shadows_multimesh() -> void:
	if _shelves_root == null or _material_factory == null:
		return
	_shelf_shadows_multimesh = MultiMeshInstance3D.new()
	_shelf_shadows_multimesh.name = "ShelfShadowsMultiMesh"
	_shelf_shadows_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shelf_shadows_multimesh.extra_cull_margin = 16.0
	_shelf_shadows_multimesh.visible = false

	var unit_plane: PlaneMesh = PlaneMesh.new()
	unit_plane.size = Vector2(1.0, 1.0)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.use_custom_data = false
	mm.mesh = unit_plane
	mm.instance_count = 0

	_shelf_shadows_material = (
		_material_factory.get_shelf_projected_shadow_material().duplicate() as ShaderMaterial
	)
	_shelf_shadows_multimesh.multimesh = mm
	_shelf_shadows_multimesh.material_override = _shelf_shadows_material
	_shelf_shadow_transforms.clear()
	_shelves_root.add_child(_shelf_shadows_multimesh)


func _rebuild_shelf_shadows_multimesh() -> void:
	_shelf_shadow_transforms.clear()
	if _shelf_shadows_multimesh == null or _shelf_shadows_multimesh.multimesh == null:
		return
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf):
			continue
		if shelf.get_elevation_tier() != 0:
			continue
		var slot_desc: Dictionary = shelf.get_slot_descriptor()
		var pos: Vector3 = shelf.position
		var yaw: float = shelf.rotation.y
		var use_live_transform: bool = (shelf == _dread_mutated_shelf and _dread_mutated_shelf_has_canonical)
		if not use_live_transform and not slot_desc.is_empty():
			var fallback_xf: Transform3D = slot_desc.get("transform", Transform3D.IDENTITY) as Transform3D
			pos = slot_desc.get("position", fallback_xf.origin) as Vector3
			yaw = float(slot_desc.get("yaw", fallback_xf.basis.get_euler().y))
		var basis: Basis = Basis(Vector3.UP, yaw) * Basis.from_scale(
			Vector3(SHELF_SHADOW_QUAD_WIDTH, 1.0, SHELF_SHADOW_QUAD_DEPTH)
		)
		var xf: Transform3D = Transform3D(basis, Vector3(pos.x, SHELF_SHADOW_Y, pos.z))
		_shelf_shadow_transforms.append(xf)

	var mm: MultiMesh = _shelf_shadows_multimesh.multimesh
	mm.instance_count = _shelf_shadow_transforms.size()
	for i: int in range(_shelf_shadow_transforms.size()):
		mm.set_instance_transform(i, _shelf_shadow_transforms[i])
	_shelf_shadows_multimesh.visible = not _shelf_shadow_transforms.is_empty()


func _build_desk_contact_shadows_multimesh(desk_root: StaticBody3D) -> void:
	_contact_shadows_multimesh = MultiMeshInstance3D.new()
	_contact_shadows_multimesh.name = "DeskContactShadowsMultiMesh"
	_contact_shadows_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact_shadows_multimesh.extra_cull_margin = 0.5

	var unit_plane: PlaneMesh = PlaneMesh.new()
	unit_plane.size = Vector2(1.0, 1.0)

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.use_custom_data = true
	mm.mesh = unit_plane
	mm.instance_count = DESK_CONTACT_SHADOW_COUNT
	_contact_shadow_transforms.resize(DESK_CONTACT_SHADOW_COUNT)
	_contact_shadow_transforms.fill(Transform3D.IDENTITY)

	_contact_shadows_multimesh.multimesh = mm
	_contact_shadows_multimesh.material_override = _material_factory.get_contact_shadow_sdf_material(
		"rounded_rect",
		0.54
	)
	desk_root.add_child(_contact_shadows_multimesh)
	_hide_legacy_contact_shadow_instance(CONTACT_SHADOW_IDX_MODE_SWITCH)
	for idx: int in range(
		CONTACT_SHADOW_IDX_POSTIT_BASE,
		CONTACT_SHADOW_IDX_POSTIT_BASE + PostitQuery.VALID_COLORS.size()
	):
		_hide_legacy_contact_shadow_instance(idx)


func _hide_legacy_contact_shadow_instance(idx: int) -> void:
	if _contact_shadows_multimesh == null or _contact_shadows_multimesh.multimesh == null:
		return
	var mm: MultiMesh = _contact_shadows_multimesh.multimesh
	if idx < 0 or idx >= mm.instance_count:
		return
	mm.set_instance_transform(
		idx,
		Transform3D(
			Basis.IDENTITY.scaled(Vector3.ZERO),
			Vector3(0.0, DESK_SURFACE_Y + 0.0015, 0.0)
		)
	)
	mm.set_instance_custom_data(idx, Color(0.0, 0.0, 0.0, 0.0))


func get_desk_small_shadow_casters_snapshot() -> Dictionary:
	if _desk_small_shadow_material == null:
		return {
			"count": 0,
			"pos_yaw": PackedVector4Array(),
			"ext_op": PackedVector4Array(),
			"rot_reach": PackedVector4Array(),
		}
	return {
		"count": int(_desk_small_shadow_material.get_shader_parameter("u_small_caster_count")),
		"pos_yaw": _desk_small_shadow_material.get_shader_parameter("u_small_caster_pos_yaw"),
		"ext_op": _desk_small_shadow_material.get_shader_parameter("u_small_caster_ext_op"),
		"rot_reach": _desk_small_shadow_material.get_shader_parameter("u_small_caster_rot_reach"),
	}


func _is_desk_small_shadow_visible(node: Node3D) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var current: Node = node
	while current != null:
		if current is Node3D and not (current as Node3D).visible:
			return false
		if current == _desk_root:
			return true
		current = current.get_parent()
	return false


func _append_small_desk_shadow_box(
	descriptors: Array[Dictionary],
	center: Vector3,
	half_extents: Vector3,
	yaw: float,
	weight: float
) -> void:
	if descriptors.size() >= DeskShadowConfig.MAX_SMALL_DESK_CASTERS:
		return
	descriptors.append({
		"center": center,
		"half_extents": half_extents,
		"yaw": yaw,
		"weight": clampf(weight, 0.0, 1.0),
	})


func _sync_desk_small_analytical_shadows() -> void:
	if _desk_small_shadow_material == null:
		return
	if _user_settings != null and not _user_settings.desk_item_shadows_enabled:
		var empty_descriptors: Array[Dictionary] = []
		var empty_packed: Dictionary = DeskShadowConfig.pack_small_desk_casters(empty_descriptors)
		var empty_count: int = int(empty_packed["count"])
		var empty_pos_yaw: PackedVector4Array = empty_packed["pos_yaw"] as PackedVector4Array
		var empty_ext_op: PackedVector4Array = empty_packed["ext_op"] as PackedVector4Array
		var empty_rot_reach: PackedVector4Array = empty_packed["rot_reach"] as PackedVector4Array
		if (
			empty_count == _last_small_shadow_count
			and empty_pos_yaw == _last_small_shadow_pos_yaw
			and empty_ext_op == _last_small_shadow_ext_op
			and empty_rot_reach == _last_small_shadow_rot_reach
		):
			return
		_last_small_shadow_count = empty_count
		_last_small_shadow_pos_yaw = empty_pos_yaw
		_last_small_shadow_ext_op = empty_ext_op
		_last_small_shadow_rot_reach = empty_rot_reach
		DeskShadowConfig.apply_packed_small_desk_casters(_desk_small_shadow_material, empty_packed)
		return
	var descriptors: Array[Dictionary] = []
	var lamp_weight: float = 1.0 if _lamp_on else 0.5

	for color_key: String in PostitQuery.VALID_COLORS:
		var pad: StaticBody3D = _postit_pads.get(color_key, null) as StaticBody3D
		if pad == null or not _is_desk_small_shadow_visible(pad):
			continue
		var pad_visual: MeshInstance3D = pad.get_node_or_null("PadMesh") as MeshInstance3D
		var pad_mesh: BoxMesh = pad_visual.mesh as BoxMesh if pad_visual != null else null
		if pad_mesh == null:
			continue
		_append_small_desk_shadow_box(
			descriptors,
			pad.position,
			pad_mesh.size * 0.5,
			pad.rotation.y,
			0.34 * lamp_weight
		)

	if _desk_mode_switch_root != null and _is_desk_small_shadow_visible(_desk_mode_switch_root):
		var switch_mesh_node: MeshInstance3D = (
			_desk_mode_switch_root.get_node_or_null("SwitchBaseWoodMesh") as MeshInstance3D
		)
		if switch_mesh_node != null and switch_mesh_node.mesh != null:
			var switch_aabb: AABB = switch_mesh_node.mesh.get_aabb()
			var switch_center: Vector3 = (
				_desk_mode_switch_root.position
				+ _desk_mode_switch_root.basis * (switch_aabb.position + switch_aabb.size * 0.5)
			)
			_append_small_desk_shadow_box(
				descriptors,
				switch_center,
				switch_aabb.size * 0.5,
				_desk_mode_switch_root.rotation.y,
				0.36 * lamp_weight
			)

	if _desk_clock_rig != null and _is_desk_small_shadow_visible(_desk_clock_rig):
		var clock_box: Dictionary = _desk_clock_rig.get_shadow_caster_box()
		_append_small_desk_shadow_box(
			descriptors,
			clock_box["center"] as Vector3,
			clock_box["half_extents"] as Vector3,
			float(clock_box["yaw"]),
			0.42 * lamp_weight
		)

	var slip_anchor: MeshInstance3D = null
	var slip_bounds_min: Vector2 = Vector2.ZERO
	var slip_bounds_max: Vector2 = Vector2.ZERO
	var slip_min_y: float = INF
	var slip_max_y: float = -INF
	var slip_bounds_initialized: bool = false
	for slip_node: MeshInstance3D in _menger_desk_slip_nodes:
		if not _is_desk_small_shadow_visible(slip_node):
			continue
		var card_mesh: BoxMesh = slip_node.mesh as BoxMesh
		if card_mesh == null:
			continue
		if slip_anchor == null:
			slip_anchor = slip_node
		var slip_yaw: float = slip_anchor.rotation.y
		var inverse_slip_basis: Basis = Basis(Vector3.UP, -slip_yaw)
		var center_local: Vector3 = inverse_slip_basis * Vector3(
			slip_node.position.x - slip_anchor.position.x,
			0.0,
			slip_node.position.z - slip_anchor.position.z
		)
		var relative_basis: Basis = inverse_slip_basis * Basis(Vector3.UP, slip_node.rotation.y)
		var half_extent: Vector2 = Vector2(
			(
				absf(relative_basis.x.x) * card_mesh.size.x
				+ absf(relative_basis.z.x) * card_mesh.size.z
			) * 0.5,
			(
				absf(relative_basis.x.z) * card_mesh.size.x
				+ absf(relative_basis.z.z) * card_mesh.size.z
			) * 0.5
		)
		var center_2d: Vector2 = Vector2(center_local.x, center_local.z)
		var card_min: Vector2 = center_2d - half_extent
		var card_max: Vector2 = center_2d + half_extent
		if not slip_bounds_initialized:
			slip_bounds_min = card_min
			slip_bounds_max = card_max
			slip_bounds_initialized = true
		else:
			slip_bounds_min = Vector2(
				minf(slip_bounds_min.x, card_min.x),
				minf(slip_bounds_min.y, card_min.y)
			)
			slip_bounds_max = Vector2(
				maxf(slip_bounds_max.x, card_max.x),
				maxf(slip_bounds_max.y, card_max.y)
			)
		slip_min_y = minf(slip_min_y, slip_node.position.y - card_mesh.size.y * 0.5)
		slip_max_y = maxf(slip_max_y, slip_node.position.y + card_mesh.size.y * 0.5)
	if slip_anchor != null and slip_bounds_initialized:
		var slip_yaw: float = slip_anchor.rotation.y
		var slip_basis: Basis = Basis(Vector3.UP, slip_yaw)
		var bounds_center: Vector2 = (slip_bounds_min + slip_bounds_max) * 0.5
		var slip_center: Vector3 = slip_anchor.position + slip_basis * Vector3(
			bounds_center.x,
			0.0,
			bounds_center.y
		)
		slip_center.y = (slip_min_y + slip_max_y) * 0.5
		var bounds_size: Vector2 = slip_bounds_max - slip_bounds_min
		_append_small_desk_shadow_box(
			descriptors,
			slip_center,
			Vector3(bounds_size.x * 0.5, (slip_max_y - slip_min_y) * 0.5, bounds_size.y * 0.5),
			slip_yaw,
			0.36 * lamp_weight
		)

	if _menger_desk_codex_node != null and _is_desk_small_shadow_visible(_menger_desk_codex_node):
		var codex_yaw: float = _menger_desk_codex_node.rotation.y
		var codex_center: Vector3 = _menger_desk_codex_node.position + Basis(
			Vector3.UP,
			codex_yaw
		) * Vector3(0.00775, 0.0, 0.0)
		_append_small_desk_shadow_box(
			descriptors,
			codex_center,
			Vector3(0.095, 0.018, 0.12),
			codex_yaw,
			0.38 * lamp_weight
		)

	if _menger_desk_fork_node != null and _is_desk_small_shadow_visible(_menger_desk_fork_node):
		var fork_yaw: float = _menger_desk_fork_node.rotation.y
		var fork_basis: Basis = Basis(Vector3.UP, fork_yaw)
		var fork_half_height: float = _menger_desk_fork_node.mesh.get_aabb().size.y * 0.5
		_append_small_desk_shadow_box(
			descriptors,
			_menger_desk_fork_node.position + fork_basis * Vector3(0.0, 0.0, -0.055),
			Vector3(0.005, fork_half_height, 0.0275),
			fork_yaw,
			0.34 * lamp_weight
		)
		for fork_x: float in [-0.018, 0.018]:
			_append_small_desk_shadow_box(
				descriptors,
				_menger_desk_fork_node.position + fork_basis * Vector3(fork_x, 0.0, 0.032),
				Vector3(0.0045, fork_half_height, 0.049),
				fork_yaw,
				0.34 * lamp_weight
			)

	if _menger_desk_loupe_node != null and _is_desk_small_shadow_visible(_menger_desk_loupe_node):
		var loupe_yaw: float = _menger_desk_loupe_node.rotation.y
		var loupe_basis: Basis = Basis(Vector3.UP, loupe_yaw)
		_append_small_desk_shadow_box(
			descriptors,
			_menger_desk_loupe_node.position + loupe_basis * Vector3(0.0, 0.0, 0.088),
			Vector3(0.007, 0.005, 0.046),
			loupe_yaw,
			0.36 * lamp_weight
		)
		_append_small_desk_shadow_box(
			descriptors,
			_menger_desk_loupe_node.position,
			Vector3(0.048, 0.006, 0.048),
			loupe_yaw,
			0.36 * lamp_weight
		)

	if _menger_desk_letter_node != null and _is_desk_small_shadow_visible(_menger_desk_letter_node):
		_append_small_desk_shadow_box(
			descriptors,
			_menger_desk_letter_node.position + Vector3(0.0, 0.003, 0.0),
			Vector3(0.075, 0.012, 0.095),
			_menger_desk_letter_node.rotation.y,
			0.32 * lamp_weight
		)

	var packed: Dictionary = DeskShadowConfig.pack_small_desk_casters(
		descriptors,
		_compute_lamp_world_pos(),
		DESK_SURFACE_Y
	)
	var count: int = int(packed["count"])
	var pos_yaw: PackedVector4Array = packed["pos_yaw"] as PackedVector4Array
	var ext_op: PackedVector4Array = packed["ext_op"] as PackedVector4Array
	var rot_reach: PackedVector4Array = packed["rot_reach"] as PackedVector4Array
	if (
		count == _last_small_shadow_count
		and pos_yaw == _last_small_shadow_pos_yaw
		and ext_op == _last_small_shadow_ext_op
		and rot_reach == _last_small_shadow_rot_reach
	):
		return
	_last_small_shadow_count = count
	_last_small_shadow_pos_yaw = pos_yaw
	_last_small_shadow_ext_op = ext_op
	_last_small_shadow_rot_reach = rot_reach
	DeskShadowConfig.apply_packed_small_desk_casters(_desk_small_shadow_material, packed)


func _set_contact_shadow_instance(
	idx: int,
	pos: Vector3,
	size: Vector2,
	shape: String,
	opacity: float,
	yaw_rad: float = 0.0
) -> void:
	if _contact_shadows_multimesh == null or _contact_shadows_multimesh.multimesh == null:
		return
	var mm: MultiMesh = _contact_shadows_multimesh.multimesh
	if idx < 0 or idx >= mm.instance_count:
		return
	var basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis.from_scale(Vector3(size.x, 1.0, size.y))
	var xf: Transform3D = Transform3D(basis, pos)
	if idx < _contact_shadow_transforms.size():
		_contact_shadow_transforms[idx] = xf
	mm.set_instance_transform(idx, xf)
	mm.set_instance_custom_data(
		idx,
		ProceduralMaterialFactory.pack_contact_shadow_custom_data(shape, opacity)
	)


func _track_contact_shadow_transform(idx: int, pos: Vector3, size: Vector2, yaw_rad: float) -> void:
	if idx < 0 or idx >= _contact_shadow_transforms.size():
		return
	var basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis.from_scale(Vector3(size.x, 1.0, size.y))
	_contact_shadow_transforms[idx] = Transform3D(basis, pos)


func _sync_lectern_contact_shadow() -> void:
	if _desk_lectern_root == null or not is_instance_valid(_desk_lectern_root):
		return
	_set_contact_shadow_instance(
		CONTACT_SHADOW_IDX_LECTERN,
		_desk_lectern_root.position + Vector3(0.0, 0.0015, 0.0),
		Vector2(LECTERN_WIDTH + 0.08, LECTERN_DEPTH + 0.08),
		"rounded_rect",
		0.50,
		_desk_lectern_root.rotation.y
	)


func _build_postit_pads(desk_root: StaticBody3D) -> void:
	var pad_mesh: BoxMesh = BoxMesh.new()
	pad_mesh.size = POSTIT_PAD_SIZE
	var pad_shape: BoxShape3D = BoxShape3D.new()
	pad_shape.size = Vector3(POSTIT_PAD_SIZE.x + 0.014, 0.04, POSTIT_PAD_SIZE.z + 0.014)

	for idx: int in range(PostitQuery.VALID_COLORS.size()):
		var color_key: String = PostitQuery.VALID_COLORS[idx]
		var base_y: float = DESK_SURFACE_Y + POSTIT_PAD_SIZE.y * 0.5

		var pad_body: StaticBody3D = StaticBody3D.new()
		pad_body.name = "PostitPad_%s" % color_key
		pad_body.collision_layer = COLLISION_LAYER_POSTIT_PAD
		pad_body.collision_mask = 0
		var pad_position: Vector3 = Vector3(
			POSTIT_PAD_ORIGIN_XZ.x + float(idx) * POSTIT_PAD_STEP_XZ.x,
			base_y,
			POSTIT_PAD_ORIGIN_XZ.y + float(idx) * POSTIT_PAD_STEP_XZ.y
		)
		var pad_yaw: float = deg_to_rad(POSTIT_PAD_YAWS_DEG[idx % POSTIT_PAD_YAWS_DEG.size()])
		pad_body.position = pad_position
		pad_body.rotation = Vector3(0.0, pad_yaw, 0.0)
		pad_body.set_meta("postit_color", color_key)
		pad_body.set_meta("base_y", base_y)
		pad_body.set_meta("base_yaw", pad_yaw)
		var legacy_shadow_idx: int = CONTACT_SHADOW_IDX_POSTIT_BASE + idx
		_postit_pad_shadow_indices[color_key] = legacy_shadow_idx
		_track_contact_shadow_transform(
			legacy_shadow_idx,
			Vector3(pad_position.x, DESK_SURFACE_Y + 0.0015, pad_position.z),
			Vector2(0.074, 0.074),
			pad_yaw
		)

		var pad_visual: MeshInstance3D = MeshInstance3D.new()
		pad_visual.name = "PadMesh"
		pad_visual.mesh = pad_mesh
		pad_visual.material_override = ShelfBlock.get_postit_material(color_key)
		pad_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad_body.add_child(pad_visual)

		var pad_collider: CollisionShape3D = CollisionShape3D.new()
		pad_collider.name = "PadCollider"
		pad_collider.shape = pad_shape
		pad_body.add_child(pad_collider)

		desk_root.add_child(pad_body)
		_postit_pads[color_key] = pad_body


func _set_desk_top_highlight(enabled: bool) -> void:
	if _desk_wood_node == null:
		return
	if _desk_bounce_material != null:
		_desk_bounce_material.set_shader_parameter(
			"bounce_strength",
			DESK_BOUNCE_STRENGTH_HOVER if enabled else DESK_BOUNCE_STRENGTH_NORMAL
		)
		_desk_bounce_material.set_shader_parameter(
			"albedo_color",
			Color(1.06, 1.04, 1.0, 1.0) if enabled else Color.WHITE
		)
		_desk_wood_node.material_override = _desk_bounce_material
		return
	if _desk_top_material == null:
		return
	if enabled:
		if _desk_top_hover_material == null:
			_desk_top_hover_material = _desk_top_material.duplicate() as StandardMaterial3D
			_desk_top_hover_material.albedo_color = _desk_top_material.albedo_color.lerp(
				DESK_WOOD_HIGHLIGHT,
				0.08
			)
		_desk_wood_node.material_override = _desk_top_hover_material
	else:
		_desk_wood_node.material_override = _desk_top_material


func _build_player_and_camera() -> void:
	_player_body = CharacterBody3D.new()
	_player_body.name = "PlayerBody"
	_player_body.position = PLAYER_START_POS
	_player_body.collision_layer = 0
	_player_body.collision_mask = ShelfBlock.COLLISION_LAYER_SHELF | COLLISION_LAYER_FLOOR | COLLISION_LAYER_DESK
	add_child(_player_body)

	var body_shape_node: CollisionShape3D = CollisionShape3D.new()
	body_shape_node.name = "PlayerCollider"
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = PLAYER_COLLIDER_RADIUS
	capsule.height = PLAYER_COLLIDER_HEIGHT
	body_shape_node.shape = capsule
	body_shape_node.position = Vector3(0.0, PLAYER_COLLIDER_HEIGHT * 0.5, 0.0)
	_player_body.add_child(body_shape_node)

	_camera_pivot = Node3D.new()
	_camera_pivot.name = "FirstPersonCameraPivot"
	_camera_pivot.position = Vector3(0.0, PLAYER_EYE_HEIGHT, 0.0)
	_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)
	_player_body.add_child(_camera_pivot)

	_camera = Camera3D.new()
	_camera.name = "DeskCamera"
	_camera.fov = 58.0
	_camera.near = 0.03
	_camera.far = 90.0
	_camera.current = true
	_camera_pivot.add_child(_camera)

	_hand_book_pivot = Node3D.new()
	_hand_book_pivot.name = "HandBookPivot"
	_hand_book_pivot.position = HAND_BOOK_BASE_POS
	_hand_book_pivot.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-24.0), deg_to_rad(6.0))
	_hand_book_pivot.visible = false
	_camera.add_child(_hand_book_pivot)

	_hand_book_mesh_node = MeshInstance3D.new()
	_hand_book_mesh_node.name = "HandBookMesh"
	_hand_book_mesh_node.mesh = ShelfBlock.get_closed_book_mesh(
		ShelfBlock.CLOSED_BOOK_MESH_BASE_SIZE,
		_carried_book_rib_count
	)
	_hand_book_mesh_node.scale = ShelfBlock.get_closed_book_mesh_scale(
		ShelfBlock.CLOSED_BOOK_MESH_BASE_SIZE
	)
	_hand_book_mesh_node.rotation.y = deg_to_rad(55.0)
	_hand_page_edges_material = _material_factory.get_paper_material(
		"page_edges",
		MATERIAL_TEX_SIZE
	)
	_hand_book_mesh_node.set_surface_override_material(
		0,
		_material_factory.get_book_cover_material("default", MATERIAL_TEX_SIZE)
	)
	_hand_book_mesh_node.set_surface_override_material(1, _hand_page_edges_material)
	_hand_book_pivot.add_child(_hand_book_mesh_node)


func _build_audio() -> void:
	_audio_player = VoidAudioPlayer.new()
	_audio_player.name = "VoidAudioPlayer"
	add_child(_audio_player)


func _mark_user_settings_dirty() -> void:
	_user_settings_dirty = true
	_user_settings_save_debounce_sec = USER_SETTINGS_SAVE_DEBOUNCE_SEC


func _step_user_settings_save_debounce(delta: float) -> void:
	if not _user_settings_dirty or not _auto_save_enabled or _settings_path.is_empty():
		return
	if _user_settings_save_debounce_sec <= 0.0:
		return
	_user_settings_save_debounce_sec = maxf(0.0, _user_settings_save_debounce_sec - maxf(delta, 0.0))
	if _user_settings_save_debounce_sec <= 0.0 and _user_settings != null:
		_user_settings.save_to_path(_settings_path)
		_user_settings_dirty = false


func _on_master_volume_changed(volume: float) -> void:
	if _audio_player == null:
		return
	var norm_vol: float = clampf(volume, 0.0, 1.0)
	_audio_player.set_master_volume(norm_vol)
	if _user_settings != null:
		_user_settings.master_volume = norm_vol
		_mark_user_settings_dirty()
	if _pause_menu != null:
		_pause_menu.set_master_volume(norm_vol)


func _build_atmosphere_overlay() -> void:
	var atmo_layer: CanvasLayer = CanvasLayer.new()
	atmo_layer.name = "AtmosphereLayer"
	atmo_layer.layer = 5
	add_child(atmo_layer)

	_atmosphere_overlay = AtmosphereOverlay.new()
	_atmosphere_overlay.name = "AtmosphereOverlay"
	atmo_layer.add_child(_atmosphere_overlay)


func _build_hud() -> void:
	_hud = DeskHud.new()
	_hud.name = "DeskHud"
	_hud.layer = 6
	add_child(_hud)
	_hud.raise_all_requested.connect(_on_raise_all_requested)
	_hud.filter_tag_requested.connect(_on_filter_tag_requested)
	_hud.collapse_requested.connect(_on_collapse_requested)
	_hud.open_reader_requested.connect(_on_open_reader_requested)
	_hud.import_requested.connect(_on_open_import_requested)
	_hud.walk_mode_toggle_requested.connect(_on_walk_mode_toggle_requested)
	_hud.return_to_desk_requested.connect(_return_to_desk)
	_hud.events_toggle_requested.connect(_on_events_toggle_requested)
	_hud.audio_mute_toggle_requested.connect(_on_audio_mute_toggle_requested)
	_hud.desk_page_turn_requested.connect(_on_desk_page_turn_requested)
	_hud.desk_open_reader_2d_requested.connect(_open_current_book_in_reader_2d)
	_hud.desk_close_book_requested.connect(_close_desk_book_animated)
	_hud.search_palette_requested.connect(_on_search_palette_toggle_requested)
	_hud.library_manager_requested.connect(_on_open_library_manager_requested)
	_hud.settings_requested.connect(_on_open_settings_requested)
	_hud.help_requested.connect(_on_help_toggle_requested)
	_hud.desk_favorite_toggle_requested.connect(_on_desk_favorite_toggle_requested)
	_hud.shelf_toggle_requested.connect(_on_shelf_toggle_requested)
	_hud.desk_lectern_toggle_requested.connect(toggle_lectern)
	_hud.desk_page_mode_toggle_requested.connect(toggle_desk_3d_page_mode)
	_hud.set_shelves_raised(false)
	_hud.set_desk_lectern_active(_lectern_pulled)
	_hud.set_desk_page_mode(is_desk_3d_image_mode(), false)
	_hud.set_zoom_magnification(1.0)
	_hud.set_events_enabled(_scheduler.is_enabled())
	_hud.set_audio_muted(_audio_player != null and _audio_player.is_muted())


func _build_preview_overlay() -> void:
	var preview_layer: CanvasLayer = CanvasLayer.new()
	preview_layer.name = "PreviewLayer"
	preview_layer.layer = 8
	add_child(preview_layer)

	_preview_panel = BookPreviewPanel.new()
	_preview_panel.name = "BookPreviewPanel"
	preview_layer.add_child(_preview_panel)


func _build_reader_overlay() -> void:
	var reader_layer: CanvasLayer = CanvasLayer.new()
	reader_layer.name = "ReaderLayer"
	reader_layer.layer = 10
	add_child(reader_layer)

	_reader_panel = BookReaderPanel.new()
	_reader_panel.name = "BookReaderPanel"
	_reader_panel.set_media_loader(_media_loader)
	reader_layer.add_child(_reader_panel)
	_reader_panel.closed.connect(_on_reader_closed)
	_reader_panel.postit_create_requested.connect(_on_postit_create_requested)
	_reader_panel.postit_move_requested.connect(_on_postit_move_requested)
	_reader_panel.postit_edit_requested.connect(_on_postit_edit_requested)
	_reader_panel.postit_delete_requested.connect(_on_postit_delete_requested)
	_reader_panel.page_changed.connect(_on_reader_page_changed)


func _build_import_overlay() -> void:
	var import_layer: CanvasLayer = CanvasLayer.new()
	import_layer.name = "ImportLayer"
	import_layer.layer = 12
	add_child(import_layer)

	_import_panel = ImportDialogPanel.new()
	_import_panel.name = "ImportDialogPanel"
	import_layer.add_child(_import_panel)
	_import_panel.closed.connect(_on_import_closed)
	_import_panel.import_requested.connect(_on_import_path_requested)
	_import_panel.import_cancel_requested.connect(_on_import_cancel_requested)


func _build_library_manager_overlay() -> void:
	var manager_layer: CanvasLayer = CanvasLayer.new()
	manager_layer.name = "LibraryManagerLayer"
	manager_layer.layer = 13
	add_child(manager_layer)

	_library_manager = LibraryManagerPanel.new()
	_library_manager.name = "LibraryManagerPanel"
	manager_layer.add_child(_library_manager)
	_library_manager.closed.connect(_on_generic_modal_closed)
	_library_manager.rename_source_requested.connect(_on_manager_rename_source_requested)
	_library_manager.recolor_source_requested.connect(_on_manager_recolor_source_requested)
	_library_manager.sync_source_requested.connect(_on_manager_sync_source_requested)
	_library_manager.export_source_requested.connect(_on_manager_export_source_requested)
	_library_manager.remove_source_requested.connect(_on_manager_remove_source_requested)


func _build_command_palette_overlay() -> void:
	var palette_layer: CanvasLayer = CanvasLayer.new()
	palette_layer.name = "CommandPaletteLayer"
	palette_layer.layer = 14
	add_child(palette_layer)

	_command_palette = CommandPalettePanel.new()
	_command_palette.name = "CommandPalettePanel"
	palette_layer.add_child(_command_palette)
	_command_palette.closed.connect(_on_generic_modal_closed)
	_command_palette.result_selected.connect(_on_command_palette_result_selected)
	_command_palette.action_selected.connect(_on_command_palette_action_selected)


func _build_settings_overlay() -> void:
	var settings_layer: CanvasLayer = CanvasLayer.new()
	settings_layer.name = "SettingsLayer"
	settings_layer.layer = 15
	add_child(settings_layer)

	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	settings_layer.add_child(_settings_panel)
	_settings_panel.closed.connect(_on_generic_modal_closed)
	_settings_panel.settings_changed.connect(_on_settings_panel_changed)


func _build_help_overlay() -> void:
	var help_layer: CanvasLayer = CanvasLayer.new()
	help_layer.name = "HelpLayer"
	help_layer.layer = 16
	add_child(help_layer)

	_help_overlay = HelpOverlay.new()
	_help_overlay.name = "HelpOverlay"
	help_layer.add_child(_help_overlay)
	_help_overlay.closed.connect(_on_generic_modal_closed)


func _build_pause_menu_overlay() -> void:
	var pause_layer: CanvasLayer = CanvasLayer.new()
	pause_layer.name = "PauseMenuLayer"
	pause_layer.layer = 11
	add_child(pause_layer)

	_pause_menu = PauseMenuPanel.new()
	_pause_menu.name = "PauseMenuPanel"
	pause_layer.add_child(_pause_menu)
	_pause_menu.resume_requested.connect(_on_pause_menu_resume_requested)
	_pause_menu.raise_all_requested.connect(_on_pause_menu_raise_all_requested)
	_pause_menu.collapse_requested.connect(_on_pause_menu_collapse_requested)
	_pause_menu.filter_tag_requested.connect(_on_pause_menu_filter_tag_requested)
	_pause_menu.return_to_desk_requested.connect(_on_pause_menu_return_to_desk_requested)
	_pause_menu.search_palette_requested.connect(_on_pause_menu_search_palette_requested)
	_pause_menu.import_requested.connect(_on_pause_menu_import_requested)
	_pause_menu.library_manager_requested.connect(_on_pause_menu_library_manager_requested)
	_pause_menu.settings_requested.connect(_on_pause_menu_settings_requested)
	_pause_menu.help_requested.connect(_on_pause_menu_help_requested)
	_pause_menu.events_toggle_requested.connect(_on_events_toggle_requested)
	_pause_menu.audio_mute_toggle_requested.connect(_on_audio_mute_toggle_requested)
	_pause_menu.master_volume_changed.connect(_on_master_volume_changed)
	_pause_menu.quit_requested.connect(_on_quit_requested)


func _sync_pause_menu_state() -> void:
	if _pause_menu == null:
		return
	var summary_shelves: int = _active_shelves.size()
	var summary_items: int = _count_active_items()
	if summary_shelves == 0 and _snapshot != null:
		summary_shelves = _snapshot.sources.size()
		summary_items = _snapshot.anchors.size()
	_pause_menu.set_catalog_summary(_origin_label, summary_shelves, summary_items)
	if _snapshot != null:
		_pause_menu.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	else:
		_pause_menu.set_available_tags([])
	_sync_shelves_raised_ui()
	_pause_menu.set_menger_mode(_in_menger_noclip)
	_pause_menu.set_events_enabled(_scheduler.is_enabled())
	_pause_menu.set_audio_muted(_audio_player != null and _audio_player.is_muted())
	if _audio_player != null:
		_pause_menu.set_master_volume(_audio_player.get_master_volume())
	elif _user_settings != null:
		_pause_menu.set_master_volume(_user_settings.master_volume)


func _open_pause_menu() -> void:
	if _pause_menu == null:
		return
	_prepare_for_modal(_pause_menu)
	_sync_pause_menu_state()
	if _audio_player != null:
		_audio_player.play_ui_click()
	_pause_menu.open_menu()
	_sync_modal_ui_state()


func _close_pause_menu() -> void:
	if _pause_menu != null and _pause_menu.is_menu_open():
		_pause_menu.close_menu()
	_is_looking = false
	_left_pressing = false
	_sync_modal_ui_state()
	_sync_mouse_capture()


func _on_pause_menu_resume_requested() -> void:
	_close_pause_menu()


func _on_pause_menu_raise_all_requested() -> void:
	_close_pause_menu()
	_on_raise_all_requested()


func _on_pause_menu_collapse_requested() -> void:
	_close_pause_menu()
	_on_collapse_requested()


func _on_pause_menu_filter_tag_requested(raw_tag: String) -> void:
	_close_pause_menu()
	_on_filter_tag_requested(raw_tag)


func _on_pause_menu_return_to_desk_requested() -> void:
	_close_pause_menu()
	_return_to_desk()


func _on_pause_menu_search_palette_requested() -> void:
	_close_pause_menu()
	_on_search_palette_toggle_requested()


func _on_pause_menu_import_requested() -> void:
	_close_pause_menu()
	_on_open_import_requested()


func _on_pause_menu_library_manager_requested() -> void:
	_close_pause_menu()
	_on_open_library_manager_requested()


func _on_pause_menu_settings_requested() -> void:
	_close_pause_menu()
	_on_open_settings_requested()


func _on_pause_menu_help_requested() -> void:
	_close_pause_menu()
	_on_help_toggle_requested()


func _on_quit_requested() -> void:
	_restore_base_window_title()
	if _scheduler != null:
		_scheduler.get_dread_state().end_window_title_anomaly()
	_flush_dirty_stores()
	if is_inside_tree():
		get_tree().quit()


func has_admin_debug_panel() -> bool:
	return _admin_panel != null and is_instance_valid(_admin_panel)


func _ensure_admin_panel_created() -> AdminDebugPanel:
	if _admin_panel != null and is_instance_valid(_admin_panel):
		return _admin_panel
	if not OS.is_debug_build() or not is_admin_panel_allowed():
		return null
	_build_admin_debug_overlay()
	return _admin_panel


func _build_admin_debug_overlay() -> void:
	if _admin_panel != null and is_instance_valid(_admin_panel):
		return
	if _admin_layer == null or not is_instance_valid(_admin_layer):
		_admin_layer = CanvasLayer.new()
		_admin_layer.name = "AdminDebugLayer"
		_admin_layer.layer = 17
		add_child(_admin_layer)

	_admin_panel = AdminDebugPanel.new()
	_admin_panel.name = "AdminDebugPanel"
	_admin_panel.visible = false
	_admin_panel.set_process(false)
	_admin_layer.add_child(_admin_panel)
	if not _admin_panel.is_inside_tree():
		_admin_panel._ready()
	_admin_panel.close_requested.connect(_on_admin_panel_closed)
	_admin_panel.telemetry_refresh_requested.connect(_refresh_admin_panel_state)
	_admin_panel.trigger_event_requested.connect(_on_admin_trigger_event_requested)
	_admin_panel.force_next_event_requested.connect(_on_admin_force_next_event_requested)
	_admin_panel.clear_transients_requested.connect(_on_admin_clear_transients_requested)
	_admin_panel.tension_changed.connect(set_psychological_tension)
	_admin_panel.horror_intensity_changed.connect(_on_admin_horror_intensity_changed)
	_admin_panel.pacing_multiplier_changed.connect(set_debug_pacing_multiplier)
	_admin_panel.spawn_apocrypha_requested.connect(_on_admin_spawn_apocrypha_requested)
	_admin_panel.open_apocrypha_requested.connect(_on_admin_open_apocrypha_requested)
	_admin_panel.unlock_all_apocrypha_requested.connect(_on_admin_unlock_all_apocrypha_requested)
	_admin_panel.reset_apocrypha_requested.connect(_on_admin_reset_apocrypha_requested)
	_admin_panel.enter_menger_requested.connect(_on_admin_enter_menger_requested)
	_admin_panel.exit_menger_requested.connect(_on_admin_exit_menger_requested)
	_admin_panel.scene_action_requested.connect(_on_admin_scene_action_requested)


func get_admin_debug_panel() -> AdminDebugPanel:
	return _ensure_admin_panel_created()


func is_admin_panel_open() -> bool:
	return _admin_panel != null and is_instance_valid(_admin_panel) and _admin_panel.is_panel_open()


func toggle_admin_panel() -> bool:
	if not OS.is_debug_build() or not is_admin_panel_allowed():
		return false
	var panel: AdminDebugPanel = _ensure_admin_panel_created()
	if panel == null:
		return false
	if panel.is_panel_open():
		panel.close_panel()
		return false
	_prepare_for_modal(panel)
	panel.open_panel(_build_admin_state_snapshot())
	_sync_modal_ui_state()
	return true


func set_psychological_tension(value: float) -> void:
	_scheduler.set_tension(value)
	if is_admin_panel_open():
		_refresh_admin_panel_state()


func set_debug_pacing_multiplier(multiplier: float) -> void:
	if is_nan(multiplier) or is_inf(multiplier):
		_debug_pacing_multiplier = 1.0
	else:
		_debug_pacing_multiplier = clampf(multiplier, DEBUG_PACING_MIN, DEBUG_PACING_MAX)
	if is_admin_panel_open():
		_refresh_admin_panel_state()


func get_debug_pacing_multiplier() -> float:
	return _debug_pacing_multiplier


func force_trigger_next_psychological_event() -> String:
	var context: Dictionary = _build_psychological_context()
	context["modal_open"] = false
	var chosen: Dictionary = _scheduler.force_pick_psychological_event(context)
	if chosen.is_empty():
		return ""
	_execute_psychological_event(chosen)
	return str(chosen.get("id", "")).strip_edges()


func unlock_all_apocrypha_for_debug() -> int:
	if _apocrypha_store == null:
		return 0
	var all_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	for book: Dictionary in all_books:
		var bid: String = str(book.get("id", "")).strip_edges()
		if not bid.is_empty():
			_apocrypha_store.mark_discovered(bid)
	_save_apocrypha_state_if_configured()
	_sync_apocryphal_shelves_if_raised()
	return _apocrypha_store.get_discovered_count()


func reset_apocrypha_for_debug() -> void:
	if not _active_apocryphal_book_id.is_empty():
		_cancel_book_interaction(false)
	_clear_active_apocrypha_drop()
	if _apocrypha_store != null:
		_apocrypha_store.clear()
		_save_apocrypha_state_if_configured()
	_remove_all_apocryphal_shelves_immediate()
	_sync_shelves_raised_ui()


func _remove_all_apocryphal_shelves_immediate() -> void:
	var remaining_active: Array[ShelfBlock] = []
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			if shelf.is_inside_tree():
				shelf.cancel_and_free_immediately()
			else:
				var parent_node: Node = shelf.get_parent()
				if parent_node != null:
					parent_node.remove_child(shelf)
				shelf.free()
		elif is_instance_valid(shelf):
			remaining_active.append(shelf)
	_active_shelves = remaining_active
	_rebuild_shelf_shadows_multimesh()

	if not _shelf_cascade_projections.is_empty():
		var kept_projs: Array[ShelfProjection] = []
		var kept_slots: Array[Transform3D] = []
		var kept_descs: Array[Dictionary] = []
		for i: int in range(_shelf_cascade_projections.size()):
			var proj: ShelfProjection = _shelf_cascade_projections[i]
			if proj != null and proj.query_kind == "apocrypha":
				continue
			kept_projs.append(proj)
			if i < _shelf_cascade_slots.size():
				kept_slots.append(_shelf_cascade_slots[i])
			if i < _shelf_cascade_slot_descriptors.size():
				kept_descs.append(_shelf_cascade_slot_descriptors[i])
		_shelf_cascade_projections = kept_projs
		_shelf_cascade_slots = kept_slots
		_shelf_cascade_slot_descriptors = kept_descs
		if _shelf_cascade_next_index > _shelf_cascade_projections.size():
			_shelf_cascade_next_index = _shelf_cascade_projections.size()


func _build_admin_state_snapshot() -> Dictionary:
	return {
		"tension": get_psychological_tension(),
		"horror_intensity": _scheduler.get_horror_intensity(),
		"pacing_multiplier": _debug_pacing_multiplier,
		"last_event_id": _last_psych_event_id,
		"active_apocrypha_id": _active_apocryphal_book_id,
		"active_apocrypha_profile": _active_apocrypha_reading_profile,
		"in_menger": _in_menger_noclip,
		"apocrypha_shelf_count": get_apocryphal_shelf_count(),
		"discovered_apocrypha_ids": _apocrypha_store.get_discovered_book_ids() if _apocrypha_store != null else [],
		"psych_context": _build_psychological_context(),
	}


func _refresh_admin_panel_state() -> void:
	if _admin_panel != null and _admin_panel.is_panel_open():
		_admin_panel.refresh_state(_build_admin_state_snapshot())


func _maybe_auto_close_admin_panel() -> void:
	if _admin_panel != null and _admin_panel.is_panel_open() and _admin_panel.is_auto_close_enabled():
		_admin_panel.close_panel()


func _on_admin_panel_closed() -> void:
	_is_looking = false
	_left_pressing = false
	_sync_modal_ui_state()
	_sync_mouse_capture()


func _on_admin_trigger_event_requested(event_id: String) -> void:
	_maybe_auto_close_admin_panel()
	trigger_psychological_event_by_id(event_id)
	_refresh_admin_panel_state()


func _on_admin_force_next_event_requested() -> void:
	_maybe_auto_close_admin_panel()
	force_trigger_next_psychological_event()
	_refresh_admin_panel_state()


func _on_admin_clear_transients_requested() -> void:
	_clear_active_watcher()
	_restore_lamp_flicker()
	_reset_psychological_transients()
	_refresh_admin_panel_state()


func _on_admin_horror_intensity_changed(intensity: int) -> void:
	var clamped: int = clampi(intensity, 1, 3)
	_scheduler.set_horror_intensity(clamped)
	if _user_settings != null:
		_user_settings.horror_intensity = clamped
		_mark_user_settings_dirty()
	_refresh_admin_panel_state()


func _on_admin_spawn_apocrypha_requested(book_id: String) -> void:
	_maybe_auto_close_admin_panel()
	if has_active_apocryphal_drop():
		_clear_active_apocrypha_drop()
	spawn_apocryphal_book(book_id)
	_refresh_admin_panel_state()


func _on_admin_open_apocrypha_requested(book_id: String) -> void:
	_maybe_auto_close_admin_panel()
	open_apocryphal_book_on_desk(book_id)
	_refresh_admin_panel_state()


func _on_admin_unlock_all_apocrypha_requested() -> void:
	unlock_all_apocrypha_for_debug()
	_refresh_admin_panel_state()


func _on_admin_reset_apocrypha_requested() -> void:
	reset_apocrypha_for_debug()
	_refresh_admin_panel_state()


func _on_admin_enter_menger_requested() -> void:
	_maybe_auto_close_admin_panel()
	enter_menger_noclip("admin_debug")
	_refresh_admin_panel_state()


func _on_admin_exit_menger_requested() -> void:
	_maybe_auto_close_admin_panel()
	exit_menger_noclip()
	if is_admin_panel_open():
		if _player_body != null:
			_player_body.position = PLAYER_START_POS
			_player_body.velocity = Vector3.ZERO
		_target_yaw = 0.0
		_target_pitch = CAMERA_INITIAL_PITCH_RAD
		_current_yaw = 0.0
		_prev_camera_yaw = _current_yaw
		_current_pitch = CAMERA_INITIAL_PITCH_RAD
		if _camera_pivot != null:
			_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)
	_refresh_admin_panel_state()


func _on_admin_scene_action_requested(action_id: String) -> void:
	match action_id:
		"toggle_lamp":
			if not _in_menger_noclip:
				toggle_lamp(true)
		"toggle_shelves":
			if not _in_menger_noclip and not _book_anim_state.is_animating() and _snapshot != null:
				if _has_raised_shelves():
					_on_collapse_requested()
				else:
					_on_raise_all_requested()
		"toggle_walk":
			if not _mouse_captured:
				if _admin_panel != null and _admin_panel.is_panel_open():
					_admin_panel.close_panel()
				_set_mouse_captured(true)
			else:
				_set_mouse_captured(false)
		"return_to_desk":
			_maybe_auto_close_admin_panel()
			if _is_modal_open():
				if _player_body != null:
					_player_body.position = PLAYER_START_POS
					_player_body.velocity = Vector3.ZERO
				_target_yaw = 0.0
				_target_pitch = CAMERA_INITIAL_PITCH_RAD
				_current_yaw = 0.0
				_prev_camera_yaw = _current_yaw
				_current_pitch = CAMERA_INITIAL_PITCH_RAD
				if _camera_pivot != null:
					_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)
			else:
				_return_to_desk()
	_refresh_admin_panel_state()


func _apply_environment_atmosphere() -> void:
	if _void_environment == null:
		return
	var mood_id: String = (
		map_mood_preset_to_atmosphere_id(_user_settings.mood_preset)
		if _user_settings != null
		else ProceduralAtmosphereProfile.DEFAULT_MOOD
	)
	var mood_profile: Dictionary = ProceduralAtmosphereProfile.get_mood_profile(mood_id)
	var arch_fog_scale: float = float(_current_architecture_tier_info.get("fog_density_scale", 1.0))
	_void_environment.fog_density = (
		BASE_FOG_DENSITY
		* float(mood_profile.get("fog_density_scale", 1.0))
		* arch_fog_scale
		* clampf(_psych_fog_scale * _apoc_read_fog_scale, 0.35, 2.6)
	)
	_void_environment.fog_light_color = _apoc_read_fog_color
	_void_environment.ambient_light_energy = (
		BASE_AMBIENT_ENERGY
		* float(mood_profile.get("ambient_energy_scale", 1.0))
	)


func _sync_taygeta_architecture(animated: bool = false) -> void:
	var total_shelves: int = ShelfQuery.count_total_shelves(_snapshot, "by_source") if _snapshot != null else 0
	var total_items: int = _snapshot.anchors.size() if _snapshot != null else 0
	var arch_mode: String = (
		_user_settings.architecture_mode
		if _user_settings != null
		else TaygetaArchitecture.MODE_ORGANIC
	)
	_current_architecture_tier_info = TaygetaArchitecture.compute_growth_tier(
		total_shelves,
		total_items,
		arch_mode
	)
	var open_ground: bool = bool(_current_architecture_tier_info.get("open_ground_floor", false))
	var drum_r: float = float(_current_architecture_tier_info.get("drum_radius", 0.0))
	var effective_arena: float = float(_current_architecture_tier_info.get("arena_radius", TaygetaArchitecture.TIER_0_ARENA_RADIUS))
	if open_ground:
		var has_perimeter_shelves: bool = total_shelves > TaygetaArchitecture.INNER_RING_CAPACITY
		if not has_perimeter_shelves:
			for shelf: ShelfBlock in _active_shelves:
				if is_instance_valid(shelf) and shelf.get_ring_index() >= 2 and shelf.get_elevation_tier() == 0:
					has_perimeter_shelves = true
					break
		if has_perimeter_shelves:
			var perim_r: float = maxf(TaygetaArchitecture.PERIMETER_MIN_RADIUS, drum_r - 0.50)
			effective_arena = maxf(effective_arena, maxf(TaygetaArchitecture.TIER_0_PERIMETER_ARENA_RADIUS, perim_r + 0.50))
	_active_arena_radius = maxf(effective_arena, 9.5)
	if _taygeta_rig != null:
		_taygeta_rig.apply_tier(
			_current_architecture_tier_info,
			LAYOUT_SEED,
			_has_raised_shelves(),
			animated
		)
		_taygeta_rig.set_lamp_factor(clampf(_lamp_switch_factor, 0.0, 1.0) * clampf(_lamp_flicker_factor, 0.0, 2.0))
	_apply_environment_atmosphere()


func refresh_localization() -> void:
	if _hud != null:
		_hud.refresh_localization()
	if _preview_panel != null:
		_preview_panel.refresh_localization()
	if _reader_panel != null:
		_reader_panel.refresh_localization()
	if _import_panel != null:
		_import_panel.refresh_localization()
	if _library_manager != null:
		_library_manager.refresh_localization()
	if _command_palette != null:
		_command_palette.refresh_localization()
	if _settings_panel != null:
		_settings_panel.refresh_localization()
	if _help_overlay != null:
		_help_overlay.refresh_localization()
	if _pause_menu != null:
		_pause_menu.refresh_localization()
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			shelf.refresh_localization()
			if (
				shelf.projection != null
				and shelf.projection.query_kind == "apocrypha"
				and ApocryphaStateStore.get_projection_wing_slot_index(shelf.projection) > 0
			):
				shelf.projection.title = "%s II" % ApocryphaCatalog.get_category_label(shelf.projection.query_value)
				shelf.set_shelf_ordinal(0)
	_invalidate_live_page_generation(true, false)
	_invalidate_apocrypha_page_cache(true)
	if not _active_apocryphal_book_id.is_empty() and _book_anim_state.has_active_book():
		var refreshed_proj: ShelfProjection = ApocryphaStateStore.build_book_projection(_active_apocryphal_book_id)
		var is_relic_book: bool = false
		if refreshed_proj == null:
			var relic_book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(_active_apocryphal_book_id)
			if not relic_book_def.is_empty():
				refreshed_proj = _build_readable_relic_projection(_active_apocryphal_book_id, relic_book_def)
				is_relic_book = true
		if refreshed_proj != null and not refreshed_proj.items.is_empty():
			var total_pages: int = refreshed_proj.items.size()
			var current_idx: int = clampi(_book_anim_state.item_index, 0, total_pages - 1)
			var source_id: String = (
				"menger:" + _active_apocryphal_book_id
				if is_relic_book
				else ApocryphaCatalog.make_source_id(_active_apocryphal_book_id)
			)
			var src: SourceRecord = refreshed_proj.items[0].source
			_carried_projection = refreshed_proj
			_carried_book_group = ShelfBookGroup.new(
				"book:" + source_id,
				source_id,
				src,
				refreshed_proj.title,
				src.get_spine_color() if src != null else SourceRecord.DEFAULT_SPINE_COLOR,
				refreshed_proj.items
			)
			_carried_item = refreshed_proj.items[current_idx]
			if _book_anim_state.is_open_on_desk():
				if _is_active_desk_book_loose_sheet():
					_refresh_desk_book_live_pages()
				else:
					_apply_apocryphal_spread_to_desk(_active_apocryphal_book_id, current_idx)
				_sync_desk_book_ui(false)
			elif _book_anim_state.state == BookAnimationState.State.READER_2D and _is_active_desk_book_loose_sheet() and _reader_panel != null and _reader_panel.visible:
				var refreshed_def: Dictionary = _resolve_apocrypha_or_relic_book_def(_active_apocryphal_book_id)
				_refresh_desk_book_live_pages()
				_populate_loose_sheet_reader_cache(refreshed_def, refreshed_proj, current_idx)
				_last_reader_page_index = -1
				_reader_panel.open_projection(_carried_projection, _snapshot, current_idx)
	elif _book_anim_state.is_open_on_desk():
		_sync_desk_book_ui(false)
	if _menger_pedestal_note_open and _reader_panel != null and _reader_panel.visible:
		_last_reader_page_index = -1
		_reader_panel.open_ephemeral_note(
			Localization.t("menger.pedestal_note.title"),
			Localization.t("menger.pedestal_note.body")
		)
	if _menger_rig != null:
		_menger_rig.refresh_localization()
	_refresh_menger_desk_relic_labels()
	_refresh_desk_clock_stats(true)
	if _in_menger_noclip:
		_update_menger_hud_status()
	_sync_pause_menu_state()
	_sync_shelves_raised_ui()


func _localized_postit_color_name(color: String) -> String:
	if POSTIT_COLOR_NAMES.has(color):
		return Localization.t("preview.color_" + color)
	return color


func _apply_user_settings() -> void:
	if _user_settings == null:
		return
	_user_settings.clamp_all()
	Localization.set_locale(_user_settings.language)
	refresh_localization()

	var atmo_mood_id: String = map_mood_preset_to_atmosphere_id(_user_settings.mood_preset)
	var mood_profile: Dictionary = ProceduralAtmosphereProfile.get_mood_profile(atmo_mood_id)
	_mood_vignette_scale = float(mood_profile.get("vignette_scale", 1.0))

	if _audio_player != null:
		_audio_player.set_mood(atmo_mood_id)
		if atmo_mood_id == ProceduralAtmosphereProfile.MOOD_CALM:
			_audio_player.set_rain_intensity(0.0)
		_audio_player.set_master_volume(_user_settings.master_volume)
		_audio_player.set_muted(_user_settings.muted)

	var sched_profile_id: String = map_event_profile_to_scheduler_id(_user_settings.event_profile)
	var events_on: bool = sched_profile_id != AtmosphereScheduler.PROFILE_OFF
	_psych_rain_override_active = false
	_psych_rain_override_remaining = 0.0
	_scheduler.set_profile(sched_profile_id)
	_scheduler.set_enabled(events_on)
	_scheduler.set_horror_intensity(_user_settings.horror_intensity)
	_scheduler.set_enabled_phobias(_user_settings.enabled_phobias)
	if not events_on:
		_clear_active_watcher()
		_restore_lamp_flicker()
		_reset_psychological_transients()
		_revert_all_archival_dread_effects()

	if _hud != null:
		_hud.set_events_enabled(events_on)
		_hud.set_audio_muted(_user_settings.muted)

	_sync_pause_menu_state()

	if _atmosphere_overlay != null:
		var tint_var: Variant = mood_profile.get("vignette_tint", AtmosphereOverlay.DEFAULT_MOOD_TINT)
		if tint_var is Color:
			_apoc_read_base_mood_tint = tint_var as Color
			if _active_apocrypha_reading_profile.is_empty():
				_apoc_read_mood_tint = _apoc_read_base_mood_tint
				_apoc_read_mood_tint_target = _apoc_read_base_mood_tint
			_atmosphere_overlay.set_mood_tint(_apoc_read_mood_tint)
		_sync_atmosphere_overlay_intensity()

	_sync_taygeta_architecture(false)

	if _reader_panel != null:
		_reader_panel.set_reading_theme(map_reader_theme_to_panel_id(_user_settings.reader_theme))
		_reader_panel.set_font_size(_user_settings.reader_font_size)
		_reader_panel.set_column_width(_user_settings.reader_column_width)

	if _camera != null:
		_apply_camera_zoom_fov()

	if DisplayServer.get_name() != "headless":
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.scaling_3d_scale = _user_settings.resolve_3d_scale()

	if _camera_micro_physics != null:
		_camera_micro_physics.set_enabled(_user_settings.headbob_enabled)

	_sync_desk_small_analytical_shadows()


func _load_initial_catalog() -> void:
	_invalidate_live_page_generation(true, true)
	if _media_loader != null:
		_media_loader.clear_cache()
	if _spine_label_atlas != null:
		_spine_label_atlas.clear()
	if _desk_book_rig != null:
		_desk_book_rig.clear_live_pages()
	var result: CatalogLoadResult = _repository.load_default()
	if not result.ok or result.snapshot == null:
		_snapshot = null
		_origin_label = result.origin_path if not result.origin_path.is_empty() else Localization.t("status.origin_unknown")
		_hud.set_controls_enabled(false)
		_hud.set_available_tags([])
		_hud.show_error("[%s] %s" % [result.error_code, result.error_message])
		_hud.set_status(_origin_label, 0, 0, Localization.t("status.catalog_load_failed"))
		_refresh_recent_books_stack()
		return

	_snapshot = result.snapshot
	if result.is_sample_fallback:
		_origin_label = Localization.t("status.origin_sample", {"file": result.origin_path.get_file()})
	else:
		_origin_label = result.origin_path

	_hud.clear_error()
	_hud.set_controls_enabled(true)
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_hud.set_status(_origin_label, 0, 0, Localization.t("status.idle"))
	_sync_taygeta_architecture(false)
	_sync_shelves_raised_ui()
	_sync_pause_menu_state()
	_refresh_recent_books_stack()


func _compute_source_badge_flags(source_id: String) -> int:
	if _reading_state == null:
		return SpineLabelAtlas.BADGE_NONE
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty():
		return SpineLabelAtlas.BADGE_NONE
	var flags: int = SpineLabelAtlas.BADGE_NONE
	var state: Dictionary = _reading_state.get_state(clean_id)
	if not state.is_empty():
		if float(state.get("progress", 0.0)) > 0.0 or int(state.get("open_count", 0)) > 0:
			flags |= SpineLabelAtlas.BADGE_HAS_PROGRESS
		if bool(state.get("favorite", false)):
			flags |= SpineLabelAtlas.BADGE_IS_FAVORITE
	return flags


func _build_badge_flags_by_source() -> Dictionary:
	var result: Dictionary = {}
	if _snapshot == null or _reading_state == null:
		return result
	for src: SourceRecord in _snapshot.sources:
		if src == null:
			continue
		var flags: int = _compute_source_badge_flags(src.id)
		if flags != SpineLabelAtlas.BADGE_NONE:
			result[src.id] = flags
	return result


func _refresh_shelf_badges_for_source(source_id: String) -> void:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty():
		return
	var flags: int = _compute_source_badge_flags(clean_id)
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf):
			continue
		for book_idx: int in range(shelf.get_book_count()):
			var group: ShelfBookGroup = shelf.get_book_group(book_idx)
			if group != null and group.source_id == clean_id:
				shelf.set_book_badge_flags(book_idx, flags)


static func resolve_recent_book_cover_identity(
	book_key: String,
	dominant_color_hex: String = "",
	preferred_style: String = ""
) -> Dictionary:
	var clean_key: String = book_key.strip_edges()
	if clean_key.is_empty():
		clean_key = "recent_book"
	var clean_style: String = preferred_style.strip_edges()
	var resolved_style: String = (
		ProceduralTextureBakery.normalize_book_cover_style(clean_style)
		if not clean_style.is_empty()
		else ShelfBlock._resolve_book_cover_style(clean_key)
	)
	var clean_hex: String = dominant_color_hex.strip_edges()
	var resolved_color: Color = (
		ProceduralMaterialFactory.calibrate_cover_tint(
			Color.from_string(clean_hex, SourceRecord.DEFAULT_SPINE_COLOR)
		)
		if (not clean_hex.is_empty() and Color.html_is_valid(clean_hex))
		else ShelfBlock._pick_palette_color(clean_key)
	)
	return {
		"style": resolved_style,
		"color": resolved_color,
	}


static func resolve_recent_books_stack_entries(
	raw_entries: Array,
	max_volumes: int = RECENT_BOOK_MAX_VISIBLE_VOLUMES,
	min_volumes: int = RECENT_BOOK_MIN_VISIBLE_VOLUMES
) -> Array[Dictionary]:
	var safe_min: int = clampi(min_volumes, RECENT_BOOK_MIN_VISIBLE_VOLUMES, RECENT_BOOK_MAX_VISIBLE_VOLUMES)
	var safe_max: int = clampi(max_volumes, safe_min, RECENT_BOOK_MAX_VISIBLE_VOLUMES)

	var has_timestamps: bool = false
	for item_var: Variant in raw_entries:
		if not (item_var is Dictionary):
			continue
		var item_d: Dictionary = item_var as Dictionary
		if bool(item_d.get("is_fallback", false)):
			continue
		if str(item_d.get("source_id", "")).strip_edges().is_empty():
			continue
		if item_d.has("last_opened_at"):
			has_timestamps = true
			break

	var deduped_by_id: Dictionary = {}
	var order_ids: Array[String] = []
	for idx: int in range(raw_entries.size()):
		var item_var: Variant = raw_entries[idx]
		if not (item_var is Dictionary):
			continue
		var item_d: Dictionary = item_var as Dictionary
		if bool(item_d.get("is_fallback", false)):
			continue
		var sid: String = str(item_d.get("source_id", "")).strip_edges()
		if sid.is_empty():
			continue
		var ts: int = int(item_d.get("last_opened_at", 0))
		if not deduped_by_id.has(sid):
			deduped_by_id[sid] = {
				"entry": item_d,
				"ts": ts,
				"input_index": idx,
			}
			order_ids.append(sid)
		elif has_timestamps:
			var prev: Dictionary = deduped_by_id[sid] as Dictionary
			if ts > int(prev["ts"]):
				deduped_by_id[sid] = {
					"entry": item_d,
					"ts": ts,
					"input_index": idx,
				}

	var records: Array[Dictionary] = []
	for sid: String in order_ids:
		records.append(deduped_by_id[sid] as Dictionary)

	if has_timestamps:
		records.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				var ta: int = int(a["ts"])
				var tb: int = int(b["ts"])
				if ta != tb:
					return ta > tb
				return int(a["input_index"]) < int(b["input_index"])
		)

	var real_list: Array[Dictionary] = []
	var real_cap: int = mini(records.size(), safe_max)
	for i: int in range(real_cap):
		real_list.append(records[i]["entry"] as Dictionary)

	# Ordena da base (índice 0) para o topo (mais recente no topo da pilha).
	var ordered_raw: Array[Dictionary] = []
	if real_list.size() < safe_min:
		var needed: int = safe_min - real_list.size()
		for f_idx: int in range(needed):
			var spec: Dictionary = RECENT_BOOK_FALLBACK_SPECS[posmod(f_idx, RECENT_BOOK_FALLBACK_SPECS.size())]
			ordered_raw.append(spec)

	for rev_idx: int in range(real_list.size() - 1, -1, -1):
		ordered_raw.append(real_list[rev_idx])

	var resolved: Array[Dictionary] = []
	for stack_idx: int in range(ordered_raw.size()):
		var raw_entry: Dictionary = ordered_raw[stack_idx]
		var is_fallback: bool = bool(raw_entry.get("is_fallback", false))
		var source_id: String = "" if is_fallback else str(raw_entry.get("source_id", "")).strip_edges()
		var book_key: String = str(raw_entry.get("book_key", source_id)).strip_edges()
		if book_key.is_empty():
			book_key = "recent_craft_%d" % stack_idx
		var title: String = str(raw_entry.get("title", source_id)).strip_edges()
		var page_count: int = maxi(int(raw_entry.get("page_count", 1)), 1)
		var dom_hex: String = str(raw_entry.get("dominant_color", "")).strip_edges()
		var pref_style: String = str(raw_entry.get("cover_style", "")).strip_edges()
		var identity: Dictionary = resolve_recent_book_cover_identity(book_key, dom_hex, pref_style)
		resolved.append({
			"source_id": source_id,
			"title": title,
			"book_key": book_key,
			"page_count": page_count,
			"dominant_color": dom_hex,
			"cover_style": str(identity["style"]),
			"cover_color": identity["color"] as Color,
			"is_fallback": is_fallback,
			"stack_index": stack_idx,
		})
	return resolved


func _refresh_recent_books_stack() -> void:
	if _recent_books_craft_root == null or not is_instance_valid(_recent_books_craft_root):
		if _recent_books_stack != null and is_instance_valid(_recent_books_stack):
			_recent_books_stack.clear_stack()
		_clear_recent_books_craft(false)
		return

	var real_entries: Array[Dictionary] = []
	if _snapshot != null and _reading_state != null:
		var exclude_id: String = ""
		if _book_anim_state.has_active_book():
			exclude_id = _book_anim_state.source_id
		var recent_limit: int = maxi(DeskRecentBooksStack.MAX_RECENT_BOOKS, RECENT_BOOK_MAX_VISIBLE_VOLUMES)
		var recent_ids: PackedStringArray = _reading_state.get_recent_sources(
			recent_limit,
			exclude_id
		)
		for sid: String in recent_ids:
			var src: SourceRecord = _snapshot.get_source(sid)
			if src == null:
				continue
			real_entries.append({
				"source_id": src.id,
				"title": src.title if not src.title.is_empty() else src.id,
				"book_key": src.id,
				"page_count": maxi(src.item_count, 1),
				"dominant_color": src.dominant_color,
				"is_fallback": false,
			})

	# Mantém a pilha legada oculta espelhando exclusivamente os livros reais (compatibilidade com testes).
	if _recent_books_stack != null and is_instance_valid(_recent_books_stack):
		if real_entries.is_empty():
			_recent_books_stack.clear_stack()
		elif _recent_books_stack.visible:
			_recent_books_stack.configure_recent_books(real_entries)
		else:
			if _recent_books_stack._books_holder != null and _recent_books_stack._books_holder.get_child_count() > 0:
				_recent_books_stack.clear_stack()
			else:
				_recent_books_stack._stack_entries.clear()
			var meta_count: int = mini(real_entries.size(), DeskRecentBooksStack.MAX_RECENT_BOOKS)
			for idx: int in range(meta_count):
				var e: Dictionary = real_entries[idx]
				_recent_books_stack._stack_entries.append({
					"index": idx,
					"source_id": str(e.get("source_id", "")).strip_edges(),
					"title": str(e.get("title", "")).strip_edges(),
					"book_key": str(e.get("book_key", "")).strip_edges(),
					"center": Vector3.ZERO,
				})

	var resolved_entries: Array[Dictionary] = resolve_recent_books_stack_entries(real_entries)
	_rebuild_recent_books_craft(resolved_entries)
	_sync_desk_visual_shader_uniforms()


func _clear_recent_books_craft(free_nodes: bool = false) -> void:
	_last_recent_books_craft_sig = ""
	_recent_books_craft_entries.clear()
	if free_nodes:
		for mi: MeshInstance3D in _recent_books_craft_nodes:
			if mi == null or not is_instance_valid(mi):
				continue
			if mi.mesh != null:
				for s_idx: int in range(mi.mesh.get_surface_count()):
					mi.set_surface_override_material(s_idx, null)
			mi.material_override = null
			var parent_ref: Node = mi.get_parent()
			if parent_ref != null:
				parent_ref.remove_child(mi)
			mi.free()
		_recent_books_craft_nodes.clear()
		_recent_book_mesh_cache.clear()
	else:
		for mi: MeshInstance3D in _recent_books_craft_nodes:
			if mi != null and is_instance_valid(mi):
				mi.visible = false
	if _recent_books_craft_shadow != null and is_instance_valid(_recent_books_craft_shadow):
		_recent_books_craft_shadow.visible = false


func _get_cached_recent_book_mesh(
	vol_w: float,
	vol_l: float,
	vol_t: float,
	with_ribbon: bool,
	layer_idx: int
) -> ArrayMesh:
	var qw: int = roundi(vol_w * 2000.0)
	var ql: int = roundi(vol_l * 2000.0)
	var qt: int = roundi(vol_t * 2000.0)
	var mesh_key: String = "%d:%d:%d:%d:%d" % [qw, ql, qt, 1 if with_ribbon else 0, layer_idx]
	if _recent_book_mesh_cache.has(mesh_key):
		return _recent_book_mesh_cache[mesh_key] as ArrayMesh
	if _recent_book_mesh_cache.size() >= RECENT_BOOK_MESH_CACHE_LIMIT:
		var keys: Array = _recent_book_mesh_cache.keys()
		if not keys.is_empty():
			_recent_book_mesh_cache.erase(keys[0])
	var built: ArrayMesh = ProceduralMeshBakery.build_recent_desk_book_mesh(
		vol_w,
		vol_l,
		vol_t,
		3,
		with_ribbon,
		811 + layer_idx * 37
	)
	_recent_book_mesh_cache[mesh_key] = built
	return built


func _rebuild_recent_books_craft(entries: Array[Dictionary]) -> void:
	if _recent_books_craft_root == null or not is_instance_valid(_recent_books_craft_root):
		_clear_recent_books_craft(false)
		return
	if entries.is_empty():
		_clear_recent_books_craft(false)
		return

	var zero_aligned: bool = (
		_scheduler != null
		and _scheduler.is_dread_enabled()
		and _scheduler.get_dread_state().has_active_mutation(ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN)
	)
	var sig_parts: PackedStringArray = PackedStringArray()
	for entry_sig: Dictionary in entries:
		var sig_col: Color = entry_sig.get("cover_color", SourceRecord.DEFAULT_SPINE_COLOR) as Color
		sig_parts.append("%s|%s|%d|%s|%s|%d" % [
			str(entry_sig.get("source_id", "")).strip_edges(),
			str(entry_sig.get("book_key", "")).strip_edges(),
			maxi(int(entry_sig.get("page_count", 1)), 1),
			str(entry_sig.get("cover_style", "")).strip_edges(),
			sig_col.to_html(false),
			1 if bool(entry_sig.get("is_fallback", false)) else 0,
		])
	var craft_sig: String = ";".join(sig_parts) + ("|za=1" if zero_aligned else "|za=0")
	if craft_sig == _last_recent_books_craft_sig and _recent_books_craft_entries.size() == entries.size():
		return

	_kill_recent_book_hover_tweens()
	_hovered_recent_book_index = -1
	_last_recent_books_craft_sig = craft_sig
	_recent_books_craft_entries.clear()

	# Reaproveita nós MeshInstance3D já alocados sem liberar/recriar a cada atualização.
	while _recent_books_craft_nodes.size() < entries.size():
		var new_idx: int = _recent_books_craft_nodes.size()
		var pooled_node: MeshInstance3D = MeshInstance3D.new()
		pooled_node.name = "RecentBookCraft_%02d" % new_idx
		pooled_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pooled_node.visible = false
		_recent_books_craft_root.add_child(pooled_node)
		_recent_books_craft_nodes.append(pooled_node)

	for hide_idx: int in range(entries.size(), _recent_books_craft_nodes.size()):
		var extra_node: MeshInstance3D = _recent_books_craft_nodes[hide_idx]
		if extra_node != null and is_instance_valid(extra_node):
			extra_node.visible = false

	var edges_mat: StandardMaterial3D = _material_factory.get_paper_material("page_edges", MATERIAL_TEX_SIZE)
	var ribbon_mat: StandardMaterial3D = _material_factory.get_bookmark_ribbon_material(64)
	var y_cursor: float = 0.0

	for idx: int in range(entries.size()):
		var entry: Dictionary = entries[idx]
		var is_fallback: bool = bool(entry.get("is_fallback", false))
		var source_id: String = "" if is_fallback else str(entry.get("source_id", "")).strip_edges()
		var title: String = str(entry.get("title", source_id)).strip_edges()
		var book_key: String = str(entry.get("book_key", source_id)).strip_edges()
		if book_key.is_empty():
			book_key = "recent_craft_%d" % idx
		var page_count: int = maxi(int(entry.get("page_count", 1)), 1)
		var cover_style: String = str(entry.get("cover_style", ProceduralTextureBakery.COVER_STYLE_LINEN))
		var cover_color: Color = entry.get("cover_color", SourceRecord.DEFAULT_SPINE_COLOR) as Color

		var layer_idx: int = clampi(idx, 0, RECENT_BOOK_LAYER_WIDTHS.size() - 1)
		var vol_w: float = RECENT_BOOK_LAYER_WIDTHS[layer_idx]
		var vol_l: float = RECENT_BOOK_LAYER_LENGTHS[layer_idx]
		var t_factor: float = ShelfBookGroup.compute_thickness_factor(page_count)
		var vol_t: float = clampf(
			RECENT_BOOK_LAYER_BASE_THICKNESS[layer_idx] * t_factor,
			RECENT_BOOK_LAYER_MIN_THICKNESS[layer_idx],
			RECENT_BOOK_LAYER_MAX_THICKNESS[layer_idx]
		)

		var yaw_deg: float = 0.0 if zero_aligned else RECENT_BOOK_LAYER_YAW_DEG[layer_idx]
		var offset_xz: Vector2 = Vector2.ZERO if zero_aligned else RECENT_BOOK_LAYER_OFFSETS_XZ[layer_idx]
		if not zero_aligned and idx > 0:
			yaw_deg += ShelfBlock._hash_unit_signed(book_key, "stack_yaw") * 1.2
			offset_xz += Vector2(
				ShelfBlock._hash_unit_signed(book_key, "stack_ox") * 0.002,
				ShelfBlock._hash_unit_signed(book_key, "stack_oz") * 0.002
			)
		var with_ribbon: bool = (idx == 0)

		var book_mesh: ArrayMesh = _get_cached_recent_book_mesh(vol_w, vol_l, vol_t, with_ribbon, idx)
		var book_node: MeshInstance3D = _recent_books_craft_nodes[idx]
		var vol_basis: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
		book_node.mesh = book_mesh
		book_node.transform = Transform3D(vol_basis, Vector3(offset_xz.x, y_cursor, offset_xz.y))
		book_node.visible = true

		var cover_mat: StandardMaterial3D = _material_factory.get_bound_cover_material(
			cover_color,
			cover_style,
			MATERIAL_TEX_SIZE
		)
		var surf_count: int = book_mesh.get_surface_count()
		if surf_count > 0:
			book_node.set_surface_override_material(0, cover_mat)
		if surf_count > 1:
			book_node.set_surface_override_material(1, edges_mat)
		if surf_count > 2:
			book_node.set_surface_override_material(2, ribbon_mat)

		var half_extents: Vector3 = Vector3(vol_w * 0.5, vol_t * 0.5, vol_l * 0.5)
		var center_local: Vector3 = Vector3(offset_xz.x, y_cursor + vol_t * 0.5, offset_xz.y)
		var local_aabb: AABB = AABB(
			Vector3(offset_xz.x - vol_w * 0.5, y_cursor, offset_xz.y - vol_l * 0.5),
			Vector3(vol_w, vol_t, vol_l)
		)
		_recent_books_craft_entries.append({
			"index": idx,
			"source_id": source_id,
			"title": title,
			"book_key": book_key,
			"cover_style": cover_style,
			"cover_color": cover_color,
			"is_fallback": is_fallback,
			"center_local": center_local,
			"base_local_pos": Vector3(offset_xz.x, y_cursor, offset_xz.y),
			"basis_local": vol_basis,
			"half_extents": half_extents,
			"y_min_local": y_cursor,
			"y_max_local": y_cursor + vol_t,
			"local_aabb": local_aabb,
			"node": book_node,
		})
		y_cursor += vol_t + RECENT_BOOK_STACK_GAP_Y

	if _recent_books_craft_shadow != null and is_instance_valid(_recent_books_craft_shadow):
		_recent_books_craft_shadow.visible = true


func _pick_recent_book_world(
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float = RAYCAST_MAX_DISTANCE
) -> Dictionary:
	if _recent_books_craft_entries.is_empty() or _recent_books_craft_root == null or max_dist <= 0.0:
		return {"hit": false}
	if world_dir.length_squared() <= ShelfPicking.EPSILON * ShelfPicking.EPSILON:
		return {"hit": false}

	var world_xf: Transform3D = (
		_recent_books_craft_root.global_transform
		if _recent_books_craft_root.is_inside_tree()
		else _recent_books_craft_root.transform
	)
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * world_origin
	var local_dir_raw: Vector3 = inv_xf.basis * world_dir.normalized()
	var local_dir_len: float = local_dir_raw.length()
	if local_dir_len <= ShelfPicking.EPSILON:
		return {"hit": false}
	var local_dir: Vector3 = local_dir_raw / local_dir_len
	var local_max_dist: float = max_dist * local_dir_len

	var best_dist: float = local_max_dist + 1.0
	var best_entry: Dictionary = {}
	for entry: Dictionary in _recent_books_craft_entries:
		if bool(entry.get("is_fallback", false)) or str(entry.get("source_id", "")).strip_edges().is_empty():
			continue
		var search_limit: float = best_dist if not best_entry.is_empty() else local_max_dist
		var t_hit: float = ShelfPicking.intersect_ray_obb(
			local_origin,
			local_dir,
			entry["center_local"] as Vector3,
			entry["basis_local"] as Basis,
			entry["half_extents"] as Vector3,
			search_limit
		)
		if t_hit >= 0.0 and t_hit < best_dist:
			best_dist = t_hit
			best_entry = entry

	if best_entry.is_empty():
		return {"hit": false}
	return {
		"hit": true,
		"source_id": str(best_entry.get("source_id", "")),
		"index": int(best_entry.get("index", -1)),
		"distance": best_dist / local_dir_len,
	}


func get_lamp_visual_parts() -> Dictionary:
	return {
		"root": _lamp_root,
		"lean_pivot": _lamp_lean_pivot,
		"brass_node": _lamp_brass_node,
		"shade_outer_node": _lamp_shade_outer_node,
		"shade_inner_node": _lamp_shade_inner_node,
		"shade_outer_material": _lamp_shade_outer_material,
		"shade_inner_material": _lamp_shade_inner_material,
	}


func get_recent_books_craft_entries() -> Array[Dictionary]:
	return _recent_books_craft_entries.duplicate(false)


func _record_stat_document_opened(doc_key: String) -> void:
	if _stats_store != null:
		_stats_store.record_document_opened(doc_key)


func _record_stat_page_turned() -> void:
	if _stats_store != null:
		_stats_store.record_page_turned(1)


func _record_stat_postit_created() -> void:
	if _stats_store != null:
		_stats_store.record_postit_created(1)


func _refresh_desk_clock_stats(force: bool = false) -> void:
	if _desk_clock_rig == null or not is_instance_valid(_desk_clock_rig):
		return
	var duration_text: String = LibraryStatsStore.format_duration(
		_stats_store.total_playtime_seconds if _stats_store != null else 0.0
	)
	var first_date: String = _stats_store.first_opened_date if _stats_store != null else ""
	var docs_total: int = _stats_store.documents_opened_total if _stats_store != null else 0
	var docs_unique: int = _stats_store.get_unique_documents_count() if _stats_store != null else 0
	var pages_total: int = _stats_store.pages_turned_total if _stats_store != null else 0
	var postits_total: int = _stats_store.postits_created_total if _stats_store != null else 0
	var exp_total: int = 0
	var relics_count: int = 0
	var anomalies_count: int = 0
	if _menger_store != null:
		exp_total = _menger_store.total_extractions + _menger_store.total_rearchives
		relics_count = _menger_store.extracted_relic_ids.size()
		anomalies_count = _menger_store.total_rearchives
	_desk_clock_rig.set_stats_snapshot({
		"duration_text": duration_text,
		"first_opened_date": first_date,
		"documents_opened_total": docs_total,
		"unique_documents_count": docs_unique,
		"pages_turned_total": pages_total,
		"postits_created_total": postits_total,
		"menger_expeditions": exp_total,
		"menger_relics": relics_count,
		"menger_relics_max": MengerRelicCatalog.RELIC_COUNT,
		"menger_anomalies": anomalies_count,
	}, force)


func _pick_desk_clock_at(screen_pos: Vector2) -> bool:
	if _desk_clock_rig == null or not is_instance_valid(_desk_clock_rig) or _in_menger_noclip:
		return false
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	return _desk_clock_rig.pick_world(
		ray["origin"] as Vector3,
		ray["dir"] as Vector3,
		RAYCAST_MAX_DISTANCE
	) >= 0.0


func toggle_desk_clock_scroll(play_audio: bool = true) -> bool:
	if _desk_clock_rig == null or not is_instance_valid(_desk_clock_rig):
		return false
	var opening: bool = not _desk_clock_rig.is_scroll_open()
	if opening:
		_refresh_desk_clock_stats(true)
	var now_open: bool = _desk_clock_rig.toggle_scroll(true)
	if play_audio and _audio_player != null:
		var world_pos: Vector3 = (
			_desk_clock_rig.global_position
			if _desk_clock_rig.is_inside_tree()
			else _desk_clock_rig.position
		)
		_audio_player.play_clock_scroll_foley(now_open, world_pos)
	_mark_hover_dirty()
	return now_open


func _on_desk_clock_second_ticked(second: int) -> void:
	if _in_menger_noclip or _is_modal_open():
		return
	if _audio_player == null or _audio_player.is_muted():
		return
	if _desk_clock_rig == null or not is_instance_valid(_desk_clock_rig):
		return
	var clock_world_pos: Vector3 = _get_safe_node_world_pos(_desk_clock_rig)
	var cam_pos: Vector3 = _get_safe_camera_world_pos()
	if cam_pos.distance_squared_to(clock_world_pos) > DESK_CLOCK_TICK_MAX_DIST_SQ:
		return
	_audio_player.play_clock_tick_3d(clock_world_pos, (second % 2) == 0)


func _record_reading_open(source_id: String, page_index: int, total_items: int, locator: String) -> void:
	if source_id.strip_edges().is_empty():
		return
	_record_stat_document_opened(source_id)
	if _reading_state == null:
		return
	if ApocryphaCatalog.is_apocryphal_source_id(source_id):
		return
	var src_title: String = source_id
	if _snapshot != null:
		var src_rec: SourceRecord = _snapshot.get_source(source_id)
		if src_rec != null and not src_rec.title.strip_edges().is_empty():
			src_title = src_rec.title.strip_edges()
	_clear_desk_stack_zero_align_mutation(false)
	_scheduler.record_dread_book_opened(source_id, src_title, false)
	_reading_state.record_open(source_id, page_index, total_items, locator)
	_refresh_shelf_badges_for_source(source_id)
	_refresh_recent_books_stack()


func _update_reading_position(source_id: String, page_index: int, total_items: int, locator: String) -> void:
	if _reading_state == null or source_id.strip_edges().is_empty():
		return
	if ApocryphaCatalog.is_apocryphal_source_id(source_id):
		return
	_reading_state.update_position(source_id, page_index, total_items, locator)
	_refresh_shelf_badges_for_source(source_id)


func _on_desk_favorite_toggle_requested() -> void:
	if _reading_state == null or not _book_anim_state.has_active_book():
		return
	if not _active_apocryphal_book_id.is_empty():
		return
	var src_id: String = _book_anim_state.source_id.strip_edges()
	if src_id.is_empty():
		return
	var next_fav: bool = not _reading_state.is_favorite(src_id)
	_reading_state.set_favorite(src_id, next_fav)
	if _hud != null:
		_hud.set_desk_book_favorite(next_fav)
	_refresh_shelf_badges_for_source(src_id)
	if _audio_player != null:
		_audio_player.play_ui_click()


func _on_walk_mode_toggle_requested() -> void:
	_set_mouse_captured(not _preferred_aim_locked)


func _on_events_toggle_requested() -> void:
	var next_state: bool = not _scheduler.is_enabled()
	_scheduler.set_enabled(next_state)
	if next_state and _scheduler.get_profile() == AtmosphereScheduler.PROFILE_OFF:
		_scheduler.set_profile(AtmosphereScheduler.PROFILE_LIMINAL)
	if _user_settings != null:
		_user_settings.event_profile = "full_liminal" if next_state else "off"
		_mark_user_settings_dirty()
	if not next_state:
		_clear_active_watcher()
		_restore_lamp_flicker()
		_reset_psychological_transients()
		_revert_all_archival_dread_effects()
	if _hud != null:
		_hud.set_events_enabled(next_state)
	if _pause_menu != null:
		_pause_menu.set_events_enabled(next_state)
	if _audio_player != null:
		_audio_player.play_ui_click()


func _on_audio_mute_toggle_requested() -> void:
	if _audio_player == null:
		return
	var next_muted: bool = not _audio_player.is_muted()
	_audio_player.set_muted(next_muted)
	if _user_settings != null:
		_user_settings.muted = next_muted
		_mark_user_settings_dirty()
	if _hud != null:
		_hud.set_audio_muted(next_muted)
	if _pause_menu != null:
		_pause_menu.set_audio_muted(next_muted)
	if not next_muted:
		_audio_player.play_ui_click()


func _has_raised_shelves() -> bool:
	return not _active_shelves.is_empty() or not _shelf_cascade_projections.is_empty()


func _sync_shelves_raised_ui() -> void:
	var has_active: bool = _has_raised_shelves()
	if _hud != null:
		_hud.set_shelves_raised(has_active)
	if _pause_menu != null:
		_pause_menu.set_has_active_shelves(has_active)


func _on_shelf_toggle_requested() -> void:
	if _in_menger_noclip or _snapshot == null or _is_modal_open() or _book_anim_state.is_animating():
		return
	if _has_raised_shelves():
		_on_collapse_requested()
	else:
		_on_raise_all_requested()


func _get_apocrypha_shelf_projections() -> Array[ShelfProjection]:
	if _apocrypha_store == null:
		return []
	return _apocrypha_store.build_apocrypha_shelf_projections()


func _save_apocrypha_state_if_configured() -> void:
	if _apocrypha_store == null or _apocrypha_state_path.is_empty():
		return
	_apocrypha_store.save_to_file(_apocrypha_state_path)


func _resolve_apocrypha_slot_descriptor(proj: ShelfProjection) -> Dictionary:
	if proj == null:
		return TaygetaArchitecture.compute_apocrypha_wing_slot("", 0)
	var wing_slot_index: int = ApocryphaStateStore.get_projection_wing_slot_index(proj)
	return TaygetaArchitecture.compute_apocrypha_wing_slot(proj.query_value, wing_slot_index)


func _sync_apocryphal_shelves_if_raised() -> void:
	if not _has_raised_shelves() or _view_mode != "all" or _shelves_root == null:
		return
	var apoc_projections: Array[ShelfProjection] = _get_apocrypha_shelf_projections()
	if apoc_projections.is_empty():
		return

	var queued_ids: Dictionary = {}
	for q_proj: ShelfProjection in _shelf_cascade_projections:
		if q_proj != null and q_proj.query_kind == "apocrypha":
			queued_ids[q_proj.shelf_id] = q_proj

	for apoc_proj: ShelfProjection in apoc_projections:
		var found_idx: int = -1
		for i: int in range(_active_shelves.size()):
			var existing: ShelfBlock = _active_shelves[i]
			if is_instance_valid(existing) and existing.projection != null and existing.projection.shelf_id == apoc_proj.shelf_id:
				found_idx = i
				break

		if found_idx >= 0:
			var old_shelf: ShelfBlock = _active_shelves[found_idx]
			if old_shelf.projection.items.size() == apoc_proj.items.size():
				continue
			var slot_desc: Dictionary = _resolve_apocrypha_slot_descriptor(apoc_proj)
			var slot_xf_existing: Transform3D = slot_desc.get("transform", Transform3D.IDENTITY) as Transform3D
			var target_y_existing: float = float(slot_desc.get("target_y", slot_xf_existing.origin.y))
			var replacement: ShelfBlock = ShelfBlock.new()
			replacement.set_spine_label_atlas(_spine_label_atlas)
			replacement.configure(apoc_proj, _material_factory, 0, {})
			replacement.set_slot_descriptor(slot_desc)
			replacement.position = Vector3(slot_xf_existing.origin.x, target_y_existing, slot_xf_existing.origin.z)
			replacement.rotation = Vector3(0.0, float(slot_desc.get("yaw", slot_xf_existing.basis.get_euler().y)), 0.0)
			_shelves_root.remove_child(old_shelf)
			old_shelf.free()
			_shelves_root.add_child(replacement)
			_active_shelves[found_idx] = replacement
			continue

		if queued_ids.has(apoc_proj.shelf_id):
			var q_idx: int = _shelf_cascade_projections.find(queued_ids[apoc_proj.shelf_id])
			if q_idx >= 0:
				_shelf_cascade_projections[q_idx] = apoc_proj
				var q_slot_desc: Dictionary = _resolve_apocrypha_slot_descriptor(apoc_proj)
				if q_idx < _shelf_cascade_slot_descriptors.size():
					_shelf_cascade_slot_descriptors[q_idx] = q_slot_desc
				if q_idx < _shelf_cascade_slots.size() and q_slot_desc.has("transform"):
					_shelf_cascade_slots[q_idx] = q_slot_desc["transform"] as Transform3D
			continue

		var slot_desc: Dictionary = _resolve_apocrypha_slot_descriptor(apoc_proj)
		var slot_xf: Transform3D = slot_desc.get("transform", Transform3D.IDENTITY) as Transform3D
		var target_y: float = float(slot_desc.get("target_y", slot_xf.origin.y))
		var new_shelf: ShelfBlock = ShelfBlock.new()
		new_shelf.set_spine_label_atlas(_spine_label_atlas)
		new_shelf.configure(apoc_proj, _material_factory, 0, {})
		new_shelf.set_slot_descriptor(slot_desc)
		var hidden_origin: Vector3 = Vector3(slot_xf.origin.x, target_y + new_shelf.get_hidden_y(), slot_xf.origin.z)
		new_shelf.transform = Transform3D(slot_xf.basis, hidden_origin)
		_shelves_root.add_child(new_shelf)
		new_shelf.rise_to(target_y)
		_active_shelves.append(new_shelf)

	_rebuild_shelf_shadows_multimesh()
	_sync_shelves_raised_ui()


func spawn_apocryphal_book(book_id: String = "") -> bool:
	if has_active_apocryphal_drop():
		return false
	var chosen_id: String = book_id.strip_edges()
	if chosen_id.is_empty():
		if _apocrypha_store == null:
			return false
		var undiscovered: Array[String] = _apocrypha_store.get_undiscovered_book_ids()
		if undiscovered.is_empty():
			return false
		var cur_tension: float = get_psychological_tension()
		var preferred: Array[String] = []
		var eligible: Array[String] = []
		for uid: String in undiscovered:
			var def: Dictionary = ApocryphaCatalog.get_book_by_id(uid)
			if def.is_empty():
				continue
			if float(def.get("min_tension", 0.0)) <= cur_tension:
				eligible.append(uid)
				if str(def.get("spawn_mode", "")) == "desk_drop":
					preferred.append(uid)
		if not preferred.is_empty():
			chosen_id = preferred[posmod(_event_rng.randi(), preferred.size())]
		elif not eligible.is_empty():
			chosen_id = eligible[posmod(_event_rng.randi(), eligible.size())]
		else:
			chosen_id = undiscovered[0]

	var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(chosen_id)
	if book_def.is_empty():
		return false

	_clear_active_apocrypha_drop()
	var drop_root: Node3D = Node3D.new()
	drop_root.name = "ApocryphaDropBook"
	var drop_pos: Vector3 = Vector3(
		DESK_BOOK_FLAT_POS.x + APOCRYPHA_DROP_OFFSET_FROM_DESK.x,
		_active_apocrypha_drop_size.x * 0.5 + 0.005,
		DESK_BOOK_FLAT_POS.z + APOCRYPHA_DROP_OFFSET_FROM_DESK.z
	)
	drop_root.position = drop_pos
	drop_root.rotation = Vector3(0.0, deg_to_rad(24.0), PI * 0.5)

	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	mesh_node.name = "Mesh"
	var rib_count: int = ShelfBlock.resolve_book_rib_count(chosen_id)
	mesh_node.mesh = ShelfBlock.get_closed_book_mesh(_active_apocrypha_drop_size, rib_count)
	mesh_node.scale = ShelfBlock.get_closed_book_mesh_scale(_active_apocrypha_drop_size)
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base_cover: StandardMaterial3D = (
		_material_factory.get_book_cover_material(chosen_id, MATERIAL_TEX_SIZE)
		if _material_factory != null
		else null
	)
	var cover_mat: StandardMaterial3D = (
		base_cover.duplicate() as StandardMaterial3D
		if base_cover != null
		else StandardMaterial3D.new()
	)
	var hex_col: String = str(book_def.get("cover_color_hex", "#3A2322"))
	cover_mat.albedo_color = Color.from_string(hex_col, Color(0.22, 0.14, 0.13, 1.0))
	mesh_node.set_surface_override_material(0, cover_mat)
	if mesh_node.mesh != null and mesh_node.mesh.get_surface_count() > 1 and _hand_page_edges_material != null:
		mesh_node.set_surface_override_material(1, _hand_page_edges_material)
	drop_root.add_child(mesh_node)

	var body: StaticBody3D = StaticBody3D.new()
	body.name = "DropCollider"
	body.collision_layer = COLLISION_LAYER_DESK
	body.collision_mask = 0
	var col_shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = _active_apocrypha_drop_size
	col_shape.shape = box
	body.add_child(col_shape)
	drop_root.add_child(body)

	add_child(drop_root)
	_active_apocrypha_drop_node = drop_root
	_active_apocrypha_drop_book_id = chosen_id
	_apocrypha_auto_spawn_cooldown_remaining = APOCRYPHA_AUTO_SPAWN_COOLDOWN_SEC

	if _audio_player != null and not _audio_player.is_muted():
		_audio_player.play_book_thud_3d(drop_pos, 0.85)
	return true


func _clear_active_apocrypha_drop() -> void:
	_hovered_apocrypha_drop = false
	_active_apocrypha_drop_book_id = ""
	if _active_apocrypha_drop_node != null and is_instance_valid(_active_apocrypha_drop_node):
		var drop_mesh: MeshInstance3D = _active_apocrypha_drop_node.get_node_or_null("Mesh") as MeshInstance3D
		if drop_mesh != null:
			drop_mesh.material_override = null
			if drop_mesh.mesh != null:
				for s_idx: int in range(drop_mesh.mesh.get_surface_count()):
					drop_mesh.set_surface_override_material(s_idx, null)
			drop_mesh.mesh = null
		var parent_node: Node = _active_apocrypha_drop_node.get_parent()
		if parent_node != null:
			parent_node.remove_child(_active_apocrypha_drop_node)
		_active_apocrypha_drop_node.free()
	_active_apocrypha_drop_node = null


func _pick_apocrypha_drop_at(screen_pos: Vector2) -> bool:
	if not has_active_apocryphal_drop():
		return false
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	var ray_origin: Vector3 = ray["origin"] as Vector3
	var ray_dir: Vector3 = ray["dir"] as Vector3
	var center: Vector3 = _get_safe_node_world_pos(_active_apocrypha_drop_node)
	var half_ext: Vector3 = Vector3(0.24, 0.14, 0.24)
	var t_hit: float = ShelfPicking.intersect_ray_aabb(
		ray_origin,
		ray_dir,
		center - half_ext,
		center + half_ext,
		RAYCAST_MAX_DISTANCE
	)
	return t_hit >= 0.0


func collect_active_apocryphal_drop() -> bool:
	if not has_active_apocryphal_drop():
		return false
	var book_id: String = _active_apocrypha_drop_book_id
	var newly_discovered: bool = false
	if _apocrypha_store != null:
		newly_discovered = _apocrypha_store.mark_discovered(book_id)
		_save_apocrypha_state_if_configured()
	_clear_active_apocrypha_drop()
	if newly_discovered:
		_sync_apocryphal_shelves_if_raised()
	return open_apocryphal_book_on_desk(book_id)


func get_apocrypha_page_cache_size() -> int:
	return _apoc_page_material_cache.size()


func get_apocrypha_cache_stats() -> Dictionary:
	return {
		"size": _apoc_page_material_cache.size(),
		"max_size": MAX_APOCRYPHA_PAGE_CACHE,
		"hits": _apoc_cache_hits,
		"misses": _apoc_cache_misses,
		"last_hit": _apoc_last_spread_was_cache_hit,
		"last_apply_ms": _apoc_last_spread_apply_ms,
		"in_flight": _apoc_in_flight_keys.size(),
		"ready_images": _apoc_ready_images.size(),
	}


func clear_apocrypha_page_cache() -> void:
	_apoc_page_material_cache.clear()
	_apoc_page_cache_order.clear()
	_apoc_ready_images.clear()


func _make_apocrypha_page_cache_key(book_id: String, page_index: int, side: String, locale: String) -> String:
	var norm_side: String = "left" if side.strip_edges().to_lower() == "left" else "right"
	return "%s|%d|%s|%s" % [book_id.strip_edges(), page_index, norm_side, locale.strip_edges().to_lower()]


func _get_apocrypha_worker_generation() -> int:
	if _apoc_worker_mutex is Mutex:
		_apoc_worker_mutex.lock()
		var gen: int = _apoc_worker_generation
		_apoc_worker_mutex.unlock()
		return gen
	return _apoc_worker_generation


func _is_apocrypha_worker_shutdown() -> bool:
	if _apoc_worker_mutex is Mutex:
		_apoc_worker_mutex.lock()
		var shutting_down: bool = _apoc_worker_shutdown
		_apoc_worker_mutex.unlock()
		return shutting_down
	return _apoc_worker_shutdown


func _is_apocrypha_worker_cancelled(job_generation: int) -> bool:
	if _apoc_worker_mutex is Mutex:
		_apoc_worker_mutex.lock()
		var cancelled: bool = _apoc_worker_shutdown or job_generation != _apoc_worker_generation
		_apoc_worker_mutex.unlock()
		return cancelled
	return _apoc_worker_shutdown or job_generation != _apoc_worker_generation


func _invalidate_apocrypha_page_cache(clear_materials: bool = true) -> void:
	if _apoc_worker_mutex is Mutex:
		_apoc_worker_mutex.lock()
		_apoc_worker_generation += 1
		_apoc_worker_mutex.unlock()
	else:
		_apoc_worker_generation += 1
	_apoc_in_flight_keys.clear()
	_apoc_ready_images.clear()
	if clear_materials:
		clear_apocrypha_page_cache()


func _shutdown_apocrypha_page_workers() -> void:
	if _apoc_worker_mutex is Mutex:
		_apoc_worker_mutex.lock()
		_apoc_worker_shutdown = true
		_apoc_worker_generation += 1
		_apoc_worker_mutex.unlock()
	else:
		_apoc_worker_shutdown = true
		_apoc_worker_generation += 1
	for task_entry: Dictionary in _apoc_worker_tasks:
		var task_id: int = int(task_entry.get("task_id", -1))
		if task_id >= 0:
			WorkerThreadPool.wait_for_task_completion(task_id)
	_apoc_worker_tasks.clear()
	_apoc_in_flight_keys.clear()
	_apoc_ready_images.clear()


func _get_cached_apocrypha_page_material(cache_key: String) -> StandardMaterial3D:
	if not _apoc_page_material_cache.has(cache_key):
		return null
	var idx: int = _apoc_page_cache_order.find(cache_key)
	if idx != -1:
		_apoc_page_cache_order.remove_at(idx)
	_apoc_page_cache_order.append(cache_key)
	return _apoc_page_material_cache[cache_key] as StandardMaterial3D


func _put_cached_apocrypha_page_material(cache_key: String, mat: StandardMaterial3D) -> void:
	if cache_key.is_empty() or mat == null:
		return
	if _apoc_page_material_cache.has(cache_key):
		_apoc_page_material_cache[cache_key] = mat
		var existing_idx: int = _apoc_page_cache_order.find(cache_key)
		if existing_idx != -1:
			_apoc_page_cache_order.remove_at(existing_idx)
		_apoc_page_cache_order.append(cache_key)
		return
	while _apoc_page_cache_order.size() >= MAX_APOCRYPHA_PAGE_CACHE:
		var oldest_key: String = _apoc_page_cache_order[0]
		_apoc_page_cache_order.remove_at(0)
		_apoc_page_material_cache.erase(oldest_key)
	_apoc_page_material_cache[cache_key] = mat
	_apoc_page_cache_order.append(cache_key)


func _enqueue_apocrypha_page_job(
	cache_key: String,
	book_def: Dictionary,
	page_index: int,
	side: String,
	render_ctx: Dictionary,
	high_priority: bool
) -> int:
	if cache_key.is_empty() or _is_apocrypha_worker_shutdown():
		return -1
	if _apoc_page_material_cache.has(cache_key) or _apoc_ready_images.has(cache_key):
		return -1
	var current_gen: int = _get_apocrypha_worker_generation()
	if int(_apoc_in_flight_keys.get(cache_key, -1)) == current_gen:
		return -1
	var job: Dictionary = {
		"cache_key": cache_key,
		"generation": current_gen,
		"high_priority": high_priority,
		"book_def": book_def.duplicate(true),
		"page_index": page_index,
		"side": "left" if side.strip_edges().to_lower() == "left" else "right",
		"render_ctx": render_ctx.duplicate(true),
		"image": null,
		"done": false,
	}
	_apoc_in_flight_keys[cache_key] = current_gen
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_apocrypha_page_worker_task").bind(job),
		high_priority,
		"ApocPage_" + str(job["side"])
	)
	if task_id >= 0:
		_apoc_worker_tasks.append({
			"task_id": task_id,
			"cache_key": cache_key,
			"generation": current_gen,
			"job": job,
		})
	else:
		_apoc_in_flight_keys.erase(cache_key)
	return task_id


func _apocrypha_page_worker_task(job: Dictionary) -> void:
	# Executado em WorkerThreadPool: APENAS CPU (Image + generate_mipmaps), zero RenderingServer/Localization/Node
	var job_gen: int = int(job.get("generation", -1))
	if _is_apocrypha_worker_cancelled(job_gen):
		return
	var book_def_var: Variant = job.get("book_def", null)
	if not (book_def_var is Dictionary):
		return
	var book_def: Dictionary = book_def_var as Dictionary
	var page_index: int = int(job.get("page_index", 0))
	var side: String = str(job.get("side", "right"))
	var ctx_var: Variant = job.get("render_ctx", {})
	var render_ctx: Dictionary = ctx_var as Dictionary if ctx_var is Dictionary else {}
	var img: Image = ApocryphaPageRenderer.render_single_page_image(
		book_def,
		page_index,
		side,
		ApocryphaPageRenderer.DEFAULT_PAGE_WIDTH,
		ApocryphaPageRenderer.DEFAULT_PAGE_HEIGHT,
		render_ctx
	)
	if _is_apocrypha_worker_cancelled(job_gen):
		return
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if not img.has_mipmaps():
			img.generate_mipmaps(false)
	if _is_apocrypha_worker_cancelled(job_gen):
		return
	job["image"] = img
	job["done"] = true


func _collect_completed_apocrypha_tasks(wait_for_keys: Array[String] = []) -> void:
	if _apoc_worker_tasks.is_empty():
		return
	var current_gen: int = _get_apocrypha_worker_generation()
	var remaining: Array[Dictionary] = []
	for entry: Dictionary in _apoc_worker_tasks:
		var task_id: int = int(entry.get("task_id", -1))
		var cache_key: String = str(entry.get("cache_key", ""))
		var job_gen: int = int(entry.get("generation", -1))
		var must_wait: bool = (not wait_for_keys.is_empty()) and wait_for_keys.has(cache_key) and job_gen == current_gen
		if task_id >= 0 and (must_wait or WorkerThreadPool.is_task_completed(task_id)):
			WorkerThreadPool.wait_for_task_completion(task_id)
			var job: Dictionary = entry["job"] as Dictionary
			if int(_apoc_in_flight_keys.get(cache_key, -1)) == job_gen:
				_apoc_in_flight_keys.erase(cache_key)
			if job_gen == current_gen and bool(job.get("done", false)):
				var img_var: Variant = job.get("image", null)
				if img_var is Image and not (img_var as Image).is_empty():
					if not _apoc_page_material_cache.has(cache_key):
						_apoc_ready_images[cache_key] = img_var as Image
		else:
			remaining.append(entry)
	_apoc_worker_tasks = remaining


func _poll_apocrypha_page_jobs() -> void:
	_collect_completed_apocrypha_tasks()
	if _apoc_ready_images.is_empty() or _material_factory == null:
		return
	var uploads_done: int = 0
	var ready_keys: Array = _apoc_ready_images.keys()
	for raw_key: Variant in ready_keys:
		if uploads_done >= APOCRYPHA_MAX_UPLOADS_PER_FRAME:
			break
		var cache_key: String = str(raw_key)
		var img_var: Variant = _apoc_ready_images[cache_key]
		_apoc_ready_images.erase(cache_key)
		if _apoc_page_material_cache.has(cache_key):
			continue
		if img_var is Image and not (img_var as Image).is_empty():
			var mat: StandardMaterial3D = _material_factory.create_live_page_material(
				img_var as Image,
				MATERIAL_TEX_SIZE,
				ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
			)
			if mat != null:
				_put_cached_apocrypha_page_material(cache_key, mat)
				uploads_done += 1


func _materialize_apocrypha_page_from_ready(cache_key: String) -> StandardMaterial3D:
	var cached: StandardMaterial3D = _get_cached_apocrypha_page_material(cache_key)
	if cached != null:
		return cached
	if not _apoc_ready_images.has(cache_key) or _material_factory == null:
		return null
	var img_var: Variant = _apoc_ready_images[cache_key]
	_apoc_ready_images.erase(cache_key)
	if not (img_var is Image) or (img_var as Image).is_empty():
		return null
	var mat: StandardMaterial3D = _material_factory.create_live_page_material(
		img_var as Image,
		MATERIAL_TEX_SIZE,
		ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
	)
	if mat != null:
		_put_cached_apocrypha_page_material(cache_key, mat)
	return mat


func _prewarm_apocrypha_neighbor_spreads(
	book_id: String,
	book_def: Dictionary,
	current_spread_index: int,
	locale: String,
	render_ctx: Dictionary
) -> void:
	if _is_apocrypha_worker_shutdown():
		return
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var total_pages: int = pages.size()
	if total_pages <= 1:
		return
	var neighbor_deltas: Array[int] = [1, -1]
	for delta: int in neighbor_deltas:
		var target_idx: int = _resolve_next_spread_target_index(current_spread_index, total_pages, delta)
		if target_idx < 0 or target_idx == current_spread_index:
			continue
		var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(target_idx, total_pages)
		var left_page_idx: int = -1 if (bool(spread["is_flyleaf"]) or int(spread["left_index"]) < 0) else int(spread["left_index"])
		var right_page_idx: int = -2 if bool(spread["is_endleaf"]) else int(spread["right_index"])
		var left_key: String = _make_apocrypha_page_cache_key(book_id, left_page_idx, "left", locale)
		var right_key: String = _make_apocrypha_page_cache_key(book_id, right_page_idx, "right", locale)
		_enqueue_apocrypha_page_job(left_key, book_def, left_page_idx, "left", render_ctx, false)
		_enqueue_apocrypha_page_job(right_key, book_def, right_page_idx, "right", render_ctx, false)


func _apply_apocryphal_spread_to_desk(book_id: String, spread_index: int) -> bool:
	if _desk_book_rig == null:
		return false
	var t0_usec: int = Time.get_ticks_usec()
	_collect_completed_apocrypha_tasks()

	var clean_id: String = book_id.strip_edges()
	var book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(clean_id)
	if book_def.is_empty():
		return false
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(spread_index, pages.size())
	var left_page_idx: int = -1 if (bool(spread["is_flyleaf"]) or int(spread["left_index"]) < 0) else int(spread["left_index"])
	var right_page_idx: int = -2 if bool(spread["is_endleaf"]) else int(spread["right_index"])
	var locale: String = Localization.get_locale()
	var left_key: String = _make_apocrypha_page_cache_key(clean_id, left_page_idx, "left", locale)
	var right_key: String = _make_apocrypha_page_cache_key(clean_id, right_page_idx, "right", locale)

	var left_mat: StandardMaterial3D = _get_cached_apocrypha_page_material(left_key)
	var right_mat: StandardMaterial3D = _get_cached_apocrypha_page_material(right_key)
	var render_ctx: Dictionary = {}
	var has_dissonance_right: bool = (
		not _active_page_dissonance_footnote.is_empty()
		and right_page_idx == 0
	)
	if has_dissonance_right:
		right_mat = null
		render_ctx = ApocryphaPageRenderer.build_render_context(book_def)
		render_ctx["dissonance_footnote"] = _active_page_dissonance_footnote
		render_ctx["dissonance_footnote_page_number"] = 1
		if _material_factory == null:
			_material_factory = ProceduralMaterialFactory.new()
		var diss_right_img: Image = ApocryphaPageRenderer.render_single_page_image(
			book_def,
			right_page_idx,
			"right",
			ApocryphaPageRenderer.DEFAULT_PAGE_WIDTH,
			ApocryphaPageRenderer.DEFAULT_PAGE_HEIGHT,
			render_ctx
		)
		if diss_right_img != null and not diss_right_img.is_empty():
			if not diss_right_img.has_mipmaps():
				diss_right_img.generate_mipmaps(false)
			right_mat = _material_factory.create_live_page_material(
				diss_right_img,
				MATERIAL_TEX_SIZE,
				ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
			)

	if left_mat != null and right_mat != null:
		if not has_dissonance_right:
			_apoc_cache_hits += 1
			_apoc_last_spread_was_cache_hit = true
		_desk_book_rig.set_live_page_materials(left_mat, right_mat)
		_sync_desk_page_lamp_bounce()
		_apoc_last_spread_apply_ms = float(Time.get_ticks_usec() - t0_usec) / 1000.0
		if render_ctx.is_empty():
			render_ctx = ApocryphaPageRenderer.build_render_context(book_def)
		_prewarm_apocrypha_neighbor_spreads(clean_id, book_def, spread_index, locale, render_ctx)
		return true

	_apoc_cache_misses += 1
	_apoc_last_spread_was_cache_hit = false
	render_ctx = ApocryphaPageRenderer.build_render_context(book_def)
	if _material_factory == null:
		_material_factory = ProceduralMaterialFactory.new()

	var wait_keys: Array[String] = []
	if left_mat == null:
		if not _apoc_ready_images.has(left_key):
			_enqueue_apocrypha_page_job(left_key, book_def, left_page_idx, "left", render_ctx, true)
			wait_keys.append(left_key)
	if right_mat == null:
		if not _apoc_ready_images.has(right_key):
			_enqueue_apocrypha_page_job(right_key, book_def, right_page_idx, "right", render_ctx, true)
			wait_keys.append(right_key)

	if not wait_keys.is_empty():
		_collect_completed_apocrypha_tasks(wait_keys)

	if left_mat == null:
		left_mat = _materialize_apocrypha_page_from_ready(left_key)
	if right_mat == null:
		right_mat = _materialize_apocrypha_page_from_ready(right_key)

	# Fallback sincrono apenas se WorkerThreadPool nao pode enfileirar a task
	if left_mat == null:
		var left_img: Image = ApocryphaPageRenderer.render_single_page_image(
			book_def,
			left_page_idx,
			"left",
			ApocryphaPageRenderer.DEFAULT_PAGE_WIDTH,
			ApocryphaPageRenderer.DEFAULT_PAGE_HEIGHT,
			render_ctx
		)
		if left_img != null and not left_img.is_empty():
			if not left_img.has_mipmaps():
				left_img.generate_mipmaps(false)
			left_mat = _material_factory.create_live_page_material(
				left_img,
				MATERIAL_TEX_SIZE,
				ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
			)
			if left_mat != null:
				_put_cached_apocrypha_page_material(left_key, left_mat)
	if right_mat == null:
		var right_img: Image = ApocryphaPageRenderer.render_single_page_image(
			book_def,
			right_page_idx,
			"right",
			ApocryphaPageRenderer.DEFAULT_PAGE_WIDTH,
			ApocryphaPageRenderer.DEFAULT_PAGE_HEIGHT,
			render_ctx
		)
		if right_img != null and not right_img.is_empty():
			if not right_img.has_mipmaps():
				right_img.generate_mipmaps(false)
			right_mat = _material_factory.create_live_page_material(
				right_img,
				MATERIAL_TEX_SIZE,
				ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
			)
			if right_mat != null:
				_put_cached_apocrypha_page_material(right_key, right_mat)

	if left_mat == null or right_mat == null:
		_apoc_last_spread_apply_ms = float(Time.get_ticks_usec() - t0_usec) / 1000.0
		return false

	_desk_book_rig.set_live_page_materials(left_mat, right_mat)
	_sync_desk_page_lamp_bounce()
	_apoc_last_spread_apply_ms = float(Time.get_ticks_usec() - t0_usec) / 1000.0
	_prewarm_apocrypha_neighbor_spreads(clean_id, book_def, spread_index, locale, render_ctx)
	return true


func open_apocryphal_book_on_desk(
	book_id: String,
	host_shelf: ShelfBlock = null,
	host_slot_index: int = -1
) -> bool:
	var clean_id: String = book_id.strip_edges()
	var is_menger_relic: bool = MengerRelicCatalog.is_readable_relic(clean_id)
	var book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(clean_id)
	if book_def.is_empty():
		return false
	var book_proj: ShelfProjection = _build_readable_relic_projection(clean_id, book_def) if is_menger_relic else ApocryphaStateStore.build_book_projection(clean_id)
	if book_proj == null or book_proj.items.is_empty():
		return false

	var newly_discovered: bool = false
	if is_menger_relic:
		if _menger_store != null and _menger_store.mark_relic_read(clean_id):
			_save_menger_store_if_configured()
	elif _apocrypha_store != null:
		newly_discovered = _apocrypha_store.mark_discovered(clean_id)
		_apocrypha_store.mark_opened(clean_id)
		_save_apocrypha_state_if_configured()
	if newly_discovered:
		_sync_apocryphal_shelves_if_raised()

	if _book_anim_state.has_active_book():
		_cancel_book_interaction(true)
	_invalidate_live_page_generation(false, true)

	var total_pages: int = book_proj.items.size()
	var source_id: String = ("menger:" + clean_id) if is_menger_relic else ApocryphaCatalog.make_source_id(clean_id)
	var src: SourceRecord = book_proj.items[0].source
	var book_group: ShelfBookGroup = ShelfBookGroup.new(
		"book:" + source_id,
		source_id,
		src,
		book_proj.title,
		src.get_spine_color() if src != null else SourceRecord.DEFAULT_SPINE_COLOR,
		book_proj.items
	)

	if not _book_anim_state.begin_pickup(book_proj.shelf_id, source_id, 0, total_pages):
		return false
	_book_anim_state.finish_pickup()
	_book_anim_state.begin_deposit()
	_book_anim_state.finish_deposit_and_open()

	_active_apocryphal_book_id = clean_id
	_apocrypha_last_page_triggered_in_open = false
	_active_apocrypha_reading_profile = str(book_def.get("ambient_reading_profile", "")).strip_edges().to_lower()
	_active_apocrypha_reading_progress = 0.0
	_apoc_read_osc_time = 0.0
	_clear_desk_stack_zero_align_mutation(true)
	if not is_menger_relic:
		_scheduler.record_dread_book_opened(clean_id, str(book_def.get("title", clean_id)), true)
	_active_page_dissonance_footnote = ""
	if not is_menger_relic and _scheduler.is_dread_enabled():
		var fn_res: Dictionary = _scheduler.get_dread_state().resolve_page_dissonance_footnote(clean_id, true)
		if bool(fn_res.get("active", false)):
			_active_page_dissonance_footnote = str(fn_res.get("fallback_text", "")).strip_edges()
	_carried_shelf = host_shelf
	_carried_slot_index = host_slot_index
	_carried_book_group = book_group
	_carried_projection = book_proj
	_carried_item = book_proj.items[0]
	_carried_book_size = MENGER_DESK_RELIC_BOOK_SIZE if is_menger_relic else _active_apocrypha_drop_size
	_carried_book_rib_count = ShelfBlock.resolve_book_rib_count(clean_id)

	if host_shelf != null and is_instance_valid(host_shelf) and host_slot_index >= 0:
		host_shelf.set_book_carried(host_slot_index, true)
	_clear_hover_highlight(true)
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = false

	var is_loose_sheet: bool = is_menger_relic and MengerRelicCatalog.is_loose_sheet_relic(clean_id)
	if _desk_book_rig != null:
		_desk_book_rig.set_book_key(source_id, _resolve_source_dominant_color(source_id, str(book_def.get("dominant_color", ""))))
		_desk_book_rig.set_presentation_mode(is_loose_sheet)
		if is_loose_sheet:
			_desk_book_rig.set_loose_sheet_pages(_format_loose_sheet_page_texts(book_def), 0)
		else:
			_desk_book_rig.set_book_dimensions(_carried_book_size, _carried_book_rib_count)
			_desk_book_rig.set_reading_progress(0, total_pages)
			_desk_book_rig.set_dissonance_footnote_override(_active_page_dissonance_footnote)
			_apply_apocryphal_spread_to_desk(clean_id, 0)
		_sync_desk_book_mount(false)
		_sync_desk_visual_shader_uniforms()
		_desk_book_rig.play_open_cover(Callable(self, "_on_desk_cover_opened"))
	else:
		_sync_desk_book_mount(false)
		_sync_desk_visual_shader_uniforms()
		_on_desk_cover_opened()

	_update_apocrypha_reading_modulation(false)

	var on_open_ev: String = str(book_def.get("on_open_event_id", "")).strip_edges()
	if not on_open_ev.is_empty():
		trigger_psychological_event_by_id(on_open_ev)

	_check_apocryphal_last_page_hooks()
	return true


func _restore_apocrypha_reading_postit() -> void:
	var color_key: String = _apoc_read_postit_color
	_apoc_read_postit_color = ""
	if color_key.is_empty():
		_apoc_read_postit_orig_rot = Vector3.ZERO
		return
	if _dragging_postit_color != color_key and _psych_postit_curl_color != color_key:
		var pad_var: Variant = _postit_pads.get(color_key, null)
		if pad_var is StaticBody3D and is_instance_valid(pad_var):
			(pad_var as StaticBody3D).rotation = _apoc_read_postit_orig_rot
			_sync_desk_small_analytical_shadows()
	_apoc_read_postit_orig_rot = Vector3.ZERO


func _apply_apocrypha_reading_postit_tilt(progress: float, page_index: int) -> void:
	if _postit_pads.is_empty():
		return
	if _apoc_read_postit_color.is_empty():
		var colors: Array = _postit_pads.keys()
		colors.sort()
		var pick_idx: int = posmod(page_index, colors.size())
		for offset: int in range(colors.size()):
			var candidate_color: String = str(colors[(pick_idx + offset) % colors.size()])
			if candidate_color == _dragging_postit_color or candidate_color == _psych_postit_curl_color:
				continue
			var pad_var: Variant = _postit_pads.get(candidate_color, null)
			if pad_var is StaticBody3D and is_instance_valid(pad_var):
				_apoc_read_postit_color = candidate_color
				_apoc_read_postit_orig_rot = (pad_var as StaticBody3D).rotation
				break
	if _apoc_read_postit_color.is_empty():
		return
	if _dragging_postit_color == _apoc_read_postit_color or _psych_postit_curl_color == _apoc_read_postit_color:
		return
	var target_var: Variant = _postit_pads.get(_apoc_read_postit_color, null)
	if target_var is StaticBody3D and is_instance_valid(target_var):
		var tilt_deg: float = clampf(1.2 + 2.6 * progress, 0.0, 3.8)
		var yaw_delta_deg: float = clampf((1.0 + 1.8 * progress) * (-1.0 if (page_index & 1) == 0 else 1.0), -3.5, 3.5)
		(target_var as StaticBody3D).rotation = Vector3(
			_apoc_read_postit_orig_rot.x + deg_to_rad(tilt_deg),
			_apoc_read_postit_orig_rot.y + deg_to_rad(yaw_delta_deg),
			_apoc_read_postit_orig_rot.z
		)
		_sync_desk_small_analytical_shadows()


func _clear_apocrypha_reading_modulation() -> void:
	var had_any: bool = (
		not _active_apocrypha_reading_profile.is_empty()
		or _active_apocrypha_reading_progress > 0.0
		or not _apoc_read_postit_color.is_empty()
		or not is_equal_approx(_apoc_read_fog_scale, 1.0)
		or not is_equal_approx(_apoc_read_fov_offset, 0.0)
		or not is_equal_approx(_apoc_read_roll_rad, 0.0)
		or not is_equal_approx(_apoc_read_dust_time_scale, 1.0)
		or not _apoc_read_lamp_color.is_equal_approx(WARM_LAMP_COLOR)
		or not _apoc_read_fog_color.is_equal_approx(VOID_BG_COLOR)
		or not _apoc_read_mood_tint.is_equal_approx(_apoc_read_base_mood_tint)
	)
	_active_apocrypha_reading_profile = ""
	_active_apocrypha_reading_progress = 0.0
	_apoc_read_osc_time = 0.0
	_apoc_read_lamp_color = WARM_LAMP_COLOR
	_apoc_read_lamp_color_target = WARM_LAMP_COLOR
	_apoc_read_fog_color = VOID_BG_COLOR
	_apoc_read_fog_color_target = VOID_BG_COLOR
	_apoc_read_mood_tint = _apoc_read_base_mood_tint
	_apoc_read_mood_tint_target = _apoc_read_base_mood_tint
	_apoc_read_fog_scale = 1.0
	_apoc_read_fog_scale_target = 1.0
	_apoc_read_fov_offset = 0.0
	_apoc_read_fov_offset_target = 0.0
	_apoc_read_roll_rad = 0.0
	_apoc_read_roll_rad_target = 0.0
	_apoc_read_dust_time_scale = 1.0
	_apoc_read_dust_time_scale_target = 1.0
	_restore_apocrypha_reading_postit()
	if had_any:
		_apply_effective_lamp_lighting()
		_apply_environment_atmosphere()
		if _atmosphere_overlay != null:
			_atmosphere_overlay.set_mood_tint(_apoc_read_base_mood_tint)
		_apply_camera_zoom_fov()
		if _camera != null:
			_camera.rotation = Vector3(0.0, 0.0, _psych_camera_roll_rad)


func _update_apocrypha_reading_modulation(page_turned: bool) -> void:
	if _active_apocryphal_book_id.is_empty() or _active_apocrypha_reading_profile.is_empty():
		return
	var total_pages: int = _carried_projection.items.size() if _carried_projection != null else 1
	var current_page: int = clampi(_book_anim_state.item_index, 0, maxi(total_pages - 1, 0))
	var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(current_page, total_pages)
	var max_visible_idx: int = maxi(int(spread["left_index"]), int(spread["right_index"]))
	var progress: float = clampf(float(maxi(max_visible_idx, 0)) / float(maxi(1, total_pages - 1)), 0.0, 1.0)
	_active_apocrypha_reading_progress = progress

	_apoc_read_lamp_color_target = WARM_LAMP_COLOR
	_apoc_read_fog_color_target = VOID_BG_COLOR
	_apoc_read_mood_tint_target = _apoc_read_base_mood_tint
	_apoc_read_fog_scale_target = 1.0
	_apoc_read_fov_offset_target = 0.0
	_apoc_read_roll_rad_target = 0.0
	_apoc_read_dust_time_scale_target = 1.0

	match _active_apocrypha_reading_profile:
		APOC_PROFILE_DISSOCIATION_DRIFT:
			if _lamp_on:
				_apoc_read_lamp_color_target = WARM_LAMP_COLOR.lerp(APOC_DISSOCIATION_LAMP_COLOR, 0.62 * progress)
			_apoc_read_mood_tint_target = _apoc_read_base_mood_tint.lerp(APOC_DISSOCIATION_OVERLAY_TINT, 0.75 * progress)
			if progress < 0.45:
				_apoc_read_dust_time_scale_target = lerpf(1.0, 0.35, progress / 0.45)
			else:
				var wave: float = 0.5 + 0.5 * sin(_apoc_read_osc_time * 1.15)
				_apoc_read_dust_time_scale_target = lerpf(-0.55, 0.15, wave)
			if progress >= 0.35:
				var roll_t: float = clampf((progress - 0.35) / 0.65, 0.0, 1.0)
				_apoc_read_roll_rad_target = deg_to_rad(lerpf(0.15, 0.65, roll_t))
				if page_turned:
					if _atmosphere_overlay != null:
						_atmosphere_overlay.trigger_visual_pulse(
							AtmosphereOverlay.PULSE_PERIPHERAL_TREMOR,
							clampf(0.28 + 0.35 * progress, 0.0, 0.85),
							1.6
						)
					_apply_apocrypha_reading_postit_tilt(progress, current_page)
		APOC_PROFILE_WATCHER_HUSH:
			_apoc_read_fog_scale_target = lerpf(1.0, 0.86, progress)
			if page_turned:
				if progress >= 0.60 and _atmosphere_overlay != null:
					_atmosphere_overlay.trigger_visual_pulse(
						AtmosphereOverlay.PULSE_VIGNETTE,
						clampf(0.24 + 0.26 * progress, 0.0, 0.60),
						1.8
					)
				if progress >= 0.75 and _audio_player != null:
					_audio_player.duck_ambient(2.2, 0.35)
		APOC_PROFILE_SPATIAL_COMPRESSION:
			_apoc_read_fog_scale_target = lerpf(1.0, 0.78, progress)
			_apoc_read_fov_offset_target = -2.5 * progress
			if page_turned and progress >= 0.60 and _atmosphere_overlay != null:
				_atmosphere_overlay.trigger_visual_pulse(
					AtmosphereOverlay.PULSE_TUNNEL_SQUEEZE,
					clampf(0.22 + 0.28 * progress, 0.0, 0.55),
					1.7
				)
		APOC_PROFILE_ASH_STILLNESS:
			_apoc_read_dust_time_scale_target = lerpf(1.0, 0.28, progress)
			if _lamp_on:
				_apoc_read_lamp_color_target = WARM_LAMP_COLOR.lerp(APOC_ASH_STILLNESS_LAMP_COLOR, 0.58 * progress)
			_apoc_read_fog_color_target = VOID_BG_COLOR.lerp(APOC_ASH_STILLNESS_FOG_COLOR, 0.55 * progress)
			_apoc_read_mood_tint_target = _apoc_read_base_mood_tint.lerp(APOC_ASH_STILLNESS_OVERLAY_TINT, 0.55 * progress)
		APOC_PROFILE_EXAM_PRESSURE:
			_apoc_read_fog_scale_target = lerpf(1.0, 0.90, progress)
			if page_turned and progress > 0.0 and _atmosphere_overlay != null:
				_atmosphere_overlay.trigger_visual_pulse(
					AtmosphereOverlay.PULSE_VIGNETTE,
					clampf(0.18 + 0.24 * progress, 0.0, 0.48),
					1.4
				)

	if not is_inside_tree():
		_step_apocrypha_reading_modulation(0.25)


func _step_apocrypha_reading_modulation(delta: float) -> void:
	if _active_apocrypha_reading_profile.is_empty():
		return
	var progress: float = _active_apocrypha_reading_progress
	if _active_apocrypha_reading_profile == APOC_PROFILE_DISSOCIATION_DRIFT:
		_apoc_read_lamp_color_target = (
			WARM_LAMP_COLOR.lerp(APOC_DISSOCIATION_LAMP_COLOR, 0.62 * progress)
			if _lamp_on
			else WARM_LAMP_COLOR
		)
		if progress >= 0.45:
			_apoc_read_osc_time += delta
			var wave: float = 0.5 + 0.5 * sin(_apoc_read_osc_time * 1.15)
			_apoc_read_dust_time_scale_target = lerpf(-0.55, 0.15, wave)
	elif _active_apocrypha_reading_profile == APOC_PROFILE_ASH_STILLNESS:
		_apoc_read_lamp_color_target = (
			WARM_LAMP_COLOR.lerp(APOC_ASH_STILLNESS_LAMP_COLOR, 0.58 * progress)
			if _lamp_on
			else WARM_LAMP_COLOR
		)

	var weight: float = clampf(delta * 4.5, 0.0, 1.0)
	var lamp_dirty: bool = false
	var fog_dirty: bool = false
	var overlay_dirty: bool = false
	var cam_dirty: bool = false

	if not _apoc_read_lamp_color.is_equal_approx(_apoc_read_lamp_color_target):
		_apoc_read_lamp_color = _apoc_read_lamp_color.lerp(_apoc_read_lamp_color_target, weight)
		lamp_dirty = true
	if not _apoc_read_fog_color.is_equal_approx(_apoc_read_fog_color_target):
		_apoc_read_fog_color = _apoc_read_fog_color.lerp(_apoc_read_fog_color_target, weight)
		fog_dirty = true
	if not is_equal_approx(_apoc_read_fog_scale, _apoc_read_fog_scale_target):
		_apoc_read_fog_scale = lerpf(_apoc_read_fog_scale, _apoc_read_fog_scale_target, weight)
		if absf(_apoc_read_fog_scale - _apoc_read_fog_scale_target) < 0.0005:
			_apoc_read_fog_scale = _apoc_read_fog_scale_target
		fog_dirty = true
	if not _apoc_read_mood_tint.is_equal_approx(_apoc_read_mood_tint_target):
		_apoc_read_mood_tint = _apoc_read_mood_tint.lerp(_apoc_read_mood_tint_target, weight)
		overlay_dirty = true
	if not is_equal_approx(_apoc_read_fov_offset, _apoc_read_fov_offset_target):
		_apoc_read_fov_offset = lerpf(_apoc_read_fov_offset, _apoc_read_fov_offset_target, weight)
		if absf(_apoc_read_fov_offset - _apoc_read_fov_offset_target) < 0.005:
			_apoc_read_fov_offset = _apoc_read_fov_offset_target
		cam_dirty = true
	if not is_equal_approx(_apoc_read_roll_rad, _apoc_read_roll_rad_target):
		_apoc_read_roll_rad = lerpf(_apoc_read_roll_rad, _apoc_read_roll_rad_target, weight)
		if absf(_apoc_read_roll_rad - _apoc_read_roll_rad_target) < 0.0001:
			_apoc_read_roll_rad = _apoc_read_roll_rad_target
		cam_dirty = true
	if not is_equal_approx(_apoc_read_dust_time_scale, _apoc_read_dust_time_scale_target):
		_apoc_read_dust_time_scale = lerpf(_apoc_read_dust_time_scale, _apoc_read_dust_time_scale_target, weight)
		if absf(_apoc_read_dust_time_scale - _apoc_read_dust_time_scale_target) < 0.002:
			_apoc_read_dust_time_scale = _apoc_read_dust_time_scale_target

	if lamp_dirty:
		_apply_effective_lamp_lighting()
	if fog_dirty:
		_apply_environment_atmosphere()
	if overlay_dirty and _atmosphere_overlay != null:
		_atmosphere_overlay.set_mood_tint(_apoc_read_mood_tint)
	if cam_dirty:
		_apply_camera_zoom_fov()
		if _camera != null and (_camera_micro_physics == null or not is_inside_tree()):
			_camera.rotation = Vector3(0.0, 0.0, _psych_camera_roll_rad + _apoc_read_roll_rad)


func _check_apocryphal_last_page_hooks() -> void:
	if _active_apocryphal_book_id.is_empty() or _apocrypha_last_page_triggered_in_open:
		return
	if _carried_projection == null or _carried_projection.items.is_empty():
		return
	var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(
		_book_anim_state.item_index,
		_carried_projection.items.size()
	)
	var max_visible_idx: int = maxi(int(spread["left_index"]), int(spread["right_index"]))
	if max_visible_idx < _carried_projection.items.size() - 1:
		return

	_apocrypha_last_page_triggered_in_open = true
	var book_id: String = _active_apocryphal_book_id
	if MengerRelicCatalog.is_readable_relic(book_id):
		if _menger_store != null and _menger_store.mark_relic_read(book_id):
			_save_menger_store_if_configured()
		return
	if _apocrypha_store != null:
		_apocrypha_store.mark_completed(book_id)
		_save_apocrypha_state_if_configured()

	var book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(book_id)
	var last_ev: String = str(book_def.get("on_last_page_event_id", "")).strip_edges()
	if not last_ev.is_empty():
		trigger_psychological_event_by_id(last_ev)

	var last_action: String = str(book_def.get("on_last_page_action", "")).strip_edges()
	if not last_action.is_empty():
		_last_apocrypha_action = last_action
		apocrypha_last_page_action_triggered.emit(book_id, last_action)


func _on_raise_all_requested() -> void:
	if _in_menger_noclip or _snapshot == null:
		return
	if _audio_player != null:
		_audio_player.play_ui_click()
	_view_mode = "all"
	_current_filter_tag = ""
	_search_highlight_source_ids.clear()
	var projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(
		_snapshot,
		"by_source",
		MAX_SHELVES
	)
	for apoc_proj: ShelfProjection in _get_apocrypha_shelf_projections():
		projections.append(apoc_proj)
	_present_projections(projections, Localization.t("status.mode_all_sources"))


func _on_filter_tag_requested(raw_tag: String) -> void:
	if _in_menger_noclip or _snapshot == null:
		return
	if _audio_player != null:
		_audio_player.play_ui_click()
	var normalized: String = CatalogRepository.normalize_tag(raw_tag)
	if normalized.is_empty():
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.tag_missing"))
		return

	_view_mode = "tag"
	_current_filter_tag = normalized
	var projection: ShelfProjection = ShelfQuery.build_shelf_by_tag(_snapshot, normalized)
	if projection.is_empty():
		_retire_active_shelves()
		_hud.set_status(_origin_label, 0, 0, Localization.t("status.tag_none", {"tag": normalized}))
		return

	var single_list: Array[ShelfProjection] = [projection]
	_present_projections(single_list, Localization.t("status.tag_filter", {"tag": normalized}))


func _on_collapse_requested() -> void:
	if _in_menger_noclip:
		return
	if _audio_player != null:
		_audio_player.play_ui_click()
	_view_mode = "none"
	_current_filter_tag = ""
	_search_highlight_source_ids.clear()
	_retire_active_shelves()
	_hud.set_status(_origin_label, 0, 0, Localization.t("status.shelves_collapsed"))


func _on_open_reader_requested() -> void:
	if _book_anim_state.has_active_book() and _carried_projection != null:
		_open_current_book_in_reader_2d()
		return
	if _active_shelves.is_empty():
		return
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			_open_shelf_in_reader(shelf, 0)
			return


func _on_open_import_requested() -> void:
	if _in_menger_noclip or _snapshot == null or _import_panel == null:
		return
	_prepare_for_modal(_import_panel)
	_cancel_book_interaction(true)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_import_panel.open_dialog()


func _on_import_closed() -> void:
	_is_looking = false
	_left_pressing = false
	_sync_modal_ui_state()
	_sync_mouse_capture()


func _on_generic_modal_closed() -> void:
	_is_looking = false
	_left_pressing = false
	_sync_modal_ui_state()
	_sync_mouse_capture()


func _on_import_cancel_requested() -> void:
	if _async_import_worker != null and _async_import_worker.is_running():
		_async_import_worker.cancel()


func _on_import_path_requested(raw_path: String, custom_title: String, dominant_color: String) -> void:
	if _snapshot == null:
		_import_panel.show_error(Localization.t("import.error_catalog_not_loaded"))
		return
	if _async_import_worker == null:
		_async_import_worker = AsyncImportWorker.new()
	if _async_import_worker.is_running():
		_import_panel.show_error(Localization.t("import.error_already_running"))
		return

	var started: bool = _async_import_worker.start_import(
		_snapshot,
		raw_path,
		custom_title,
		dominant_color
	)
	if not started:
		_import_panel.show_error(Localization.t("import.error_start_failed"))
		return
	_async_import_active = true
	_import_panel.set_import_in_progress(true, Localization.t("import.in_progress_file", {"name": raw_path.get_file()}), -1.0)


func _poll_async_import_worker() -> void:
	if not _async_import_active or _async_import_worker == null:
		return
	var polled: Dictionary = _async_import_worker.poll_result()
	if not bool(polled.get("done", false)):
		return

	_async_import_active = false
	if _import_panel != null:
		_import_panel.set_import_in_progress(false)

	var was_cancelled: bool = bool(polled.get("cancelled", false))
	var result: ImportResult = polled.get("result", null) as ImportResult
	var next_snap: CatalogSnapshot = polled.get("snapshot", null) as CatalogSnapshot

	if was_cancelled or result == null or not result.ok or next_snap == null:
		if _import_panel != null:
			_import_panel.show_import_result(result, false)
		return

	var must_save: bool = result.has_changes() or not FileAccess.file_exists(CatalogRepository.USER_CATALOG_PATH)
	if must_save:
		var save_err: Error = _repository.save_user_catalog(next_snap)
		if save_err != OK:
			var io_msg: String = Localization.t("import.error_save_failed", {
				"path": CatalogRepository.USER_CATALOG_PATH,
				"code": save_err,
			})
			if _import_panel != null:
				_import_panel.show_error(io_msg)
			if _hud != null:
				_hud.show_error(io_msg)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH

	_apply_catalog_snapshot_mutation(next_snap)
	if _import_panel != null:
		_import_panel.show_import_result(result, must_save)


func _apply_catalog_snapshot_mutation(next_snap: CatalogSnapshot) -> void:
	var prev_tier: int = get_current_architecture_tier()
	_snapshot = next_snap
	_invalidate_live_page_generation(true, true)
	if _media_loader != null:
		_media_loader.clear_cache()
	if _spine_label_atlas != null:
		_spine_label_atlas.clear()
	if _hud != null:
		_hud.clear_error()
		_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_sync_pause_menu_state()
	_rebuild_active_view_after_mutation()
	_sync_taygeta_architecture(true)
	if _has_raised_shelves() and get_current_architecture_tier() != prev_tier:
		_resync_raised_shelf_slots_for_architecture()
	if (
		_user_settings != null
		and _user_settings.architecture_mode == TaygetaArchitecture.MODE_ORGANIC
		and prev_tier >= 0
		and get_current_architecture_tier() > prev_tier
		and _hud != null
	):
		_hud.set_status(
			_origin_label,
			_active_shelves.size(),
			_count_active_items(),
			Localization.t("status.library_expanded", {"tier": str(_current_architecture_tier_info.get("tier_name", ""))})
		)
	_refresh_recent_books_stack()
	if _library_manager != null and _library_manager.visible:
		_library_manager.refresh_sources(_snapshot)


func _on_open_library_manager_requested() -> void:
	if _in_menger_noclip or _snapshot == null or _library_manager == null:
		return
	if _library_manager.visible:
		_library_manager.close_manager()
		return
	_prepare_for_modal(_library_manager)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_library_manager.open_manager(_snapshot)


func _on_search_palette_toggle_requested() -> void:
	if _command_palette == null:
		return
	if _command_palette.visible:
		_command_palette.close_palette()
		return
	if _in_menger_noclip or _snapshot == null:
		return
	_prepare_for_modal(_command_palette)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_command_palette.open_palette(_snapshot, _reading_state)


func _on_open_settings_requested() -> void:
	if _settings_panel == null:
		return
	if _settings_panel.visible:
		_settings_panel.close_settings()
		return
	_prepare_for_modal(_settings_panel)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_settings_panel.open_settings(_user_settings)


func _on_help_toggle_requested() -> void:
	if _help_overlay == null:
		return
	if _help_overlay.visible:
		_help_overlay.close_help()
		return
	_prepare_for_modal(_help_overlay)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_help_overlay.open_help()


func _on_settings_panel_changed(settings: UserSettings) -> void:
	if settings == null:
		return
	if _user_settings == null:
		_user_settings = UserSettings.new()
	var prev_mode: String = _user_settings.architecture_mode
	var prev_lang: String = _user_settings.language
	_user_settings.apply_from_dictionary(settings.to_dictionary())
	_mark_user_settings_dirty()
	_apply_user_settings()
	if _user_settings.language != prev_lang and _auto_save_enabled and not _settings_path.is_empty():
		_user_settings.save_to_path(_settings_path)
		_user_settings_dirty = false
		_user_settings_save_debounce_sec = 0.0
	if _user_settings.architecture_mode != prev_mode:
		_sync_taygeta_architecture(true)
		if _has_raised_shelves():
			_resync_raised_shelf_slots_for_architecture()


func _on_command_palette_action_selected(action_id: String) -> void:
	match action_id:
		"raise_all":
			_on_raise_all_requested()
		"collapse_all":
			_on_collapse_requested()
		"return_to_desk":
			_return_to_desk()
		"open_import":
			_on_open_import_requested()
		"open_manager":
			_on_open_library_manager_requested()
		"open_settings":
			_on_open_settings_requested()
		"open_help":
			_on_help_toggle_requested()


func _on_command_palette_result_selected(result: Dictionary) -> void:
	if _snapshot == null or result.is_empty():
		return
	var source_id: String = str(result.get("source_id", "")).strip_edges()
	if source_id.is_empty():
		return
	var item_index: int = maxi(int(result.get("item_index", 0)), 0)
	var match_kind: String = str(result.get("match_kind", "source"))

	_search_highlight_source_ids = {}
	if _command_palette != null:
		_search_highlight_source_ids = _command_palette.get_matching_source_ids()
	_search_highlight_source_ids[source_id] = true

	var found_shelf: ShelfBlock = _find_active_shelf_with_source(source_id)
	if found_shelf == null:
		var all_projs: Array[ShelfProjection] = ShelfQuery.build_all_shelves(
			_snapshot,
			"by_source",
			MAX_SHELVES
		)
		for apoc_proj: ShelfProjection in _get_apocrypha_shelf_projections():
			all_projs.append(apoc_proj)
		var contains_target: bool = false
		for proj: ShelfProjection in all_projs:
			if _projection_has_source(proj, source_id):
				contains_target = true
				break
		if contains_target:
			_view_mode = "all"
			_current_filter_tag = ""
			_present_projections(all_projs, Localization.t("status.search_prefix", {"query": source_id}))
		else:
			var single_proj: ShelfProjection = _build_projection_for_source(source_id)
			if single_proj != null and not single_proj.is_empty():
				_view_mode = "search"
				_current_filter_tag = ""
				_present_projections([single_proj], Localization.t("status.search_prefix", {"query": single_proj.title}))

	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			shelf.apply_search_highlight(_search_highlight_source_ids)

	if found_shelf != null and is_instance_valid(found_shelf) and found_shelf.is_distant_or_elevated():
		var found_idx: int = _active_shelves.find(found_shelf)
		if found_idx >= 0:
			summon_shelf_to_front(found_idx, true)

	var open_in_reader: bool = match_kind != "source"
	_open_source_on_desk(source_id, item_index, open_in_reader)


func _projection_has_source(projection: ShelfProjection, source_id: String) -> bool:
	if projection == null:
		return false
	for item: ShelfItem in projection.items:
		if item != null and item.source_id == source_id:
			return true
	return false


func _find_active_shelf_with_source(source_id: String) -> ShelfBlock:
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf):
			continue
		if _projection_has_source(shelf.get_projection(), source_id):
			return shelf
	return null


func _build_projection_for_source(source_id: String) -> ShelfProjection:
	if _snapshot == null:
		return null
	var src: SourceRecord = _snapshot.get_source(source_id)
	if src == null:
		return null
	var items: Array[ShelfItem] = []
	for anchor: AnchorRecord in _snapshot.anchors:
		if anchor == null or anchor.source_id != source_id:
			continue
		if PostitQuery.is_postit(anchor):
			continue
		items.append(ShelfItem.new(anchor, src, src.id, anchor.locator, anchor.title, src.get_spine_color()))
	if items.is_empty():
		return null
	return ShelfProjection.new(
		"source:" + src.id,
		src.title if not src.title.is_empty() else src.id,
		"source",
		src.id,
		items
	)


func _open_source_on_desk(
	source_id: String,
	preferred_page_index: int = -1,
	open_in_reader: bool = false
) -> bool:
	_mark_hover_dirty()
	if _snapshot == null or source_id.strip_edges().is_empty():
		return false
	_clear_apocrypha_reading_modulation()
	var target_proj: ShelfProjection = _build_projection_for_source(source_id)
	if target_proj == null or target_proj.items.is_empty():
		return false

	var total: int = target_proj.items.size()
	var resolved_idx: int = (
		clampi(preferred_page_index, 0, total - 1)
		if preferred_page_index >= 0
		else _reading_state.get_last_page_index(source_id, total)
	)

	var host_shelf: ShelfBlock = _find_active_shelf_with_source(source_id)
	if host_shelf != null:
		for b_idx: int in range(host_shelf.get_book_count()):
			var grp: ShelfBookGroup = host_shelf.get_book_group(b_idx)
			if grp != null and grp.source_id == source_id:
				if _book_anim_state.has_active_book():
					_cancel_book_interaction(true)
				_pickup_book(host_shelf, b_idx, grp, resolved_idx)
				if _book_anim_state.state == BookAnimationState.State.PICKING_UP:
					if _desk_book_rig != null:
						_desk_book_rig.cancel_transit_tween()
					_on_pickup_arc_finished()
				if open_in_reader:
					_open_current_book_in_reader_2d()
				else:
					_begin_deposit_carried_book()
				return true

	# Fonte não está em nenhuma estante ativa: abre projeção direta no Leitor 2D ou na mesa.
	if _book_anim_state.has_active_book():
		_cancel_book_interaction(true)
	if open_in_reader and _reader_panel != null:
		_prepare_for_modal(_reader_panel)
		_open_shelf_id = target_proj.shelf_id
		var open_item: ShelfItem = target_proj.items[resolved_idx]
		_record_reading_open(source_id, resolved_idx, total, open_item.locator if open_item != null else "")
		_last_reader_page_index = -1
		_reader_panel.open_projection(target_proj, _snapshot, resolved_idx)
		return true

	var src: SourceRecord = _snapshot.get_source(source_id)
	var direct_group: ShelfBookGroup = ShelfBookGroup.new(
		"book:" + source_id,
		source_id,
		src,
		target_proj.title,
		src.get_spine_color() if src != null else SourceRecord.DEFAULT_SPINE_COLOR,
		target_proj.items
	)
	if not _book_anim_state.begin_pickup(target_proj.shelf_id, source_id, resolved_idx, total):
		return false
	_carried_shelf = null
	_carried_slot_index = -1
	_carried_book_group = direct_group
	_carried_projection = target_proj
	_carried_item = target_proj.items[resolved_idx]
	_carried_book_size = Vector3(
		ShelfBlock.BOOK_BASE_WIDTH,
		ShelfBlock.BOOK_BASE_HEIGHT,
		ShelfBlock.BOOK_BASE_DEPTH
	)
	_carried_book_rib_count = ShelfBlock.resolve_book_rib_count(source_id)
	if _desk_book_rig != null:
		_desk_book_rig.set_presentation_mode(false)
		_desk_book_rig.set_book_key(source_id, _resolve_source_dominant_color(source_id))
		_desk_book_rig.set_book_dimensions(_carried_book_size, _carried_book_rib_count)
		_desk_book_rig.set_reading_progress(resolved_idx, total)
	_on_pickup_arc_finished()
	_begin_deposit_carried_book()
	return true


func _on_manager_rename_source_requested(source_id: String, new_title: String) -> void:
	if _snapshot == null:
		return
	var res: Dictionary = CatalogEditor.update_source_metadata(_snapshot, source_id, {"title": new_title})
	if not bool(res.get("ok", false)) or res.get("snapshot", null) == null:
		if _library_manager != null:
			_library_manager.show_feedback(str(res.get("error_message", Localization.t("library.err_rename_failed"))), true)
		return
	var next_snap: CatalogSnapshot = res["snapshot"] as CatalogSnapshot
	if _auto_save_enabled:
		var save_err: Error = _repository.save_user_catalog(next_snap)
		if save_err != OK:
			if _library_manager != null:
				_library_manager.show_feedback(Localization.t("library.err_save_failed", {"code": save_err}), true)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH
	_apply_catalog_snapshot_mutation(next_snap)
	if _library_manager != null:
		_library_manager.show_feedback(Localization.t("library.msg_renamed", {"title": new_title}), false)


func _on_manager_recolor_source_requested(source_id: String, hex_color: String) -> void:
	if _snapshot == null:
		return
	var res: Dictionary = CatalogEditor.update_source_metadata(_snapshot, source_id, {"dominant_color": hex_color})
	if not bool(res.get("ok", false)) or res.get("snapshot", null) == null:
		if _library_manager != null:
			_library_manager.show_feedback(str(res.get("error_message", Localization.t("library.err_recolor_failed"))), true)
		return
	var next_snap: CatalogSnapshot = res["snapshot"] as CatalogSnapshot
	if _auto_save_enabled:
		var save_err: Error = _repository.save_user_catalog(next_snap)
		if save_err != OK:
			if _library_manager != null:
				_library_manager.show_feedback(Localization.t("library.err_save_failed", {"code": save_err}), true)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH
	_apply_catalog_snapshot_mutation(next_snap)
	if _library_manager != null:
		_library_manager.show_feedback(Localization.t("library.msg_recolored", {"color": hex_color}), false)


func _on_manager_sync_source_requested(source_id: String) -> void:
	if _snapshot == null:
		return
	var sync_res: ImportResult = FolderSync.sync_folder_source(_snapshot, source_id)
	if sync_res == null or not sync_res.ok or sync_res.snapshot == null:
		var err_msg: String = sync_res.error_message if sync_res != null else Localization.t("library.err_sync_failed")
		if _library_manager != null:
			_library_manager.show_feedback(err_msg, true)
		return
	if sync_res.has_changes() and _auto_save_enabled:
		var save_err: Error = _repository.save_user_catalog(sync_res.snapshot)
		if save_err != OK:
			if _library_manager != null:
				_library_manager.show_feedback(Localization.t("library.err_save_failed", {"code": save_err}), true)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH
	_apply_catalog_snapshot_mutation(sync_res.snapshot)
	if _library_manager != null:
		_library_manager.show_feedback(
			Localization.t("library.msg_synced", {
				"added": sync_res.added_anchors,
				"skipped": sync_res.skipped_items,
			}),
			false
		)


func _on_manager_export_source_requested(source_id: String) -> void:
	if _snapshot == null:
		return
	var slug: String = AdapterUtils.slugify_id(source_id, 48)
	var out_path: String = "user://exports/%s_postits.md" % slug
	var color_labels: Dictionary = _user_settings.postit_color_labels if _user_settings != null else {}
	var err: int = MarkdownExporter.export_source_postits_to_file(_snapshot, source_id, out_path, color_labels)
	if err != OK:
		if _library_manager != null:
			_library_manager.show_feedback(Localization.t("library.err_export_failed", {"code": err}), true)
		return
	if _library_manager != null:
		_library_manager.show_feedback(Localization.t("library.msg_exported", {"path": out_path}), false)


func _on_manager_remove_source_requested(source_id: String) -> void:
	if _snapshot == null:
		return
	var res: Dictionary = CatalogEditor.delete_source(_snapshot, source_id)
	if not bool(res.get("ok", false)) or res.get("snapshot", null) == null:
		if _library_manager != null:
			_library_manager.show_feedback(str(res.get("error_message", Localization.t("library.err_remove_failed"))), true)
		return
	if _book_anim_state.has_active_book() and _book_anim_state.source_id == source_id:
		_cancel_book_interaction(false)
	if _reading_state != null:
		_reading_state.remove_source(source_id)
	var next_snap: CatalogSnapshot = res["snapshot"] as CatalogSnapshot
	if _auto_save_enabled:
		var save_err: Error = _repository.save_user_catalog(next_snap)
		if save_err != OK:
			if _library_manager != null:
				_library_manager.show_feedback(Localization.t("library.err_save_failed", {"code": save_err}), true)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH
	_apply_catalog_snapshot_mutation(next_snap)
	if _library_manager != null:
		_library_manager.show_feedback(Localization.t("library.msg_removed"), false)


func _handle_primary_interact(screen_pos: Vector2) -> void:
	_mark_hover_dirty()
	var handled: bool = _try_primary_interact(screen_pos)
	if handled and _hud != null and _mouse_captured:
		_hud.pulse_reticle_interact()


func _try_primary_interact(screen_pos: Vector2) -> bool:
	if _in_menger_noclip:
		var sector_info: Dictionary = _menger_expedition.evaluate_sector(_menger_expedition.sector)
		if bool(sector_info.get("is_anchor", false)) and _is_player_targeting_menger_pedestal_note(screen_pos):
			if _menger_store != null and not _menger_store.is_pedestal_letter_claimed():
				_claim_menger_pedestal_letter()
			else:
				_open_menger_pedestal_note()
			return true
		if bool(sector_info.get("is_anchor", false)) and _is_player_targeting_menger_beacon(screen_pos):
			_extract_and_exit_menger_noclip()
			return true
		if bool(sector_info.get("has_relic", false)) and _is_player_targeting_menger_relic_niche(screen_pos):
			_collect_menger_sector_relic()
			return true
		return false

	if _book_anim_state.is_animating():
		return false

	if _book_anim_state.state != BookAnimationState.State.CARRYING:
		var pad_color: String = _pick_postit_pad_at(screen_pos)
		if not pad_color.is_empty():
			_activate_postit_pad(pad_color)
			return true

	if _pick_lamp_at(screen_pos):
		toggle_lamp(true)
		return true

	if _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK and _desk_book_rig != null:
		var open_ray: Dictionary = _get_pick_ray(screen_pos)
		if bool(open_ray.get("valid", false)):
			var open_origin: Vector3 = open_ray["origin"] as Vector3
			var open_dir: Vector3 = open_ray["dir"] as Vector3
			var open_hit: Dictionary = _desk_book_rig.pick_open_book_world(open_origin, open_dir, RAYCAST_MAX_DISTANCE)
			if bool(open_hit.get("hit", false)):
				var zone: String = str(open_hit.get("zone", ""))
				if zone == "postit_tab":
					_jump_desk_book_to_page(int(open_hit.get("page_index", -1)))
					return true
				if zone == "left_page":
					_on_desk_page_turn_requested(-1)
					return true
				if zone == "right_page":
					_on_desk_page_turn_requested(1)
					return true
				if zone == "center":
					_open_current_book_in_reader_2d()
					return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING and not _recent_books_craft_entries.is_empty():
		var rec_ray: Dictionary = _get_pick_ray(screen_pos)
		if bool(rec_ray.get("valid", false)):
			var rec_origin: Vector3 = rec_ray["origin"] as Vector3
			var rec_dir: Vector3 = rec_ray["dir"] as Vector3
			var rec_hit: Dictionary = _pick_recent_book_world(rec_origin, rec_dir, RAYCAST_MAX_DISTANCE)
			if bool(rec_hit.get("hit", false)):
				var rec_source_id: String = str(rec_hit.get("source_id", ""))
				if not rec_source_id.is_empty():
					_clear_desk_stack_zero_align_mutation(true)
					_open_source_on_desk(rec_source_id, -1, false)
					return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_apocrypha_drop_at(screen_pos):
		collect_active_apocryphal_drop()
		return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING:
		var desk_relic_slot: String = _pick_menger_desk_relic_at(screen_pos)
		if not desk_relic_slot.is_empty():
			_interact_menger_desk_relic(desk_relic_slot)
			return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_desk_clock_at(screen_pos):
		toggle_desk_clock_scroll(true)
		return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_mode_switch_at(screen_pos):
		toggle_desk_3d_page_mode()
		return true

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_lectern_at(screen_pos):
		toggle_lectern()
		return true

	if _pick_desk_at(screen_pos):
		if _book_anim_state.state == BookAnimationState.State.CARRYING:
			_begin_deposit_carried_book()
			return true
		if _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK:
			_open_current_book_in_reader_2d()
			return true

	var book_and_shelf: Dictionary = _pick_book_and_shelf_at(screen_pos)
	var book_hit: Dictionary = book_and_shelf["book_hit"] as Dictionary
	if not book_hit.is_empty():
		var book_shelf: ShelfBlock = book_hit["shelf"] as ShelfBlock
		if book_shelf != null and is_instance_valid(book_shelf) and book_shelf.is_distant_or_elevated():
			var book_shelf_idx: int = _active_shelves.find(book_shelf)
			if book_shelf_idx >= 0:
				summon_shelf_to_front(book_shelf_idx, true)
			return true
		var book_index: int = int(book_hit["item_index"])
		var group: ShelfBookGroup = book_hit["group"] as ShelfBookGroup
		if group != null and ApocryphaCatalog.is_apocryphal_source_id(group.source_id):
			open_apocryphal_book_on_desk(
				ApocryphaCatalog.extract_book_id_from_source_id(group.source_id),
				book_shelf,
				book_index
			)
			return true
		_pickup_book(book_shelf, book_index, group)
		return true

	var clicked_shelf: ShelfBlock = book_and_shelf["shelf"] as ShelfBlock
	if clicked_shelf != null:
		if clicked_shelf.is_distant_or_elevated():
			var clicked_idx: int = _active_shelves.find(clicked_shelf)
			if clicked_idx >= 0:
				summon_shelf_to_front(clicked_idx, true)
			return true
		if clicked_shelf.projection != null and clicked_shelf.projection.query_kind == "apocrypha":
			var first_group: ShelfBookGroup = clicked_shelf.get_book_group(0)
			if first_group != null and ApocryphaCatalog.is_apocryphal_source_id(first_group.source_id):
				open_apocryphal_book_on_desk(
					ApocryphaCatalog.extract_book_id_from_source_id(first_group.source_id),
					clicked_shelf,
					0
				)
			return true
		_open_shelf_in_reader(clicked_shelf, 0)
		return true

	return false


func _pickup_book(
	shelf: ShelfBlock,
	book_index: int,
	group: ShelfBookGroup,
	preferred_page_index: int = -1
) -> void:
	if shelf == null or group == null or group.items.is_empty():
		return

	var book_projection: ShelfProjection = group.to_projection(shelf.get_projection())
	if book_projection == null or book_projection.items.is_empty():
		return

	var total_items: int = book_projection.items.size()
	var start_item_index: int = 0
	if preferred_page_index >= 0:
		start_item_index = clampi(preferred_page_index, 0, total_items - 1)
	elif _reading_state != null:
		start_item_index = _reading_state.get_last_page_index(group.source_id, total_items)

	var start_global: Transform3D = shelf.get_book_world_transform(book_index)

	if _book_anim_state.has_active_book():
		_cancel_book_interaction(true)
	_clear_apocrypha_reading_modulation()
	_invalidate_live_page_generation(false, true)

	if not _book_anim_state.begin_pickup(
		book_projection.shelf_id,
		group.source_id,
		start_item_index,
		total_items
	):
		return

	_carried_shelf = shelf
	_carried_slot_index = book_index
	_carried_book_group = group
	_carried_projection = book_projection
	_carried_item = book_projection.items[start_item_index]
	_carried_book_size = shelf.get_book_size(book_index)
	_carried_book_rib_count = shelf.get_book_rib_count(book_index)
	_configure_book_in_hand_mesh(group)
	if _desk_book_rig != null:
		_desk_book_rig.set_presentation_mode(false)
		_desk_book_rig.set_book_key(group.source_id, _resolve_source_dominant_color(group.source_id))
		_desk_book_rig.set_book_dimensions(_carried_book_size, _carried_book_rib_count)
		_desk_book_rig.set_reading_progress(start_item_index, total_items)

	shelf.set_book_carried(book_index, true)
	_clear_hover_highlight(true)
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = false
	if _audio_player != null:
		_audio_player.play_book_pickup_3d(start_global.origin)

	if _desk_book_rig != null and _hand_book_mesh_node != null:
		_desk_book_rig.play_pickup_arc(
			start_global,
			_hand_book_mesh_node,
			group.page_count,
			Callable(self, "_on_pickup_arc_finished")
		)
	else:
		_on_pickup_arc_finished()


func _on_pickup_arc_finished() -> void:
	if not _book_anim_state.finish_pickup() or _carried_book_group == null:
		return
	_apply_book_in_hand_visuals(_carried_book_group)


func _configure_book_in_hand_mesh(group: ShelfBookGroup) -> void:
	if _hand_book_mesh_node != null:
		var source_size: Vector3 = _carried_book_size
		var hand_scale: float = 0.28 / maxf(source_size.y, 0.060)
		var hand_size: Vector3 = source_size * hand_scale
		var cover_material: StandardMaterial3D = _material_factory.get_book_cover_material(
			group.source_id,
			MATERIAL_TEX_SIZE
		)
		_hand_book_mesh_node.mesh = ShelfBlock.get_closed_book_mesh(
			source_size,
			_carried_book_rib_count
		)
		_hand_book_mesh_node.scale = ShelfBlock.get_closed_book_mesh_scale(hand_size)
		_hand_book_mesh_node.set_surface_override_material(0, cover_material)
		_hand_book_mesh_node.set_surface_override_material(1, _hand_page_edges_material)
		_refresh_hand_book_postit_tabs(group, hand_size)


func _refresh_hand_book_postit_tabs(group: ShelfBookGroup, hand_size: Vector3) -> void:
	_clear_hand_postit_tabs()
	if group == null or _snapshot == null or _hand_book_mesh_node == null:
		return
	var context: Dictionary = _build_postit_context()
	var postit_sources: Dictionary = context.get("postit_sources", {}) as Dictionary
	var page_locators: Dictionary = context.get("page_locators", {}) as Dictionary
	var source_key: String = group.source_id.strip_edges()
	if not postit_sources.has(source_key) or not page_locators.has(source_key):
		return
	var tabs: Array[Dictionary] = PostitQuery.build_shelf_tabs(
		_snapshot,
		source_key,
		page_locators[source_key] as Array[String],
		ShelfBlock.MAX_BOOK_POSTIT_TABS
	)
	var mesh_scale: Vector3 = _hand_book_mesh_node.scale
	var limit: int = mini(tabs.size(), ShelfBlock.MAX_BOOK_POSTIT_TABS)
	for tab_idx: int in range(limit):
		var tab: Dictionary = tabs[tab_idx]
		var edge: String = str(tab.get("edge", "none"))
		var tab_node: MeshInstance3D = MeshInstance3D.new()
		tab_node.name = "HandPostitTab_%02d" % tab_idx
		tab_node.mesh = ShelfBlock.get_postit_tab_mesh()
		tab_node.material_override = ShelfBlock.get_postit_material(
			str(tab.get("color", PostitQuery.DEFAULT_COLOR))
		)
		tab_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tab_pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(
			hand_size,
			float(tab.get("page_ratio", 0.5)),
			edge,
			tab_idx
		)
		tab_node.position = Vector3(
			tab_pos.x / mesh_scale.x,
			tab_pos.y / mesh_scale.y,
			tab_pos.z / mesh_scale.z
		)
		tab_node.rotation = Postit3DLayout.compute_shelf_tab_local_rotation(edge)
		_hand_book_mesh_node.add_child(tab_node)
		_hand_postit_nodes.append(tab_node)


func _clear_hand_postit_tabs() -> void:
	for tab_node: MeshInstance3D in _hand_postit_nodes:
		if is_instance_valid(tab_node):
			tab_node.queue_free()
	_hand_postit_nodes.clear()


func _apply_book_in_hand_visuals(group: ShelfBookGroup) -> void:
	_configure_book_in_hand_mesh(group)
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = true

	var label_title: String = group.title
	if group.page_count > 1:
		label_title += Localization.t("status.book_pages_suffix", {"count": group.page_count})
	if _hud != null:
		_hud.set_desk_book_mode(false)
		_hud.set_carried_book(label_title)
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.loading_book", {"title": label_title}))


func _get_carried_page_count() -> int:
	if _carried_book_group != null:
		return maxi(_carried_book_group.page_count, 1)
	if _carried_projection != null:
		return maxi(_carried_projection.items.size(), 1)
	return 1


func _begin_deposit_carried_book() -> void:
	if _carried_projection == null or _carried_item == null or _desk_book_rig == null:
		return
	if not _book_anim_state.begin_deposit():
		return

	_clear_hand_postit_tabs()
	_sync_desk_book_mount(false)
	var start_global: Transform3D = _desk_book_rig.get_desk_closed_global_transform()
	if _hand_book_mesh_node != null:
		start_global = _hand_book_mesh_node.global_transform if _hand_book_mesh_node.is_inside_tree() else _hand_book_mesh_node.transform
	elif _hand_book_pivot != null:
		start_global = _hand_book_pivot.global_transform if _hand_book_pivot.is_inside_tree() else _hand_book_pivot.transform
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = false
	if _hud != null:
		_hud.set_carried_book("")
	_clear_active_watcher()
	_clear_hover_highlight(true)

	_desk_book_rig.play_deposit_arc(
		start_global,
		_get_carried_page_count(),
		Callable(self, "_on_deposit_arc_finished")
	)
	_request_live_page_spread(
		clampi(_book_anim_state.item_index, 0, maxi(_carried_projection.items.size() - 1, 0)),
		true
	)


func _on_deposit_arc_finished() -> void:
	if not _book_anim_state.finish_deposit_and_open():
		return
	_pulse_dust_turbulence(0.85)
	if _audio_player != null:
		var deposit_pos: Vector3 = (
			_desk_book_rig.global_position
			if (_desk_book_rig != null and _desk_book_rig.is_inside_tree())
			else Vector3(0.04, DESK_SURFACE_Y, 0.05)
		)
		_audio_player.play_book_thud_3d(
			deposit_pos,
			ShelfBookGroup.compute_thickness_factor(_get_carried_page_count())
		)
	if _desk_book_rig != null:
		_refresh_desk_book_live_pages()
		_desk_book_rig.play_open_cover(Callable(self, "_on_desk_cover_opened"))
	else:
		_on_desk_cover_opened()
	_sync_desk_visual_shader_uniforms()


func _on_desk_cover_opened() -> void:
	if not _book_anim_state.finish_opening():
		return
	if _audio_player != null:
		var open_pos: Vector3 = (
			_desk_book_rig.global_position
			if (_desk_book_rig != null and _desk_book_rig.is_inside_tree())
			else DESK_BOOK_FLAT_POS
		)
		_audio_player.play_book_cover_open_3d(open_pos)
	if _carried_projection != null and not _carried_projection.items.is_empty():
		var idx: int = clampi(_book_anim_state.item_index, 0, _carried_projection.items.size() - 1)
		var item: ShelfItem = _carried_projection.items[idx]
		_record_reading_open(
			_book_anim_state.source_id,
			idx,
			_carried_projection.items.size(),
			item.locator if item != null else ""
		)
		if _desk_book_rig != null and not _is_active_desk_book_loose_sheet():
			var open_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(idx, _carried_projection.items.size())
			var open_max_visible: int = maxi(int(open_spread["left_index"]), int(open_spread["right_index"]))
			_desk_book_rig.set_reading_progress(maxi(open_max_visible, 0), _carried_projection.items.size())
	_sync_desk_book_ui(false)
	_sync_desk_visual_shader_uniforms()


func _resolve_next_spread_target_index(current_idx: int, total_pages: int, delta: int) -> int:
	if total_pages <= 1 or delta == 0:
		return -1
	var safe_cur: int = clampi(current_idx, 0, total_pages - 1)
	var cur_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(safe_cur, total_pages)
	var cur_left: int = int(cur_spread["left_index"])
	if delta > 0:
		if safe_cur <= 0:
			return 1 if total_pages > 1 else -1
		var next_left: int = cur_left + 2
		return next_left if next_left < total_pages else -1
	if safe_cur <= 2:
		return 0 if safe_cur > 0 else -1
	return maxi(cur_left - 2, 0)


func _should_hide_desk_book_preview() -> bool:
	if not _active_apocryphal_book_id.is_empty():
		return true
	if _book_anim_state.is_open_on_desk():
		if _desk_preview_hidden_by_zoom:
			return _current_zoom_level >= DESK_PREVIEW_SHOW_ZOOM_THRESHOLD
		return _current_zoom_level > DESK_PREVIEW_HIDE_ZOOM_THRESHOLD
	return false


func _on_desk_page_turn_requested(delta: int) -> void:
	if _is_modal_open():
		return
	if _carried_projection == null or _carried_projection.items.is_empty():
		return
	var is_loose_sheet: bool = _is_active_desk_book_loose_sheet()
	if is_loose_sheet and _book_anim_state.state == BookAnimationState.State.TURNING_PAGE:
		if _desk_book_rig != null:
			_desk_book_rig.cancel_page_tween()
		_book_anim_state.finish_turn_page()
		if _carried_projection != null and _book_anim_state.item_index >= 0 and _book_anim_state.item_index < _carried_projection.items.size():
			_carried_item = _carried_projection.items[_book_anim_state.item_index]
	if _book_anim_state.state != BookAnimationState.State.OPEN_ON_DESK:
		return
	var total_pages: int = _carried_projection.items.size()
	var current_idx: int = clampi(_book_anim_state.item_index, 0, total_pages - 1)
	if is_loose_sheet:
		if total_pages <= 1 or delta == 0:
			return
		var sheet_step: int = 1 if delta > 0 else -1
		var sheet_target_idx: int = current_idx + sheet_step
		if sheet_target_idx < 0 or sheet_target_idx >= total_pages:
			return
		if not _book_anim_state.begin_turn_page(sheet_step):
			return
		_record_stat_page_turned()
		_book_anim_state.pending_item_index = sheet_target_idx
		if _audio_player != null:
			_audio_player.play_page_turn_foley(_book_anim_state.turn_direction)
		_sync_desk_book_ui(true)
		if _desk_book_rig != null:
			_desk_book_rig.play_loose_sheet_transition(
				current_idx,
				sheet_target_idx,
				Callable(self, "_on_desk_page_turn_finished")
			)
		else:
			_on_desk_page_turn_finished()
		return
	var target_idx: int = _resolve_next_spread_target_index(current_idx, total_pages, delta)
	if target_idx < 0 or target_idx == current_idx:
		return
	var step_dir: int = 1 if target_idx > current_idx else -1
	if not _book_anim_state.begin_turn_page(step_dir):
		return
	_record_stat_page_turned()
	_book_anim_state.pending_item_index = target_idx
	_request_live_page_spread(_book_anim_state.pending_item_index, true)
	if _audio_player != null:
		_audio_player.play_page_turn_foley(_book_anim_state.turn_direction)
	_sync_desk_book_ui(true)
	if _desk_book_rig != null:
		_desk_book_rig.play_page_turn(
			_book_anim_state.turn_direction,
			Callable(self, "_on_desk_page_turn_finished")
		)
	else:
		_on_desk_page_turn_finished()


func _jump_desk_book_to_page(target_page_index: int) -> void:
	if _is_modal_open() or _carried_projection == null or _carried_projection.items.is_empty():
		return
	if _book_anim_state.state != BookAnimationState.State.OPEN_ON_DESK:
		return
	var total: int = _carried_projection.items.size()
	var clamped_idx: int = clampi(target_page_index, 0, total - 1)
	if clamped_idx == _book_anim_state.item_index:
		return
	_record_stat_page_turned()
	var dir: int = 1 if clamped_idx > _book_anim_state.item_index else -1
	_book_anim_state.item_index = clamped_idx
	_book_anim_state.pending_item_index = clamped_idx
	_carried_item = _carried_projection.items[clamped_idx]
	_update_reading_position(
		_book_anim_state.source_id,
		clamped_idx,
		total,
		_carried_item.locator if _carried_item != null else ""
	)
	if _desk_book_rig != null:
		if _is_active_desk_book_loose_sheet():
			_desk_book_rig.set_loose_sheet_page(clamped_idx)
		else:
			var jump_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(clamped_idx, total)
			var jump_max_visible: int = maxi(int(jump_spread["left_index"]), int(jump_spread["right_index"]))
			_desk_book_rig.set_reading_progress(maxi(jump_max_visible, 0), total)
	if _audio_player != null:
		_audio_player.play_page_turn_foley(dir)
	_refresh_desk_book_live_pages()
	_sync_desk_book_ui(false)
	if not _active_apocryphal_book_id.is_empty():
		_update_apocrypha_reading_modulation(true)
	_check_apocryphal_last_page_hooks()


func _on_desk_page_turn_finished() -> void:
	if not _book_anim_state.finish_turn_page():
		return
	if _carried_projection != null and _book_anim_state.item_index >= 0 and _book_anim_state.item_index < _carried_projection.items.size():
		_carried_item = _carried_projection.items[_book_anim_state.item_index]
		_update_reading_position(
			_book_anim_state.source_id,
			_book_anim_state.item_index,
			_carried_projection.items.size(),
			_carried_item.locator if _carried_item != null else ""
		)
		if _desk_book_rig != null and not _is_active_desk_book_loose_sheet():
			var done_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(
				_book_anim_state.item_index,
				_carried_projection.items.size()
			)
			var done_max_visible: int = maxi(int(done_spread["left_index"]), int(done_spread["right_index"]))
			_desk_book_rig.set_reading_progress(maxi(done_max_visible, 0), _carried_projection.items.size())
	_refresh_desk_book_live_pages()
	_sync_desk_book_ui(false)
	if not _active_apocryphal_book_id.is_empty():
		_update_apocrypha_reading_modulation(true)
	_check_apocryphal_last_page_hooks()


func _sync_desk_book_ui(turning: bool) -> void:
	if _carried_projection == null or _carried_projection.items.is_empty():
		return
	var total_pages: int = _carried_projection.items.size()
	var current_idx: int = clampi(_book_anim_state.item_index, 0, total_pages - 1)
	var current_item: ShelfItem = _carried_projection.items[current_idx]
	_carried_item = current_item

	var is_loose_sheet: bool = _is_active_desk_book_loose_sheet()
	var pos_text: String = "%d / %d" % [current_idx + 1, total_pages]
	var can_prev: bool = false
	var can_next: bool = false
	if is_loose_sheet:
		can_prev = (
			_book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
			and current_idx > 0
			and total_pages > 1
		)
		can_next = (
			_book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
			and current_idx < total_pages - 1
			and total_pages > 1
		)
	else:
		var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(current_idx, total_pages)
		var left_idx: int = int(spread["left_index"])
		var right_idx: int = int(spread["right_index"])
		var max_visible_idx: int = maxi(left_idx, right_idx)

		if _desk_book_rig != null:
			_desk_book_rig.set_reading_progress(maxi(max_visible_idx, 0), total_pages)

		if left_idx >= 0 and right_idx >= 0:
			pos_text = "%d–%d / %d" % [left_idx + 1, right_idx + 1, total_pages]
		elif right_idx >= 0:
			pos_text = "%d / %d" % [right_idx + 1, total_pages]
		elif left_idx >= 0:
			pos_text = "%d / %d" % [left_idx + 1, total_pages]

		can_prev = (
			_book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
			and current_idx > 0
			and total_pages > 1
		)
		can_next = (
			_book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
			and max_visible_idx >= 0
			and max_visible_idx < total_pages - 1
		)

	var book_title: String = _carried_book_group.title if _carried_book_group != null else _carried_projection.title
	var page_label: String = current_item.display_title if not current_item.display_title.is_empty() else current_item.locator
	var banner_title: String = book_title if page_label == book_title else "%s — %s" % [book_title, page_label]

	if _hud != null:
		_hud.set_desk_book_mode(
			true,
			banner_title,
			pos_text,
			can_prev,
			can_next,
			turning
		)
		_hud.set_desk_page_mode(is_desk_3d_image_mode(), is_current_desk_book_image_capable())
		_hud.set_desk_book_favorite(_reading_state != null and _reading_state.is_favorite(_book_anim_state.source_id))
		_hud.set_status(
			_origin_label,
			_active_shelves.size(),
			_count_active_items(),
			Localization.t("status.desk_book_open_pos", {"pos": pos_text})
		)

	var page_postits: Array[Dictionary] = _refresh_desk_postits(not turning)

	if _preview_panel != null:
		_preview_showing_shelf_hover = false
		if _is_modal_open() or _should_hide_desk_book_preview():
			_desk_preview_hidden_by_zoom = (
				_active_apocryphal_book_id.is_empty()
				and not _is_modal_open()
				and (
					_current_zoom_level >= DESK_PREVIEW_SHOW_ZOOM_THRESHOLD
					if _desk_preview_hidden_by_zoom
					else _current_zoom_level > DESK_PREVIEW_HIDE_ZOOM_THRESHOLD
				)
			)
			_preview_panel.hide_preview(true)
		else:
			_desk_preview_hidden_by_zoom = false
			_preview_panel.show_preview(
				current_item,
				current_idx,
				total_pages,
				page_postits
			)


func _open_current_book_in_reader_2d() -> void:
	var is_loose_sheet: bool = _is_active_desk_book_loose_sheet()
	if not _active_apocryphal_book_id.is_empty() and not is_loose_sheet:
		if _hud != null:
			_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.apocrypha_desk_only"))
		return
	if _carried_projection == null or _reader_panel == null or _snapshot == null:
		return

	if _book_anim_state.state == BookAnimationState.State.PICKING_UP:
		if _desk_book_rig != null:
			_desk_book_rig.cancel_transit_tween()
		_book_anim_state.finish_pickup()

	var armed_color: String = pending_postit_color
	pending_postit_color = ""

	if not _book_anim_state.enter_reader_2d():
		return

	_clear_hand_postit_tabs()
	var target_index: int = clampi(_book_anim_state.item_index, 0, maxi(_carried_projection.items.size() - 1, 0))
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = false
	if _desk_book_rig != null:
		if _carried_book_group != null:
			_desk_book_rig.set_book_key(_carried_book_group.source_id, _resolve_source_dominant_color(_carried_book_group.source_id))
		if is_loose_sheet:
			_desk_book_rig.set_presentation_mode(true)
			_desk_book_rig.set_loose_sheet_page(target_index)
		_desk_book_rig.set_open_static(_get_carried_page_count())
		if not is_loose_sheet:
			_refresh_desk_postits()
	if _hud != null:
		_hud.set_carried_book("")
		_hud.set_desk_book_mode(false)
	_sync_desk_visual_shader_uniforms()
	if _audio_player != null:
		_audio_player.play_ui_click()

	_clear_active_watcher()
	_sync_mouse_capture(true)
	_is_looking = false
	_left_pressing = false
	_hold_zoom_key_active = false
	_hold_zoom_rmb_active = false
	_cancel_postit_pad_drag(true)
	_clear_hover_highlight(true)
	_reset_walk_state()
	_open_shelf_id = _carried_projection.shelf_id
	_restore_lamp_flicker()
	var open_item: ShelfItem = _carried_projection.items[target_index]
	_record_reading_open(
		_book_anim_state.source_id,
		target_index,
		_carried_projection.items.size(),
		open_item.locator if open_item != null else ""
	)
	if is_loose_sheet:
		_loose_sheet_reader_return_to_desk = true
		var sheet_book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(_active_apocryphal_book_id)
		_populate_loose_sheet_reader_cache(sheet_book_def, _carried_projection, target_index)
	_last_reader_page_index = -1
	_reader_panel.open_projection(_carried_projection, _snapshot, target_index, armed_color)
	_sync_modal_ui_state()
	_sync_mouse_capture()
	_refresh_desk_book_live_pages()
	_sync_desk_visual_shader_uniforms()


func _close_desk_book_animated() -> void:
	_mark_hover_dirty()
	_clear_apocrypha_reading_modulation()
	_invalidate_live_page_generation(false, false)
	if not _book_anim_state.begin_closing():
		_cancel_book_interaction(true)
		return

	if _hud != null:
		_hud.set_desk_book_mode(false)
		_hud.set_carried_book("")
	if _preview_panel != null:
		_preview_panel.hide_preview(false)
	if _audio_player != null:
		var close_pos: Vector3 = (
			_desk_book_rig.global_position
			if (_desk_book_rig != null and _desk_book_rig.is_inside_tree())
			else (_desk_book_rig.position if _desk_book_rig != null else Vector3(0.0, DESK_SURFACE_Y, 0.0))
		)
		var close_pages: int = _get_carried_page_count()
		var close_factor: float = ShelfBookGroup.compute_thickness_factor(close_pages)
		var close_style: String = (
			ShelfBlock._resolve_book_cover_style(_carried_book_group.source_id)
			if _carried_book_group != null
			else ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
		)
		_audio_player.play_book_cover_close_3d(close_pos, close_factor, close_style)

	if _desk_book_rig != null:
		_desk_book_rig.play_close_cover(Callable(self, "_on_desk_cover_closed"))
	else:
		_on_desk_cover_closed()
	_sync_desk_visual_shader_uniforms()


func _on_desk_cover_closed() -> void:
	if not _book_anim_state.finish_closing():
		return
	_clear_desk_stack_zero_align_mutation(false)
	_restore_and_clear_carried_refs(true)
	_refresh_all_shelf_postit_tabs()
	_refresh_recent_books_stack()
	_sync_desk_visual_shader_uniforms()
	if _hud != null:
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.book_returned"))


func _cancel_book_interaction(restore_on_shelf: bool) -> void:
	if _desk_book_rig != null:
		_desk_book_rig.cancel_and_hide()
	_book_anim_state.cancel_to_idle()
	_clear_desk_stack_zero_align_mutation(false)
	_restore_and_clear_carried_refs(restore_on_shelf)
	if _preview_panel != null:
		_preview_panel.hide_preview(true)
	_refresh_recent_books_stack()
	_sync_desk_visual_shader_uniforms()


func _restore_and_clear_carried_refs(restore_on_shelf: bool) -> void:
	if restore_on_shelf and _carried_shelf != null and is_instance_valid(_carried_shelf) and _carried_slot_index >= 0:
		_carried_shelf.set_book_carried(_carried_slot_index, false)
	_carried_shelf = null
	_carried_slot_index = -1
	_carried_book_group = null
	_carried_item = null
	_carried_projection = null
	_carried_book_size = Vector3(
		ShelfBlock.BOOK_BASE_WIDTH,
		ShelfBlock.BOOK_BASE_HEIGHT,
		ShelfBlock.BOOK_BASE_DEPTH
	)
	_carried_book_rib_count = 4
	_clear_hand_postit_tabs()
	pending_postit_color = ""
	_active_apocryphal_book_id = ""
	_apocrypha_last_page_triggered_in_open = false
	_active_page_dissonance_footnote = ""
	_loose_sheet_reader_return_to_desk = false
	_desk_preview_hidden_by_zoom = false
	_clear_apocrypha_reading_modulation()
	_invalidate_live_page_generation(false, true)
	if _desk_book_rig != null:
		_desk_book_rig.clear_dissonance_footnote_override()
		_desk_book_rig.clear_postits()
		_desk_book_rig.clear_live_pages()
		_desk_book_rig.set_presentation_mode(false)
	if _hand_book_pivot != null:
		_hand_book_pivot.visible = false
	if _hud != null:
		_hud.set_carried_book("")
		_hud.set_desk_book_mode(false)
	_sync_desk_visual_shader_uniforms()


func _open_shelf_in_reader(shelf: ShelfBlock, initial_index: int = 0) -> void:
	if shelf == null or _reader_panel == null or _snapshot == null:
		return
	var projection: ShelfProjection = shelf.get_projection()
	if projection == null:
		return
	if _book_anim_state.has_active_book():
		_cancel_book_interaction(true)
	_clear_active_watcher()
	_sync_mouse_capture(true)
	_is_looking = false
	_left_pressing = false
	_hold_zoom_key_active = false
	_hold_zoom_rmb_active = false
	_cancel_postit_pad_drag(true)
	_clear_hover_highlight(true)
	_reset_walk_state()
	if _audio_player != null:
		_audio_player.play_ui_click()
	_open_shelf_id = projection.shelf_id
	_restore_lamp_flicker()
	if not projection.items.is_empty():
		var clamped_idx: int = clampi(initial_index, 0, projection.items.size() - 1)
		var open_item: ShelfItem = projection.items[clamped_idx]
		if open_item != null and not open_item.source_id.is_empty():
			_record_reading_open(open_item.source_id, clamped_idx, projection.items.size(), open_item.locator)
	_last_reader_page_index = -1
	_reader_panel.open_projection(projection, _snapshot, initial_index)
	_sync_modal_ui_state()
	_sync_mouse_capture()


func _on_reader_closed() -> void:
	_last_reader_page_index = -1
	_restore_lamp_flicker()
	_open_shelf_id = ""
	_is_looking = false
	_left_pressing = false
	if _menger_pedestal_note_open:
		_menger_pedestal_note_open = false
		_sync_modal_ui_state()
		if _in_menger_noclip:
			if _hud != null:
				_hud.set_shelves_toggle_visible(false)
			_update_menger_hud_status()
			if DisplayServer.get_name() != "headless":
				_set_mouse_captured(true)
			return
	_sync_modal_ui_state()
	_sync_mouse_capture()
	if _loose_sheet_reader_return_to_desk and _book_anim_state.state == BookAnimationState.State.READER_2D:
		_loose_sheet_reader_return_to_desk = false
		_book_anim_state.state = BookAnimationState.State.OPEN_ON_DESK
		if _desk_book_rig != null and _carried_projection != null and not _carried_projection.items.is_empty():
			var ret_idx: int = clampi(_book_anim_state.item_index, 0, _carried_projection.items.size() - 1)
			_desk_book_rig.set_loose_sheet_page(ret_idx)
		_sync_desk_book_ui(false)
		_sync_desk_visual_shader_uniforms()
		return
	if _book_anim_state.state == BookAnimationState.State.READER_2D:
		_close_desk_book_animated()
	else:
		_refresh_all_shelf_postit_tabs()
		_refresh_recent_books_stack()


func _on_reader_page_changed(item_index: int) -> void:
	var prev_idx: int = _last_reader_page_index
	_last_reader_page_index = item_index
	if prev_idx >= 0 and item_index != prev_idx and _audio_player != null:
		_audio_player.play_page_turn_foley(1 if item_index > prev_idx else -1)
	if _book_anim_state.state != BookAnimationState.State.READER_2D or _carried_projection == null:
		return
	if item_index < 0 or item_index >= _carried_projection.items.size():
		return
	if item_index != _book_anim_state.item_index:
		_record_stat_page_turned()
	_book_anim_state.item_index = item_index
	_carried_item = _carried_projection.items[item_index]
	_update_reading_position(
		_book_anim_state.source_id,
		item_index,
		_carried_projection.items.size(),
		_carried_item.locator if _carried_item != null else ""
	)
	if _is_active_desk_book_loose_sheet():
		var sheet_book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(_active_apocryphal_book_id)
		_populate_loose_sheet_reader_cache(sheet_book_def, _carried_projection, item_index)
		if _desk_book_rig != null:
			_desk_book_rig.set_loose_sheet_page(item_index)
		return
	if _desk_book_rig != null:
		_desk_book_rig.set_reading_progress(item_index, _carried_projection.items.size())
	var page_postits: Array[Dictionary] = _refresh_desk_postits()
	_refresh_desk_book_live_pages()
	_show_desk_book_preview(page_postits)


func _on_postit_create_requested(
	source_id: String,
	locator: String,
	color: String,
	u: float,
	v: float,
	edge: String
) -> void:
	var mutation: AnchorMutationResult = CatalogEditor.create_postit(
		_snapshot,
		source_id,
		locator,
		"",
		[],
		color,
		u,
		v,
		edge
	)
	_apply_postit_mutation(mutation, Localization.t("status.postit_created"), true, "attach")
	if mutation != null and mutation.ok and _snapshot == mutation.snapshot:
		_record_stat_postit_created()


func _on_postit_move_requested(postit_id: String, u: float, v: float, edge: String) -> void:
	var existing: AnchorRecord = _find_snapshot_anchor(postit_id)
	if existing == null:
		var missing: AnchorMutationResult = AnchorMutationResult.failure(
			"ANCHOR_NOT_FOUND",
			Localization.t("status.postit_not_found", {"id": postit_id}),
			postit_id
		)
		_apply_postit_mutation(missing, "", false)
		return
	var mutation: AnchorMutationResult = CatalogEditor.update_postit(
		_snapshot,
		postit_id,
		existing.note,
		existing.tags,
		PostitQuery.extract_color(existing),
		u,
		v,
		edge,
		existing.title
	)
	_apply_postit_mutation(mutation, Localization.t("status.postit_moved"), false)


func _on_postit_edit_requested(postit_id: String, note: String, raw_tags: Array, color: String) -> void:
	var existing: AnchorRecord = _find_snapshot_anchor(postit_id)
	var pos: Vector2 = PostitQuery.extract_pos(existing)
	var edge: String = PostitQuery.extract_edge(existing)
	var mutation: AnchorMutationResult = CatalogEditor.update_postit(
		_snapshot,
		postit_id,
		note,
		raw_tags,
		color,
		pos.x,
		pos.y,
		edge
	)
	_apply_postit_mutation(mutation, Localization.t("status.postit_saved"), false)


func _on_postit_delete_requested(postit_id: String) -> void:
	var mutation: AnchorMutationResult = CatalogEditor.delete_postit(_snapshot, postit_id)
	_apply_postit_mutation(mutation, Localization.t("status.postit_deleted"), false, "detach")


func _find_snapshot_anchor(anchor_id: String) -> AnchorRecord:
	if _snapshot == null:
		return null
	for anchor: AnchorRecord in _snapshot.anchors:
		if anchor != null and anchor.id == anchor_id:
			return anchor
	return null


func _apply_postit_mutation(
	mutation: AnchorMutationResult,
	success_message: String,
	focus_note: bool,
	foley_action: String = ""
) -> void:
	if mutation == null or not mutation.ok or mutation.snapshot == null:
		var err_code: String = mutation.error_code if mutation != null else "UNKNOWN_ERROR"
		var err_msg: String = mutation.error_message if mutation != null else Localization.t("status.postit_unknown_error")
		var full_err: String = "[%s] %s" % [err_code, err_msg]
		_hud.show_error(full_err)
		_reader_panel.refresh_postits(_snapshot, "", full_err, true)
		return

	var save_err: Error = _repository.save_user_catalog(mutation.snapshot)
	if save_err != OK:
		var io_msg: String = Localization.t("import.error_save_failed", {
			"path": CatalogRepository.USER_CATALOG_PATH,
			"code": save_err,
		})
		_hud.show_error(io_msg)
		_reader_panel.refresh_postits(_snapshot, "", io_msg, true)
		return

	_snapshot = mutation.snapshot
	_origin_label = CatalogRepository.USER_CATALOG_PATH
	if not foley_action.is_empty() and _audio_player != null:
		_audio_player.play_postit_foley(foley_action)
	_hud.clear_error()
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_sync_pause_menu_state()
	var page_postits: Array[Dictionary] = _refresh_desk_postits()
	_refresh_all_shelf_postit_tabs()
	_reader_panel.refresh_postits(_snapshot, mutation.anchor_id, success_message, false, focus_note)
	_show_desk_book_preview(page_postits)


func _show_desk_book_preview(page_postits: Array[Dictionary]) -> void:
	if _preview_panel == null or _carried_projection == null or _carried_projection.items.is_empty():
		return
	_preview_showing_shelf_hover = false
	if _is_modal_open() or _should_hide_desk_book_preview():
		_preview_panel.hide_preview(true)
		return
	var current_idx: int = clampi(_book_anim_state.item_index, 0, _carried_projection.items.size() - 1)
	_preview_panel.show_preview(
		_carried_projection.items[current_idx],
		current_idx,
		_carried_projection.items.size(),
		page_postits
	)


func _rebuild_active_view_after_mutation() -> ShelfProjection:
	if _snapshot == null:
		_retire_active_shelves()
		return null

	var projections: Array[ShelfProjection] = []
	var detail: String = ""

	if _view_mode == "all":
		projections = ShelfQuery.build_all_shelves(_snapshot, "by_source", MAX_SHELVES)
		for apoc_proj: ShelfProjection in _get_apocrypha_shelf_projections():
			projections.append(apoc_proj)
		detail = Localization.t("status.mode_all_sources")
		_present_projections(projections, detail)
	elif _view_mode == "tag" and not _current_filter_tag.is_empty():
		var tag_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(_snapshot, _current_filter_tag)
		if tag_proj.is_empty():
			_retire_active_shelves()
			_hud.set_status(_origin_label, 0, 0, Localization.t("status.tag_none_remaining", {"tag": _current_filter_tag}))
			return tag_proj
		projections = [tag_proj]
		detail = Localization.t("status.tag_filter", {"tag": _current_filter_tag})
		_present_projections(projections, detail)
	else:
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.catalog_updated"))

	var parsed_id: Dictionary = ShelfBookGroup.parse_book_shelf_id(_open_shelf_id)
	var parent_id: String = str(parsed_id.get("parent_shelf_id", _open_shelf_id))
	var grouped_source_id: String = str(parsed_id.get("source_id", ""))

	for projection: ShelfProjection in projections:
		if projection.shelf_id == parent_id:
			if not grouped_source_id.is_empty():
				var group: ShelfBookGroup = ShelfBookGroup.find_group_for_source(projection, grouped_source_id)
				if group != null:
					var book_proj: ShelfProjection = group.to_projection(projection)
					_open_shelf_id = book_proj.shelf_id
					return book_proj
			return projection

	if not projections.is_empty():
		_open_shelf_id = projections[0].shelf_id
		return projections[0]

	if parent_id.begins_with("tag:"):
		return ShelfQuery.build_shelf_by_tag(_snapshot, parent_id.substr(4))

	return null


func _get_desk_book_flat_transform() -> Transform3D:
	return Transform3D(
		Basis(Vector3.UP, deg_to_rad(DESK_BOOK_FLAT_YAW_DEG)),
		DESK_BOOK_FLAT_POS
	)


func _compute_target_desk_book_mount_transform() -> Transform3D:
	if not _lectern_pulled:
		return _get_desk_book_flat_transform()
	var target_lectern_xf: Transform3D = DeskTactileMath.compute_lectern_pose(true, DESK_SURFACE_Y)
	var page_depth: float = _desk_book_rig.get_book_page_depth() if _desk_book_rig != null else 0.34
	return DeskTactileMath.compute_lectern_book_mount_transform(
		target_lectern_xf,
		LECTERN_TILT_DEG,
		LECTERN_BOARD_HEIGHT,
		0.018,
		0.014,
		LECTERN_DEPTH,
		page_depth
	)


func _sync_desk_book_mount(animated: bool) -> void:
	if _desk_book_rig == null:
		return
	var book_mounted: bool = (
		_book_anim_state.state == BookAnimationState.State.DEPOSITING
		or _book_anim_state.state == BookAnimationState.State.OPENING
		or _book_anim_state.is_open_on_desk()
		or _book_anim_state.state == BookAnimationState.State.READER_2D
	)
	if not book_mounted:
		return
	var target_xf: Transform3D = _compute_target_desk_book_mount_transform()
	_desk_book_rig.set_reading_mount_transform(target_xf, animated)
	_sync_desk_visual_shader_uniforms()


func is_lectern_pulled() -> bool:
	return _lectern_pulled


func set_lectern_pulled(pulled: bool, animated: bool = true, play_sound: bool = true) -> void:
	_apply_lectern_pulled(pulled, animated, play_sound, true)


func _apply_lectern_pulled(
	pulled: bool,
	animated: bool,
	play_sound: bool,
	persist: bool
) -> void:
	var changed: bool = (_lectern_pulled != pulled)
	_lectern_pulled = pulled
	_mark_hover_dirty()
	_kill_lectern_tween()

	var target_pose: Transform3D = DeskTactileMath.compute_lectern_pose(pulled, DESK_SURFACE_Y)
	if _desk_lectern_root != null:
		if not animated or not is_inside_tree() or DisplayServer.get_name() == "headless":
			_desk_lectern_root.transform = target_pose
			_sync_lectern_contact_shadow()
		else:
			var tween: Tween = create_tween()
			_lectern_tween = tween
			tween.set_parallel(true)
			tween.set_trans(Tween.TRANS_CUBIC)
			tween.set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(_desk_lectern_root, "position", target_pose.origin, LECTERN_SLIDE_DURATION_SEC)
			tween.tween_property(_desk_lectern_root, "rotation:y", target_pose.basis.get_euler().y, LECTERN_SLIDE_DURATION_SEC)
			tween.tween_method(
				func(_t: float) -> void:
					_sync_lectern_contact_shadow()
					_sync_desk_visual_shader_uniforms(),
				0.0,
				1.0,
				LECTERN_SLIDE_DURATION_SEC
			)
			tween.chain().tween_callback(_on_lectern_tween_finished)

	_sync_desk_book_mount(animated)
	_sync_desk_page_lamp_bounce()
	_sync_desk_visual_shader_uniforms()
	if _hud != null:
		_hud.set_desk_lectern_active(pulled)
	if pulled:
		_revalidate_postit_pad_positions(persist)
	if persist and _reading_state != null:
		_reading_state.set_desk_lectern_pulled(pulled)
	if play_sound and changed and _audio_player != null:
		_audio_player.play_lectern_slide_3d(target_pose.origin, pulled)


func _kill_lectern_tween() -> void:
	if _lectern_tween != null and _lectern_tween.is_valid():
		_lectern_tween.kill()
	_lectern_tween = null


func _on_lectern_tween_finished() -> void:
	_lectern_tween = null
	if _desk_lectern_root != null:
		_desk_lectern_root.transform = DeskTactileMath.compute_lectern_pose(_lectern_pulled, DESK_SURFACE_Y)
		_sync_lectern_contact_shadow()
	_sync_desk_visual_shader_uniforms()


func toggle_lectern() -> void:
	set_lectern_pulled(not _lectern_pulled, true, true)


func get_desk_3d_page_mode() -> String:
	return _desk_3d_page_mode


func is_desk_3d_image_mode() -> bool:
	return _desk_3d_page_mode == DESK_3D_MODE_IMAGE


func get_desk_mode_switch_lever_angle_rad() -> float:
	if _desk_mode_switch_lever_pivot != null and is_instance_valid(_desk_mode_switch_lever_pivot):
		return _desk_mode_switch_lever_pivot.rotation.z
	return DESK_MODE_SWITCH_IMAGE_TILT_RAD if is_desk_3d_image_mode() else DESK_MODE_SWITCH_TEXT_TILT_RAD


func _is_pdf_page_item(item: ShelfItem) -> bool:
	if item == null or item.source == null:
		return false
	var clean_loc: String = item.locator.strip_edges()
	var ext: String = item.source.path.strip_edges().get_extension().to_lower()
	if ext == "pdf" and clean_loc.begins_with("page:"):
		return true
	if clean_loc.begins_with("file:"):
		var hash_idx: int = clean_loc.rfind("#page=")
		if hash_idx > 5:
			var rel_path: String = clean_loc.substr(5, hash_idx - 5).strip_edges()
			return rel_path.get_extension().to_lower() == "pdf"
	return false


func is_current_desk_book_image_capable() -> bool:
	if not _active_apocryphal_book_id.is_empty():
		return false
	if _carried_projection == null or _carried_projection.items.is_empty():
		return false
	for item: ShelfItem in _carried_projection.items:
		if _is_pdf_page_item(item):
			return true
	return false


func _get_mode_switch_audio_world_pos() -> Vector3:
	if _desk_mode_switch_root != null and _desk_mode_switch_root.is_inside_tree():
		return _desk_mode_switch_root.global_position
	return Vector3(DESK_MODE_SWITCH_POS_XZ.x, DESK_SURFACE_Y + 0.03, DESK_MODE_SWITCH_POS_XZ.y)


func _kill_mode_switch_tween() -> void:
	if _desk_mode_switch_tween != null and _desk_mode_switch_tween.is_valid():
		_desk_mode_switch_tween.kill()
	_desk_mode_switch_tween = null


func _update_mode_switch_lever_visual(animated: bool) -> void:
	if _desk_mode_switch_lever_pivot == null or not is_instance_valid(_desk_mode_switch_lever_pivot):
		return
	_kill_mode_switch_tween()
	var target_z: float = DESK_MODE_SWITCH_IMAGE_TILT_RAD if is_desk_3d_image_mode() else DESK_MODE_SWITCH_TEXT_TILT_RAD
	if not animated or not is_inside_tree() or DisplayServer.get_name() == "headless":
		_desk_mode_switch_lever_pivot.rotation.z = target_z
		return
	var tween: Tween = create_tween()
	_desk_mode_switch_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_desk_mode_switch_lever_pivot, "rotation:z", target_z, DESK_MODE_SWITCH_ANIM_SEC)


func set_desk_3d_page_mode(mode: String, animated: bool = true, play_sound: bool = true) -> void:
	var clean_mode: String = mode.strip_edges().to_lower()
	var target_mode: String = DESK_3D_MODE_IMAGE if clean_mode == DESK_3D_MODE_IMAGE else DESK_3D_MODE_TEXT

	if target_mode == DESK_3D_MODE_IMAGE and _book_anim_state.has_active_book() and not is_current_desk_book_image_capable():
		_desk_3d_page_mode = DESK_3D_MODE_TEXT
		_update_mode_switch_lever_visual(animated)
		if play_sound and _audio_player != null:
			_audio_player.play_lamp_switch_3d(_get_mode_switch_audio_world_pos(), false)
		if _hud != null:
			_hud.set_desk_page_mode(false, false)
			_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), Localization.t("status.desk_mode_text_only"))
		return

	var changed: bool = (_desk_3d_page_mode != target_mode)
	_desk_3d_page_mode = target_mode
	_update_mode_switch_lever_visual(animated)
	if play_sound and changed and _audio_player != null:
		_audio_player.play_lamp_switch_3d(_get_mode_switch_audio_world_pos(), is_desk_3d_image_mode())
	if _hud != null:
		_hud.set_desk_page_mode(is_desk_3d_image_mode(), _book_anim_state.is_open_on_desk() and is_current_desk_book_image_capable())
	if _can_apply_live_pages_to_desk() and _active_apocryphal_book_id.is_empty():
		_invalidate_live_page_generation(false, false)
		_refresh_desk_book_live_pages()


func toggle_desk_3d_page_mode() -> void:
	set_desk_3d_page_mode(DESK_3D_MODE_TEXT if is_desk_3d_image_mode() else DESK_3D_MODE_IMAGE, true, true)


func _pick_mode_switch_world(ray_origin: Vector3, ray_dir: Vector3) -> bool:
	if _desk_mode_switch_root == null or not is_instance_valid(_desk_mode_switch_root):
		return false
	var world_xf: Transform3D = (
		_desk_mode_switch_root.global_transform
		if _desk_mode_switch_root.is_inside_tree()
		else _desk_mode_switch_root.transform
	)
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * ray_origin
	var local_dir_raw: Vector3 = inv_xf.basis * ray_dir
	var local_len: float = local_dir_raw.length()
	if local_len <= ShelfPicking.EPSILON:
		return false
	var local_dir: Vector3 = local_dir_raw / local_len
	var local_max: float = RAYCAST_MAX_DISTANCE * local_len
	return ShelfPicking.intersect_ray_aabb(
		local_origin,
		local_dir,
		Vector3(-0.062, 0.0, -0.046),
		Vector3(0.062, 0.075, 0.046),
		local_max
	) >= 0.0


func _pick_mode_switch_at(screen_pos: Vector2) -> bool:
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	return _pick_mode_switch_world(
		ray["origin"] as Vector3,
		ray["dir"] as Vector3
	)


func _restore_desk_tactile_state() -> void:
	if _reading_state == null:
		return
	var saved_pulled: bool = _reading_state.is_desk_lectern_pulled()
	if saved_pulled != _lectern_pulled:
		_apply_lectern_pulled(saved_pulled, false, false, false)
	var saved_positions: Dictionary = _reading_state.get_desk_postit_positions()
	for color_var: Variant in saved_positions.keys():
		var color_key: String = str(color_var)
		var pos_var: Variant = saved_positions[color_var]
		if pos_var is Vector2:
			_apply_postit_pad_position_internal(color_key, pos_var as Vector2, false)


func _pick_lamp_world(ray_origin: Vector3, ray_dir: Vector3) -> bool:
	var lx: float = LAMP_POS_XZ.x
	var lz: float = LAMP_POS_XZ.y
	var y0: float = DESK_SURFACE_Y
	if ShelfPicking.intersect_ray_aabb(
		ray_origin,
		ray_dir,
		Vector3(lx - 0.14, y0, lz - 0.14),
		Vector3(lx + 0.14, y0 + 0.06, lz + 0.14),
		RAYCAST_MAX_DISTANCE
	) >= 0.0:
		return true
	if ShelfPicking.intersect_ray_aabb(
		ray_origin,
		ray_dir,
		Vector3(lx - 0.04, y0 + 0.04, lz - 0.04),
		Vector3(lx + 0.04, y0 + 0.49, lz + 0.04),
		RAYCAST_MAX_DISTANCE
	) >= 0.0:
		return true
	return ShelfPicking.intersect_ray_aabb(
		ray_origin,
		ray_dir,
		Vector3(lx - 0.20, y0 + 0.42, lz - 0.20),
		Vector3(lx + 0.20, y0 + 0.62, lz + 0.20),
		RAYCAST_MAX_DISTANCE
	) >= 0.0


func _pick_lamp_at(screen_pos: Vector2) -> bool:
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	return _pick_lamp_world(
		ray["origin"] as Vector3,
		ray["dir"] as Vector3
	)


func _pick_lectern_world(ray_origin: Vector3, ray_dir: Vector3) -> bool:
	if _desk_lectern_root == null:
		return false
	var world_xf: Transform3D = _desk_lectern_root.global_transform if _desk_lectern_root.is_inside_tree() else _desk_lectern_root.transform
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * ray_origin
	var local_dir_raw: Vector3 = inv_xf.basis * ray_dir
	var local_len: float = local_dir_raw.length()
	if local_len <= ShelfPicking.EPSILON:
		return false
	var local_dir: Vector3 = local_dir_raw / local_len
	var local_max: float = RAYCAST_MAX_DISTANCE * local_len

	# Base retangular apoiada sobre a mesa
	var base_min: Vector3 = Vector3(-LECTERN_WIDTH * 0.5, 0.0, -LECTERN_DEPTH * 0.5)
	var base_max: Vector3 = Vector3(LECTERN_WIDTH * 0.5, 0.032, LECTERN_DEPTH * 0.5)
	if ShelfPicking.intersect_ray_aabb(local_origin, local_dir, base_min, base_max, local_max) >= 0.0:
		return true

	# Placa inclinada (OBB)
	var board_basis: Basis = Basis(Vector3.RIGHT, deg_to_rad(LECTERN_TILT_DEG))
	var pivot: Vector3 = Vector3(0.0, 0.018, LECTERN_DEPTH * 0.5 - 0.022)
	var board_center: Vector3 = pivot + board_basis * Vector3(0.0, 0.012, -LECTERN_BOARD_HEIGHT * 0.5)
	var board_half: Vector3 = Vector3(LECTERN_WIDTH * 0.5, 0.022, LECTERN_BOARD_HEIGHT * 0.5)
	if ShelfPicking.intersect_ray_obb(local_origin, local_dir, board_center, board_basis, board_half, local_max) >= 0.0:
		return true
	return false


func _pick_lectern_at(screen_pos: Vector2) -> bool:
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	return _pick_lectern_world(
		ray["origin"] as Vector3,
		ray["dir"] as Vector3
	)


func _build_pad_keepout_zones(exclude_color: String) -> Dictionary:
	var circles: Array[Dictionary] = [
		{"center": LAMP_POS_XZ, "radius": 0.165},
		{"center": DESK_MODE_SWITCH_POS_XZ, "radius": 0.075},
		{"center": DESK_CLOCK_POS_XZ, "radius": DESK_CLOCK_KEEPOUT_RADIUS},
	]
	if _desk_clock_rig != null and is_instance_valid(_desk_clock_rig) and _desk_clock_rig.is_scroll_open():
		circles.append({"center": Vector2(0.74, -0.17), "radius": 0.055})
		circles.append({"center": Vector2(0.82, -0.13), "radius": 0.048})
	for key_var: Variant in _postit_pads.keys():
		var other_color: String = str(key_var)
		if other_color == exclude_color:
			continue
		var other_pad: StaticBody3D = _postit_pads[key_var] as StaticBody3D
		if other_pad != null and is_instance_valid(other_pad):
			circles.append({
				"center": Vector2(other_pad.position.x, other_pad.position.z),
				"radius": POSTIT_PAD_RADIUS + 0.008,
			})

	var rects: Array[Rect2] = [
		# Pilha de recentes (RECENT_BOOK_POS_XZ)
		Rect2(Vector2(RECENT_BOOK_POS_XZ.x - 0.15, RECENT_BOOK_POS_XZ.y - 0.18), Vector2(0.30, 0.36)),
		# Zona do livro aberto / leitura na mesa
		Rect2(Vector2(DESK_BOOK_FLAT_POS.x - 0.34, DESK_BOOK_FLAT_POS.z - 0.22), Vector2(0.68, 0.44)),
	]
	if _menger_store != null:
		if not _menger_store.get_extracted_slip_ids().is_empty():
			rects.append(Rect2(
				Vector2(MengerRelicCatalog.DESK_SLOT_SLIP_STACK.x - 0.075, MengerRelicCatalog.DESK_SLOT_SLIP_STACK.z - 0.095),
				Vector2(0.15, 0.19)
			))
		if _menger_store.has_codex():
			rects.append(Rect2(
				Vector2(MengerRelicCatalog.DESK_SLOT_CODEX.x - 0.10, MengerRelicCatalog.DESK_SLOT_CODEX.z - 0.13),
				Vector2(0.20, 0.26)
			))
		if _menger_store.has_tuning_fork():
			rects.append(Rect2(
				Vector2(MengerRelicCatalog.DESK_SLOT_TUNING_FORK.x - 0.05, MengerRelicCatalog.DESK_SLOT_TUNING_FORK.z - 0.09),
				Vector2(0.10, 0.18)
			))
		if _menger_store.is_pedestal_letter_claimed():
			rects.append(Rect2(
				Vector2(MengerRelicCatalog.DESK_SLOT_PEDESTAL_LETTER.x - 0.085, MengerRelicCatalog.DESK_SLOT_PEDESTAL_LETTER.z - 0.105),
				Vector2(0.17, 0.21)
			))
		if _menger_store.has_amber_loupe():
			circles.append({
				"center": Vector2(MengerRelicCatalog.DESK_SLOT_AMBER_LOUPE.x, MengerRelicCatalog.DESK_SLOT_AMBER_LOUPE.z),
				"radius": 0.08,
			})
	var lectern_xz: Vector2 = DeskTactileMath.LECTERN_PULLED_XZ if _lectern_pulled else DeskTactileMath.LECTERN_REST_XZ
	rects.append(Rect2(
		Vector2(lectern_xz.x - LECTERN_WIDTH * 0.52, lectern_xz.y - LECTERN_DEPTH * 0.52),
		Vector2(LECTERN_WIDTH * 1.04, LECTERN_DEPTH * 1.04)
	))
	return {"circles": circles, "rects": rects}


func get_postit_pad_positions() -> Dictionary:
	var out: Dictionary = {}
	for key_var: Variant in _postit_pads.keys():
		var pad: StaticBody3D = _postit_pads[key_var] as StaticBody3D
		if pad != null and is_instance_valid(pad):
			out[str(key_var)] = Vector2(pad.position.x, pad.position.z)
	return out


func set_postit_pad_position(color: String, local_xz: Vector2) -> bool:
	return _apply_postit_pad_position_internal(color, local_xz, true)


func _apply_postit_pad_position_internal(color: String, local_xz: Vector2, persist: bool) -> bool:
	var clean_color: String = color.strip_edges().to_lower()
	var pad_variant: Variant = _postit_pads.get(clean_color, null)
	if not (pad_variant is StaticBody3D) or not is_instance_valid(pad_variant):
		return false
	var pad: StaticBody3D = pad_variant as StaticBody3D
	var keepout: Dictionary = _build_pad_keepout_zones(clean_color)
	var circles: Array[Dictionary] = keepout["circles"] as Array[Dictionary]
	var rects: Array[Rect2] = keepout["rects"] as Array[Rect2]
	var resolved_xz: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(
		local_xz,
		DESK_TOP_MIN_XZ,
		DESK_TOP_MAX_XZ,
		POSTIT_PAD_RADIUS,
		circles,
		rects
	)
	pad.position.x = resolved_xz.x
	pad.position.z = resolved_xz.y
	if _postit_pad_shadow_indices.has(clean_color):
		_track_contact_shadow_transform(
			int(_postit_pad_shadow_indices[clean_color]),
			Vector3(resolved_xz.x, DESK_SURFACE_Y + 0.0015, resolved_xz.y),
			Vector2(0.074, 0.074),
			float(pad.get_meta("base_yaw", 0.0))
		)
	_sync_desk_small_analytical_shadows()
	if persist and _reading_state != null:
		_reading_state.set_desk_postit_positions(get_postit_pad_positions())
	return true


func _revalidate_postit_pad_positions(persist: bool) -> void:
	var any_changed: bool = false
	var current_positions: Dictionary = get_postit_pad_positions()
	for key_var: Variant in current_positions.keys():
		var color_key: String = str(key_var)
		var old_xz: Vector2 = current_positions[key_var] as Vector2
		_apply_postit_pad_position_internal(color_key, old_xz, false)
		var pad: StaticBody3D = _postit_pads.get(color_key, null) as StaticBody3D
		if pad != null and Vector2(pad.position.x, pad.position.z).distance_to(old_xz) > 0.0005:
			any_changed = true
	if persist and any_changed and _reading_state != null:
		_reading_state.set_desk_postit_positions(get_postit_pad_positions())


func _update_postit_pad_hold_drag(delta: float) -> void:
	if _pending_postit_color.is_empty() or not _dragging_postit_color.is_empty():
		return
	if not _left_pressing or _is_modal_open() or _mouse_captured:
		_pending_postit_color = ""
		_pending_postit_hold_sec = 0.0
		return
	_pending_postit_hold_sec += maxf(delta, 0.0)
	if _pending_postit_hold_sec >= POSTIT_PAD_DRAG_HOLD_SEC:
		_begin_postit_pad_drag(_pending_postit_color, _dragging_postit_pointer_pos)


func _begin_postit_pad_drag(color: String, screen_pos: Vector2) -> void:
	var pad_variant: Variant = _postit_pads.get(color, null)
	if not (pad_variant is StaticBody3D) or not is_instance_valid(pad_variant):
		_pending_postit_color = ""
		_pending_postit_hold_sec = 0.0
		return
	if _apoc_read_postit_color == color:
		_restore_apocrypha_reading_postit()
	_clear_hover_highlight(false)
	_pending_postit_color = ""
	_pending_postit_hold_sec = 0.0
	_dragging_postit_color = color
	_dragging_postit_pointer_pos = screen_pos
	var pad: StaticBody3D = pad_variant as StaticBody3D
	var base_y: float = float(pad.get_meta("base_y", pad.position.y))
	var base_yaw: float = float(pad.get_meta("base_yaw", pad.rotation.y))
	pad.position.y = base_y + POSTIT_PAD_DRAG_LIFT_Y
	pad.rotation = Vector3(POSTIT_PAD_DRAG_TILT_RAD, base_yaw, 0.0)
	if _audio_player != null:
		_audio_player.play_postit_foley("lift")
	if _hud != null:
		var color_name: String = _localized_postit_color_name(color)
		_hud.set_interaction_hint(Localization.t("status.postit_drag_hint", {"color": color_name}))
	_update_postit_pad_drag(screen_pos)
	_sync_desk_small_analytical_shadows()


func _update_postit_pad_drag(screen_pos: Vector2) -> void:
	if _dragging_postit_color.is_empty() or _camera == null:
		return
	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
	var hit: Dictionary = DeskTactileMath.intersect_ray_horizontal_plane(ray_origin, ray_dir, DESK_SURFACE_Y)
	if not bool(hit.get("hit", false)):
		return
	var point: Vector3 = hit["point"] as Vector3
	_apply_postit_pad_position_internal(_dragging_postit_color, Vector2(point.x, point.z), false)


func _finish_postit_pad_drag() -> void:
	var color: String = _dragging_postit_color
	if color.is_empty():
		return
	_dragging_postit_color = ""
	var pad_variant: Variant = _postit_pads.get(color, null)
	if pad_variant is StaticBody3D and is_instance_valid(pad_variant):
		var pad: StaticBody3D = pad_variant as StaticBody3D
		var base_y: float = float(pad.get_meta("base_y", pad.position.y))
		var base_yaw: float = float(pad.get_meta("base_yaw", pad.rotation.y))
		pad.position.y = base_y
		pad.rotation = Vector3(0.0, base_yaw, 0.0)
	_sync_desk_small_analytical_shadows()
	if _reading_state != null:
		_reading_state.set_desk_postit_positions(get_postit_pad_positions())
	if _audio_player != null:
		_audio_player.play_postit_foley("place")
	if _hud != null:
		_hud.set_interaction_hint("")
	_restore_idle_status()


func _cancel_postit_pad_drag(persist: bool) -> void:
	_pending_postit_color = ""
	_pending_postit_hold_sec = 0.0
	if _dragging_postit_color.is_empty():
		return
	var color: String = _dragging_postit_color
	_dragging_postit_color = ""
	var pad_variant: Variant = _postit_pads.get(color, null)
	if pad_variant is StaticBody3D and is_instance_valid(pad_variant):
		var pad: StaticBody3D = pad_variant as StaticBody3D
		var base_y: float = float(pad.get_meta("base_y", pad.position.y))
		var base_yaw: float = float(pad.get_meta("base_yaw", pad.rotation.y))
		pad.position.y = base_y
		pad.rotation = Vector3(0.0, base_yaw, 0.0)
	_sync_desk_small_analytical_shadows()
	if persist and _reading_state != null:
		_reading_state.set_desk_postit_positions(get_postit_pad_positions())


func _pick_desk_at(screen_pos: Vector2) -> bool:
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return false
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return false

	var ray_origin: Vector3 = ray["origin"] as Vector3
	var ray_end: Vector3 = ray_origin + (ray["dir"] as Vector3) * RAYCAST_MAX_DISTANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = COLLISION_LAYER_DESK

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	return not hit.is_empty()


func _pick_postit_pad_at(screen_pos: Vector2) -> String:
	if _postit_pads.is_empty():
		return ""
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return ""
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return ""

	var ray_origin: Vector3 = ray["origin"] as Vector3
	var ray_end: Vector3 = ray_origin + (ray["dir"] as Vector3) * RAYCAST_MAX_DISTANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = COLLISION_LAYER_POSTIT_PAD

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var collider_variant: Variant = hit.get("collider", null)
	if collider_variant is StaticBody3D and (collider_variant as StaticBody3D).has_meta("postit_color"):
		return str((collider_variant as StaticBody3D).get_meta("postit_color"))
	return ""


func _update_postit_pad_hover(screen_pos: Vector2) -> bool:
	var color: String = ""
	if _book_anim_state.state != BookAnimationState.State.CARRYING:
		color = _pick_postit_pad_at(screen_pos)
	if color == _hovered_postit_color:
		return not color.is_empty()

	_clear_hover_highlight(false)
	if color.is_empty():
		return false

	_hovered_postit_color = color
	_set_postit_pad_lifted(color, true)
	if _hud != null:
		var color_name: String = _localized_postit_color_name(color)
		var detail: String = Localization.t(
			"status.postit_hover_open" if _book_anim_state.is_open_on_desk() else "status.postit_hover_idle",
			{"color": color_name}
		)
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), detail)
		_hud.set_interaction_hint(Localization.t("status.hint_postit_pad"))
	return true


func _set_postit_pad_lifted(color: String, lifted: bool) -> void:
	var pad_variant: Variant = _postit_pads.get(color, null)
	if not (pad_variant is StaticBody3D) or not is_instance_valid(pad_variant):
		return
	var pad: StaticBody3D = pad_variant as StaticBody3D
	var base_y: float = float(pad.get_meta("base_y", pad.position.y))
	pad.position.y = base_y + (POSTIT_PAD_HOVER_LIFT_Y if lifted else 0.0)
	_sync_desk_small_analytical_shadows()


func _activate_postit_pad(color: String) -> void:
	var color_name: String = _localized_postit_color_name(color)
	if _book_anim_state.state != BookAnimationState.State.OPEN_ON_DESK:
		if _hud != null:
			_hud.set_status(
				_origin_label,
				_active_shelves.size(),
				_count_active_items(),
				Localization.t("status.postit_need_book", {"color": color_name})
			)
		return

	pending_postit_color = PostitQuery.normalize_color(color)
	if _audio_player != null:
		_audio_player.play_ui_click()
	_open_current_book_in_reader_2d()


func _restore_idle_status() -> void:
	if _hud == null:
		return
	var detail: String = Localization.t("status.idle")
	if _book_anim_state.is_open_on_desk():
		var pos_text: String = "%d / %d" % [_book_anim_state.item_index + 1, _book_anim_state.item_count]
		detail = Localization.t("status.desk_book_open_pos", {"pos": pos_text})
	elif _book_anim_state.state == BookAnimationState.State.CARRYING and _carried_book_group != null:
		detail = Localization.t("status.carrying_book", {"title": _carried_book_group.title})
	_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), detail)


func _build_postit_context() -> Dictionary:
	var postit_sources: Dictionary = {}
	var page_locators: Dictionary = {}
	var seen_pages: Dictionary = {}
	if _snapshot != null:
		for anchor: AnchorRecord in _snapshot.anchors:
			if anchor == null:
				continue
			var src_id: String = anchor.source_id.strip_edges()
			if src_id.is_empty():
				continue
			if PostitQuery.is_postit(anchor):
				postit_sources[src_id] = true
				continue
			var loc: String = anchor.locator.strip_edges()
			var page_key: String = "%s\n%s" % [src_id, loc]
			if loc.is_empty() or seen_pages.has(page_key):
				continue
			seen_pages[page_key] = true
			if not page_locators.has(src_id):
				var fresh_list: Array[String] = []
				page_locators[src_id] = fresh_list
			(page_locators[src_id] as Array[String]).append(loc)
	return {
		"postit_sources": postit_sources,
		"page_locators": page_locators,
	}


func _refresh_shelf_postit_tabs(shelf: ShelfBlock, context: Dictionary) -> void:
	if shelf == null or not is_instance_valid(shelf):
		return
	var postit_sources: Dictionary = context.get("postit_sources", {}) as Dictionary
	var page_locators: Dictionary = context.get("page_locators", {}) as Dictionary
	var tabs_by_index: Dictionary = {}
	for book_idx: int in range(shelf.get_book_count()):
		var tabs: Array[Dictionary] = []
		var group: ShelfBookGroup = shelf.get_book_group(book_idx)
		if group != null:
			var source_key: String = group.source_id.strip_edges()
			if postit_sources.has(source_key) and page_locators.has(source_key):
				tabs = PostitQuery.build_shelf_tabs(
					_snapshot,
					source_key,
					page_locators[source_key] as Array[String],
					ShelfBlock.MAX_BOOK_POSTIT_TABS
				)
		tabs_by_index[book_idx] = tabs
	shelf.refresh_shelf_postit_tabs_batch(tabs_by_index)


func _refresh_all_shelf_postit_tabs() -> void:
	if _active_shelves.is_empty():
		return
	var context: Dictionary = _build_postit_context()
	for shelf: ShelfBlock in _active_shelves:
		_refresh_shelf_postit_tabs(shelf, context)


func _refresh_desk_postits(update_nodes: bool = true) -> Array[Dictionary]:
	if _desk_book_rig == null:
		return []
	var book_visible: bool = (
		_book_anim_state.state == BookAnimationState.State.OPENING
		or _book_anim_state.is_open_on_desk()
		or _book_anim_state.state == BookAnimationState.State.READER_2D
	)
	if not book_visible or _snapshot == null or _carried_projection == null or _carried_projection.items.is_empty():
		if update_nodes:
			_desk_book_rig.clear_postits()
		return []

	var page_locators: Array[String] = []
	for page_item: ShelfItem in _carried_projection.items:
		page_locators.append(page_item.locator if page_item != null else "")
	var page_index: int = clampi(_book_anim_state.item_index, 0, page_locators.size() - 1)
	var projection: Dictionary = PostitQuery.build_desk_projection(
		_snapshot,
		_book_anim_state.source_id,
		page_index,
		page_locators,
		PostitQuery.DEFAULT_MAX_DESK_TABS_PER_SIDE
	)
	projection["current_page_index"] = page_index
	projection["total_pages"] = page_locators.size()
	var current_page_postits: Array[Dictionary] = []
	var raw_postits: Variant = projection.get("current_page_postits", [])
	if raw_postits is Array:
		for raw_postit: Variant in (raw_postits as Array):
			if raw_postit is Dictionary:
				current_page_postits.append(raw_postit as Dictionary)
	if update_nodes:
		_desk_book_rig.set_desk_postits(projection)
	return current_page_postits


func _get_pick_ray(screen_pos: Vector2) -> Dictionary:
	if _hover_ray_override_active:
		return {
			"valid": true,
			"origin": _hover_ray_override_origin,
			"dir": _hover_ray_override_dir,
		}
	if _camera != null and _camera.is_inside_tree():
		return {
			"valid": true,
			"origin": _camera.project_ray_origin(screen_pos),
			"dir": _camera.project_ray_normal(screen_pos),
		}
	return {"valid": false}


func update_hover_for_world_ray(ray_origin: Vector3, ray_dir: Vector3) -> void:
	_hover_ray_override_active = true
	_hover_ray_override_origin = ray_origin
	_hover_ray_override_dir = ray_dir.normalized() if ray_dir.length_squared() > 0.000001 else Vector3.FORWARD
	_update_hover_at(Vector2.ZERO)
	_hover_ray_override_active = false


func try_primary_interact_for_world_ray(ray_origin: Vector3, ray_dir: Vector3) -> bool:
	_hover_ray_override_active = true
	_hover_ray_override_origin = ray_origin
	_hover_ray_override_dir = ray_dir.normalized() if ray_dir.length_squared() > 0.000001 else Vector3.FORWARD
	var handled: bool = _try_primary_interact(Vector2.ZERO)
	_hover_ray_override_active = false
	return handled


func _raycast_active_shelf(ray_origin: Vector3, ray_dir: Vector3) -> ShelfBlock:
	_last_shelf_ray_hit_dist = RAYCAST_MAX_DISTANCE + 1.0
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		if _hover_ray_override_active:
			var best_shelf: ShelfBlock = null
			var best_dist: float = RAYCAST_MAX_DISTANCE + 1.0
			for candidate: ShelfBlock in _active_shelves:
				if not is_instance_valid(candidate) or candidate.is_rising():
					continue
				var book_pick: Dictionary = candidate.pick_book_world(ray_origin, ray_dir, minf(RAYCAST_MAX_DISTANCE, best_dist))
				if bool(book_pick.get("hit", false)):
					var d: float = float(book_pick.get("distance", RAYCAST_MAX_DISTANCE + 1.0))
					if d < best_dist:
						best_dist = d
						best_shelf = candidate
			if best_shelf != null:
				_last_shelf_ray_hit_dist = best_dist
			return best_shelf
		return null

	var ray_end: Vector3 = ray_origin + ray_dir * RAYCAST_MAX_DISTANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = ShelfBlock.COLLISION_LAYER_SHELF

	var shelf_hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if shelf_hit.is_empty():
		return null
	var collider_variant: Variant = shelf_hit.get("collider", null)
	if not (collider_variant is Node):
		return null
	var parent_node: Node = (collider_variant as Node).get_parent()
	if parent_node is ShelfBlock:
		var candidate_shelf: ShelfBlock = parent_node as ShelfBlock
		if is_instance_valid(candidate_shelf) and _active_shelves.has(candidate_shelf):
			var hit_pos: Vector3 = shelf_hit.get("position", ray_end) as Vector3
			_last_shelf_ray_hit_dist = ray_origin.distance_to(hit_pos)
			return candidate_shelf
	return null


func _pick_book_and_shelf_at(screen_pos: Vector2) -> Dictionary:
	if _active_shelves.is_empty():
		return {"book_hit": {}, "shelf": null}
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return {"book_hit": {}, "shelf": null}

	var ray_origin: Vector3 = ray["origin"] as Vector3
	var ray_dir: Vector3 = ray["dir"] as Vector3

	# 1. Livros caídos no chão podem ficar fora da ShelfHitbox.
	var best_fallen_shelf: ShelfBlock = null
	var best_fallen_index: int = -1
	var best_fallen_dist: float = RAYCAST_MAX_DISTANCE + 1.0
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf) or shelf.is_rising():
			continue
		var fallen_hit: Dictionary = shelf.pick_fallen_book_world(
			ray_origin,
			ray_dir,
			minf(RAYCAST_MAX_DISTANCE, best_fallen_dist)
		)
		if bool(fallen_hit.get("hit", false)):
			var hit_dist: float = float(fallen_hit.get("distance", RAYCAST_MAX_DISTANCE + 1.0))
			if hit_dist < best_fallen_dist:
				best_fallen_dist = hit_dist
				best_fallen_shelf = shelf
				best_fallen_index = int(fallen_hit.get("item_index", -1))

	# 2. Raycast de física único em COLLISION_LAYER_SHELF (compartilhado entre livro e estante).
	var hit_shelf: ShelfBlock = _raycast_active_shelf(ray_origin, ray_dir)
	var shelf_hit_dist: float = _last_shelf_ray_hit_dist

	if best_fallen_shelf != null and best_fallen_dist <= shelf_hit_dist:
		var fallen_group: ShelfBookGroup = best_fallen_shelf.get_book_group(best_fallen_index)
		var fallen_item: ShelfItem = best_fallen_shelf.get_book_item(best_fallen_index)
		if fallen_group != null and fallen_item != null:
			return {
				"book_hit": {
					"shelf": best_fallen_shelf,
					"item_index": best_fallen_index,
					"item": fallen_item,
					"group": fallen_group,
				},
				"shelf": hit_shelf,
			}

	if hit_shelf == null:
		return {"book_hit": {}, "shelf": null}

	var book_pick: Dictionary = hit_shelf.pick_book_world(
		ray_origin,
		ray_dir,
		RAYCAST_MAX_DISTANCE
	)
	if not bool(book_pick.get("hit", false)):
		return {"book_hit": {}, "shelf": hit_shelf}

	var book_index: int = int(book_pick.get("item_index", -1))
	var group: ShelfBookGroup = hit_shelf.get_book_group(book_index)
	var preview_item: ShelfItem = hit_shelf.get_book_item(book_index)
	if group == null or preview_item == null:
		return {"book_hit": {}, "shelf": hit_shelf}

	return {
		"book_hit": {
			"shelf": hit_shelf,
			"item_index": book_index,
			"item": preview_item,
			"group": group,
		},
		"shelf": hit_shelf,
	}


func _pick_book_at(screen_pos: Vector2) -> Dictionary:
	return _pick_book_and_shelf_at(screen_pos)["book_hit"] as Dictionary


func _pick_shelf_at(screen_pos: Vector2) -> ShelfBlock:
	if _camera == null or _active_shelves.is_empty():
		return null
	return _raycast_active_shelf(
		_camera.project_ray_origin(screen_pos),
		_camera.project_ray_normal(screen_pos)
	)


func _update_hover_at(screen_pos: Vector2) -> void:
	if _in_menger_noclip:
		var sector_info: Dictionary = _menger_expedition.evaluate_sector(_menger_expedition.sector)
		var is_anchor: bool = bool(sector_info.get("is_anchor", false))
		var has_relic: bool = bool(sector_info.get("has_relic", false))
		var targeting_note: bool = is_anchor and _is_player_targeting_menger_pedestal_note(screen_pos)
		if targeting_note:
			_hovered_menger_beacon = false
			_hovered_menger_relic_niche = false
			if _hud != null:
				_hud.set_interaction_hint(Localization.t("menger.prompt.read_pedestal_note"))
			return
		var targeting_beacon: bool = is_anchor and _is_player_targeting_menger_beacon(screen_pos)
		var targeting_relic: bool = has_relic and _is_player_targeting_menger_relic_niche(screen_pos)
		_hovered_menger_beacon = targeting_beacon
		_hovered_menger_relic_niche = targeting_relic
		if _hud != null:
			if targeting_beacon:
				if not _menger_expedition.carried_relic_ids.is_empty():
					_hud.set_interaction_hint(Localization.t("menger.prompt.extract"))
				else:
					_hud.set_interaction_hint(Localization.t("status.hint_menger_return"))
			elif targeting_relic:
				_hud.set_interaction_hint(Localization.t("menger.prompt.collect_relic"))
			else:
				_hud.set_interaction_hint("")
		return

	if _book_anim_state.is_animating():
		return

	if _is_modal_open():
		if _hovered_book_shelf != null or _hovered_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(true)
		return

	if _update_postit_pad_hover(screen_pos):
		return

	if _pick_lamp_at(screen_pos):
		if not _hovered_lamp or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_lamp = true
		if _hud != null:
			_hud.set_interaction_hint(Localization.t("status.hint_lamp_off" if _lamp_on else "status.hint_lamp_on"))
		return

	if _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK and _desk_book_rig != null:
		var open_ray: Dictionary = _get_pick_ray(screen_pos)
		if bool(open_ray.get("valid", false)):
			var open_origin: Vector3 = open_ray["origin"] as Vector3
			var open_dir: Vector3 = open_ray["dir"] as Vector3
			var open_hit: Dictionary = _desk_book_rig.pick_open_book_world(open_origin, open_dir, RAYCAST_MAX_DISTANCE)
			if bool(open_hit.get("hit", false)):
				if not _hovered_desk or _hovered_book_shelf != null or _hovered_shelf != null or _preview_showing_shelf_hover:
					_clear_hover_highlight(false)
					_hovered_desk = true
					_set_desk_top_highlight(true)
				var zone: String = str(open_hit.get("zone", ""))
				if _hud != null:
					if zone == "postit_tab":
						_hud.set_interaction_hint(Localization.t("status.hint_postit_tab"))
					elif zone == "left_page":
						_hud.set_interaction_hint(Localization.t("status.hint_prev_page"))
					elif zone == "right_page":
						_hud.set_interaction_hint(Localization.t("status.hint_next_page"))
					else:
						_hud.set_interaction_hint(Localization.t("status.hint_open_reader_2d"))
				return

	if _book_anim_state.state != BookAnimationState.State.CARRYING and not _recent_books_craft_entries.is_empty():
		var rec_ray: Dictionary = _get_pick_ray(screen_pos)
		if bool(rec_ray.get("valid", false)):
			var rec_origin: Vector3 = rec_ray["origin"] as Vector3
			var rec_dir: Vector3 = rec_ray["dir"] as Vector3
			var rec_hit: Dictionary = _pick_recent_book_world(rec_origin, rec_dir, RAYCAST_MAX_DISTANCE)
			if bool(rec_hit.get("hit", false)):
				var rec_idx: int = int(rec_hit.get("index", -1))
				if not _hovered_recent_book or _hovered_recent_book_index != rec_idx or _hovered_book_shelf != null or _preview_showing_shelf_hover:
					_clear_hover_highlight(false)
					_hovered_recent_book = true
					_set_recent_book_craft_hover(rec_idx)
					if _hud != null:
						_hud.set_interaction_hint(Localization.t("status.hint_recent_book"))
				return

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_apocrypha_drop_at(screen_pos):
		if not _hovered_apocrypha_drop or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_apocrypha_drop = true
		if _hud != null:
			_hud.set_interaction_hint(Localization.t("status.hint_apocrypha_pickup"))
		return

	if _book_anim_state.state != BookAnimationState.State.CARRYING:
		var desk_relic_slot: String = _pick_menger_desk_relic_at(screen_pos)
		if not desk_relic_slot.is_empty():
			if _hovered_desk_relic_id != desk_relic_slot or _hovered_book_shelf != null or _preview_showing_shelf_hover:
				_clear_hover_highlight(false)
				_hovered_desk_relic_id = desk_relic_slot
				if _hud != null:
					_hud.set_interaction_hint(_get_menger_desk_relic_hint(desk_relic_slot))
			return

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_desk_clock_at(screen_pos):
		if not _hovered_desk_clock or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_desk_clock = true
		if _hud != null:
			var is_open: bool = _desk_clock_rig != null and _desk_clock_rig.is_scroll_open()
			_hud.set_interaction_hint(Localization.t("status.hint_clock_close" if is_open else "status.hint_clock_open"))
		return

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_mode_switch_at(screen_pos):
		if not _hovered_mode_switch or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_mode_switch = true
		if _hud != null:
			_hud.set_interaction_hint(Localization.t("status.hint_mode_switch_text" if is_desk_3d_image_mode() else "status.hint_mode_switch_image"))
		return

	if _book_anim_state.state != BookAnimationState.State.CARRYING and _pick_lectern_at(screen_pos):
		if not _hovered_lectern or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_lectern = true
		if _hud != null:
			_hud.set_interaction_hint(Localization.t("status.hint_lectern_retract" if _lectern_pulled else "status.hint_lectern_pull"))
		return

	var desk_interactive: bool = (
		_book_anim_state.state == BookAnimationState.State.CARRYING
		or _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
	)
	if desk_interactive and _pick_desk_at(screen_pos):
		if not _hovered_desk or _hovered_book_shelf != null or _preview_showing_shelf_hover:
			_clear_hover_highlight(false)
			_hovered_desk = true
			_set_desk_top_highlight(true)
		if _hud != null:
			if _book_anim_state.state == BookAnimationState.State.CARRYING:
				_hud.set_interaction_hint(Localization.t("status.hint_place_book"))
			else:
				_hud.set_interaction_hint(Localization.t("status.hint_turn_or_reader"))
		return

	var book_and_shelf: Dictionary = _pick_book_and_shelf_at(screen_pos)
	var book_hit: Dictionary = book_and_shelf["book_hit"] as Dictionary
	if not book_hit.is_empty():
		var hit_shelf: ShelfBlock = book_hit["shelf"] as ShelfBlock
		if hit_shelf != null and is_instance_valid(hit_shelf) and hit_shelf.is_distant_or_elevated():
			if hit_shelf == _hovered_shelf and _hovered_book_shelf == null and not _preview_showing_shelf_hover:
				return
			_clear_hover_highlight(false)
			_hovered_shelf = hit_shelf
			_hovered_shelf.set_highlighted(true)
			if _hud != null:
				_hud.set_interaction_hint(Localization.t("status.hint_summon_shelf"))
			return
		var hit_index: int = int(book_hit["item_index"])
		var hit_item: ShelfItem = book_hit["item"] as ShelfItem

		if hit_shelf == _hovered_book_shelf and hit_index == _hovered_book_index and _preview_showing_shelf_hover:
			return

		_clear_hover_highlight(false)
		_hovered_book_shelf = hit_shelf
		_hovered_book_index = hit_index
		_hovered_book_shelf.set_book_highlighted(hit_index, true)
		if _hud != null:
			_hud.set_interaction_hint(Localization.t("status.hint_pick_book"))
		if _preview_panel != null:
			_preview_showing_shelf_hover = true
			_preview_panel.show_preview(hit_item, hit_index, hit_shelf.get_book_count())
		return

	var shelf_hit: ShelfBlock = book_and_shelf["shelf"] as ShelfBlock
	if (
		shelf_hit == _hovered_shelf
		and _hovered_book_shelf == null
		and not _preview_showing_shelf_hover
		and not _hovered_desk
		and not _hovered_recent_book
		and not _hovered_lamp
		and not _hovered_lectern
		and not _hovered_desk_clock
		and not _hovered_mode_switch
		and not _hovered_apocrypha_drop
		and _hovered_desk_relic_id.is_empty()
		and _hovered_postit_color.is_empty()
	):
		return

	_clear_hover_highlight(false)
	if shelf_hit != null and is_instance_valid(shelf_hit):
		_hovered_shelf = shelf_hit
		_hovered_shelf.set_highlighted(true)
		if _hud != null:
			if shelf_hit.is_distant_or_elevated():
				_hud.set_interaction_hint(Localization.t("status.hint_summon_shelf"))
			else:
				_hud.set_interaction_hint(Localization.t("status.hint_open_shelf"))
	elif _hud != null:
		_hud.set_interaction_hint("")


func _clear_hover_highlight(force_hide_preview: bool = false) -> void:
	var was_shelf_preview: bool = _preview_showing_shelf_hover
	_preview_showing_shelf_hover = false

	if _hovered_book_shelf != null and is_instance_valid(_hovered_book_shelf):
		_hovered_book_shelf.clear_book_highlights()
	_hovered_book_shelf = null
	_hovered_book_index = -1

	if _hovered_shelf != null and is_instance_valid(_hovered_shelf):
		_hovered_shelf.set_highlighted(false)
	_hovered_shelf = null

	if _hovered_desk:
		_hovered_desk = false
		_set_desk_top_highlight(false)

	_hovered_lamp = false
	_hovered_lectern = false
	_hovered_desk_clock = false
	_hovered_mode_switch = false
	_hovered_recent_book = false
	_set_recent_book_craft_hover(-1)
	_hovered_apocrypha_drop = false
	_hovered_desk_relic_id = ""
	_hovered_menger_relic_niche = false

	if not _hovered_postit_color.is_empty():
		_set_postit_pad_lifted(_hovered_postit_color, false)
		_hovered_postit_color = ""
		_restore_idle_status()

	if _hud != null:
		_hud.set_interaction_hint("")

	if _preview_panel != null and (force_hide_preview or was_shelf_preview or not _book_anim_state.is_open_on_desk()):
		_preview_panel.hide_preview(false)


func summon_shelf_to_front(shelf_index: int, animated: bool = true) -> bool:
	if shelf_index < 0 or shelf_index >= _active_shelves.size():
		return false
	var target_shelf: ShelfBlock = _active_shelves[shelf_index]
	if target_shelf == null or not is_instance_valid(target_shelf):
		return false

	var slots: Array[Dictionary] = []
	for i: int in range(_active_shelves.size()):
		var sh: ShelfBlock = _active_shelves[i]
		if sh != null and is_instance_valid(sh):
			slots.append(sh.get_slot_descriptor())
		else:
			slots.append({})

	var cam_pos: Vector3 = PLAYER_START_POS + Vector3(0.0, PLAYER_EYE_HEIGHT, 0.0)
	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
	if _camera != null and _camera.is_inside_tree():
		cam_pos = _camera.global_position
		cam_fwd = -_camera.global_transform.basis.z

	var plan: Dictionary = TaygetaArchitecture.compute_summon_swap_plan(
		slots,
		shelf_index,
		cam_pos,
		cam_fwd
	)
	if not bool(plan.get("valid", false)):
		return false

	var front_index: int = int(plan.get("front_index", -1))
	if front_index < 0 or front_index >= _active_shelves.size():
		return false
	var front_shelf: ShelfBlock = _active_shelves[front_index]
	if front_shelf == null or not is_instance_valid(front_shelf):
		return false

	var target_new_slot: Dictionary = plan["target_new_slot"] as Dictionary
	var front_new_slot: Dictionary = plan["front_new_slot"] as Dictionary

	if _book_anim_state.has_active_book() and (_carried_shelf == target_shelf or _carried_shelf == front_shelf):
		_cancel_book_interaction(true)
	if target_shelf == _dread_mutated_shelf or front_shelf == _dread_mutated_shelf:
		_clear_shelf_misalignment_mutation(false)
	_clear_hover_highlight(true)

	target_shelf.reposition_to_slot(target_new_slot, animated)
	front_shelf.reposition_to_slot(front_new_slot, animated)
	_rebuild_shelf_shadows_multimesh()

	_pulse_dust_turbulence(0.70)
	if _audio_player != null:
		var rumble_pos: Vector3 = target_new_slot.get("position", target_shelf.position) as Vector3
		_audio_player.play_shelf_rumble_3d(rumble_pos, true)
	if _hud != null:
		var title: String = target_shelf.projection.title if target_shelf.projection != null else Localization.t("shelf.default_title")
		_hud.set_status(
			_origin_label,
			_active_shelves.size(),
			_count_active_items(),
			Localization.t("status.shelf_summoned", {"title": title})
		)
	return true


func _compute_slot_descriptors_for_projections(projections: Array[ShelfProjection]) -> Array[Dictionary]:
	var user_count: int = 0
	for proj: ShelfProjection in projections:
		if proj != null and proj.query_kind != "apocrypha":
			user_count += 1
	var user_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(
		user_count,
		_current_architecture_tier_info,
		LAYOUT_SEED
	)
	var descriptors: Array[Dictionary] = []
	var user_cursor: int = 0
	for proj: ShelfProjection in projections:
		if proj != null and proj.query_kind == "apocrypha":
			descriptors.append(_resolve_apocrypha_slot_descriptor(proj))
		else:
			if user_cursor < user_slots.size():
				descriptors.append(user_slots[user_cursor])
			else:
				descriptors.append({})
			user_cursor += 1
	return descriptors


func _resync_raised_shelf_slots_for_architecture() -> void:
	_clear_shelf_misalignment_mutation(false)
	var user_count: int = 0
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and (shelf.projection == null or shelf.projection.query_kind != "apocrypha"):
			user_count += 1
	for i: int in range(_shelf_cascade_next_index, _shelf_cascade_projections.size()):
		var q_proj: ShelfProjection = _shelf_cascade_projections[i]
		if q_proj != null and q_proj.query_kind != "apocrypha":
			user_count += 1

	var user_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(
		user_count,
		_current_architecture_tier_info,
		LAYOUT_SEED
	)
	_clear_hover_highlight(false)

	var user_cursor: int = 0
	for shelf: ShelfBlock in _active_shelves:
		if not is_instance_valid(shelf):
			continue
		var new_slot: Dictionary
		if shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			new_slot = _resolve_apocrypha_slot_descriptor(shelf.projection)
		else:
			new_slot = user_slots[user_cursor] if user_cursor < user_slots.size() else {}
			user_cursor += 1
		if new_slot.is_empty():
			continue
		var fallback_xf: Transform3D = new_slot.get("transform", Transform3D.IDENTITY) as Transform3D
		var target_pos: Vector3 = new_slot.get("position", fallback_xf.origin) as Vector3
		var target_y: float = float(new_slot.get("target_y", new_slot.get("elevation_y", target_pos.y)))
		var full_target_pos: Vector3 = Vector3(target_pos.x, target_y, target_pos.z)
		var target_yaw: float = float(new_slot.get("yaw", fallback_xf.basis.get_euler().y))
		if shelf.position.is_equal_approx(full_target_pos) and is_equal_approx(shelf.rotation.y, target_yaw) and not shelf.is_rising():
			shelf.set_slot_descriptor(new_slot)
		else:
			shelf.reposition_to_slot(new_slot, false)

	if _book_anim_state.has_active_book() and _carried_shelf != null and is_instance_valid(_carried_shelf) and _carried_shelf.is_distant_or_elevated():
		_cancel_book_interaction(true)

	for i: int in range(_shelf_cascade_next_index, _shelf_cascade_projections.size()):
		var q_proj: ShelfProjection = _shelf_cascade_projections[i]
		var q_slot: Dictionary
		if q_proj != null and q_proj.query_kind == "apocrypha":
			q_slot = _resolve_apocrypha_slot_descriptor(q_proj)
		else:
			q_slot = user_slots[user_cursor] if user_cursor < user_slots.size() else {}
			user_cursor += 1
		if i < _shelf_cascade_slot_descriptors.size():
			_shelf_cascade_slot_descriptors[i] = q_slot
		if i < _shelf_cascade_slots.size() and q_slot.has("transform"):
			_shelf_cascade_slots[i] = q_slot["transform"] as Transform3D
	_rebuild_shelf_shadows_multimesh()


func _present_projections(projections: Array[ShelfProjection], detail: String) -> void:
	_retire_active_shelves(projections.is_empty())

	_shelf_cascade_projections = projections.duplicate()
	_shelf_cascade_slot_descriptors = _compute_slot_descriptors_for_projections(projections)
	_shelf_cascade_slots.clear()
	for slot_desc: Dictionary in _shelf_cascade_slot_descriptors:
		_shelf_cascade_slots.append(slot_desc["transform"] as Transform3D)
	if not projections.is_empty() and _taygeta_rig != null:
		_taygeta_rig.set_emerged(true, true)
	_shelf_cascade_context = _build_postit_context()
	_shelf_cascade_badge_flags = _build_badge_flags_by_source() if not projections.is_empty() else {}
	if not projections.is_empty() and _spine_label_atlas != null:
		ShelfBlock.preallocate_spine_atlas_for_projections(
			_spine_label_atlas,
			projections,
			_shelf_cascade_badge_flags
		)
		_spine_label_atlas.get_atlas_texture()
	_shelf_cascade_detail = detail
	_shelf_cascade_next_index = 0
	_shelf_cascade_elapsed = 0.0
	_shelf_cascade_active_token = _shelf_cascade_token
	_shelf_cascade_waiting_for_prewarm = (
		not projections.is_empty()
		and _material_factory != null
		and not _material_factory.is_prewarm_ready()
	)
	if _shelf_cascade_waiting_for_prewarm:
		_hud.set_status(_origin_label, 0, 0, Localization.t("status.shelves_preparing"))
	elif projections.is_empty():
		_hud.set_status(_origin_label, 0, 0, detail)
	else:
		_spawn_next_shelf(_shelf_cascade_token)
	_sync_shelves_raised_ui()


func _tick_shelf_cascade(delta: float) -> void:
	if _shelf_cascade_projections.is_empty():
		return
	var token: int = _shelf_cascade_active_token
	if token != _shelf_cascade_token:
		return
	if _shelf_cascade_waiting_for_prewarm:
		if _material_factory == null:
			_shelf_cascade_waiting_for_prewarm = false
		elif not _material_factory.is_prewarm_ready():
			_material_factory.poll_prewarm_step(2)
			return
		_shelf_cascade_waiting_for_prewarm = false
		_shelf_cascade_elapsed = 0.0
		_spawn_next_shelf(token)
		return

	_shelf_cascade_elapsed += delta
	if _shelf_cascade_elapsed >= SHELF_CASCADE_INTERVAL_SEC:
		_shelf_cascade_elapsed = 0.0
		_spawn_next_shelf(token)


func _spawn_next_shelf(token: int) -> void:
	if token != _shelf_cascade_token:
		return
	if _shelf_cascade_next_index < 0 or _shelf_cascade_next_index >= _shelf_cascade_projections.size():
		return
	var projection: ShelfProjection = _shelf_cascade_projections[_shelf_cascade_next_index]
	var slot_desc: Dictionary = (
		_shelf_cascade_slot_descriptors[_shelf_cascade_next_index]
		if _shelf_cascade_next_index < _shelf_cascade_slot_descriptors.size()
		else {}
	)
	var slot: Transform3D = _shelf_cascade_slots[_shelf_cascade_next_index]
	var target_y: float = float(slot_desc.get("target_y", slot.origin.y))
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.set_spine_label_atlas(_spine_label_atlas)
	var is_apocrypha: bool = projection != null and projection.query_kind == "apocrypha"
	var shelf_ordinal: int = 0
	if not is_apocrypha:
		var non_apoc_count: int = 0
		for existing_shelf: ShelfBlock in _active_shelves:
			if is_instance_valid(existing_shelf) and existing_shelf.projection != null and existing_shelf.projection.query_kind != "apocrypha":
				non_apoc_count += 1
		shelf_ordinal = non_apoc_count + 1
	var badge_flags: Dictionary = _shelf_cascade_badge_flags if not _shelf_cascade_badge_flags.is_empty() else _build_badge_flags_by_source()
	shelf.configure(
		projection,
		_material_factory,
		shelf_ordinal,
		badge_flags
	)
	shelf.set_slot_descriptor(slot_desc)
	var hidden_origin: Vector3 = Vector3(slot.origin.x, target_y + shelf.get_hidden_y(), slot.origin.z)
	shelf.transform = Transform3D(slot.basis, hidden_origin)
	_shelves_root.add_child(shelf)
	shelf.rise_to(target_y)
	_active_shelves.append(shelf)
	_mark_hover_dirty()
	_rebuild_shelf_shadows_multimesh()
	_sync_shelves_raised_ui()
	if not _search_highlight_source_ids.is_empty():
		shelf.apply_search_highlight(_search_highlight_source_ids)
	_refresh_shelf_postit_tabs(shelf, _shelf_cascade_context)
	_pulse_dust_turbulence(0.75)
	if _audio_player != null:
		_audio_player.play_shelf_rumble_3d(slot.origin, true)
	_shelf_cascade_next_index += 1
	_hud.set_status(
		_origin_label,
		_active_shelves.size(),
		_count_active_items(),
		_shelf_cascade_detail
	)
	if _shelf_cascade_next_index >= _shelf_cascade_projections.size():
		_shelf_cascade_projections.clear()
		_shelf_cascade_slots.clear()
		_shelf_cascade_slot_descriptors.clear()
		_shelf_cascade_context.clear()
		_shelf_cascade_badge_flags.clear()
		_shelf_cascade_detail = ""
		_shelf_cascade_next_index = 0
		_shelf_cascade_elapsed = 0.0
		_shelf_cascade_waiting_for_prewarm = false


func _retire_active_shelves(submerge_architecture: bool = true) -> void:
	_cancel_shelf_cascade()
	_clear_shelf_misalignment_mutation(false)
	_clear_active_watcher()
	_cancel_book_interaction(false)
	_clear_hover_highlight(true)
	for old_shelf: ShelfBlock in _retiring_shelves:
		if is_instance_valid(old_shelf):
			old_shelf.cancel_and_free_immediately()
	_retiring_shelves.clear()

	if not _active_shelves.is_empty():
		_pulse_dust_turbulence(0.65)
		if _audio_player != null:
			var first_shelf: ShelfBlock = _active_shelves[0]
			var sink_pos: Vector3 = Vector3.ZERO
			if is_instance_valid(first_shelf):
				sink_pos = first_shelf.global_position if first_shelf.is_inside_tree() else first_shelf.position
			_audio_player.play_shelf_rumble_3d(sink_pos, false)

	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			shelf.sink_and_free(0.0)
			_retiring_shelves.append(shelf)
	_active_shelves.clear()
	_mark_hover_dirty()
	_rebuild_shelf_shadows_multimesh()
	if submerge_architecture and _taygeta_rig != null:
		_taygeta_rig.set_emerged(false, true)
	_sync_shelves_raised_ui()


func _cancel_shelf_cascade() -> void:
	_shelf_cascade_token += 1
	_shelf_cascade_projections.clear()
	_shelf_cascade_slots.clear()
	_shelf_cascade_slot_descriptors.clear()
	_shelf_cascade_context.clear()
	_shelf_cascade_badge_flags.clear()
	_shelf_cascade_detail = ""
	_shelf_cascade_next_index = 0
	_shelf_cascade_elapsed = 0.0
	_shelf_cascade_waiting_for_prewarm = false


func _count_active_items() -> int:
	var total: int = 0
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.projection != null:
			total += shelf.projection.items.size()
	return total


func _start_live_page_base_paper_prewarm() -> void:
	if _is_live_page_shutdown():
		return
	if _live_page_base_paper != null and not _live_page_base_paper.is_empty():
		return
	if _live_page_paper_task_id >= 0:
		return
	_live_page_paper_job = {"image": null, "done": false}
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_live_page_paper_worker_task").bind(_live_page_paper_job),
		false,
		"Prewarm_LivePageBasePaper"
	)
	if task_id >= 0:
		_live_page_paper_task_id = task_id
	else:
		_live_page_paper_job = {}


func _live_page_paper_worker_task(job: Dictionary) -> void:
	if _is_live_page_shutdown():
		return
	var paper_img: Image = ProceduralPageComposer.build_paper_base_image(
		LIVE_PAGE_TEX_WIDTH,
		LIVE_PAGE_TEX_HEIGHT
	)
	if _is_live_page_shutdown():
		return
	job["image"] = paper_img
	job["done"] = true


func _try_collect_live_page_base_paper() -> void:
	if _live_page_paper_task_id < 0:
		return
	if not WorkerThreadPool.is_task_completed(_live_page_paper_task_id):
		return
	WorkerThreadPool.wait_for_task_completion(_live_page_paper_task_id)
	_live_page_paper_task_id = -1
	if bool(_live_page_paper_job.get("done", false)):
		var collected: Variant = _live_page_paper_job.get("image", null)
		if collected is Image and not (collected as Image).is_empty():
			_live_page_base_paper = collected as Image
	_live_page_paper_job = {}


func _get_live_page_base_paper() -> Image:
	_try_collect_live_page_base_paper()
	if _live_page_base_paper == null or _live_page_base_paper.is_empty():
		_live_page_base_paper = ProceduralPageComposer.build_paper_base_image(
			LIVE_PAGE_TEX_WIDTH,
			LIVE_PAGE_TEX_HEIGHT
		)
	return _live_page_base_paper


func _get_live_page_base_paper_snapshot() -> Image:
	_try_collect_live_page_base_paper()
	if _live_page_base_paper != null and not _live_page_base_paper.is_empty():
		return _live_page_base_paper.duplicate() as Image
	return null


func _get_live_page_generation() -> int:
	if _live_page_mutex is Mutex:
		_live_page_mutex.lock()
		var gen: int = _live_page_generation
		_live_page_mutex.unlock()
		return gen
	return _live_page_generation


func _is_live_page_shutdown() -> bool:
	if _live_page_mutex is Mutex:
		_live_page_mutex.lock()
		var shutting_down: bool = _live_page_shutdown
		_live_page_mutex.unlock()
		return shutting_down
	return _live_page_shutdown


func _is_live_page_job_cancelled(job_generation: int) -> bool:
	if _live_page_mutex is Mutex:
		_live_page_mutex.lock()
		var cancelled: bool = _live_page_shutdown or job_generation != _live_page_generation
		_live_page_mutex.unlock()
		return cancelled
	return _live_page_shutdown or job_generation != _live_page_generation


func _invalidate_live_page_generation(
	clear_material_cache: bool = false,
	clear_media_cache: bool = false
) -> void:
	if _live_page_mutex is Mutex:
		_live_page_mutex.lock()
		_live_page_generation += 1
		_live_page_mutex.unlock()
	else:
		_live_page_generation += 1
	_live_page_upload_queue.clear()
	_live_page_in_flight_keys.clear()
	_live_page_applied_left_key = ""
	_live_page_applied_right_key = ""
	if clear_material_cache:
		_clear_live_page_cache()
	elif clear_media_cache:
		_clear_live_page_media_cache()


func _shutdown_live_page_workers() -> void:
	if _live_page_mutex is Mutex:
		_live_page_mutex.lock()
		_live_page_shutdown = true
		_live_page_generation += 1
		_live_page_mutex.unlock()
	else:
		_live_page_shutdown = true
		_live_page_generation += 1

	if _live_page_paper_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_live_page_paper_task_id)
		_live_page_paper_task_id = -1
	_live_page_paper_job = {}

	for task_entry: Dictionary in _live_page_tasks:
		var task_id: int = int(task_entry.get("task_id", -1))
		if task_id >= 0:
			WorkerThreadPool.wait_for_task_completion(task_id)
	_live_page_tasks.clear()
	_live_page_in_flight_keys.clear()
	_live_page_upload_queue.clear()
	_live_page_applied_left_key = ""
	_live_page_applied_right_key = ""
	_clear_live_page_media_cache()


func _get_cached_live_page_material(cache_key: String) -> StandardMaterial3D:
	if not _live_page_material_cache.has(cache_key):
		return null
	var idx: int = _live_page_cache_order.find(cache_key)
	if idx != -1:
		_live_page_cache_order.remove_at(idx)
	_live_page_cache_order.append(cache_key)
	return _live_page_material_cache[cache_key] as StandardMaterial3D


func _put_cached_live_page_material(cache_key: String, mat: StandardMaterial3D) -> void:
	if cache_key.is_empty() or mat == null:
		return
	if _live_page_material_cache.has(cache_key):
		_live_page_material_cache[cache_key] = mat
		var existing_idx: int = _live_page_cache_order.find(cache_key)
		if existing_idx != -1:
			_live_page_cache_order.remove_at(existing_idx)
		_live_page_cache_order.append(cache_key)
		return
	while _live_page_cache_order.size() >= MAX_LIVE_PAGE_CACHE:
		var oldest_key: String = _live_page_cache_order[0]
		_live_page_cache_order.remove_at(0)
		_live_page_material_cache.erase(oldest_key)
	_live_page_material_cache[cache_key] = mat
	_live_page_cache_order.append(cache_key)


func _clear_live_page_cache() -> void:
	_live_page_material_cache.clear()
	_live_page_cache_order.clear()
	_live_page_applied_left_key = ""
	_live_page_applied_right_key = ""
	_clear_live_page_media_cache()


func _make_live_page_media_key(item: ShelfItem, prefer_image: bool = false) -> String:
	if item == null or item.source == null:
		return ""
	var suffix: String = ":img" if prefer_image else ":txt"
	return "%s|%s|%s%s" % [
		item.source.id,
		item.source.path.strip_edges(),
		item.locator.strip_edges(),
		suffix,
	]


func _put_live_page_media_cache(media_key: String, result: MediaLoadResult) -> void:
	if media_key.is_empty() or result == null or not result.ok:
		return
	if _live_page_media_cache.has(media_key):
		_live_page_media_cache[media_key] = result
		var existing_idx: int = _live_page_media_cache_order.find(media_key)
		if existing_idx != -1:
			_live_page_media_cache_order.remove_at(existing_idx)
		_live_page_media_cache_order.append(media_key)
		return
	while _live_page_media_cache_order.size() >= MAX_LIVE_PAGE_MEDIA_CACHE:
		var oldest_key: String = _live_page_media_cache_order[0]
		_live_page_media_cache_order.remove_at(0)
		_live_page_media_cache.erase(oldest_key)
	_live_page_media_cache[media_key] = result
	_live_page_media_cache_order.append(media_key)


func _clear_live_page_media_cache() -> void:
	_live_page_media_cache.clear()
	_live_page_media_cache_order.clear()


func _item_requires_sidecar(item: ShelfItem) -> bool:
	if item == null or item.source == null:
		return false
	var src_type: String = item.source.type.strip_edges().to_lower()
	if src_type == "pdf_doc" or src_type == "docx_doc" or src_type == "xlsx_doc" or src_type == "pptx_doc":
		return true
	var raw_path: String = item.source.path.strip_edges()
	var ext: String = raw_path.get_extension().to_lower()
	if OnDemandMediaLoader.SIDECAR_EXTENSIONS.has(ext):
		return true
	var clean_loc: String = item.locator.strip_edges()
	if clean_loc.begins_with("file:"):
		var hash_idx: int = clean_loc.rfind("#")
		if hash_idx != -1:
			var fragment: String = clean_loc.substr(hash_idx + 1).strip_edges()
			if (
				fragment.begins_with("page=")
				or fragment.begins_with("section=")
				or fragment.begins_with("sheet=")
				or fragment.begins_with("slide=")
			):
				return true
	return false


func _lookup_cached_media_result(item: ShelfItem, prefer_image: bool = false) -> MediaLoadResult:
	if item == null or item.source == null:
		return null
	if _media_loader != null:
		var reader_cached: MediaLoadResult = _media_loader.peek_cached(
			item.source,
			item.locator,
			prefer_image,
			true,
			SidecarRunner.DEFAULT_RENDER_MAX_SIDE
		)
		if reader_cached != null:
			return reader_cached
		var live_cached: MediaLoadResult = _media_loader.peek_cached(
			item.source,
			item.locator,
			prefer_image,
			true,
			LIVE_PAGE_MEDIA_MAX_SIDE
		)
		if live_cached != null:
			return live_cached
	var mode_key: String = _make_live_page_media_key(item, prefer_image)
	if _live_page_media_cache.has(mode_key):
		var media_idx: int = _live_page_media_cache_order.find(mode_key)
		if media_idx != -1:
			_live_page_media_cache_order.remove_at(media_idx)
		_live_page_media_cache_order.append(mode_key)
		return _live_page_media_cache[mode_key] as MediaLoadResult
	return null


func _make_live_page_keys(item: ShelfItem, item_index: int, side: String, prefer_image: bool = false) -> Dictionary:
	var anchor_id: String = item.anchor.id if item.anchor != null else ""
	var mode_tag: String = "img" if prefer_image else "txt"
	var prefix: String = "page|%s|%d|%s|%s|%s|%s" % [
		item.source_id,
		item_index,
		anchor_id,
		item.locator,
		side,
		mode_tag,
	]
	return {
		"full_key": prefix + "|full",
		"meta_key": prefix + "|meta",
	}


func _make_flyleaf_key(
	book_title: String,
	subtitle: String,
	total_pages: int,
	source_id: String
) -> String:
	return "flyleaf|%s|%s|%s|%d" % [
		source_id,
		book_title,
		subtitle,
		total_pages,
	]


func _make_endleaf_key(
	book_title: String,
	total_pages: int,
	source_id: String
) -> String:
	return "endleaf|%s|%s|%d" % [
		source_id,
		book_title,
		total_pages,
	]


func _promote_or_find_upload_queue(cache_key: String, current_gen: int, high_priority: bool) -> bool:
	for idx: int in range(_live_page_upload_queue.size()):
		var entry: Dictionary = _live_page_upload_queue[idx]
		if str(entry.get("cache_key", "")) == cache_key and int(entry.get("generation", -1)) == current_gen:
			if high_priority and idx > 0:
				entry["high_priority"] = true
				_live_page_upload_queue.remove_at(idx)
				_live_page_upload_queue.push_front(entry)
			return true
	return false


func _enqueue_live_page_item_job(
	item: ShelfItem,
	item_index: int,
	total_pages: int,
	side: String,
	allow_sidecar_load: bool,
	high_priority: bool
) -> void:
	if item == null or _material_factory == null or _is_live_page_shutdown():
		return

	var want_pdf_image: bool = is_desk_3d_image_mode() and _is_pdf_page_item(item)
	var keys: Dictionary = _make_live_page_keys(item, item_index, side, want_pdf_image)
	var full_key: String = str(keys["full_key"])
	var meta_key: String = str(keys["meta_key"])
	var current_gen: int = _get_live_page_generation()

	var cached_media: MediaLoadResult = _lookup_cached_media_result(item, want_pdf_image)
	var skipped_sidecar: bool = (
		cached_media == null
		and not allow_sidecar_load
		and _item_requires_sidecar(item)
	)
	var target_key: String = meta_key if skipped_sidecar else full_key

	if _live_page_material_cache.has(target_key):
		return
	if _promote_or_find_upload_queue(target_key, current_gen, high_priority):
		return
	if int(_live_page_in_flight_keys.get(target_key, -1)) == current_gen:
		return

	var page_title: String = item.display_title.strip_edges()
	if page_title.is_empty() and item.anchor != null:
		page_title = item.anchor.title.strip_edges()
	if page_title.is_empty():
		page_title = item.locator.strip_edges()
	var page_label: String = "%d / %d" % [item_index + 1, total_pages]

	var tags: PackedStringArray = PackedStringArray()
	if item.anchor != null:
		for raw_tag: String in item.anchor.tags:
			var clean_tag: String = raw_tag.strip_edges()
			if not clean_tag.is_empty():
				tags.append(clean_tag)

	var job: Dictionary = {
		"is_flyleaf": false,
		"cache_key": target_key,
		"generation": current_gen,
		"high_priority": high_priority,
		"prefer_image": want_pdf_image,
		"media_key": _make_live_page_media_key(item, want_pdf_image),
		"page_title": page_title,
		"page_label": page_label,
		"side": side,
		"tags": tags,
		"locator": item.locator.strip_edges(),
		"fallback_body_base": _build_live_page_fallback_body_base(item),
		"page_labels": ProceduralPageComposer.build_labels_context(),
		"ref_template": Localization.t("page.ref_line"),
		"base_paper": _get_live_page_base_paper_snapshot(),
		"has_prefetched_media": false,
		"prefetched_ok": false,
		"prefetched_kind": "",
		"prefetched_text": "",
		"prefetched_image": null,
		"prefetched_error": "",
		"should_load_media": false,
		"done": false,
		"composed_image": null,
		"media_result": null,
	}

	if cached_media != null:
		job["has_prefetched_media"] = true
		job["prefetched_ok"] = cached_media.ok
		job["prefetched_kind"] = cached_media.kind
		job["prefetched_error"] = cached_media.error_message
		if cached_media.ok and cached_media.kind == "text":
			var text_slice: String = cached_media.text_content
			if text_slice.length() > LIVE_PAGE_MAX_BODY_CHARS:
				text_slice = text_slice.substr(0, LIVE_PAGE_MAX_BODY_CHARS)
			job["prefetched_text"] = text_slice
		elif cached_media.ok and cached_media.kind == "image" and cached_media.image != null and not cached_media.image.is_empty():
			job["prefetched_image"] = cached_media.image.duplicate() as Image
	elif not skipped_sidecar and item.source != null:
		job["should_load_media"] = true
		job["source_id"] = item.source.id
		job["source_title"] = item.source.title
		job["source_type"] = item.source.type
		job["source_year"] = item.source.year
		job["source_date"] = item.source.date
		job["source_path"] = item.source.path
		job["source_item_count"] = item.source.item_count
		job["source_locator_kind"] = item.source.locator_kind
		job["source_dominant_color"] = item.source.dominant_color
		job["source_description"] = item.source.description

	_live_page_in_flight_keys[target_key] = current_gen
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_live_page_worker_task").bind(job),
		high_priority,
		"LivePage_" + side
	)
	if task_id >= 0:
		_live_page_tasks.append({
			"task_id": task_id,
			"job": job,
		})
	else:
		_live_page_in_flight_keys.erase(target_key)


func _enqueue_flyleaf_job(
	book_title: String,
	subtitle: String,
	total_pages: int,
	source_id: String,
	high_priority: bool
) -> void:
	if _material_factory == null or _is_live_page_shutdown():
		return

	var cache_key: String = _make_flyleaf_key(book_title, subtitle, total_pages, source_id)
	var current_gen: int = _get_live_page_generation()

	if _live_page_material_cache.has(cache_key):
		return
	if _promote_or_find_upload_queue(cache_key, current_gen, high_priority):
		return
	if int(_live_page_in_flight_keys.get(cache_key, -1)) == current_gen:
		return

	var job: Dictionary = {
		"is_flyleaf": true,
		"cache_key": cache_key,
		"generation": current_gen,
		"high_priority": high_priority,
		"book_title": book_title,
		"subtitle": subtitle,
		"total_pages": total_pages,
		"page_labels": ProceduralPageComposer.build_labels_context(),
		"base_paper": _get_live_page_base_paper_snapshot(),
		"done": false,
		"composed_image": null,
		"media_result": null,
	}

	_live_page_in_flight_keys[cache_key] = current_gen
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_live_page_worker_task").bind(job),
		high_priority,
		"LivePage_flyleaf"
	)
	if task_id >= 0:
		_live_page_tasks.append({
			"task_id": task_id,
			"job": job,
		})
	else:
		_live_page_in_flight_keys.erase(cache_key)


func _enqueue_endleaf_job(
	book_title: String,
	total_pages: int,
	source_id: String,
	high_priority: bool
) -> void:
	if _material_factory == null or _is_live_page_shutdown():
		return

	var cache_key: String = _make_endleaf_key(book_title, total_pages, source_id)
	var current_gen: int = _get_live_page_generation()

	if _live_page_material_cache.has(cache_key):
		return
	if _promote_or_find_upload_queue(cache_key, current_gen, high_priority):
		return
	if int(_live_page_in_flight_keys.get(cache_key, -1)) == current_gen:
		return

	var job: Dictionary = {
		"is_endleaf": true,
		"cache_key": cache_key,
		"generation": current_gen,
		"high_priority": high_priority,
		"base_paper": _get_live_page_base_paper_snapshot(),
		"done": false,
		"composed_image": null,
		"media_result": null,
	}

	_live_page_in_flight_keys[cache_key] = current_gen
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_live_page_worker_task").bind(job),
		high_priority,
		"LivePage_endleaf"
	)
	if task_id >= 0:
		_live_page_tasks.append({
			"task_id": task_id,
			"job": job,
		})
	else:
		_live_page_in_flight_keys.erase(cache_key)


func _live_page_worker_task(job: Dictionary) -> void:
	# Executado em WorkerThreadPool: APENAS CPU (load isolado + composição + mipmaps), zero Node/SceneTree/ImageTexture
	var job_gen: int = int(job.get("generation", -1))
	if _is_live_page_job_cancelled(job_gen):
		return

	var base_paper_variant: Variant = job.get("base_paper", null)
	var base_paper: Image = base_paper_variant as Image if base_paper_variant is Image else null
	var composed: Image = null
	var loaded_media_result: MediaLoadResult = null

	var page_labels_var: Variant = job.get("page_labels", {})
	var page_labels: Dictionary = page_labels_var as Dictionary if page_labels_var is Dictionary else {}
	if bool(job.get("is_endleaf", false)):
		if base_paper != null and not base_paper.is_empty():
			composed = base_paper.duplicate() as Image
			if composed.is_compressed():
				composed.decompress()
			if composed.has_mipmaps():
				composed.clear_mipmaps()
			if composed.get_format() != Image.FORMAT_RGBA8:
				composed.convert(Image.FORMAT_RGBA8)
			if composed.get_width() != LIVE_PAGE_TEX_WIDTH or composed.get_height() != LIVE_PAGE_TEX_HEIGHT:
				composed.resize(LIVE_PAGE_TEX_WIDTH, LIVE_PAGE_TEX_HEIGHT, Image.INTERPOLATE_BILINEAR)
		else:
			composed = ProceduralPageComposer.build_paper_base_image(LIVE_PAGE_TEX_WIDTH, LIVE_PAGE_TEX_HEIGHT)
	elif bool(job.get("is_flyleaf", false)):
		composed = ProceduralPageComposer.compose_flyleaf_page(
			str(job.get("book_title", "")),
			str(job.get("subtitle", "")),
			int(job.get("total_pages", 0)),
			base_paper,
			LIVE_PAGE_TEX_WIDTH,
			LIVE_PAGE_TEX_HEIGHT,
			page_labels
		)
	else:
		var page_title: String = str(job.get("page_title", ""))
		var page_label: String = str(job.get("page_label", ""))
		var side: String = str(job.get("side", "right"))
		var tags: PackedStringArray = job.get("tags", PackedStringArray()) as PackedStringArray
		var locator: String = str(job.get("locator", ""))
		var fallback_body_base: String = str(job.get("fallback_body_base", ""))

		var media_ok: bool = false
		var media_kind: String = ""
		var media_text: String = ""
		var media_image: Image = null
		var media_error: String = ""

		var prefer_image: bool = bool(job.get("prefer_image", false))
		if bool(job.get("has_prefetched_media", false)):
			media_ok = bool(job.get("prefetched_ok", false))
			media_kind = str(job.get("prefetched_kind", ""))
			media_text = str(job.get("prefetched_text", ""))
			media_error = str(job.get("prefetched_error", ""))
			var pref_img_var: Variant = job.get("prefetched_image", null)
			if pref_img_var is Image and not (pref_img_var as Image).is_empty():
				media_image = pref_img_var as Image
		elif bool(job.get("should_load_media", false)):
			var worker_source: SourceRecord = SourceRecord.new(
				str(job.get("source_id", "")),
				str(job.get("source_title", "")),
				str(job.get("source_type", "")),
				int(job.get("source_year", 0)),
				str(job.get("source_date", "")),
				str(job.get("source_path", "")),
				int(job.get("source_item_count", 0)),
				str(job.get("source_locator_kind", "")),
				str(job.get("source_dominant_color", "")),
				str(job.get("source_description", ""))
			)
			var worker_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
			var res: MediaLoadResult = worker_loader.load_item(
				worker_source,
				locator,
				prefer_image,
				true,
				LIVE_PAGE_MEDIA_MAX_SIDE
			)
			if prefer_image and (res == null or not res.ok):
				res = worker_loader.load_item(
					worker_source,
					locator,
					false,
					false,
					LIVE_PAGE_MEDIA_MAX_SIDE
				)
			if res != null:
				media_ok = res.ok
				media_kind = res.kind
				media_text = res.text_content
				media_image = res.image
				media_error = res.error_message
				if res.ok:
					loaded_media_result = res

		if _is_live_page_job_cancelled(job_gen):
			return

		if media_ok and media_kind == "image" and media_image != null and not media_image.is_empty():
			var composed_title: String = "" if prefer_image else page_title
			composed = ProceduralPageComposer.compose_image_page(
				media_image,
				composed_title,
				page_label,
				side,
				base_paper,
				LIVE_PAGE_IMAGE_TEX_WIDTH,
				LIVE_PAGE_IMAGE_TEX_HEIGHT,
				page_labels
			)
		elif media_ok and media_kind == "text":
			var body_slice: String = media_text
			if body_slice.length() > LIVE_PAGE_MAX_BODY_CHARS:
				body_slice = body_slice.substr(0, LIVE_PAGE_MAX_BODY_CHARS)
			composed = ProceduralPageComposer.compose_text_page(
				page_title,
				body_slice,
				page_label,
				side,
				tags,
				base_paper,
				LIVE_PAGE_TEX_WIDTH,
				LIVE_PAGE_TEX_HEIGHT,
				page_labels
			)
		else:
			var fallback_body: String = fallback_body_base
			if fallback_body.is_empty() and not media_error.strip_edges().is_empty():
				fallback_body = media_error.strip_edges()
			if fallback_body.is_empty() and not locator.is_empty():
				var ref_tmpl: String = str(job.get("ref_template", "Ref: {locator}"))
				fallback_body = ref_tmpl.replace("{locator}", locator)
			composed = ProceduralPageComposer.compose_text_page(
				page_title,
				fallback_body,
				page_label,
				side,
				tags,
				base_paper,
				LIVE_PAGE_TEX_WIDTH,
				LIVE_PAGE_TEX_HEIGHT,
				page_labels
			)

	if _is_live_page_job_cancelled(job_gen):
		return

	if composed != null and not composed.is_empty():
		if composed.is_compressed():
			composed.decompress()
		if not composed.has_mipmaps():
			composed.generate_mipmaps(false)

	if _is_live_page_job_cancelled(job_gen):
		return

	job["composed_image"] = composed
	job["media_result"] = loaded_media_result
	job["done"] = true


func _poll_live_page_jobs() -> void:
	_try_collect_live_page_base_paper()

	var current_gen: int = _get_live_page_generation()

	# 1. Recolhe tasks concluídas no WorkerThreadPool (sempre com wait_for_task_completion)
	if not _live_page_tasks.is_empty():
		var remaining_tasks: Array[Dictionary] = []
		for task_entry: Dictionary in _live_page_tasks:
			var task_id: int = int(task_entry.get("task_id", -1))
			if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
				WorkerThreadPool.wait_for_task_completion(task_id)
				var job: Dictionary = task_entry["job"] as Dictionary
				var cache_key: String = str(job.get("cache_key", ""))
				var job_gen: int = int(job.get("generation", -1))
				if int(_live_page_in_flight_keys.get(cache_key, -1)) == job_gen:
					_live_page_in_flight_keys.erase(cache_key)

				if job_gen == current_gen and bool(job.get("done", false)):
					var composed_var: Variant = job.get("composed_image", null)
					if composed_var is Image and not (composed_var as Image).is_empty():
						var media_var: Variant = job.get("media_result", null)
						if media_var is MediaLoadResult and (media_var as MediaLoadResult).ok:
							_put_live_page_media_cache(str(job.get("media_key", "")), media_var as MediaLoadResult)
						if (
							not _live_page_material_cache.has(cache_key)
							and not _promote_or_find_upload_queue(cache_key, current_gen, bool(job.get("high_priority", false)))
						):
							var upload_entry: Dictionary = {
								"cache_key": cache_key,
								"generation": job_gen,
								"high_priority": bool(job.get("high_priority", false)),
								"composed_image": composed_var as Image,
							}
							if bool(upload_entry["high_priority"]):
								_live_page_upload_queue.push_front(upload_entry)
							else:
								_live_page_upload_queue.append(upload_entry)
			else:
				remaining_tasks.append(task_entry)
		_live_page_tasks = remaining_tasks

	# 2. Drena no máximo LIVE_PAGE_MAX_UPLOADS_PER_FRAME uploads de ImageTexture na main thread
	var uploads_done: int = 0
	while uploads_done < LIVE_PAGE_MAX_UPLOADS_PER_FRAME and not _live_page_upload_queue.is_empty():
		var upload_entry: Dictionary = _live_page_upload_queue.pop_front() as Dictionary
		var entry_gen: int = int(upload_entry.get("generation", -1))
		var cache_key: String = str(upload_entry.get("cache_key", ""))
		if entry_gen != current_gen or cache_key.is_empty() or _live_page_material_cache.has(cache_key):
			continue
		var img_var: Variant = upload_entry.get("composed_image", null)
		if not (img_var is Image) or (img_var as Image).is_empty() or _material_factory == null:
			continue
		var mat: StandardMaterial3D = _material_factory.create_live_page_material(
			img_var as Image,
			MATERIAL_TEX_SIZE,
			ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
		)
		if mat != null:
			_put_cached_live_page_material(cache_key, mat)
			uploads_done += 1

	# 3. Se houve upload novo e o livro está em estado seguro, aplica spread pronto e pré-aquece próximo passo
	if uploads_done > 0 and _can_apply_live_pages_to_desk():
		var spread_complete: bool = _apply_cached_desk_spread(false, false)
		if spread_complete and _carried_projection != null and not _carried_projection.items.is_empty():
			var current_idx: int = clampi(_book_anim_state.item_index, 0, _carried_projection.items.size() - 1)
			_schedule_speculative_next_spread(current_idx)


func _can_apply_live_pages_to_desk() -> bool:
	return (
		_desk_book_rig != null
		and (
			_book_anim_state.state == BookAnimationState.State.OPENING
			or _book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
			or _book_anim_state.state == BookAnimationState.State.READER_2D
		)
	)


func _request_live_page_spread(target_index: int, high_priority: bool) -> void:
	if not _active_apocryphal_book_id.is_empty():
		return
	if _carried_projection == null or _carried_projection.items.is_empty():
		return
	var total_pages: int = _carried_projection.items.size()
	var clamped_idx: int = clampi(target_index, 0, total_pages - 1)
	var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(clamped_idx, total_pages)
	var left_idx: int = int(spread["left_index"])
	var right_idx: int = int(spread["right_index"])
	var fallback_item: ShelfItem = _carried_projection.items[clamped_idx]
	var book_title: String = _get_active_live_page_book_title(fallback_item)
	var source_id: String = _carried_book_group.source_id if _carried_book_group != null else fallback_item.source_id

	if bool(spread["is_flyleaf"]):
		_enqueue_flyleaf_job(book_title, _build_flyleaf_subtitle(), total_pages, source_id, high_priority)
	elif left_idx >= 0 and left_idx < total_pages:
		var left_item: ShelfItem = _carried_projection.items[left_idx]
		_enqueue_live_page_item_job(left_item, left_idx, total_pages, "left", true, high_priority)

	if bool(spread["is_endleaf"]):
		_enqueue_endleaf_job(book_title, total_pages, source_id, high_priority)
	elif right_idx >= 0 and right_idx < total_pages:
		var right_item: ShelfItem = _carried_projection.items[right_idx]
		_enqueue_live_page_item_job(right_item, right_idx, total_pages, "right", true, high_priority)


func _schedule_speculative_next_spread(current_idx: int) -> void:
	if _carried_projection == null or _carried_projection.items.is_empty():
		return
	var total_pages: int = _carried_projection.items.size()
	var next_target: int = _resolve_next_spread_target_index(current_idx, total_pages, 1)
	if next_target < 0:
		return

	var next_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(next_target, total_pages)
	var next_left_idx: int = int(next_spread["left_index"])
	var next_right_idx: int = int(next_spread["right_index"])
	var fallback_item: ShelfItem = _carried_projection.items[clampi(next_target, 0, total_pages - 1)]
	var book_title: String = _get_active_live_page_book_title(fallback_item)
	var source_id: String = _carried_book_group.source_id if _carried_book_group != null else fallback_item.source_id

	if next_left_idx >= 0 and next_left_idx < total_pages:
		var next_left_item: ShelfItem = _carried_projection.items[next_left_idx]
		var next_left_img: bool = is_desk_3d_image_mode() and _is_pdf_page_item(next_left_item)
		if not (_item_requires_sidecar(next_left_item) and _lookup_cached_media_result(next_left_item, next_left_img) == null):
			_enqueue_live_page_item_job(next_left_item, next_left_idx, total_pages, "left", false, false)

	if bool(next_spread["is_endleaf"]):
		_enqueue_endleaf_job(book_title, total_pages, source_id, false)
	elif next_right_idx >= 0 and next_right_idx < total_pages:
		var next_right_item: ShelfItem = _carried_projection.items[next_right_idx]
		var next_right_img: bool = is_desk_3d_image_mode() and _is_pdf_page_item(next_right_item)
		if not (_item_requires_sidecar(next_right_item) and _lookup_cached_media_result(next_right_item, next_right_img) == null):
			_enqueue_live_page_item_job(next_right_item, next_right_idx, total_pages, "right", false, false)


func _get_active_live_page_book_title(fallback_item: ShelfItem) -> String:
	var book_title: String = _carried_projection.title if _carried_projection != null else ""
	if _carried_book_group != null and not _carried_book_group.title.strip_edges().is_empty():
		book_title = _carried_book_group.title
	if book_title.strip_edges().is_empty() and fallback_item != null:
		book_title = fallback_item.display_title
	return book_title


func _apply_cached_desk_spread(force_apply: bool, enqueue_missing: bool) -> bool:
	if _desk_book_rig == null:
		return false
	if _carried_projection == null or _carried_projection.items.is_empty():
		if force_apply:
			_desk_book_rig.clear_live_pages()
			_live_page_applied_left_key = ""
			_live_page_applied_right_key = ""
		return false

	var total_pages: int = _carried_projection.items.size()
	var current_idx: int = clampi(_book_anim_state.item_index, 0, total_pages - 1)
	var spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(current_idx, total_pages)
	var left_idx: int = int(spread["left_index"])
	var right_idx: int = int(spread["right_index"])
	var fallback_item: ShelfItem = _carried_projection.items[current_idx]
	var book_title: String = _get_active_live_page_book_title(fallback_item)
	var source_id: String = _carried_book_group.source_id if _carried_book_group != null else fallback_item.source_id

	var right_mat: StandardMaterial3D = null
	var right_applied_key: String = ""
	var right_ready: bool = false
	if bool(spread["is_endleaf"]):
		var endleaf_key: String = _make_endleaf_key(book_title, total_pages, source_id)
		right_mat = _get_cached_live_page_material(endleaf_key)
		if right_mat != null:
			right_applied_key = endleaf_key
			right_ready = true
		elif enqueue_missing:
			_enqueue_endleaf_job(book_title, total_pages, source_id, true)
	elif right_idx >= 0 and right_idx < total_pages:
		var right_item: ShelfItem = _carried_projection.items[right_idx]
		var right_want_image: bool = is_desk_3d_image_mode() and _is_pdf_page_item(right_item)
		var right_keys: Dictionary = _make_live_page_keys(right_item, right_idx, "right", right_want_image)
		var right_full_key: String = str(right_keys["full_key"])
		var right_meta_key: String = str(right_keys["meta_key"])
		right_mat = _get_cached_live_page_material(right_full_key)
		if right_mat != null:
			right_applied_key = right_full_key
			right_ready = true
		else:
			var right_meta_mat: StandardMaterial3D = _get_cached_live_page_material(right_meta_key)
			if right_meta_mat != null:
				right_mat = right_meta_mat
				right_applied_key = right_meta_key
			if enqueue_missing:
				_enqueue_live_page_item_job(right_item, right_idx, total_pages, "right", true, true)

	var left_mat: StandardMaterial3D = null
	var left_applied_key: String = ""
	var left_ready: bool = false
	if bool(spread["is_flyleaf"]):
		var subtitle: String = _build_flyleaf_subtitle()
		var flyleaf_key: String = _make_flyleaf_key(book_title, subtitle, total_pages, source_id)
		left_mat = _get_cached_live_page_material(flyleaf_key)
		if left_mat != null:
			left_applied_key = flyleaf_key
			left_ready = true
		elif enqueue_missing:
			_enqueue_flyleaf_job(book_title, subtitle, total_pages, source_id, true)
	elif left_idx >= 0 and left_idx < total_pages:
		var left_item: ShelfItem = _carried_projection.items[left_idx]
		var left_want_image: bool = is_desk_3d_image_mode() and _is_pdf_page_item(left_item)
		var left_keys: Dictionary = _make_live_page_keys(left_item, left_idx, "left", left_want_image)
		var left_full_key: String = str(left_keys["full_key"])
		var left_meta_key: String = str(left_keys["meta_key"])
		left_mat = _get_cached_live_page_material(left_full_key)
		if left_mat != null:
			left_applied_key = left_full_key
			left_ready = true
		else:
			var left_meta_mat: StandardMaterial3D = _get_cached_live_page_material(left_meta_key)
			if left_meta_mat != null:
				left_mat = left_meta_mat
				left_applied_key = left_meta_key
				if _item_requires_sidecar(left_item) and _lookup_cached_media_result(left_item, left_want_image) == null:
					left_ready = true
			if not left_ready and enqueue_missing:
				_enqueue_live_page_item_job(left_item, left_idx, total_pages, "left", true, true)

	if force_apply or left_applied_key != _live_page_applied_left_key or right_applied_key != _live_page_applied_right_key:
		_desk_book_rig.set_live_page_materials(left_mat, right_mat)
		_live_page_applied_left_key = left_applied_key
		_live_page_applied_right_key = right_applied_key
	_sync_desk_page_lamp_bounce()

	return left_ready and right_ready


func _build_flyleaf_subtitle() -> String:
	if _carried_book_group == null:
		return ""
	var src: SourceRecord = _carried_book_group.source
	if src != null and not src.description.strip_edges().is_empty():
		return src.description.strip_edges()
	var parts: PackedStringArray = PackedStringArray()
	if not _carried_book_group.shelf_row.strip_edges().is_empty():
		parts.append(_carried_book_group.shelf_row.strip_edges())
	if src != null:
		if not src.date.strip_edges().is_empty():
			parts.append(src.date.strip_edges())
		elif src.year > 0:
			parts.append(str(src.year))
		if not src.type.strip_edges().is_empty():
			parts.append(src.type.strip_edges().replace("_", " "))
	return " · ".join(parts)


func _build_live_page_fallback_body_base(item: ShelfItem) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if item != null and item.anchor != null:
		if not item.anchor.note.strip_edges().is_empty():
			lines.append(item.anchor.note.strip_edges())
		if not item.anchor.date.strip_edges().is_empty():
			lines.append(Localization.t("page.date_line", {"date": item.anchor.date.strip_edges()}))
		if not item.anchor.meta.is_empty():
			var meta_keys: Array = item.anchor.meta.keys()
			meta_keys.sort()
			for raw_key: Variant in meta_keys:
				var key_text: String = str(raw_key).strip_edges()
				if (
					key_text.is_empty()
					or key_text.begins_with("shelf_")
					or key_text == "text_chars"
					or key_text == "estimated_pages"
					or key_text.begins_with("postit_")
				):
					continue
				var val_text: String = _format_live_page_meta_value(item.anchor.meta[raw_key])
				if not val_text.is_empty():
					lines.append("- %s: %s" % [key_text, val_text])
	if lines.is_empty() and item != null and item.source != null:
		if not item.source.description.strip_edges().is_empty():
			lines.append(item.source.description.strip_edges())
	return "\n".join(lines)


func _format_live_page_meta_value(value: Variant) -> String:
	if value is Array:
		var parts: PackedStringArray = PackedStringArray()
		for entry: Variant in (value as Array):
			var text: String = str(entry).strip_edges()
			if not text.is_empty():
				parts.append(text)
		return ", ".join(parts)
	if value is bool:
		return Localization.t("preview.bool_yes" if (value as bool) else "preview.bool_no")
	return str(value).strip_edges()


func _is_active_desk_book_loose_sheet() -> bool:
	return not _active_apocryphal_book_id.is_empty() and MengerRelicCatalog.is_loose_sheet_relic(_active_apocryphal_book_id)


func _format_loose_sheet_page_texts(book_def: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var title: String = str(book_def.get("title", "")).strip_edges()
	var subtitle: String = str(book_def.get("subtitle", "")).strip_edges()
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	for page_var: Variant in pages:
		var page_dict: Dictionary = page_var as Dictionary if page_var is Dictionary else {}
		var footnote: String = str(page_dict.get("footnote", subtitle)).strip_edges()
		var heading: String = str(page_dict.get("heading", "")).strip_edges()
		var body: String = str(page_dict.get("body", "")).strip_edges()
		var lines: Array[String] = []
		if not title.is_empty():
			lines.append(title)
		if not footnote.is_empty():
			lines.append(footnote)
		if not lines.is_empty():
			lines.append("— — — — —")
		if not heading.is_empty():
			lines.append(heading)
			lines.append("")
		if not body.is_empty():
			lines.append(body)
		result.append("\n".join(lines))
	return result


func _populate_loose_sheet_reader_cache(
	book_def: Dictionary,
	projection: ShelfProjection,
	center_index: int
) -> void:
	if _reader_panel == null or projection == null or projection.items.is_empty():
		return
	var loader: OnDemandMediaLoader = _reader_panel.get_media_loader()
	if loader == null:
		return
	var texts: Array[String] = _format_loose_sheet_page_texts(book_def)
	var total: int = projection.items.size()
	var safe_center: int = clampi(center_index, 0, total - 1)
	var order: Array[int] = []
	if safe_center - 1 >= 0:
		order.append(safe_center - 1)
	if safe_center + 1 < total:
		order.append(safe_center + 1)
	order.append(safe_center)
	for idx: int in order:
		var item: ShelfItem = projection.items[idx]
		if item == null or item.source == null:
			continue
		var page_text: String = texts[idx] if idx < texts.size() else ""
		loader.put_cached(item.source, item.locator, MediaLoadResult.success_text(item.locator, page_text))


func _refresh_desk_book_live_pages() -> void:
	if _desk_book_rig == null:
		return
	if not _active_apocryphal_book_id.is_empty():
		var total_pages: int = _carried_projection.items.size() if _carried_projection != null else 1
		var current_idx: int = clampi(_book_anim_state.item_index, 0, maxi(total_pages - 1, 0))
		if _is_active_desk_book_loose_sheet():
			var sheet_book_def: Dictionary = _resolve_apocrypha_or_relic_book_def(_active_apocryphal_book_id)
			_desk_book_rig.set_loose_sheet_pages(_format_loose_sheet_page_texts(sheet_book_def), current_idx)
		else:
			_apply_apocryphal_spread_to_desk(_active_apocryphal_book_id, current_idx)
		return
	var spread_complete: bool = _apply_cached_desk_spread(true, true)
	if spread_complete and _carried_projection != null and not _carried_projection.items.is_empty():
		var current_idx: int = clampi(_book_anim_state.item_index, 0, _carried_projection.items.size() - 1)
		_schedule_speculative_next_spread(current_idx)


func is_in_menger_noclip() -> bool:
	return _in_menger_noclip


func get_menger_sponge_rig() -> MengerSpongeRig:
	return _menger_rig


func get_menger_edge_push_elapsed() -> float:
	return _menger_edge_push_sec


func _on_apocrypha_last_page_action_triggered(_book_id: String, action_id: String) -> void:
	if action_id == "noclip_menger":
		enter_menger_noclip("apocrypha_gate")


func _set_library_world_visible(world_visible: bool) -> void:
	if _floor_body != null and is_instance_valid(_floor_body):
		_floor_body.visible = world_visible
	if _desk_root != null and is_instance_valid(_desk_root):
		_desk_root.visible = world_visible
	if _shelves_root != null and is_instance_valid(_shelves_root):
		_shelves_root.visible = world_visible
	if _taygeta_rig != null and is_instance_valid(_taygeta_rig):
		_taygeta_rig.visible = world_visible
	if _active_apocrypha_drop_node != null and is_instance_valid(_active_apocrypha_drop_node):
		_active_apocrypha_drop_node.visible = world_visible
	_sync_desk_small_analytical_shadows()


func _is_player_targeting_menger_beacon(screen_pos: Vector2) -> bool:
	if not _in_menger_noclip or _menger_rig == null:
		return false
	var sector_info: Dictionary = _menger_expedition.evaluate_sector(_menger_expedition.sector)
	if not bool(sector_info.get("is_anchor", false)):
		return false
	var beacon_pos: Vector3 = _menger_rig.get_return_beacon_world_position()
	if _player_body != null:
		var flat_dist: float = Vector2(
			_player_body.position.x - beacon_pos.x,
			_player_body.position.z - beacon_pos.z
		).length()
		if flat_dist < MENGER_BEACON_PROXIMITY_DIST:
			return true
	if _camera != null and _camera.is_inside_tree():
		var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
		var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
		if _menger_rig.is_aiming_at_return_beacon(ray_origin, ray_dir, MENGER_BEACON_INTERACT_MAX_DIST):
			return true
	return false


func _is_player_targeting_menger_pedestal_note(screen_pos: Vector2) -> bool:
	if not _in_menger_noclip or _menger_rig == null:
		return false
	var sector_info: Dictionary = _menger_expedition.evaluate_sector(_menger_expedition.sector)
	if not bool(sector_info.get("is_anchor", false)):
		return false
	if _camera == null or not _camera.is_inside_tree():
		return false
	return _menger_rig.is_aiming_at_pedestal_note(
		_camera.project_ray_origin(screen_pos),
		_camera.project_ray_normal(screen_pos),
		MENGER_PEDESTAL_NOTE_INTERACT_MAX_DIST
	)


func _is_player_targeting_menger_relic_niche(screen_pos: Vector2) -> bool:
	if not _in_menger_noclip or _menger_rig == null:
		return false
	var sector_info: Dictionary = _menger_expedition.evaluate_sector(_menger_expedition.sector)
	if not bool(sector_info.get("has_relic", false)):
		return false
	var relic_pos: Vector3 = _menger_rig.get_active_relic_world_position()
	if _player_body != null:
		var flat_dist: float = Vector2(
			_player_body.position.x - relic_pos.x,
			_player_body.position.z - relic_pos.z
		).length()
		if flat_dist < MENGER_RELIC_PROXIMITY_DIST:
			return true
	if _camera != null and _camera.is_inside_tree():
		var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
		var ray_dir: Vector3 = _camera.project_ray_normal(screen_pos)
		if _menger_rig.is_aiming_at_relic_niche(ray_origin, ray_dir, MENGER_RELIC_INTERACT_MAX_DIST):
			return true
	return false


func _save_menger_store_if_configured() -> void:
	if _menger_store != null and not _menger_store_path.is_empty():
		_menger_store.save_to_path(_menger_store_path)


func _resolve_apocrypha_or_relic_book_def(clean_id: String) -> Dictionary:
	var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(clean_id)
	if not book_def.is_empty():
		return book_def
	if MengerRelicCatalog.is_readable_relic(clean_id):
		return MengerRelicCatalog.build_readable_book_def(clean_id)
	return {}


func _build_readable_relic_projection(clean_id: String, book_def: Dictionary) -> ShelfProjection:
	var source_id: String = "menger:" + clean_id
	var title: String = str(book_def.get("title", clean_id))
	var cover_hex: String = str(book_def.get("cover_color_hex", "#343A3B"))
	var spine_color: Color = Color.from_string(cover_hex, SourceRecord.DEFAULT_SPINE_COLOR)
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var src: SourceRecord = SourceRecord.new(
		source_id,
		title,
		"menger_relic",
		0,
		"",
		"menger_relic://" + clean_id,
		pages.size(),
		"page",
		cover_hex,
		str(book_def.get("description", ""))
	)
	var items: Array[ShelfItem] = []
	for page_idx: int in range(pages.size()):
		var page_dict: Dictionary = pages[page_idx] as Dictionary if pages[page_idx] is Dictionary else {}
		var page_heading: String = str(page_dict.get("heading", title))
		items.append(ShelfItem.new(null, src, source_id, "page:%d" % (page_idx + 1), page_heading, spine_color))
	return ShelfProjection.new(
		"menger_relic:" + clean_id,
		title,
		"menger_relic",
		clean_id,
		items
	)


func _update_menger_hud_status(extra_note: String = "") -> void:
	if _hud == null:
		return
	var has_loupe: bool = _menger_store != null and _menger_store.has_amber_loupe()
	var has_fork: bool = _menger_store != null and _menger_store.has_tuning_fork()
	var snap: Dictionary = _menger_expedition.get_hud_snapshot(has_loupe, has_fork)
	var parts: Array[String] = [
		Localization.t("menger.hud.coordinate", {
			"coord": str(snap.get("display_coord", "0·0")),
			"depth": int(snap.get("depth", 0)),
		}),
		Localization.t("menger.hud.carried_relics", {
			"count": int(snap.get("carried_count", 0)),
		}),
	]
	if bool(snap.get("has_tuning_fork", false)):
		var fork_hint: String = Localization.t("menger.hud.pulse_fork_hint")
		var cd_rem: float = float(snap.get("pulse_cooldown_remaining", 0.0))
		if cd_rem > 0.05:
			fork_hint = "%s (%.1fs)" % [fork_hint, cd_rem]
		if _menger_niche_hint_dir != Vector2i.ZERO and bool(snap.get("has_relic", false)):
			var dir_symbol: String = ""
			if _menger_niche_hint_dir == Vector2i.LEFT:
				dir_symbol = "◀"
			elif _menger_niche_hint_dir == Vector2i.RIGHT:
				dir_symbol = "▶"
			elif _menger_niche_hint_dir == Vector2i.UP:
				dir_symbol = "▲"
			elif _menger_niche_hint_dir == Vector2i.DOWN:
				dir_symbol = "▼"
			if not dir_symbol.is_empty():
				fork_hint = "%s · ◈ %s" % [fork_hint, dir_symbol]
		parts.append(fork_hint)
	if snap.has("distance_to_anchor"):
		parts.append(Localization.t("menger.hud.distance_to_anchor", {
			"distance": int(snap.get("distance_to_anchor", 0)),
		}))
	if not extra_note.is_empty() and not parts.has(extra_note):
		parts.append(extra_note)
	_hud.set_status(
		_origin_label,
		0,
		0,
		"  |  ".join(parts),
		_in_menger_noclip and has_fork
	)


func _handle_menger_sector_step(delta_x: int, delta_z: int) -> void:
	_mark_hover_dirty()
	_menger_niche_hint_dir = Vector2i.ZERO
	_menger_niche_hint_remaining = 0.0
	_menger_last_cooldown_tenths = -1
	var result: Dictionary = _menger_expedition.step_sector_transition(delta_x, delta_z)
	var outcome: String = str(result.get("outcome", "noop"))
	var sec_info: Dictionary = result.get("sector_info", _menger_expedition.evaluate_sector(_menger_expedition.sector)) as Dictionary
	if outcome == "entered_sector":
		if _menger_rig != null:
			_menger_rig.apply_sector_visual_state(sec_info)
		_update_menger_hud_status()
		if (
			bool(sec_info.get("anomaly_active", false))
			and int(sec_info.get("anomaly", MengerExpeditionState.ANOMALY_NONE)) == MengerExpeditionState.AnomalyType.ANOMALY_ACOUSTIC_DISSONANCE
		):
			if _hud != null:
				_hud.trigger_reticle_acoustic_pulse(0.50)
			if _audio_player != null:
				var cue_pos: Vector3 = _get_safe_camera_world_pos() + Vector3(8.5 if delta_x >= 0 else -8.5, 0.2, 6.0 if delta_z >= 0 else -6.0)
				var cue_id: String = "triple_knock" if (_menger_expedition.sectors_visited_count % 2 == 0) else "whisper_paper"
				_audio_player.play_psychological_sfx_3d(cue_id, cue_pos, 0.72)
	elif outcome == "anomaly_retreat_ok":
		if _menger_rig != null:
			_menger_rig.apply_sector_visual_state(sec_info)
		_update_menger_hud_status(Localization.t("menger.prompt.retreat"))
		if _hud != null:
			_hud.trigger_subliminal_whisper(Localization.t("menger.whisper.sector_crosscheck"), 2.4)
	elif outcome == "rearchived":
		var spawn_pos: Vector3 = MengerSpongeMath.get_spawn_position()
		if _player_body != null:
			_player_body.position = spawn_pos
			_player_body.velocity = Vector3.ZERO
		if _menger_rig != null:
			_menger_rig.apply_sector_visual_state(sec_info)
			_menger_rig.update_shader_focus(_get_safe_camera_world_pos())
		if _menger_store != null:
			_menger_store.record_rearchive(
				_menger_expedition.max_depth_this_run,
				_menger_expedition.sectors_visited_count
			)
			_save_menger_store_if_configured()
			if _desk_clock_rig != null and _desk_clock_rig.is_scroll_open():
				_refresh_desk_clock_stats(false)
		if _atmosphere_overlay != null:
			_atmosphere_overlay.trigger_visual_pulse("cold_flash", 0.82, 1.1)
		if _audio_player != null:
			_audio_player.play_psychological_sfx_2d("abyss_infrasound", 0.92)
		if _hud != null:
			_hud.trigger_subliminal_whisper(Localization.t("menger.prompt.rearchive"), 2.8)
		_update_menger_hud_status(Localization.t("menger.prompt.rearchive"))


func _trigger_menger_acoustic_pulse() -> void:
	if not _in_menger_noclip:
		return
	var has_fork: bool = _menger_store != null and _menger_store.has_tuning_fork()
	if not has_fork:
		return
	var has_loupe: bool = _menger_store != null and _menger_store.has_amber_loupe()
	var res: Dictionary = _menger_expedition.trigger_acoustic_pulse(has_fork, has_loupe)
	if not bool(res.get("triggered", false)):
		return
	var pulse_origin: Vector3 = _get_safe_camera_world_pos()
	var is_anomalous: bool = bool(res.get("is_anomalous", false))
	var highlight_seams: bool = bool(res.get("highlight_seams", false))
	var wave_radius: float = float(res.get("wave_radius", MengerExpeditionState.PULSE_WAVE_RADIUS_BASE))
	var hint_dir: Vector2i = res.get("niche_hint_dir", Vector2i.ZERO) as Vector2i
	if hint_dir != Vector2i.ZERO:
		_menger_niche_hint_dir = hint_dir
		_menger_niche_hint_remaining = MENGER_NICHE_HINT_DURATION_SEC
	else:
		_menger_niche_hint_dir = Vector2i.ZERO
		_menger_niche_hint_remaining = 0.0
	_menger_last_cooldown_tenths = int(ceil(_menger_expedition.pulse_cooldown_remaining * 10.0)) if _menger_expedition.pulse_cooldown_remaining > 0.05 else 0
	if _menger_rig != null:
		_menger_rig.trigger_pulse_wave(pulse_origin, wave_radius, highlight_seams, is_anomalous)
	if _audio_player != null:
		_audio_player.play_menger_acoustic_pulse(is_anomalous, has_fork, pulse_origin)
	if is_anomalous and _hud != null:
		_hud.trigger_subliminal_whisper(Localization.t("menger.whisper.pulse_return"), 2.4)
	_update_menger_hud_status()


func _collect_menger_sector_relic() -> void:
	var res: Dictionary = _menger_expedition.collect_current_sector_relic()
	if not bool(res.get("collected", false)):
		return
	var relic_id: String = str(res.get("relic_id", ""))
	_menger_niche_hint_dir = Vector2i.ZERO
	_menger_niche_hint_remaining = 0.0
	if _menger_rig != null:
		_menger_rig.apply_sector_visual_state(_menger_expedition.evaluate_sector(_menger_expedition.sector))
	if _audio_player != null:
		_audio_player.play_menger_relic_chime(false)
	var relic_title: String = Localization.t("menger.relic.%s.title" % relic_id)
	if _hud != null:
		_hud.trigger_subliminal_whisper(relic_title, 2.5)
	_update_menger_hud_status(relic_title)


func _extract_and_exit_menger_noclip() -> void:
	var extract_res: Dictionary = _menger_expedition.extract_at_anchor()
	var added_count: int = 0
	if bool(extract_res.get("extracted", false)):
		var raw_ids: Variant = extract_res.get("relic_ids", [])
		var relic_ids: Array[String] = []
		if raw_ids is Array:
			for raw_id: Variant in raw_ids as Array:
				relic_ids.append(str(raw_id))
		if _menger_store != null:
			var added: Array[String] = _menger_store.record_extraction(
				relic_ids,
				int(extract_res.get("max_depth", 0)),
				int(extract_res.get("sectors_visited", 0))
			)
			added_count = added.size()
			_save_menger_store_if_configured()
		if added_count > 0 and _audio_player != null:
			_audio_player.play_menger_relic_chime(true)
	_refresh_menger_desk_relics_visuals()
	if _desk_clock_rig != null and _desk_clock_rig.is_scroll_open():
		_refresh_desk_clock_stats(false)
	_revalidate_postit_pad_positions(_auto_save_enabled)
	exit_menger_noclip()
	if added_count > 0 and _hud != null:
		_hud.trigger_subliminal_whisper(
			Localization.t("menger.prompt.extraction_complete", {"count": added_count}),
			3.0
		)


func _claim_menger_pedestal_letter() -> bool:
	if _menger_store == null or not _menger_store.claim_pedestal_letter():
		return false
	_save_menger_store_if_configured()
	if _menger_rig != null:
		_menger_rig.set_pedestal_letter_visible(false)
	if _audio_player != null:
		_audio_player.play_menger_relic_chime(false)
	_update_menger_hud_status()
	_refresh_menger_desk_relics_visuals()
	if _desk_clock_rig != null and _desk_clock_rig.is_scroll_open():
		_refresh_desk_clock_stats(false)
	_revalidate_postit_pad_positions(_auto_save_enabled)
	return _open_menger_pedestal_note()


func _open_menger_pedestal_note() -> bool:
	if (
		_reader_panel == null
		or (
			_in_menger_noclip
			and not bool(_menger_expedition.evaluate_sector(_menger_expedition.sector).get("is_anchor", false))
		)
		or (
			not _in_menger_noclip
			and (_menger_store == null or not _menger_store.is_pedestal_letter_claimed())
		)
	):
		return false
	var title: String = Localization.t("menger.pedestal_note.title")
	var body: String = Localization.t("menger.pedestal_note.body")
	_prepare_for_modal(_reader_panel)
	_menger_pedestal_note_open = true
	_record_stat_document_opened("menger:pedestal_note")
	_last_reader_page_index = -1
	_reader_panel.open_ephemeral_note(title, body)
	_sync_modal_ui_state()
	_sync_mouse_capture()
	return true


func _build_menger_desk_relics() -> void:
	if _desk_root == null or _menger_desk_relics_root != null:
		return
	if _material_factory == null:
		_material_factory = ProceduralMaterialFactory.new()
	_menger_desk_relics_root = Node3D.new()
	_menger_desk_relics_root.name = "MengerDeskRelicsRoot"
	_desk_root.add_child(_menger_desk_relics_root)

	# 1. Maço de Fichas (1..5 folhas sutis empilhadas)
	_menger_desk_slip_nodes.clear()
	_menger_desk_slip_labels.clear()
	var slip_mat: StandardMaterial3D = StandardMaterial3D.new()
	slip_mat.albedo_color = Color(0.84, 0.78, 0.65, 1.0)
	slip_mat.roughness = 0.88
	slip_mat.metallic = 0.0
	var slip_mesh: BoxMesh = BoxMesh.new()
	slip_mesh.size = Vector3(0.115, 0.004, 0.165)
	for i: int in range(5):
		var slip_node: MeshInstance3D = MeshInstance3D.new()
		slip_node.name = "MengerSlipCard_%d" % (i + 1)
		slip_node.mesh = slip_mesh
		slip_node.material_override = slip_mat
		slip_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slip_node.position = MengerRelicCatalog.DESK_SLOT_SLIP_STACK + Vector3(
			float(i) * 0.003 - 0.006,
			0.002 + float(i) * 0.0045,
			float(i % 2) * 0.003
		)
		slip_node.rotation = Vector3(0.0, deg_to_rad(-8.0 + float(i) * 4.5), 0.0)
		slip_node.visible = false
		var slip_label: Label3D = _create_diegetic_label("DeskSlipLabel_%d" % (i + 1))
		slip_label.position = Vector3(-0.095 * 0.5, 0.002 + 0.0007, -0.141 * 0.5)
		slip_label.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		slip_node.add_child(slip_label)
		_menger_desk_slip_labels.append(slip_label)
		_menger_desk_relics_root.add_child(slip_node)
		_menger_desk_slip_nodes.append(slip_node)

	# 2. Códice do Sub-Acervo (capa linho ardósia + detalhe de latão)
	var brass_mat: StandardMaterial3D = StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.66, 0.50, 0.24, 1.0)
	brass_mat.roughness = 0.38
	brass_mat.metallic = 0.72

	_menger_desk_codex_node = MeshInstance3D.new()
	_menger_desk_codex_node.name = "MengerCodexMesh"
	var codex_mesh: BoxMesh = BoxMesh.new()
	codex_mesh.size = Vector3(0.17, 0.032, 0.24)
	_menger_desk_codex_node.mesh = codex_mesh
	_menger_desk_codex_node.material_override = _material_factory.get_bound_cover_material(
		Color.from_string("#343A3B", SourceRecord.DEFAULT_SPINE_COLOR),
		"linen",
		MATERIAL_TEX_SIZE
	)
	_menger_desk_codex_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menger_desk_codex_node.position = MengerRelicCatalog.DESK_SLOT_CODEX + Vector3(0.0, 0.016, 0.0)
	_menger_desk_codex_node.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
	_menger_desk_codex_node.visible = false
	var codex_clasp: MeshInstance3D = MeshInstance3D.new()
	codex_clasp.name = "MengerCodexClasp"
	var clasp_mesh: BoxMesh = BoxMesh.new()
	clasp_mesh.size = Vector3(0.025, 0.012, 0.06)
	codex_clasp.mesh = clasp_mesh
	codex_clasp.material_override = brass_mat
	codex_clasp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	codex_clasp.position = Vector3(0.088, 0.002, 0.0)
	_menger_desk_codex_node.add_child(codex_clasp)
	_menger_desk_relics_root.add_child(_menger_desk_codex_node)

	# 3. Diapasão de Latão
	_menger_desk_fork_node = MeshInstance3D.new()
	_menger_desk_fork_node.name = "MengerTuningForkMesh"
	var fork_st: SurfaceTool = SurfaceTool.new()
	fork_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_surface(fork_st, Vector3(0.0, 0.0, -0.055), Vector3(0.010, 0.010, 0.055))
	_append_box_surface(fork_st, Vector3(0.0, 0.0, -0.022), Vector3(0.044, 0.010, 0.012))
	_append_box_surface(fork_st, Vector3(-0.018, 0.0, 0.032), Vector3(0.009, 0.010, 0.098))
	_append_box_surface(fork_st, Vector3(0.018, 0.0, 0.032), Vector3(0.009, 0.010, 0.098))
	_menger_desk_fork_node.mesh = fork_st.commit()
	_menger_desk_fork_node.material_override = brass_mat
	_menger_desk_fork_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fork_half_height: float = _menger_desk_fork_node.mesh.get_aabb().size.y * 0.5
	_menger_desk_fork_node.position = (
		MengerRelicCatalog.DESK_SLOT_TUNING_FORK + Vector3(0.0, fork_half_height, 0.0)
	)
	_menger_desk_fork_node.rotation = Vector3(0.0, deg_to_rad(-24.0), 0.0)
	_menger_desk_fork_node.visible = false
	_menger_desk_relics_root.add_child(_menger_desk_fork_node)

	# 4. Carta dobrada deixada no pedestal.
	_menger_desk_letter_node = MeshInstance3D.new()
	_menger_desk_letter_node.name = "MengerPedestalLetterMesh"
	var letter_mat: StandardMaterial3D = StandardMaterial3D.new()
	letter_mat.albedo_color = Color(0.91, 0.83, 0.67, 1.0)
	letter_mat.roughness = 0.92
	var letter_mesh: BoxMesh = BoxMesh.new()
	letter_mesh.size = Vector3(0.15, 0.006, 0.19)
	_menger_desk_letter_node.mesh = letter_mesh
	_menger_desk_letter_node.material_override = letter_mat
	_menger_desk_letter_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menger_desk_letter_node.position = MengerRelicCatalog.DESK_SLOT_PEDESTAL_LETTER + Vector3(0.0, 0.004, 0.0)
	_menger_desk_letter_node.rotation = Vector3(0.0, deg_to_rad(-8.0), deg_to_rad(-5.0))
	_menger_desk_letter_node.visible = false
	var folded_half: MeshInstance3D = MeshInstance3D.new()
	folded_half.name = "MengerPedestalLetterFold"
	var folded_mesh: BoxMesh = BoxMesh.new()
	folded_mesh.size = Vector3(0.15, 0.006, 0.095)
	folded_half.mesh = folded_mesh
	folded_half.material_override = letter_mat
	folded_half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	folded_half.position = Vector3(0.0, 0.006, -0.047)
	folded_half.rotation.x = deg_to_rad(22.0)
	_menger_desk_letter_node.add_child(folded_half)
	_menger_desk_letter_top_label = _create_diegetic_label("DeskLetterTopLabel")
	_menger_desk_letter_top_label.position = Vector3(-0.130 * 0.5, 0.003 + 0.0007, -0.077 * 0.5)
	_menger_desk_letter_top_label.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	folded_half.add_child(_menger_desk_letter_top_label)
	_menger_desk_letter_bottom_label = _create_diegetic_label("DeskLetterBottomLabel")
	_menger_desk_letter_bottom_label.position = Vector3(-0.130 * 0.5, 0.003 + 0.0007, 0.009)
	_menger_desk_letter_bottom_label.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	_menger_desk_letter_node.add_child(_menger_desk_letter_bottom_label)
	_menger_desk_relics_root.add_child(_menger_desk_letter_node)

	# 5. Lupa Âmbar (cabo + aro de latão + lente âmbar)
	_menger_desk_loupe_node = MeshInstance3D.new()
	_menger_desk_loupe_node.name = "MengerAmberLoupeMesh"
	var rim_mesh: TorusMesh = TorusMesh.new()
	rim_mesh.inner_radius = 0.036
	rim_mesh.outer_radius = 0.048
	rim_mesh.rings = 16
	rim_mesh.ring_segments = 8
	_menger_desk_loupe_node.mesh = rim_mesh
	_menger_desk_loupe_node.material_override = brass_mat
	_menger_desk_loupe_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menger_desk_loupe_node.position = MengerRelicCatalog.DESK_SLOT_AMBER_LOUPE + Vector3(0.0, 0.007, 0.0)
	_menger_desk_loupe_node.rotation = Vector3(0.0, deg_to_rad(28.0), 0.0)
	_menger_desk_loupe_node.visible = false

	var handle_node: MeshInstance3D = MeshInstance3D.new()
	handle_node.name = "MengerLoupeHandle"
	var handle_mesh: BoxMesh = BoxMesh.new()
	handle_mesh.size = Vector3(0.014, 0.010, 0.092)
	handle_node.mesh = handle_mesh
	handle_node.material_override = brass_mat
	handle_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	handle_node.position = Vector3(0.0, 0.0, 0.088)
	_menger_desk_loupe_node.add_child(handle_node)

	var lens_node: MeshInstance3D = MeshInstance3D.new()
	lens_node.name = "MengerLoupeLens"
	var lens_mesh: CylinderMesh = CylinderMesh.new()
	lens_mesh.top_radius = 0.036
	lens_mesh.bottom_radius = 0.036
	lens_mesh.height = 0.006
	lens_mesh.radial_segments = 16
	lens_node.mesh = lens_mesh
	var amber_mat: StandardMaterial3D = StandardMaterial3D.new()
	amber_mat.albedo_color = Color(0.88, 0.62, 0.22, 0.72)
	amber_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amber_mat.roughness = 0.16
	lens_node.material_override = amber_mat
	lens_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_menger_desk_loupe_node.add_child(lens_node)
	_menger_desk_relics_root.add_child(_menger_desk_loupe_node)
	_refresh_menger_desk_relic_labels(true)


static func _get_diegetic_label_font() -> SystemFont:
	if _diegetic_label_font == null:
		_diegetic_label_font = SystemFont.new()
		_diegetic_label_font.font_names = PackedStringArray([
			"Georgia",
			"Cambria",
			"Times New Roman",
			"DejaVu Serif",
			"Liberation Serif",
			"Noto Serif",
			"Segoe UI",
			"Serif",
		])
	return _diegetic_label_font


func _create_diegetic_label(label_name: String) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.name = label_name
	lbl.shaded = true
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.double_sided = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lbl.modulate = Color(0.15, 0.10, 0.06, 0.88)
	lbl.outline_size = 0
	lbl.font = _get_diegetic_label_font()
	lbl.font_size = 18
	lbl.line_spacing = 2.5
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return lbl


func _refresh_menger_desk_relic_labels(force: bool = false) -> void:
	var extracted_slips: Array[String] = _menger_store.get_extracted_slip_ids() if _menger_store != null else []
	var sig: String = "%s|%s" % [Localization.get_locale(), ",".join(extracted_slips)]
	if not force and sig == _desk_relic_labels_sig:
		return
	_desk_relic_labels_sig = sig

	var halves: Dictionary = MengerSpongeRig._split_pedestal_note_halves()
	if _menger_desk_letter_top_label != null and is_instance_valid(_menger_desk_letter_top_label):
		MengerSpongeRig._fit_note_label_3d(
			_menger_desk_letter_top_label,
			str(halves.get("top", "")),
			0.130,
			0.077,
			18,
			2.5,
			0.00026,
			0.00009
		)
	if _menger_desk_letter_bottom_label != null and is_instance_valid(_menger_desk_letter_bottom_label):
		MengerSpongeRig._fit_note_label_3d(
			_menger_desk_letter_bottom_label,
			str(halves.get("bottom", "")),
			0.130,
			0.077,
			18,
			2.5,
			0.00026,
			0.00009
		)

	var fallback_slip_ids: Array[String] = [
		MengerRelicCatalog.ID_SLIP_01,
		MengerRelicCatalog.ID_SLIP_02,
		MengerRelicCatalog.ID_SLIP_03,
		MengerRelicCatalog.ID_SLIP_04,
		MengerRelicCatalog.ID_SLIP_05,
	]
	for i: int in range(_menger_desk_slip_labels.size()):
		var lbl: Label3D = _menger_desk_slip_labels[i]
		if lbl == null or not is_instance_valid(lbl):
			continue
		var slip_id: String = extracted_slips[i] if i < extracted_slips.size() else fallback_slip_ids[i]
		var prefix: String = "menger.relic.%s" % slip_id
		var slip_text: String = "%s\n%s\n\n%s" % [
			Localization.t("%s.title" % prefix),
			Localization.t("%s.code" % prefix),
			Localization.t("%s.page_1" % prefix),
		]
		MengerSpongeRig._fit_note_label_3d(
			lbl,
			slip_text,
			0.095,
			0.141,
			18,
			2.5,
			0.00028,
			0.00012
		)


func get_menger_desk_letter_labels() -> Array[Label3D]:
	var result: Array[Label3D] = []
	if _menger_desk_letter_top_label != null and is_instance_valid(_menger_desk_letter_top_label):
		result.append(_menger_desk_letter_top_label)
	if _menger_desk_letter_bottom_label != null and is_instance_valid(_menger_desk_letter_bottom_label):
		result.append(_menger_desk_letter_bottom_label)
	return result


func get_menger_desk_slip_labels() -> Array[Label3D]:
	var result: Array[Label3D] = []
	for lbl: Label3D in _menger_desk_slip_labels:
		if lbl != null and is_instance_valid(lbl):
			result.append(lbl)
	return result


func _append_box_surface(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var p: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z),
	]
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
		var a: Vector3 = p[int(q[0])]
		var b: Vector3 = p[int(q[1])]
		var c: Vector3 = p[int(q[2])]
		var d: Vector3 = p[int(q[3])]
		var n: Vector3 = q[4] as Vector3
		if (c - a).cross(b - a).dot(n) >= 0.0:
			for v: Vector3 in [a, b, c, a, c, d]:
				st.set_normal(n)
				st.add_vertex(v)
		else:
			for v: Vector3 in [a, d, c, a, c, b]:
				st.set_normal(n)
				st.add_vertex(v)


func _refresh_menger_desk_relics_visuals() -> void:
	if _menger_desk_relics_root == null:
		return
	var slip_count: int = _menger_store.get_extracted_slip_ids().size() if _menger_store != null else 0
	for i: int in range(_menger_desk_slip_nodes.size()):
		var node: MeshInstance3D = _menger_desk_slip_nodes[i]
		if node != null and is_instance_valid(node):
			node.visible = i < slip_count
	if _menger_desk_codex_node != null and is_instance_valid(_menger_desk_codex_node):
		_menger_desk_codex_node.visible = _menger_store != null and _menger_store.has_codex()
	if _menger_desk_fork_node != null and is_instance_valid(_menger_desk_fork_node):
		_menger_desk_fork_node.visible = _menger_store != null and _menger_store.has_tuning_fork()
	if _menger_desk_letter_node != null and is_instance_valid(_menger_desk_letter_node):
		_menger_desk_letter_node.visible = (
			_menger_store != null and _menger_store.is_pedestal_letter_claimed()
		)
	if _menger_desk_loupe_node != null and is_instance_valid(_menger_desk_loupe_node):
		_menger_desk_loupe_node.visible = _menger_store != null and _menger_store.has_amber_loupe()
	_refresh_menger_desk_relic_labels(false)
	if not _postit_pads.is_empty():
		_revalidate_postit_pad_positions(false)
	_sync_desk_small_analytical_shadows()


func _pick_menger_desk_relic_at(screen_pos: Vector2) -> String:
	if _menger_store == null or _in_menger_noclip:
		return ""
	var ray: Dictionary = _get_pick_ray(screen_pos)
	if not bool(ray.get("valid", false)):
		return ""
	var ray_origin: Vector3 = ray["origin"] as Vector3
	var ray_dir: Vector3 = ray["dir"] as Vector3
	var candidates: Array[Dictionary] = []
	if not _menger_store.get_extracted_slip_ids().is_empty():
		candidates.append({
			"id": "slip_stack",
			"min": MengerRelicCatalog.DESK_SLOT_SLIP_STACK + Vector3(-0.08, -0.01, -0.10),
			"max": MengerRelicCatalog.DESK_SLOT_SLIP_STACK + Vector3(0.08, 0.05, 0.10),
		})
	if _menger_store.has_codex():
		candidates.append({
			"id": MengerRelicCatalog.ID_CODEX,
			"min": MengerRelicCatalog.DESK_SLOT_CODEX + Vector3(-0.10, -0.01, -0.13),
			"max": MengerRelicCatalog.DESK_SLOT_CODEX + Vector3(0.10, 0.05, 0.13),
		})
	if _menger_store.has_tuning_fork():
		candidates.append({
			"id": MengerRelicCatalog.ID_TUNING_FORK,
			"min": MengerRelicCatalog.DESK_SLOT_TUNING_FORK + Vector3(-0.06, -0.01, -0.09),
			"max": MengerRelicCatalog.DESK_SLOT_TUNING_FORK + Vector3(0.06, 0.04, 0.09),
		})
	if _menger_store.is_pedestal_letter_claimed():
		candidates.append({
			"id": "pedestal_letter",
			"min": MengerRelicCatalog.DESK_SLOT_PEDESTAL_LETTER + Vector3(-0.09, -0.01, -0.11),
			"max": MengerRelicCatalog.DESK_SLOT_PEDESTAL_LETTER + Vector3(0.09, 0.04, 0.11),
		})
	if _menger_store.has_amber_loupe():
		candidates.append({
			"id": MengerRelicCatalog.ID_AMBER_LOUPE,
			"min": MengerRelicCatalog.DESK_SLOT_AMBER_LOUPE + Vector3(-0.07, -0.01, -0.10),
			"max": MengerRelicCatalog.DESK_SLOT_AMBER_LOUPE + Vector3(0.07, 0.04, 0.12),
		})
	var best_id: String = ""
	var best_dist: float = RAYCAST_MAX_DISTANCE
	for entry: Dictionary in candidates:
		var t: float = ShelfPicking.intersect_ray_aabb(
			ray_origin,
			ray_dir,
			entry["min"] as Vector3,
			entry["max"] as Vector3,
			best_dist
		)
		if t >= 0.0 and t < best_dist:
			best_dist = t
			best_id = str(entry["id"])
	return best_id


func _get_menger_desk_relic_hint(slot_id: String) -> String:
	if slot_id == "slip_stack":
		var slips: Array[String] = _menger_store.get_extracted_slip_ids() if _menger_store != null else []
		if not slips.is_empty():
			var next_id: String = slips[posmod(_menger_slip_cycle_index, slips.size())]
			return Localization.t("menger.relic.%s.title" % next_id)
	if slot_id == MengerRelicCatalog.ID_CODEX:
		return Localization.t("menger.relic.menger_codex_sub_archive.title")
	if slot_id == MengerRelicCatalog.ID_TUNING_FORK:
		return Localization.t("menger.relic.menger_tool_tuning_fork.title")
	if slot_id == "pedestal_letter":
		return Localization.t("menger.prompt.desk_pedestal_letter")
	if slot_id == MengerRelicCatalog.ID_AMBER_LOUPE:
		return Localization.t("menger.relic.menger_tool_amber_loupe.title")
	return ""


func _interact_menger_desk_relic(slot_id: String) -> void:
	if _menger_store == null:
		return
	if slot_id == "slip_stack":
		var slips: Array[String] = _menger_store.get_extracted_slip_ids()
		if slips.is_empty():
			return
		var idx: int = posmod(_menger_slip_cycle_index, slips.size())
		_menger_slip_cycle_index = (idx + 1) % slips.size()
		open_apocryphal_book_on_desk(slips[idx])
	elif slot_id == MengerRelicCatalog.ID_CODEX:
		open_apocryphal_book_on_desk(MengerRelicCatalog.ID_CODEX)
	elif slot_id == MengerRelicCatalog.ID_TUNING_FORK:
		if _audio_player != null:
			var fork_pos: Vector3 = (
				_menger_desk_fork_node.global_position
				if (_menger_desk_fork_node != null and _menger_desk_fork_node.is_inside_tree())
				else MengerRelicCatalog.DESK_SLOT_TUNING_FORK
			)
			_audio_player.play_desk_tuning_fork(fork_pos)
		if _hud != null:
			_hud.trigger_subliminal_whisper(Localization.t("menger.relic.menger_tool_tuning_fork.desc"), 3.0)
	elif slot_id == "pedestal_letter":
		_open_menger_pedestal_note()
	elif slot_id == MengerRelicCatalog.ID_AMBER_LOUPE:
		if _hud != null:
			_hud.trigger_subliminal_whisper(Localization.t("menger.relic.menger_tool_amber_loupe.desc"), 3.0)


func enter_menger_noclip(reason: String = "manual") -> bool:
	if _in_menger_noclip:
		return false
	if _is_modal_open() and reason != "apocrypha_gate" and reason != "admin_debug":
		return false
	if _menger_rig == null:
		return false

	_pre_menger_walking = _preferred_aim_locked
	_pre_menger_lamp_on = _lamp_on

	_clear_active_watcher()
	_restore_lamp_flicker()
	_reset_psychological_transients()
	_clear_hover_highlight(true)
	if _book_anim_state.has_active_book():
		_cancel_book_interaction(true)

	_in_menger_noclip = true
	_mark_hover_dirty()
	_hovered_menger_beacon = false
	_hovered_menger_relic_niche = false
	_menger_edge_push_sec = 0.0
	_menger_abort_confirm_remaining = 0.0
	_menger_niche_hint_dir = Vector2i.ZERO
	_menger_niche_hint_remaining = 0.0
	_menger_last_cooldown_tenths = -1
	_walk_velocity = Vector3.ZERO
	_set_library_world_visible(false)
	var owned_ids: Array[String] = _menger_store.get_extracted_relic_ids() if _menger_store != null else []
	var exp_seed: int = int(Time.get_ticks_usec()) ^ int(_event_rng.randi())
	var dread_stage: int = _scheduler.get_dread_stage() if _scheduler != null else 0
	_menger_expedition.begin_expedition(exp_seed, dread_stage, owned_ids)
	_menger_rig.set_active(true)
	_menger_rig.set_pedestal_letter_visible(
		_menger_store == null or not _menger_store.is_pedestal_letter_claimed()
	)
	_menger_rig.apply_sector_visual_state(_menger_expedition.evaluate_sector(Vector2i.ZERO))

	if _void_environment != null:
		_void_environment.background_color = Color(0.008, 0.008, 0.012, 1.0)

	var spawn_pos: Vector3 = MengerSpongeMath.get_spawn_position()
	if _player_body != null:
		_player_body.position = spawn_pos
		_player_body.velocity = Vector3.ZERO
	_target_yaw = 0.0
	_current_yaw = 0.0
	_prev_camera_yaw = _current_yaw
	_target_pitch = 0.0
	_current_pitch = 0.0
	if _camera_pivot != null:
		_camera_pivot.position = Vector3(0.0, MengerSpongeMath.PLAYER_EYE_HEIGHT, 0.0)
		_camera_pivot.rotation = Vector3.ZERO

	_menger_rig.update_shader_focus(_get_safe_camera_world_pos())
	if DisplayServer.get_name() != "headless":
		_set_mouse_captured(true)

	if _atmosphere_overlay != null:
		_atmosphere_overlay.trigger_visual_pulse("cold_flash", 0.78, 1.4)
		_atmosphere_overlay.trigger_visual_pulse("tunnel_squeeze", 0.55, 1.1)
	if _audio_player != null:
		_audio_player.set_menger_mode(true)
		_audio_player.duck_ambient(3.0, 0.15)
		_audio_player.play_psychological_sfx_2d("abyss_infrasound", 0.9)
	if _hud != null:
		_hud.set_menger_mode(true)
		_hud.set_shelves_raised(false)
		_hud.set_shelves_toggle_visible(false)
		_hud.trigger_subliminal_whisper(Localization.t("whisper.menger_out_of_catalog"), 2.8)
		_update_menger_hud_status()

	return true


func exit_menger_noclip() -> bool:
	if not _in_menger_noclip:
		return false

	_in_menger_noclip = false
	_mark_hover_dirty()
	_hovered_menger_beacon = false
	_hovered_menger_relic_niche = false
	_menger_edge_push_sec = 0.0
	_menger_edge_cooldown_sec = MENGER_EDGE_REENTRY_COOLDOWN_SEC
	_menger_abort_confirm_remaining = 0.0
	_menger_niche_hint_dir = Vector2i.ZERO
	_menger_niche_hint_remaining = 0.0
	_menger_last_cooldown_tenths = -1
	_walk_velocity = Vector3.ZERO

	if _menger_rig != null:
		_menger_rig.set_active(false)
	_set_library_world_visible(true)
	_refresh_menger_desk_relics_visuals()

	if _camera_pivot != null:
		_camera_pivot.position = Vector3(0.0, PLAYER_EYE_HEIGHT, 0.0)
	if _void_environment != null:
		_void_environment.background_color = VOID_BG_COLOR
	_apply_environment_atmosphere()
	_apply_effective_lamp_lighting()
	if _audio_player != null:
		_audio_player.set_menger_mode(false)
	if _hud != null:
		_hud.set_menger_mode(false)
		_hud.clear_status()
		_hud.set_shelves_toggle_visible(true)
	_sync_shelves_raised_ui()

	_return_to_desk()
	_preferred_aim_locked = _pre_menger_walking
	_sync_mouse_capture()

	if _atmosphere_overlay != null:
		_atmosphere_overlay.trigger_visual_pulse("cold_flash", 0.50, 0.60)

	return true


func _resolve_source_dominant_color(source_id: String, fallback_hex: String = "") -> String:
	var clean_id: String = source_id.strip_edges()
	if _snapshot != null and not clean_id.is_empty():
		var src: SourceRecord = _snapshot.get_source(clean_id)
		if src != null:
			var dom: String = src.dominant_color.strip_edges()
			if not dom.is_empty() and Color.html_is_valid(dom):
				return dom
	var clean_fb: String = fallback_hex.strip_edges()
	if not clean_fb.is_empty() and Color.html_is_valid(clean_fb):
		return clean_fb
	return ""


func _kill_recent_book_hover_tweens() -> void:
	for k: Variant in _recent_book_hover_tweens.keys():
		var tw_var: Variant = _recent_book_hover_tweens[k]
		if tw_var is Tween and (tw_var as Tween).is_valid():
			(tw_var as Tween).kill()
	_recent_book_hover_tweens.clear()


func _set_recent_book_craft_hover(index: int) -> void:
	var target_idx: int = index if (index >= 0 and index < _recent_books_craft_entries.size()) else -1
	if target_idx == _hovered_recent_book_index:
		return
	if _hovered_recent_book_index >= 0 and _hovered_recent_book_index < _recent_books_craft_entries.size():
		_apply_recent_book_craft_hover_offset(_hovered_recent_book_index, false)
	_hovered_recent_book_index = target_idx
	if _hovered_recent_book_index >= 0:
		_apply_recent_book_craft_hover_offset(_hovered_recent_book_index, true)


func _apply_recent_book_craft_hover_offset(index: int, hovered: bool) -> void:
	if index < 0 or index >= _recent_books_craft_entries.size():
		return
	var entry: Dictionary = _recent_books_craft_entries[index]
	var node_var: Variant = entry.get("node", null)
	if not (node_var is Node3D) or not is_instance_valid(node_var):
		return
	var prev_tw_var: Variant = _recent_book_hover_tweens.get(index, null)
	if prev_tw_var is Tween and (prev_tw_var as Tween).is_valid():
		(prev_tw_var as Tween).kill()
	_recent_book_hover_tweens.erase(index)
	var base_pos: Vector3 = entry.get("base_local_pos", (node_var as Node3D).position) as Vector3
	var target_pos: Vector3 = base_pos + (Vector3(0.0, RECENT_BOOK_HOVER_LIFT_Y, RECENT_BOOK_HOVER_SLIDE_Z) if hovered else Vector3.ZERO)
	if is_inside_tree():
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(node_var as Node3D, "position", target_pos, RECENT_BOOK_HOVER_TWEEN_SEC)
		tw.tween_callback(func() -> void: _recent_book_hover_tweens.erase(index))
		_recent_book_hover_tweens[index] = tw
	else:
		(node_var as Node3D).position = target_pos