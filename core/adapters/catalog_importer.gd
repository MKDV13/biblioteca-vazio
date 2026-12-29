class_name CatalogImporter
extends RefCounted

const IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
const OFFICE_PDF_EXTENSIONS: Array[String] = ["pdf", "docx", "xlsx", "xlsm", "pptx"]
const LEGACY_OFFICE_EXTENSIONS: Array[String] = ["doc", "xls", "ppt"]


static func import_path(
	snapshot: CatalogSnapshot,
	raw_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(raw_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Informe um caminho de pasta ou arquivo.")

	var fs_path: String = AdapterUtils.to_filesystem_path(normalized_path)
	if DirAccess.dir_exists_absolute(fs_path):
		if ObsidianVaultAdapter.is_obsidian_vault(normalized_path):
			return ObsidianVaultAdapter.import_vault(
				snapshot,
				normalized_path,
				custom_title,
				dominant_color
			)
		return FolderMediaAdapter.import_folder(
			snapshot,
			normalized_path,
			custom_title,
			dominant_color,
			true
		)

	if not FileAccess.file_exists(normalized_path):
		return ImportResult.failure(
			"PATH_NOT_FOUND",
			"Caminho não encontrado no disco: %s" % normalized_path
		)

	var ext: String = normalized_path.get_extension().to_lower()
	if ext == "zip":
		return NotionZipAdapter.import_zip_file(snapshot, normalized_path, custom_title, dominant_color)
	if ext == "csv":
		return TextCsvAdapter.import_csv_file(snapshot, normalized_path, custom_title, dominant_color)
	if ext == "json":
		return TextCsvAdapter.import_catalog_json(snapshot, normalized_path)
	if ext == "txt" or ext == "md":
		return TextCsvAdapter.import_text_file(snapshot, normalized_path, custom_title, dominant_color)
	if IMAGE_EXTENSIONS.has(ext):
		return _import_single_image_file(snapshot, normalized_path, custom_title, dominant_color)
	if OFFICE_PDF_EXTENSIONS.has(ext):
		return OfficePdfAdapter.import_document(snapshot, normalized_path, custom_title, dominant_color)
	if LEGACY_OFFICE_EXTENSIONS.has(ext):
		return ImportResult.failure(
			"UNSUPPORTED_FORMAT",
			"Formato legado '.%s' não é suportado. Converta para o formato moderno (.docx, .xlsx ou .pptx)." % ext
		)

	var ext_label: String = "." + ext if not ext.is_empty() else "(sem extensão)"
	return ImportResult.failure(
		"UNSUPPORTED_FORMAT",
		"Formato '%s' não é suportado (suportados: pasta, .zip, .csv, .json, .txt, .md, .png, .jpg, .jpeg, .webp, .pdf, .docx, .xlsx, .xlsm, .pptx)." % ext_label
	)


static func _import_single_image_file(
	snapshot: CatalogSnapshot,
	normalized_path: String,
	custom_title: String,
	dominant_color: String
) -> ImportResult:
	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var file_name: String = normalized_path.get_file()
	var default_title: String = file_name.get_basename()
	if default_title.is_empty():
		default_title = file_name
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else default_title
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0

	var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, normalized_path)
	if target_source == null:
		var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, resolved_title)
		source_ids[new_source_id] = true
		var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
		target_source = SourceRecord.new(
			new_source_id,
			resolved_title,
			"image_file",
			int(now_dict.get("year", 0)),
			Time.get_date_string_from_system(true),
			normalized_path,
			1,
			"file",
			clean_color,
			"Imagem avulsa importada (%s)." % file_name
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	var locator: String = "file:" + file_name
	if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator):
		skipped_items += 1
	else:
		var image_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(default_title, 32))
		var tags: Array[String] = []
		if not image_tag.is_empty():
			tags.append(image_tag)

		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anchor_id] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			resolved_title,
			"",
			"",
			tags,
			{}
		))
		added_anchors += 1

	if added_sources > 0 or updated_sources > 0 or added_anchors > 0:
		AdapterUtils.touch_updated_at(next_snapshot)

	return ImportResult.success(
		next_snapshot,
		added_sources,
		updated_sources,
		added_anchors,
		skipped_items,
		[]
	)