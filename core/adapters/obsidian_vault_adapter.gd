class_name ObsidianVaultAdapter
extends RefCounted

const SOURCE_TYPE: String = "obsidian_vault"
const MAX_DIR_DEPTH: int = 16
const MULTI_SHELF_N1_THRESHOLD: int = 5
const FLAT_PARTITION_THRESHOLD: int = 100
const FLAT_PARTITION_CHUNK_SIZE: int = 100
const MAX_NOTE_BYTES: int = 4 * 1024 * 1024
const PARTITION_LABEL_MAX_CHARS: int = 24
const GENERAL_ROW_NAME: String = "Geral"
const ATTACHMENTS_ROW_NAME: String = "Anexos"

const ATTACHMENT_EXTENSIONS: Array[String] = [
	"png", "jpg", "jpeg", "webp", "pdf", "txt", "csv",
]

const IGNORED_DIR_NAMES: Array[String] = [
	".obsidian",
	".trash",
	".git",
	".hg",
	".svn",
	".vscode",
	".idea",
	".venv",
	"venv",
	"__pycache__",
	"node_modules",
	"$recycle.bin",
	"system volume information",
]

const IGNORED_FILE_NAMES: Array[String] = [
	".ds_store",
	"thumbs.db",
	"desktop.ini",
]


static func is_obsidian_vault(folder_path: String) -> bool:
	var normalized: String = AdapterUtils.normalize_slashes(folder_path)
	if normalized.is_empty():
		return false
	var fs_folder: String = AdapterUtils.to_filesystem_path(normalized)
	if not DirAccess.dir_exists_absolute(fs_folder):
		return false
	return DirAccess.dir_exists_absolute(fs_folder.path_join(".obsidian"))


static func import_vault(
	snapshot: CatalogSnapshot,
	vault_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_vault: String = AdapterUtils.normalize_slashes(vault_path)
	if normalized_vault.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do vault vazio.")

	var fs_vault: String = AdapterUtils.to_filesystem_path(normalized_vault)
	if not DirAccess.dir_exists_absolute(fs_vault):
		return ImportResult.failure(
			"FOLDER_NOT_FOUND",
			"Pasta do vault não encontrada no disco: %s" % normalized_vault
		)

	if not DirAccess.dir_exists_absolute(fs_vault.path_join(".obsidian")):
		return ImportResult.failure(
			"NOT_OBSIDIAN_VAULT",
			"Pasta não contém o diretório '.obsidian': %s" % normalized_vault
		)

	var warnings: Array[String] = []
	var vault_title: String = custom_title.strip_edges()
	if vault_title.is_empty():
		vault_title = normalized_vault.get_file()
	if vault_title.is_empty():
		vault_title = "obsidian_vault"
	var vault_slug: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(vault_title, 48))
	if vault_slug.is_empty():
		vault_slug = "obsidian_vault"
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

	# 1. Leitura somente-leitura de attachmentFolderPath em .obsidian/app.json
	var att_rel_dir: String = _read_attachment_folder_path(fs_vault, warnings)
	var att_dir_norm: String = ""
	var att_dir_key: String = ""
	var collected_attachments: Array[Dictionary] = []

	if not att_rel_dir.is_empty():
		var att_fs_dir: String = fs_vault.path_join(att_rel_dir)
		if DirAccess.dir_exists_absolute(att_fs_dir):
			att_dir_norm = normalized_vault.path_join(att_rel_dir)
			att_dir_key = AdapterUtils.normalize_path_key(att_dir_norm)
			var att_visited: Dictionary = {}
			att_visited[AdapterUtils.normalize_path_key(att_fs_dir)] = true
			_scan_attachments_recursive(
				att_fs_dir,
				att_rel_dir,
				"",
				0,
				att_visited,
				collected_attachments,
				warnings
			)
		else:
			warnings.append("Pasta de anexos configurada em .obsidian/app.json não encontrada: %s" % att_rel_dir)

	# 2. Varredura segura das notas Markdown do vault (MAX_DIR_DEPTH = 16 + proteção contra symlinks/loops)
	var collected_notes: Array[Dictionary] = []
	var visited_dirs: Dictionary = {}
	visited_dirs[AdapterUtils.normalize_path_key(fs_vault)] = true
	_scan_notes_recursive(
		fs_vault,
		normalized_vault,
		"",
		[],
		0,
		att_dir_key,
		visited_dirs,
		collected_notes,
		warnings
	)

	if collected_notes.is_empty() and collected_attachments.is_empty():
		return ImportResult.failure(
			"EMPTY_OBSIDIAN_VAULT",
			"Nenhuma nota Markdown ou anexo suportado encontrado no vault: %s" % normalized_vault,
			warnings
		)

	# 3. Planejamento adaptativo de topologia (sem truncamento em MAX_FILES = 500)
	var book_plans: Array[Dictionary] = _build_adaptive_book_plans(
		normalized_vault,
		vault_title,
		vault_slug,
		collected_notes,
		att_dir_norm,
		collected_attachments
	)
	_apply_flat_partitioning_to_plans(book_plans)

	# 4. Passada 1: materialização idempotente com lookup O(1) e ignore_postits = true
	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)
	var anchor_id_cursor: Dictionary = {}
	var existing_locators: Dictionary = AdapterUtils.build_anchor_locator_set(next_snapshot, true)
	var sources_by_path_key: Dictionary = {}
	for src: SourceRecord in next_snapshot.sources:
		if src == null:
			continue
		var skey: String = AdapterUtils.normalize_path_key(src.path)
		if not skey.is_empty():
			sources_by_path_key[skey] = src

	var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
	var current_year: int = int(now_dict.get("year", 0))
	var current_date: String = Time.get_date_string_from_system(true)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0
	var pending_link_records: Array[Dictionary] = []

	for plan: Dictionary in book_plans:
		var source_path: String = str(plan["source_path"])
		var book_title: String = str(plan["title"])
		var col_key: String = str(plan["shelf_collection"])
		var col_title: String = str(plan["shelf_collection_title"])
		var row_name: String = str(plan["shelf_row"])
		var row_index: int = int(plan["shelf_row_index"])
		var notes_list: Array = plan.get("notes", []) as Array
		var attachments_list: Array = plan.get("attachments", []) as Array
		var planned_count: int = notes_list.size() + attachments_list.size()
		if planned_count <= 0:
			continue

		var path_key: String = AdapterUtils.normalize_path_key(source_path)
		var target_source: SourceRecord = sources_by_path_key.get(path_key, null) as SourceRecord
		var description: String = (
			"Vault Obsidian: %s · Anexos (%d)" % [vault_title, attachments_list.size()]
			if bool(plan.get("is_attachment_source", false)) and notes_list.is_empty()
			else "Vault Obsidian: %s · %s (%d)" % [vault_title, row_name, planned_count]
		)

		if target_source == null:
			var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, book_title)
			source_ids[new_source_id] = true
			target_source = SourceRecord.new(
				new_source_id,
				book_title,
				SOURCE_TYPE,
				current_year,
				current_date,
				source_path,
				planned_count,
				"file",
				clean_color,
				description
			)
			next_snapshot.sources.append(target_source)
			sources_by_path_key[path_key] = target_source
			added_sources += 1
		else:
			var source_changed: bool = false
			if target_source.item_count != planned_count:
				target_source.item_count = planned_count
				source_changed = true
			if not clean_color.is_empty() and target_source.dominant_color != clean_color:
				target_source.dominant_color = clean_color
				source_changed = true
			if source_changed:
				updated_sources += 1

		for note_var: Variant in notes_list:
			var note_entry: Dictionary = note_var as Dictionary
			var rel_in_src: String = str(note_entry["rel_in_source"])
			var locator: String = "file:" + rel_in_src
			var loc_key: String = AdapterUtils.make_anchor_locator_key(target_source.id, locator)
			if existing_locators.has(loc_key):
				skipped_items += 1
				continue

			var abs_fs_path: String = str(note_entry["abs_fs_path"])
			var read_res: Dictionary = _read_markdown_file(abs_fs_path)
			if not bool(read_res.get("ok", false)):
				warnings.append("Nota ignorada '%s': %s" % [str(note_entry["rel_from_vault"]), str(read_res.get("error", "Erro de leitura."))])
				skipped_items += 1
				continue

			var raw_text: String = str(read_res["text"])
			var file_size: int = int(read_res["file_size"])
			var file_mtime: int = int(read_res["file_mtime"])
			var parsed: Dictionary = ObsidianMarkdownParser.parse(raw_text)

			var note_title: String = str(parsed.get("title", "")).strip_edges()
			if note_title.is_empty():
				note_title = str(note_entry["file_name"]).get_basename()
			if note_title.is_empty():
				note_title = str(note_entry["file_name"])

			var text_chars: int = int(parsed.get("text_chars", 0))
			var chapter_path: Array = (note_entry.get("chapter_path", []) as Array).duplicate()
			var item_meta: Dictionary = {
				"shelf_collection": col_key,
				"shelf_collection_title": col_title,
				"shelf_row": row_name,
				"shelf_row_index": row_index,
				"chapter_path": chapter_path,
				"vault_root": normalized_vault,
				"vault_rel_path": str(note_entry["rel_from_vault"]),
				"file_mtime": file_mtime,
				"file_size": file_size,
				"text_chars": text_chars,
				"estimated_pages": ShelfBookGroup.estimate_pages_from_text_chars(text_chars),
			}

			var partition_label: String = str(note_entry.get("obsidian_partition", "")).strip_edges()
			if not partition_label.is_empty():
				item_meta["obsidian_partition"] = partition_label

			var aliases: Array = parsed.get("aliases", []) as Array
			if not aliases.is_empty():
				item_meta["aliases"] = aliases.duplicate()

			var tags_typed: Array[String] = []
			for t_var: Variant in (parsed.get("tags", []) as Array):
				var norm_t: String = CatalogRepository.normalize_tag(str(t_var))
				if not norm_t.is_empty():
					tags_typed.append(norm_t)

			var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp", anchor_id_cursor)
			anchor_ids[new_anchor_id] = true
			var new_anchor: AnchorRecord = AnchorRecord.new(
				new_anchor_id,
				target_source.id,
				locator,
				note_title,
				str(parsed.get("date", "")),
				"",
				tags_typed,
				item_meta
			)
			next_snapshot.anchors.append(new_anchor)
			existing_locators[loc_key] = true
			added_anchors += 1

			var raw_wikilinks: Array = parsed.get("wikilinks", []) as Array
			var raw_embeds: Array = parsed.get("embeds", []) as Array
			if not raw_wikilinks.is_empty() or not raw_embeds.is_empty():
				pending_link_records.append({
					"anchor": new_anchor,
					"vault_rel_path": str(note_entry["rel_from_vault"]),
					"wikilinks": raw_wikilinks,
					"embeds": raw_embeds,
				})

		for att_var: Variant in attachments_list:
			var att_entry: Dictionary = att_var as Dictionary
			var rel_in_src: String = str(att_entry["rel_in_source"])
			var locator: String = "file:" + rel_in_src
			var loc_key: String = AdapterUtils.make_anchor_locator_key(target_source.id, locator)
			if existing_locators.has(loc_key):
				skipped_items += 1
				continue

			var abs_fs_path: String = str(att_entry["abs_fs_path"])
			var file_size: int = _get_file_size(abs_fs_path)
			var file_mtime: int = FileAccess.get_modified_time(abs_fs_path)
			var att_file_name: String = str(att_entry["file_name"])
			var att_title: String = att_file_name.get_basename()
			if att_title.is_empty():
				att_title = att_file_name

			var att_meta: Dictionary = {
				"obsidian_attachment": true,
				"shelf_collection": col_key,
				"shelf_collection_title": col_title,
				"shelf_row": row_name,
				"shelf_row_index": row_index,
				"chapter_path": (att_entry.get("chapter_path", []) as Array).duplicate(),
				"vault_root": normalized_vault,
				"vault_rel_path": str(att_entry["rel_from_vault"]),
				"file_mtime": file_mtime,
				"file_size": file_size,
			}

			var att_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp", anchor_id_cursor)
			anchor_ids[att_anchor_id] = true
			next_snapshot.anchors.append(AnchorRecord.new(
				att_anchor_id,
				target_source.id,
				locator,
				att_title,
				"",
				"",
				[],
				att_meta
			))
			existing_locators[loc_key] = true
			added_anchors += 1

	next_snapshot.rebuild_index()

	# 5. Passada 2: resolução determinística de wikilinks e embeds
	if not pending_link_records.is_empty():
		var resolver_index: Dictionary = _build_vault_resolver_index(next_snapshot, normalized_vault)
		for pending: Dictionary in pending_link_records:
			var anchor: AnchorRecord = pending["anchor"] as AnchorRecord
			var origin_rel: String = str(pending["vault_rel_path"])
			var origin_dir: String = _get_parent_dir(origin_rel)

			var raw_links: Array = pending["wikilinks"] as Array
			if not raw_links.is_empty():
				var resolved_links: Array[Dictionary] = []
				for raw_link_var: Variant in raw_links:
					var resolved: Dictionary = _resolve_link_entry(
						raw_link_var as Dictionary,
						origin_dir,
						resolver_index,
						false
					)
					resolved_links.append(resolved)
				anchor.meta["links"] = resolved_links

			var raw_embeds: Array = pending["embeds"] as Array
			if not raw_embeds.is_empty():
				var resolved_embeds: Array[Dictionary] = []
				for raw_embed_var: Variant in raw_embeds:
					var resolved_emb: Dictionary = _resolve_link_entry(
						raw_embed_var as Dictionary,
						origin_dir,
						resolver_index,
						true
					)
					resolved_embeds.append(resolved_emb)
				anchor.meta["embeds"] = resolved_embeds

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


static func _read_attachment_folder_path(fs_vault: String, warnings: Array[String]) -> String:
	var app_json_fs: String = fs_vault.path_join(".obsidian/app.json")
	if not FileAccess.file_exists(app_json_fs):
		return ""

	var file: FileAccess = FileAccess.open(app_json_fs, FileAccess.READ)
	if file == null:
		warnings.append("Não foi possível ler .obsidian/app.json (erro %d)." % FileAccess.get_open_error())
		return ""

	var raw_text: String = AdapterUtils.strip_bom(file.get_as_text())
	file.close()
	if raw_text.strip_edges().is_empty():
		return ""

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK or not (json.data is Dictionary):
		warnings.append("Conteúdo inválido em .obsidian/app.json; attachmentFolderPath ignorado.")
		return ""

	var cfg: Dictionary = json.data as Dictionary
	var raw_att: Variant = cfg.get("attachmentFolderPath", "")
	if not (raw_att is String):
		return ""

	var clean: String = (raw_att as String).strip_edges().replace("\\", "/")
	while clean.begins_with("./"):
		clean = clean.substr(2)
	while clean.begins_with("/"):
		clean = clean.substr(1)
	while clean.ends_with("/"):
		clean = clean.substr(0, clean.length() - 1)

	if clean.is_empty() or clean == ".":
		return ""
	if clean.contains(":"):
		warnings.append("attachmentFolderPath absoluto ignorado por segurança: %s" % clean)
		return ""
	for seg: String in clean.split("/"):
		if seg.is_empty() or seg == "." or seg == "..":
			warnings.append("attachmentFolderPath inválido ignorado por segurança: %s" % clean)
			return ""

	return clean


static func _scan_notes_recursive(
	abs_dir: String,
	norm_dir: String,
	rel_prefix: String,
	dir_segments: Array[String],
	depth: int,
	att_dir_key: String,
	visited_dirs: Dictionary,
	out_notes: Array[Dictionary],
	warnings: Array[String]
) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return

	var files: Array[String] = []
	var subdirs: Array[String] = []

	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if _is_symlink_entry(dir, entry):
			warnings.append("Symlink ignorado por segurança: %s" % _join_rel(rel_prefix, entry))
			continue
		if dir.current_is_dir():
			if not _is_ignored_dir_name(entry):
				subdirs.append(entry)
		else:
			if not _is_ignored_file_name(entry):
				files.append(entry)

	dir.list_dir_end()
	files.sort()
	subdirs.sort()

	for fname: String in files:
		var rel_path: String = _join_rel(rel_prefix, fname)
		var lowered: String = fname.to_lower()
		if lowered.ends_with(".excalidraw.md"):
			warnings.append("Desenho Excalidraw ignorado (sem importar JSON bruto): %s" % rel_path)
			continue
		if fname.get_extension().to_lower() == "md":
			out_notes.append({
				"rel_from_vault": rel_path,
				"abs_fs_path": abs_dir.path_join(fname),
				"file_name": fname,
				"dir_segments": dir_segments.duplicate(),
			})

	for sub_name: String in subdirs:
		var next_norm: String = norm_dir.path_join(sub_name)
		var next_norm_key: String = AdapterUtils.normalize_path_key(next_norm)
		if not att_dir_key.is_empty() and next_norm_key == att_dir_key:
			continue

		if depth >= MAX_DIR_DEPTH:
			warnings.append(
				"Profundidade máxima (%d) atingida; subpasta ignorada: %s" % [
					MAX_DIR_DEPTH,
					_join_rel(rel_prefix, sub_name),
				]
			)
			continue

		var next_abs: String = abs_dir.path_join(sub_name)
		var visit_key: String = AdapterUtils.normalize_path_key(next_abs)
		if visited_dirs.has(visit_key):
			warnings.append("Loop de diretório detectado e ignorado: %s" % _join_rel(rel_prefix, sub_name))
			continue
		visited_dirs[visit_key] = true

		var next_segs: Array[String] = dir_segments.duplicate()
		next_segs.append(sub_name)
		_scan_notes_recursive(
			next_abs,
			next_norm,
			_join_rel(rel_prefix, sub_name),
			next_segs,
			depth + 1,
			att_dir_key,
			visited_dirs,
			out_notes,
			warnings
		)


static func _scan_attachments_recursive(
	abs_dir: String,
	vault_rel_prefix: String,
	src_rel_prefix: String,
	depth: int,
	visited_dirs: Dictionary,
	out_attachments: Array[Dictionary],
	warnings: Array[String]
) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return

	var files: Array[String] = []
	var subdirs: Array[String] = []

	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if _is_symlink_entry(dir, entry):
			warnings.append("Symlink de anexo ignorado: %s" % _join_rel(vault_rel_prefix, entry))
			continue
		if dir.current_is_dir():
			if not _is_ignored_dir_name(entry):
				subdirs.append(entry)
		else:
			if not _is_ignored_file_name(entry):
				files.append(entry)

	dir.list_dir_end()
	files.sort()
	subdirs.sort()

	for fname: String in files:
		var ext: String = fname.get_extension().to_lower()
		if not ATTACHMENT_EXTENSIONS.has(ext):
			continue
		var rel_in_src: String = _join_rel(src_rel_prefix, fname)
		var chapter_path: Array[String] = []
		if not src_rel_prefix.is_empty():
			for seg: String in src_rel_prefix.split("/", false):
				chapter_path.append(seg)
		out_attachments.append({
			"rel_from_vault": _join_rel(vault_rel_prefix, fname),
			"rel_in_source": rel_in_src,
			"abs_fs_path": abs_dir.path_join(fname),
			"file_name": fname,
			"chapter_path": chapter_path,
		})

	for sub_name: String in subdirs:
		if depth >= MAX_DIR_DEPTH:
			warnings.append(
				"Profundidade máxima (%d) atingida na pasta de anexos: %s" % [
					MAX_DIR_DEPTH,
					_join_rel(vault_rel_prefix, sub_name),
				]
			)
			continue
		var next_abs: String = abs_dir.path_join(sub_name)
		var visit_key: String = AdapterUtils.normalize_path_key(next_abs)
		if visited_dirs.has(visit_key):
			continue
		visited_dirs[visit_key] = true
		_scan_attachments_recursive(
			next_abs,
			_join_rel(vault_rel_prefix, sub_name),
			_join_rel(src_rel_prefix, sub_name),
			depth + 1,
			visited_dirs,
			out_attachments,
			warnings
		)


static func _build_adaptive_book_plans(
	normalized_vault: String,
	vault_title: String,
	vault_slug: String,
	collected_notes: Array[Dictionary],
	att_dir_norm: String,
	collected_attachments: Array[Dictionary]
) -> Array[Dictionary]:
	var root_notes: Array[Dictionary] = []
	var notes_by_n1: Dictionary = {}
	var level1_dirs: Array[String] = []

	for note: Dictionary in collected_notes:
		var segs: Array = note.get("dir_segments", []) as Array
		if segs.is_empty():
			var root_copy: Dictionary = note.duplicate(true)
			root_copy["rel_in_source"] = str(note["file_name"])
			root_copy["chapter_path"] = []
			root_notes.append(root_copy)
		else:
			var n1_name: String = str(segs[0])
			if not notes_by_n1.has(n1_name):
				notes_by_n1[n1_name] = []
				level1_dirs.append(n1_name)
			(notes_by_n1[n1_name] as Array).append(note)

	level1_dirs.sort()
	var is_multi_shelf: bool = level1_dirs.size() > MULTI_SHELF_N1_THRESHOLD
	var plans: Array[Dictionary] = []
	var plans_by_path_key: Dictionary = {}
	var max_vault_row_index: int = 0

	if level1_dirs.is_empty():
		if not root_notes.is_empty():
			var flat_plan: Dictionary = _make_book_plan(
				normalized_vault,
				vault_title,
				vault_slug,
				vault_title,
				GENERAL_ROW_NAME,
				0,
				root_notes,
				[],
				false
			)
			plans.append(flat_plan)
			plans_by_path_key[AdapterUtils.normalize_path_key(normalized_vault)] = flat_plan
	else:
		for n1_idx: int in range(level1_dirs.size()):
			var n1_name: String = level1_dirs[n1_idx]
			var n1_norm_dir: String = normalized_vault.path_join(n1_name)
			var n1_notes: Array = notes_by_n1[n1_name] as Array

			var col_key: String = vault_slug
			var col_title: String = vault_title
			if is_multi_shelf:
				var n1_slug: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(n1_name, 32))
				if n1_slug.is_empty():
					n1_slug = "pasta_%d" % n1_idx
				col_key = "%s_%s" % [vault_slug, n1_slug]
				col_title = n1_name

			var direct_n1: Array[Dictionary] = []
			var by_n2: Dictionary = {}
			var n2_names: Array[String] = []

			for note_var: Variant in n1_notes:
				var note: Dictionary = note_var as Dictionary
				var segs: Array = note.get("dir_segments", []) as Array
				if segs.size() == 1:
					var direct_copy: Dictionary = note.duplicate(true)
					direct_copy["rel_in_source"] = str(note["file_name"])
					direct_copy["chapter_path"] = []
					direct_n1.append(direct_copy)
				else:
					var n2_name: String = str(segs[1])
					if not by_n2.has(n2_name):
						by_n2[n2_name] = []
						n2_names.append(n2_name)
					var sub_rel_parts: PackedStringArray = PackedStringArray()
					var chap_parts: Array[String] = []
					for s_idx: int in range(2, segs.size()):
						var seg_str: String = str(segs[s_idx])
						sub_rel_parts.append(seg_str)
						chap_parts.append(seg_str)
					sub_rel_parts.append(str(note["file_name"]))
					var sub_copy: Dictionary = note.duplicate(true)
					sub_copy["rel_in_source"] = "/".join(sub_rel_parts)
					sub_copy["chapter_path"] = chap_parts
					(by_n2[n2_name] as Array).append(sub_copy)

			n2_names.sort()
			if n2_names.is_empty():
				var row_label: String = n1_name
				var row_idx: int = 0 if is_multi_shelf else n1_idx
				var n1_plan: Dictionary = _make_book_plan(
					n1_norm_dir,
					n1_name,
					col_key,
					col_title,
					row_label,
					row_idx,
					direct_n1,
					[],
					false
				)
				plans.append(n1_plan)
				plans_by_path_key[AdapterUtils.normalize_path_key(n1_norm_dir)] = n1_plan
			else:
				for n2_idx: int in range(n2_names.size()):
					var n2_name: String = n2_names[n2_idx]
					var n2_norm_dir: String = n1_norm_dir.path_join(n2_name)
					var n2_row_label: String = n2_name if is_multi_shelf else n1_name
					var n2_row_idx: int = n2_idx if is_multi_shelf else n1_idx
					var n2_plan: Dictionary = _make_book_plan(
						n2_norm_dir,
						n2_name,
						col_key,
						col_title,
						n2_row_label,
						n2_row_idx,
						by_n2[n2_name] as Array,
						[],
						false
					)
					plans.append(n2_plan)
					plans_by_path_key[AdapterUtils.normalize_path_key(n2_norm_dir)] = n2_plan

				if not direct_n1.is_empty():
					var dir_row_label: String = GENERAL_ROW_NAME if is_multi_shelf else n1_name
					var dir_row_idx: int = n2_names.size() if is_multi_shelf else n1_idx
					var dir_title: String = n1_name if is_multi_shelf else ("%s — Notas" % n1_name)
					var dir_plan: Dictionary = _make_book_plan(
						n1_norm_dir,
						dir_title,
						col_key,
						col_title,
						dir_row_label,
						dir_row_idx,
						direct_n1,
						[],
						false
					)
					plans.append(dir_plan)
					plans_by_path_key[AdapterUtils.normalize_path_key(n1_norm_dir)] = dir_plan

			if not is_multi_shelf:
				max_vault_row_index = maxi(max_vault_row_index, n1_idx)

		if not root_notes.is_empty():
			var root_row_idx: int = 0 if is_multi_shelf else (level1_dirs.size())
			var root_plan: Dictionary = _make_book_plan(
				normalized_vault,
				"%s — %s" % [vault_title, GENERAL_ROW_NAME],
				vault_slug,
				vault_title,
				GENERAL_ROW_NAME,
				root_row_idx,
				root_notes,
				[],
				false
			)
			plans.append(root_plan)
			plans_by_path_key[AdapterUtils.normalize_path_key(normalized_vault)] = root_plan
			if not is_multi_shelf:
				max_vault_row_index = maxi(max_vault_row_index, root_row_idx)

	# SourceRecord dedicado para anexos de attachmentFolderPath
	if not collected_attachments.is_empty() and not att_dir_norm.is_empty():
		var att_key: String = AdapterUtils.normalize_path_key(att_dir_norm)
		if plans_by_path_key.has(att_key):
			var existing_plan: Dictionary = plans_by_path_key[att_key] as Dictionary
			var existing_atts: Array = existing_plan["attachments"] as Array
			for att_item: Dictionary in collected_attachments:
				existing_atts.append(att_item)
		else:
			var att_title: String = att_dir_norm.get_file()
			if att_title.is_empty():
				att_title = ATTACHMENTS_ROW_NAME
			var att_plan: Dictionary = _make_book_plan(
				att_dir_norm,
				att_title,
				vault_slug,
				vault_title,
				ATTACHMENTS_ROW_NAME,
				max_vault_row_index + 1,
				[],
				collected_attachments,
				true
			)
			plans.append(att_plan)
			plans_by_path_key[att_key] = att_plan

	return plans


static func _make_book_plan(
	source_path: String,
	title: String,
	shelf_collection: String,
	shelf_collection_title: String,
	shelf_row: String,
	shelf_row_index: int,
	notes: Array,
	attachments: Array,
	is_attachment_source: bool
) -> Dictionary:
	return {
		"source_path": source_path,
		"title": title,
		"shelf_collection": shelf_collection,
		"shelf_collection_title": shelf_collection_title,
		"shelf_row": shelf_row,
		"shelf_row_index": shelf_row_index,
		"notes": notes.duplicate(),
		"attachments": attachments.duplicate(),
		"is_attachment_source": is_attachment_source,
	}


static func _apply_flat_partitioning_to_plans(plans: Array[Dictionary]) -> void:
	for plan: Dictionary in plans:
		var notes_list: Array = plan.get("notes", []) as Array
		if notes_list.size() <= FLAT_PARTITION_THRESHOLD:
			continue

		var flat_indices: Array[int] = []
		for idx: int in range(notes_list.size()):
			var note: Dictionary = notes_list[idx] as Dictionary
			var chap: Array = note.get("chapter_path", []) as Array
			if chap.is_empty():
				flat_indices.append(idx)

		if flat_indices.size() <= FLAT_PARTITION_THRESHOLD:
			continue

		var flat_notes: Array[Dictionary] = []
		for idx: int in flat_indices:
			flat_notes.append(notes_list[idx] as Dictionary)

		flat_notes.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				var na: String = str(a.get("file_name", "")).get_basename()
				var nb: String = str(b.get("file_name", "")).get_basename()
				var cmp: int = na.naturalnocasecmp_to(nb)
				if cmp != 0:
					return cmp < 0
				return na < nb
		)

		var total_flat: int = flat_notes.size()
		var offset: int = 0
		while offset < total_flat:
			var chunk_end: int = mini(offset + FLAT_PARTITION_CHUNK_SIZE, total_flat)
			var first_stem: String = str(flat_notes[offset].get("file_name", "")).get_basename()
			var last_stem: String = str(flat_notes[chunk_end - 1].get("file_name", "")).get_basename()
			var label: String = _build_partition_label(first_stem, last_stem)
			for k: int in range(offset, chunk_end):
				var entry: Dictionary = flat_notes[k]
				entry["chapter_path"] = [label]
				entry["obsidian_partition"] = label
			offset = chunk_end


static func _build_partition_label(first_stem: String, last_stem: String) -> String:
	var a: String = first_stem.strip_edges()
	var b: String = last_stem.strip_edges()
	if a.is_empty():
		a = "0"
	if b.is_empty():
		b = a

	var first_char_a: String = a.substr(0, 1).to_upper()
	var first_char_b: String = b.substr(0, 1).to_upper()
	if first_char_a != first_char_b:
		return "%s–%s" % [first_char_a, first_char_b]

	var max_prefix: int = mini(10, maxi(a.length(), b.length()))
	var short_a: String = a.substr(0, mini(a.length(), max_prefix)).strip_edges()
	var short_b: String = b.substr(0, mini(b.length(), max_prefix)).strip_edges()
	if short_a == short_b:
		var fallback: String = "%s–%s" % [a, b]
		return fallback.substr(0, mini(fallback.length(), PARTITION_LABEL_MAX_CHARS))
	var combined: String = "%s–%s" % [short_a, short_b]
	if combined.length() > PARTITION_LABEL_MAX_CHARS:
		return "%s–%s" % [
			short_a.substr(0, mini(short_a.length(), 11)),
			short_b.substr(0, mini(short_b.length(), 11)),
		]
	return combined


static func _build_vault_resolver_index(snapshot: CatalogSnapshot, normalized_vault: String) -> Dictionary:
	var vault_key: String = AdapterUtils.normalize_path_key(normalized_vault)
	var by_rel_path: Dictionary = {}
	var by_dir_and_name: Dictionary = {}
	var by_basename: Dictionary = {}
	var by_alias: Dictionary = {}
	var all_entries: Array[Dictionary] = []

	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or PostitQuery.is_postit(anchor) or anchor.meta.is_empty():
			continue
		var anc_vault_root: String = str(anchor.meta.get("vault_root", ""))
		if anc_vault_root.is_empty() or AdapterUtils.normalize_path_key(anc_vault_root) != vault_key:
			continue
		var rel_path: String = str(anchor.meta.get("vault_rel_path", "")).replace("\\", "/").strip_edges()
		if rel_path.is_empty():
			continue

		var rel_lower: String = rel_path.to_lower()
		var file_name: String = rel_path.get_file()
		var file_lower: String = file_name.to_lower()
		var is_md: bool = file_name.get_extension().to_lower() == "md"
		var base_name: String = file_name.get_basename() if is_md else file_name
		var base_lower: String = base_name.to_lower()
		var parent_dir_lower: String = _get_parent_dir(rel_path).to_lower()
		var depth: int = rel_path.split("/", false).size() - 1
		var rel_no_md_lower: String = rel_lower.substr(0, rel_lower.length() - 3) if is_md else rel_lower

		var entry: Dictionary = {
			"anchor_id": anchor.id,
			"source_id": anchor.source_id,
			"locator": anchor.locator,
			"rel_lower": rel_lower,
			"rel_no_md_lower": rel_no_md_lower,
			"depth": depth,
			"is_md": is_md,
		}
		all_entries.append(entry)

		if not by_rel_path.has(rel_lower):
			by_rel_path[rel_lower] = entry
		if is_md and not by_rel_path.has(rel_no_md_lower):
			by_rel_path[rel_no_md_lower] = entry

		var dir_file_key: String = parent_dir_lower + "\u001F" + file_lower
		if not by_dir_and_name.has(dir_file_key):
			by_dir_and_name[dir_file_key] = entry
		if is_md:
			var dir_base_key: String = parent_dir_lower + "\u001F" + base_lower
			if not by_dir_and_name.has(dir_base_key):
				by_dir_and_name[dir_base_key] = entry

		_append_resolver_candidate(by_basename, file_lower, entry)
		if is_md and base_lower != file_lower:
			_append_resolver_candidate(by_basename, base_lower, entry)

		var raw_aliases: Variant = anchor.meta.get("aliases", [])
		if raw_aliases is Array:
			for al_var: Variant in (raw_aliases as Array):
				var al_key: String = str(al_var).strip_edges().to_lower()
				if not al_key.is_empty():
					_append_resolver_candidate(by_alias, al_key, entry)

	var sort_fn: Callable = func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = int(a.get("depth", 0))
		var db: int = int(b.get("depth", 0))
		if da != db:
			return da < db
		return str(a.get("rel_lower", "")) < str(b.get("rel_lower", ""))

	all_entries.sort_custom(sort_fn)
	for key_var: Variant in by_basename.keys():
		(by_basename[key_var] as Array).sort_custom(sort_fn)
	for key_var: Variant in by_alias.keys():
		(by_alias[key_var] as Array).sort_custom(sort_fn)

	return {
		"by_rel_path": by_rel_path,
		"by_dir_and_name": by_dir_and_name,
		"by_basename": by_basename,
		"by_alias": by_alias,
		"all_entries": all_entries,
	}


static func _append_resolver_candidate(map: Dictionary, key: String, entry: Dictionary) -> void:
	if key.is_empty():
		return
	if not map.has(key):
		map[key] = []
	var arr: Array = map[key] as Array
	var aid: String = str(entry["anchor_id"])
	for existing_var: Variant in arr:
		if str((existing_var as Dictionary)["anchor_id"]) == aid:
			return
	arr.append(entry)


static func _resolve_link_entry(
	parsed_link: Dictionary,
	origin_dir: String,
	resolver_index: Dictionary,
	_is_embed: bool
) -> Dictionary:
	var raw: String = str(parsed_link.get("raw", ""))
	var target: String = str(parsed_link.get("target", "")).replace("\\", "/").strip_edges()
	var subpath: String = str(parsed_link.get("subpath", ""))
	var alias: String = str(parsed_link.get("alias", ""))
	var is_block: bool = bool(parsed_link.get("is_block", false))

	var target_lower: String = target.to_lower()
	var origin_dir_lower: String = origin_dir.to_lower()

	var by_rel_path: Dictionary = resolver_index["by_rel_path"] as Dictionary
	var by_dir_and_name: Dictionary = resolver_index["by_dir_and_name"] as Dictionary
	var by_basename: Dictionary = resolver_index["by_basename"] as Dictionary
	var by_alias: Dictionary = resolver_index["by_alias"] as Dictionary
	var all_entries: Array = resolver_index["all_entries"] as Array

	var matched: Dictionary = {}
	var ambiguous: bool = false

	# 1. Path relativo
	if target_lower.contains("/"):
		if by_rel_path.has(target_lower):
			matched = by_rel_path[target_lower] as Dictionary
		elif not origin_dir_lower.is_empty():
			var joined_lower: String = origin_dir_lower + "/" + target_lower
			if by_rel_path.has(joined_lower):
				matched = by_rel_path[joined_lower] as Dictionary
		if matched.is_empty():
			var suffix_full: String = "/" + target_lower
			var suffix_hits: Array[Dictionary] = []
			for entry_var: Variant in all_entries:
				var entry: Dictionary = entry_var as Dictionary
				var rel_l: String = str(entry["rel_lower"])
				var rel_no_md: String = str(entry["rel_no_md_lower"])
				if rel_l.ends_with(suffix_full) or (bool(entry["is_md"]) and rel_no_md.ends_with(suffix_full)):
					suffix_hits.append(entry)
			if not suffix_hits.is_empty():
				matched = suffix_hits[0]
				ambiguous = suffix_hits.size() > 1

	# 2. Mesma pasta
	if matched.is_empty():
		var same_dir_key: String = origin_dir_lower + "\u001F" + target_lower
		if by_dir_and_name.has(same_dir_key):
			matched = by_dir_and_name[same_dir_key] as Dictionary

	# 3. Basename único
	var base_candidates: Array = []
	if matched.is_empty() and by_basename.has(target_lower):
		base_candidates = by_basename[target_lower] as Array
		if base_candidates.size() == 1:
			matched = base_candidates[0] as Dictionary

	# 4. Alias único
	var alias_candidates: Array = []
	if matched.is_empty() and by_alias.has(target_lower):
		alias_candidates = by_alias[target_lower] as Array
		if alias_candidates.size() == 1:
			matched = alias_candidates[0] as Dictionary

	# 5. Menor profundidade + flag ambiguous
	if matched.is_empty():
		if base_candidates.size() > 1:
			matched = base_candidates[0] as Dictionary
			ambiguous = true
		elif alias_candidates.size() > 1:
			matched = alias_candidates[0] as Dictionary
			ambiguous = true

	var is_resolved: bool = not matched.is_empty()
	return {
		"raw": raw,
		"target": target,
		"subpath": subpath,
		"alias": alias,
		"is_block": is_block,
		"resolved": is_resolved,
		"ambiguous": ambiguous if is_resolved else false,
		"target_anchor_id": str(matched.get("anchor_id", "")) if is_resolved else "",
		"target_source_id": str(matched.get("source_id", "")) if is_resolved else "",
		"target_locator": str(matched.get("locator", "")) if is_resolved else "",
	}


static func _read_markdown_file(abs_fs_path: String) -> Dictionary:
	if not FileAccess.file_exists(abs_fs_path):
		return {"ok": false, "error": "Arquivo não encontrado."}
	var file: FileAccess = FileAccess.open(abs_fs_path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "Falha ao abrir arquivo (código %d)." % FileAccess.get_open_error()}
	var byte_len: int = file.get_length()
	if byte_len > MAX_NOTE_BYTES:
		file.close()
		return {"ok": false, "error": "Arquivo excede limite de 4 MB (%d bytes)." % byte_len}
	var content: String = file.get_as_text()
	file.close()
	var mtime: int = FileAccess.get_modified_time(abs_fs_path)
	return {
		"ok": true,
		"text": content,
		"file_size": byte_len,
		"file_mtime": mtime,
	}


static func _get_file_size(abs_fs_path: String) -> int:
	var file: FileAccess = FileAccess.open(abs_fs_path, FileAccess.READ)
	if file == null:
		return 0
	var byte_len: int = file.get_length()
	file.close()
	return byte_len


static func _is_symlink_entry(dir: DirAccess, entry: String) -> bool:
	if dir != null and dir.has_method("is_link"):
		return bool(dir.call("is_link", entry))
	return false


static func _is_ignored_dir_name(dir_name: String) -> bool:
	var lowered: String = dir_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with("."):
		return true
	return IGNORED_DIR_NAMES.has(lowered)


static func _is_ignored_file_name(file_name: String) -> bool:
	var lowered: String = file_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with(".") or lowered.begins_with("~$"):
		return true
	return IGNORED_FILE_NAMES.has(lowered)


static func _join_rel(prefix: String, name: String) -> String:
	if prefix.is_empty():
		return name
	return "%s/%s" % [prefix, name]


static func _get_parent_dir(rel_path: String) -> String:
	var slash_idx: int = rel_path.rfind("/")
	if slash_idx == -1:
		return ""
	return rel_path.substr(0, slash_idx)
