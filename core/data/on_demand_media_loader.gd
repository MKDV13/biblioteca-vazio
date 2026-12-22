class_name OnDemandMediaLoader
extends RefCounted

const MAX_CACHE_ENTRIES: int = 3
const IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
const TEXT_EXTENSIONS: Array[String] = ["txt", "md"]
const DIRECT_CANDIDATE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "txt", "md"]

var _cache: Dictionary = {}
var _cache_order: Array[String] = []


func load_item(source: SourceRecord, locator: String) -> MediaLoadResult:
	if source == null or source.path.strip_edges().is_empty():
		return MediaLoadResult.failure(
			"missing",
			"MISSING_SOURCE_PATH",
			"A fonte não possui caminho configurado."
		)

	var raw_path: String = source.path.strip_edges()
	var clean_locator: String = locator.strip_edges()
	var cache_key: String = _make_cache_key(source.id, raw_path, clean_locator)
	if _cache.has(cache_key):
		_touch_cache_key(cache_key)
		return _cache[cache_key] as MediaLoadResult

	var result: MediaLoadResult = null
	if FileAccess.file_exists(raw_path):
		result = _load_direct_file(raw_path)
	elif _directory_exists(raw_path):
		result = _load_from_directory_locator(raw_path, clean_locator)
	else:
		result = MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			"Arquivo ou diretório não encontrado no disco: %s" % raw_path,
			raw_path
		)

	if result.ok:
		_put_cache(cache_key, result)

	return result


func preload_neighbors(items: Array[ShelfItem], current_index: int) -> void:
	if items.is_empty() or current_index < 0 or current_index >= items.size():
		return

	var neighbor_indices: Array[int] = [current_index - 1, current_index + 1]
	for idx: int in neighbor_indices:
		if idx < 0 or idx >= items.size():
			continue
		var neighbor: ShelfItem = items[idx]
		if neighbor == null or neighbor.source == null:
			continue
		var key: String = _make_cache_key(
			neighbor.source.id,
			neighbor.source.path.strip_edges(),
			neighbor.locator.strip_edges()
		)
		if not _cache.has(key):
			load_item(neighbor.source, neighbor.locator)

	# Mantém o item atual como mais recente no cache
	var current_item: ShelfItem = items[current_index]
	if current_item != null and current_item.source != null:
		var current_key: String = _make_cache_key(
			current_item.source.id,
			current_item.source.path.strip_edges(),
			current_item.locator.strip_edges()
		)
		if _cache.has(current_key):
			_touch_cache_key(current_key)


func get_cache_size() -> int:
	return _cache.size()


func clear_cache() -> void:
	_cache.clear()
	_cache_order.clear()


func _load_from_directory_locator(dir_path: String, clean_locator: String) -> MediaLoadResult:
	if not clean_locator.begins_with("page:"):
		return MediaLoadResult.failure(
			"missing",
			"UNRESOLVED_DIRECTORY_LOCATOR",
			"Locator '%s' não aponta para um arquivo direto em '%s'." % [clean_locator, dir_path],
			dir_path
		)

	var page_token: String = clean_locator.substr(5).strip_edges()
	if page_token.is_empty():
		return MediaLoadResult.failure(
			"missing",
			"EMPTY_PAGE_TOKEN",
			"Locator de página sem índice em '%s'." % dir_path,
			dir_path
		)

	var prefixes: Array[String] = [page_token, "page_" + page_token]
	for prefix: String in prefixes:
		for ext: String in DIRECT_CANDIDATE_EXTENSIONS:
			var candidate: String = dir_path.path_join("%s.%s" % [prefix, ext])
			if FileAccess.file_exists(candidate):
				return _load_direct_file(candidate)

	return MediaLoadResult.failure(
		"missing",
		"PAGE_FILE_NOT_FOUND",
		"Nenhum arquivo direto encontrado para '%s' em '%s'." % [clean_locator, dir_path],
		dir_path
	)


func _load_direct_file(path: String) -> MediaLoadResult:
	var ext: String = path.get_extension().to_lower()
	if IMAGE_EXTENSIONS.has(ext):
		var fs_path: String = _to_filesystem_path(path)
		var loaded_image: Image = Image.load_from_file(fs_path)
		if loaded_image == null or loaded_image.is_empty():
			return MediaLoadResult.failure(
				"unsupported",
				"IMAGE_DECODE_ERROR",
				"Falha ao decodificar imagem: %s" % path,
				path
			)
		return MediaLoadResult.success_image(path, loaded_image)

	if TEXT_EXTENSIONS.has(ext):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			return MediaLoadResult.failure(
				"missing",
				"FILE_OPEN_ERROR",
				"Falha ao abrir arquivo de texto (%s): código %d" % [path, FileAccess.get_open_error()],
				path
			)
		var content: String = file.get_as_text()
		file.close()
		return MediaLoadResult.success_text(path, content)

	var ext_label: String = "." + ext if not ext.is_empty() else "(sem extensão)"
	return MediaLoadResult.failure(
		"unsupported",
		"UNSUPPORTED_FORMAT",
		"Formato '%s' não é suportado pelo leitor 2D neste lote: %s" % [ext_label, path],
		path
	)


func _directory_exists(path: String) -> bool:
	return DirAccess.dir_exists_absolute(_to_filesystem_path(path))


func _to_filesystem_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


func _make_cache_key(source_id: String, raw_path: String, clean_locator: String) -> String:
	return "%s|%s|%s" % [source_id, raw_path, clean_locator]


func _put_cache(key: String, result: MediaLoadResult) -> void:
	if _cache.has(key):
		_cache[key] = result
		_touch_cache_key(key)
		return

	while _cache_order.size() >= MAX_CACHE_ENTRIES:
		var oldest_key: String = _cache_order[0]
		_cache_order.remove_at(0)
		_cache.erase(oldest_key)

	_cache[key] = result
	_cache_order.append(key)


func _touch_cache_key(key: String) -> void:
	var idx: int = _cache_order.find(key)
	if idx != -1:
		_cache_order.remove_at(idx)
	_cache_order.append(key)