class_name FolderMediaAdapter
extends RefCounted

const MAX_FILES: int = 500
const SUPPORTED_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "txt", "md"]


static func import_folder(
	snapshot: CatalogSnapshot,
	folder_path: String,
	custom_title: String = "",
	dominant_color: String = "",
	recursive: bool = false
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_folder: String = AdapterUtils.normalize_slashes(folder_path)
	if normalized_folder.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho da pasta vazio.")

	var fs_folder: String = AdapterUtils.to_filesystem_path(normalized_folder)
	if not DirAccess.dir_exists_absolute(fs_folder):
		return ImportResult.failure(
			"FOLDER_NOT_FOUND",
			"Pasta não encontrada no disco: %s" % normalized_folder
		)

	var warnings: Array[String] = []
	var collected_files: Array[String] = []
	_scan_directory(fs_folder, "", recursive, collected_files)
	collected_files.sort()

	if collected_files.is_empty():
		return ImportResult.failure(
			"EMPTY_FOLDER",
			"Nenhum arquivo suportado (.png, .jpg, .webp, .txt, .md) encontrado em: %s" % normalized_folder
		)

	var total_found: int = collected_files.size()
	if total_found > MAX_FILES:
		warnings.append(
			"Pasta contém %d arquivos suportados; importação limitada aos primeiros %d." % [total_found, MAX_FILES]
		)
		collected_files = collected_files.slice(0, MAX_FILES)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var folder_name: String = normalized_folder.get_file()
	if folder_name.is_empty():
		folder_name = "pasta_importada"
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else folder_name
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0

	var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, normalized_folder)
	if target_source == null:
		var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, resolved_title)
		source_ids[new_source_id] = true
		var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
		var current_year: int = int(now_dict.get("year", 0))
		var current_date: String = Time.get_date_string_from_system(true)
		target_source = SourceRecord.new(
			new_source_id,
			resolved_title,
			"image_folder",
			current_year,
			current_date,
			normalized_folder,
			collected_files.size(),
			"file",
			clean_color,
			"Pasta local importada (%d arquivos suportados)." % collected_files.size()
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if target_source.item_count != collected_files.size():
			target_source.item_count = collected_files.size()
			source_changed = true
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	var folder_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(folder_name, 32))
	var base_tags: Array[String] = []
	if not folder_tag.is_empty():
		base_tags.append(folder_tag)

	for rel_path: String in collected_files:
		var locator: String = "file:" + rel_path
		if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator):
			skipped_items += 1
			continue

		var file_name: String = rel_path.get_file()
		var item_title: String = file_name.get_basename()
		if item_title.is_empty():
			item_title = file_name

		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anchor_id] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			item_title,
			"",
			"",
			base_tags,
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
		warnings
	)


static func _scan_directory(
	abs_dir_path: String,
	rel_prefix: String,
	recursive: bool,
	out_files: Array[String]
) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir_path)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return

	var subdirs: Array[String] = []
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if dir.current_is_dir():
			if recursive:
				subdirs.append(entry)
		else:
			var ext: String = entry.get_extension().to_lower()
			if SUPPORTED_EXTENSIONS.has(ext):
				var rel_path: String = entry if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, entry]
				out_files.append(rel_path)

	dir.list_dir_end()

	if recursive:
		subdirs.sort()
		for subdir: String in subdirs:
			var child_abs: String = abs_dir_path.path_join(subdir)
			var child_rel: String = subdir if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, subdir]
			_scan_directory(child_abs, child_rel, true, out_files)