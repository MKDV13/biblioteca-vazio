class_name TestLote19DataFoundation
extends RefCounted

const TMP_STATE_PATH: String = "user://test_lote19_reading_state.json"
const TMP_SETTINGS_PATH: String = "user://test_lote19_settings.cfg"
const TMP_EXPORT_MD_PATH: String = "user://test_lote19_export.md"
const TMP_PERF_CSV_PATH: String = "user://test_lote19_perf.csv"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_reading_state_store_roundtrip_progress_recent_favorites_and_clamp", "callable": Callable(self, "test_reading_state_store_roundtrip_progress_recent_favorites_and_clamp")},
		{"name": "test_user_settings_defaults_clamping_roundtrip_and_hd4000_scale", "callable": Callable(self, "test_user_settings_defaults_clamping_roundtrip_and_hd4000_scale")},
		{"name": "test_markdown_exporter_natural_order_labels_tags_and_file", "callable": Callable(self, "test_markdown_exporter_natural_order_labels_tags_and_file")},
		{"name": "test_performance_smoke_on_large_import_and_cow", "callable": Callable(self, "test_performance_smoke_on_large_import_and_cow")},
	]


func _cleanup_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func test_reading_state_store_roundtrip_progress_recent_favorites_and_clamp() -> bool:
	var bak_path: String = TMP_STATE_PATH + CatalogRepository.BACKUP_SUFFIX
	var tmp_path: String = TMP_STATE_PATH + CatalogRepository.TEMP_SUFFIX
	_cleanup_file(TMP_STATE_PATH)
	_cleanup_file(bak_path)
	_cleanup_file(tmp_path)

	var store: ReadingStateStore = ReadingStateStore.new()
	store.record_open("src_a", 2, 10, "page:3", 1000)
	store.record_open("src_b", 99, 5, "page:5", 2000)
	store.record_open("src_c", -4, 4, "page:1", 3000)
	store.set_favorite("src_b", true)
	store.update_position("src_a", 4, 10, "page:5", 4000)

	if not store.is_dirty():
		printerr("  Store deveria estar dirty após mutações.")
		return false
	if store.get_last_page_index("src_b") != 4:
		printerr("  Clamp superior falhou para src_b: %d" % store.get_last_page_index("src_b"))
		return false
	if store.get_last_page_index("src_c") != 0:
		printerr("  Clamp inferior falhou para src_c: %d" % store.get_last_page_index("src_c"))
		return false

	var recents: PackedStringArray = store.get_recent_sources(2, "src_a")
	if recents.size() != 2 or recents[0] != "src_c" or recents[1] != "src_b":
		printerr("  Ordem de recentes incorreta: %s" % str(recents))
		return false

	var passed: bool = true
	if store.save_to_path(TMP_STATE_PATH) != OK:
		printerr("  save_to_path falhou.")
		passed = false
	elif store.is_dirty():
		printerr("  Store não deveria estar dirty após save OK.")
		passed = false

	var reloaded: ReadingStateStore = ReadingStateStore.new()
	if passed and reloaded.load_from_path(TMP_STATE_PATH) != OK:
		printerr("  load_from_path falhou.")
		passed = false

	if passed:
		var state_a: Dictionary = reloaded.get_state("src_a")
		if int(state_a.get("last_page_index", -1)) != 4 or str(state_a.get("last_locator", "")) != "page:5":
			printerr("  Estado recarregado de src_a divergente: %s" % str(state_a))
			passed = false
		elif not is_equal_approx(float(state_a.get("progress", 0.0)), 0.5):
			printerr("  Progresso de src_a deveria ser 0.5, obteve %s" % str(state_a.get("progress", 0.0)))
			passed = false
		elif int(state_a.get("open_count", 0)) != 1:
			printerr("  update_position não deveria incrementar open_count.")
			passed = false
		elif not reloaded.is_favorite("src_b") or reloaded.is_favorite("src_a"):
			printerr("  Favoritos divergentes após reload.")
			passed = false
		elif reloaded.get_last_page_index("src_a", 2) != 1:
			printerr("  Clamp dinâmico por total_items falhou.")
			passed = false

		reloaded.remove_source("src_c")
		if not reloaded.get_state("src_c").is_empty():
			printerr("  remove_source falhou.")
			passed = false
		reloaded.clear()
		if not reloaded.get_recent_sources(5).is_empty():
			printerr("  clear falhou.")
			passed = false

	var c1: bool = _cleanup_file(TMP_STATE_PATH)
	var c2: bool = _cleanup_file(bak_path)
	var c3: bool = _cleanup_file(tmp_path)
	if not (c1 and c2 and c3):
		printerr("  Falha ao limpar arquivos temporários de ReadingStateStore.")
		passed = false

	return passed


func test_user_settings_defaults_clamping_roundtrip_and_hd4000_scale() -> bool:
	var tmp_path: String = TMP_SETTINGS_PATH + CatalogRepository.TEMP_SUFFIX
	_cleanup_file(TMP_SETTINGS_PATH)
	_cleanup_file(tmp_path)

	var settings: UserSettings = UserSettings.new()
	if settings.mood_preset != "amber_vigil" or settings.reader_theme != "sepia_night":
		printerr("  Defaults inesperados em UserSettings.")
		return false
	if not is_equal_approx(settings.resolve_3d_scale("Intel(R) HD Graphics 4000"), 0.75):
		printerr("  resolve_3d_scale deveria retornar 0.75 para Intel HD Graphics 4000.")
		return false
	if not is_equal_approx(settings.resolve_3d_scale("NVIDIA GeForce RTX 4060"), 1.0):
		printerr("  resolve_3d_scale deveria retornar 1.0 para GPU moderna.")
		return false

	settings.apply_from_dictionary({
		"master_volume": 5.0,
		"ambient_volume": -2.0,
		"mouse_sensitivity": 0.9,
		"fov_deg": 120.0,
		"grain_intensity": -1.0,
		"reader_font_size": 99,
		"reader_column_width": 100,
		"mood_preset": "invalido",
		"event_profile": "contemplative",
		"reader_theme": "high_contrast",
		"render_scale_profile": "balanced_85",
		"muted": true,
		"invert_y": true,
		"postit_color_labels": {"pink": "Urgente", "yellow": "   "},
	})
	if not is_equal_approx(settings.master_volume, 1.0) or not is_equal_approx(settings.ambient_volume, 0.0):
		printerr("  Clamping de volume falhou.")
		return false
	if not is_equal_approx(settings.mouse_sensitivity, UserSettings.MAX_MOUSE_SENSITIVITY):
		printerr("  Clamping de sensibilidade falhou.")
		return false
	if not is_equal_approx(settings.fov_deg, UserSettings.MAX_FOV_DEG):
		printerr("  Clamping de FOV falhou.")
		return false
	if settings.reader_font_size != UserSettings.MAX_READER_FONT_SIZE or settings.reader_column_width != UserSettings.MIN_READER_COLUMN_WIDTH:
		printerr("  Clamping de leitor 2D falhou.")
		return false
	if settings.mood_preset != "amber_vigil" or settings.event_profile != "contemplative":
		printerr("  Sanitização de presets falhou.")
		return false
	if str(settings.postit_color_labels.get("pink", "")) != "Urgente" or str(settings.postit_color_labels.get("yellow", "")) != "Nota":
		printerr("  Sanitização de rótulos de post-it falhou.")
		return false
	if not is_equal_approx(settings.resolve_3d_scale("Intel(R) HD Graphics 4000"), 0.85):
		printerr("  Perfil explícito balanced_85 deveria retornar 0.85.")
		return false

	var passed: bool = true
	if settings.save_to_path(TMP_SETTINGS_PATH) != OK:
		printerr("  save_to_path falhou para UserSettings.")
		passed = false

	var reloaded: UserSettings = UserSettings.new()
	if passed and reloaded.load_from_path(TMP_SETTINGS_PATH) != OK:
		printerr("  load_from_path falhou para UserSettings.")
		passed = false
	elif passed:
		if reloaded.muted != true or reloaded.invert_y != true or reloaded.reader_theme != "high_contrast":
			printerr("  Roundtrip ConfigFile falhou em UserSettings.")
			passed = false
		elif str(reloaded.postit_color_labels.get("pink", "")) != "Urgente":
			printerr("  Rótulo customizado de post-it perdido no roundtrip.")
			passed = false

	var c1: bool = _cleanup_file(TMP_SETTINGS_PATH)
	var c2: bool = _cleanup_file(tmp_path)
	if not (c1 and c2):
		printerr("  Falha ao limpar arquivos temporários de UserSettings.")
		passed = false

	return passed


func test_markdown_exporter_natural_order_labels_tags_and_file() -> bool:
	var src: SourceRecord = SourceRecord.new(
		"src_exp",
		"Caderno de Campo",
		"notebook_scan",
		2026,
		"2026-12-25",
		"user://campo.pdf",
		20,
		"page",
		"#8C3B2B",
		"Teste de exportação"
	)
	var empty_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "exp", "2026-12-25T00:00:00Z", [src], [])
	var empty_md: String = MarkdownExporter.export_source_postits_markdown(empty_snap, "src_exp")
	if not empty_md.contains("# Caderno de Campo") or not empty_md.contains("Nenhum post-it registrado"):
		printerr("  Fallback de exportação sem post-its inválido.")
		return false

	var snap: CatalogSnapshot = empty_snap
	var r1: AnchorMutationResult = CatalogEditor.create_postit(snap, "src_exp", "page:10", "Nota dez\nSegunda linha", ["final", "revisar"], "pink")
	var r2: AnchorMutationResult = CatalogEditor.create_postit(r1.snapshot, "src_exp", "page:2", "Nota dois", ["inicio"], "blue")
	var r3: AnchorMutationResult = CatalogEditor.create_postit(r2.snapshot, "src_exp", "page:1", "Nota um", [], "yellow")
	if not r3.ok or r3.snapshot == null:
		return false

	var md: String = MarkdownExporter.export_source_postits_markdown(r3.snapshot, "src_exp", {"pink": "Crítico"})
	var idx_1: int = md.find("## page:1\n")
	var idx_2: int = md.find("## page:2\n")
	var idx_10: int = md.find("## page:10\n")
	if idx_1 == -1 or idx_2 == -1 or idx_10 == -1 or not (idx_1 < idx_2 and idx_2 < idx_10):
		printerr("  Ordenação natural de páginas falhou (idx=%d, %d, %d)." % [idx_1, idx_2, idx_10])
		return false
	if not md.contains("[Crítico · `pink`]") or not md.contains("#final #revisar") or not md.contains("  > Segunda linha"):
		printerr("  Conteúdo exportado incompleto:\n%s" % md)
		return false

	var passed: bool = true
	if MarkdownExporter.export_source_postits_to_file(r3.snapshot, "src_exp", TMP_EXPORT_MD_PATH, {"pink": "Crítico"}) != OK:
		printerr("  export_source_postits_to_file falhou.")
		passed = false
	else:
		var file: FileAccess = FileAccess.open(TMP_EXPORT_MD_PATH, FileAccess.READ)
		if file == null:
			printerr("  Falha ao reler Markdown exportado.")
			passed = false
		else:
			var disk_md: String = file.get_as_text()
			file.close()
			if disk_md != md:
				printerr("  Conteúdo do arquivo exportado diverge da string gerada.")
				passed = false

	if not _cleanup_file(TMP_EXPORT_MD_PATH):
		printerr("  Falha ao limpar Markdown exportado temporário.")
		passed = false

	return passed


func test_performance_smoke_on_large_import_and_cow() -> bool:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("id,Title,Date,Tags,Note")
	for idx: int in range(1, 501):
		lines.append("item_%04d,\"Entrada %d\",2026-12-25,\"#Lote, perf\",\"Linha descritiva %d\"" % [idx, idx, idx])
	var csv_payload: String = "\n".join(lines)

	var base: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "perf", "2026-12-25T00:00:00Z", [], [])
	var t0: int = Time.get_ticks_msec()
	var imp: ImportResult = TextCsvAdapter.import_csv_text(base, csv_payload, TMP_PERF_CSV_PATH, "Perf CSV")
	if not imp.ok or imp.snapshot == null or imp.added_anchors != 500:
		printerr("  Importação CSV de 500 linhas falhou: ok=%s anc=%d msg=%s" % [str(imp.ok), imp.added_anchors, imp.error_message])
		return false

	var src_id: String = imp.snapshot.sources[0].id
	var cur: CatalogSnapshot = imp.snapshot
	for p: int in range(25):
		var mut: AnchorMutationResult = CatalogEditor.create_postit(cur, src_id, "row:item_%04d" % (p + 1), "Nota %d" % p)
		if not mut.ok or mut.snapshot == null:
			printerr("  create_postit no smoke de perf falhou na iteração %d." % p)
			return false
		cur = mut.snapshot

	var elapsed_ms: int = Time.get_ticks_msec() - t0
	if cur.anchors.size() != 525 or imp.snapshot.anchors.size() != 500:
		printerr("  Contagens pós-CoW incorretas: cur=%d orig=%d" % [cur.anchors.size(), imp.snapshot.anchors.size()])
		return false
	if elapsed_ms > 5000:
		printerr("  Smoke de performance excedeu 5000 ms: %d ms" % elapsed_ms)
		return false

	return true
