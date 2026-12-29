class_name AdapterUtils
extends RefCounted

const UTF8_BOM: String = "\uFEFF"
const MAX_TEXT_VOLUME_READ_BYTES: int = 4 * 1024 * 1024
const DOCX_FALLBACK_BYTES_PER_CHAR: int = 6

const TITLE_HEADERS: Array[String] = ["title", "titulo", "nome", "name"]
const DATE_HEADERS: Array[String] = ["date", "data", "created", "criado"]
const NOTE_HEADERS: Array[String] = ["note", "nota", "descricao", "description", "resumo", "content", "conteudo"]
const TAG_HEADERS: Array[String] = ["tags", "tag", "etiquetas", "categorias", "categories"]
const ID_HEADERS: Array[String] = ["id", "locator"]


static func normalize_slashes(path: String) -> String:
	var clean: String = path.strip_edges()
	while clean.length() >= 2 and (
		(clean.begins_with("\"") and clean.ends_with("\""))
		or (clean.begins_with("'") and clean.ends_with("'"))
	):
		clean = clean.substr(1, clean.length() - 2).strip_edges()
	clean = clean.replace("\\", "/")
	if clean.is_empty():
		return ""

	var prefix: String = ""
	var body: String = clean
	if clean.begins_with("res://"):
		prefix = "res://"
		body = clean.substr(6)
	elif clean.begins_with("user://"):
		prefix = "user://"
		body = clean.substr(7)
	elif clean.begins_with("//"):
		prefix = "//"
		body = clean.substr(2)
		while body.begins_with("/"):
			body = body.substr(1)

	while body.contains("//"):
		body = body.replace("//", "/")

	while body.ends_with("/") and body.length() > 1:
		if body.length() == 3 and body[1] == ":":
			break
		body = body.substr(0, body.length() - 1)

	if prefix.is_empty():
		return body
	if body == "/":
		return prefix
	return prefix + body


static func normalize_path_key(raw_path: String) -> String:
	var norm: String = normalize_slashes(raw_path)
	if norm.is_empty():
		return ""
	var is_win_drive: bool = false
	if norm.length() >= 2 and norm[1] == ":":
		var code0: int = norm.unicode_at(0)
		is_win_drive = (code0 >= 65 and code0 <= 90) or (code0 >= 97 and code0 <= 122)
	var is_unc: bool = norm.begins_with("//")
	if is_win_drive or is_unc or (OS.get_name() == "Windows" and not norm.begins_with("res://")):
		return norm.to_lower()
	return norm


static func to_filesystem_path(path: String) -> String:
	var clean: String = path.strip_edges()
	if clean.begins_with("res://") or clean.begins_with("user://"):
		return ProjectSettings.globalize_path(clean)
	return clean


static func _resolve_file_access_path(path: String) -> String:
	var clean: String = normalize_slashes(path)
	if clean.is_empty():
		return ""
	if clean.begins_with("res://") or clean.begins_with("user://"):
		return clean
	return to_filesystem_path(clean)


static func strip_bom(raw_text: String) -> String:
	if raw_text.begins_with(UTF8_BOM):
		return raw_text.substr(1)
	return raw_text


static func measure_text_file_chars(path: String) -> int:
	var access_path: String = _resolve_file_access_path(path)
	if access_path.is_empty() or not FileAccess.file_exists(access_path):
		return 0

	var file: FileAccess = FileAccess.open(access_path, FileAccess.READ)
	if file == null:
		return 0

	var byte_len: int = file.get_length()
	if byte_len <= 0:
		file.close()
		return 0
	if byte_len > MAX_TEXT_VOLUME_READ_BYTES:
		file.close()
		return byte_len

	var content: String = strip_bom(file.get_as_text())
	file.close()
	return content.length()


static func resolve_docx_section_text_chars(
	item_meta: Dictionary,
	doc_path: String,
	section_count: int = 1
) -> int:
	if item_meta.has("text_chars"):
		var raw_tc: Variant = item_meta["text_chars"]
		if (raw_tc is int or raw_tc is float) and int(raw_tc) > 0:
			return int(raw_tc)

	if item_meta.has("char_count"):
		var raw_cc: Variant = item_meta["char_count"]
		if (raw_cc is int or raw_cc is float) and int(raw_cc) > 0:
			return int(raw_cc)

	return estimate_docx_fallback_chars(doc_path, section_count)


static func estimate_docx_fallback_chars(path: String, section_count: int = 1) -> int:
	var access_path: String = _resolve_file_access_path(path)
	if access_path.is_empty() or not FileAccess.file_exists(access_path):
		return 0

	var safe_sections: int = maxi(section_count, 1)
	var zip: ZIPReader = ZIPReader.new()
	if zip.open(access_path) == OK:
		if zip.file_exists("word/document.xml"):
			var xml_bytes: PackedByteArray = zip.read_file("word/document.xml")
			zip.close()
			if not xml_bytes.is_empty():
				var total_xml_chars: int = 0
				if xml_bytes.size() > MAX_TEXT_VOLUME_READ_BYTES:
					total_xml_chars = maxi(1, xml_bytes.size() / 4)
				else:
					total_xml_chars = _count_xml_text_chars(xml_bytes.get_string_from_utf8())
				if total_xml_chars > 0:
					return maxi(1, int(ceil(float(total_xml_chars) / float(safe_sections))))
		else:
			zip.close()

	var file: FileAccess = FileAccess.open(access_path, FileAccess.READ)
	if file == null:
		return 0
	var byte_len: int = file.get_length()
	file.close()
	if byte_len <= 0:
		return 0

	var approx_total: int = maxi(1, byte_len / DOCX_FALLBACK_BYTES_PER_CHAR)
	return maxi(1, int(ceil(float(approx_total) / float(safe_sections))))


static func _count_xml_text_chars(xml_text: String) -> int:
	var total: int = 0
	for chunk: String in xml_text.split("<"):
		var gt_idx: int = chunk.find(">")
		if gt_idx != -1 and gt_idx + 1 < chunk.length():
			total += chunk.substr(gt_idx + 1).strip_edges().length()
	return total


static func sanitize_hex_color(raw_color: String) -> String:
	var clean: String = raw_color.strip_edges()
	if clean.is_empty():
		return ""
	if not clean.begins_with("#"):
		clean = "#" + clean
	if Color.html_is_valid(clean):
		return clean.to_upper()
	return ""


static func slugify_id(raw: String, max_len: int = 40) -> String:
	var folded: String = _fold_accents(raw.strip_edges().to_lower())
	var out: String = ""
	var last_was_sep: bool = false

	for idx: int in range(folded.length()):
		var ch: String = folded[idx]
		var code: int = ch.unicode_at(0)
		var is_alnum: bool = (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		if is_alnum:
			out += ch
			last_was_sep = false
		elif not last_was_sep and not out.is_empty():
			out += "_"
			last_was_sep = true

	while out.ends_with("_"):
		out = out.substr(0, out.length() - 1)

	if max_len > 0 and out.length() > max_len:
		out = out.substr(0, max_len)
		while out.ends_with("_"):
			out = out.substr(0, out.length() - 1)

	if out.is_empty():
		return "item"
	return out


static func build_unique_source_id(existing_ids: Dictionary, base_label: String) -> String:
	var base_slug: String = slugify_id(base_label, 32)
	var candidate: String = "src_" + base_slug
	if not existing_ids.has(candidate):
		return candidate

	var counter: int = 2
	while true:
		var numbered: String = "src_%s_%02d" % [base_slug, counter]
		if not existing_ids.has(numbered):
			return numbered
		counter += 1

	return candidate


static func build_unique_anchor_id(
	existing_ids: Dictionary,
	prefix: String = "anc_imp",
	cursor_state: Dictionary = {}
) -> String:
	var clean_prefix: String = prefix.strip_edges()
	if clean_prefix.is_empty():
		clean_prefix = "anc_imp"

	var counter: int = maxi(int(cursor_state.get(clean_prefix, 1)), 1)
	while true:
		var candidate: String = "%s_%03d" % [clean_prefix, counter]
		if not existing_ids.has(candidate):
			cursor_state[clean_prefix] = counter + 1
			return candidate
		counter += 1

	return "%s_001" % clean_prefix


static func collect_source_ids(snapshot: CatalogSnapshot) -> Dictionary:
	var ids: Dictionary = {}
	if snapshot == null:
		return ids
	for source: SourceRecord in snapshot.sources:
		if source != null and not source.id.is_empty():
			ids[source.id] = true
	return ids


static func collect_anchor_ids(snapshot: CatalogSnapshot) -> Dictionary:
	var ids: Dictionary = {}
	if snapshot == null:
		return ids
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor != null and not anchor.id.is_empty():
			ids[anchor.id] = true
	return ids


static func find_source_by_path(snapshot: CatalogSnapshot, normalized_path: String) -> SourceRecord:
	if snapshot == null:
		return null
	var target_key: String = normalize_path_key(normalized_path)
	if target_key.is_empty():
		return null
	for source: SourceRecord in snapshot.sources:
		if source != null and normalize_path_key(source.path) == target_key:
			return source
	return null


static func make_anchor_locator_key(source_id: String, locator: String) -> String:
	return source_id.strip_edges() + "\u001F" + locator.strip_edges()


static func build_anchor_locator_set(snapshot: CatalogSnapshot, ignore_postits: bool = false) -> Dictionary:
	var keys: Dictionary = {}
	if snapshot == null:
		return keys
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		if ignore_postits and PostitQuery.is_postit(anchor):
			continue
		keys[make_anchor_locator_key(anchor.source_id, anchor.locator)] = true
	return keys


static func make_postit_signature(source_id: String, anchor: AnchorRecord) -> String:
	if anchor == null:
		return ""
	var pos: Vector2 = PostitQuery.extract_pos(anchor)
	var color_key: String = PostitQuery.extract_color(anchor)
	var pos_str: String = "%.4f,%.4f" % [pos.x, pos.y]
	return "\u001F".join([
		source_id.strip_edges(),
		anchor.locator.strip_edges(),
		anchor.note.strip_edges(),
		pos_str,
		color_key,
	])


static func build_postit_signature_set(snapshot: CatalogSnapshot) -> Dictionary:
	var sigs: Dictionary = {}
	if snapshot == null:
		return sigs
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or not PostitQuery.is_postit(anchor):
			continue
		sigs[make_postit_signature(anchor.source_id, anchor)] = true
	return sigs


static func has_anchor_locator(
	snapshot: CatalogSnapshot,
	source_id: String,
	locator: String,
	ignore_postits: bool = false
) -> bool:
	if snapshot == null or source_id.is_empty() or locator.is_empty():
		return false
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		if ignore_postits and PostitQuery.is_postit(anchor):
			continue
		if anchor.source_id == source_id and anchor.locator == locator:
			return true
	return false


static func parse_tags_cell(raw_cell: String) -> Array[String]:
	var clean: String = raw_cell.strip_edges()
	if clean.is_empty():
		return []

	var unified: String = clean.replace(";", ",").replace("|", ",").replace("\r", ",").replace("\n", ",")
	var raw_tokens: Array = []
	for segment: String in unified.split(","):
		var part: String = segment.strip_edges()
		if part.is_empty():
			continue
		if part.contains("#"):
			for hash_piece: String in part.split("#"):
				var trimmed_piece: String = hash_piece.strip_edges()
				if trimmed_piece.is_empty():
					continue
				if part.begins_with("#") and trimmed_piece.contains(" "):
					for ws_piece: String in trimmed_piece.split(" ", false):
						raw_tokens.append(ws_piece)
				else:
					raw_tokens.append(trimmed_piece)
		else:
			raw_tokens.append(part)

	return CatalogRepository.normalize_tags(raw_tokens)


static func detect_csv_delimiter(header_line: String) -> String:
	var clean_line: String = strip_bom(header_line)
	var comma_count: int = 0
	var semicolon_count: int = 0
	var in_quotes: bool = false
	var length: int = clean_line.length()
	var idx: int = 0

	while idx < length:
		var ch: String = clean_line[idx]
		if ch == "\"":
			if in_quotes and idx + 1 < length and clean_line[idx + 1] == "\"":
				idx += 2
				continue
			in_quotes = not in_quotes
		elif not in_quotes:
			if ch == ",":
				comma_count += 1
			elif ch == ";":
				semicolon_count += 1
		idx += 1

	if semicolon_count > comma_count:
		return ";"
	return ","


static func parse_csv_text(raw_text: String, delim: String = "") -> Array[PackedStringArray]:
	var text: String = strip_bom(raw_text)
	var rows: Array[PackedStringArray] = []
	if text.strip_edges().is_empty():
		return rows

	var separator: String = delim
	if separator.is_empty():
		var first_line: String = _extract_first_csv_line(text)
		separator = detect_csv_delimiter(first_line)

	var current_row: PackedStringArray = PackedStringArray()
	var field_chunks: PackedStringArray = PackedStringArray()
	var has_chunks: bool = false
	var in_quotes: bool = false
	var span_start: int = 0
	var idx: int = 0
	var length: int = text.length()

	while idx < length:
		var ch: String = text[idx]
		if in_quotes:
			if ch == "\"":
				if idx + 1 < length and text[idx + 1] == "\"":
					if idx > span_start:
						field_chunks.append(text.substr(span_start, idx - span_start))
					field_chunks.append("\"")
					has_chunks = true
					idx += 2
					span_start = idx
					continue
				if idx > span_start:
					field_chunks.append(text.substr(span_start, idx - span_start))
					has_chunks = true
				in_quotes = false
				idx += 1
				span_start = idx
				continue
		else:
			if ch == "\"" and not has_chunks and idx == span_start:
				in_quotes = true
				idx += 1
				span_start = idx
				continue
			elif ch == separator:
				var sep_field: String = ""
				if has_chunks:
					if idx > span_start:
						field_chunks.append(text.substr(span_start, idx - span_start))
					sep_field = "".join(field_chunks)
					field_chunks.clear()
					has_chunks = false
				elif idx > span_start:
					sep_field = text.substr(span_start, idx - span_start)
				current_row.append(sep_field)
				idx += 1
				span_start = idx
				continue
			elif ch == "\r" or ch == "\n":
				var eol_field: String = ""
				if has_chunks:
					if idx > span_start:
						field_chunks.append(text.substr(span_start, idx - span_start))
					eol_field = "".join(field_chunks)
					field_chunks.clear()
					has_chunks = false
				elif idx > span_start:
					eol_field = text.substr(span_start, idx - span_start)
				current_row.append(eol_field)
				rows.append(current_row)
				current_row = PackedStringArray()
				if ch == "\r" and idx + 1 < length and text[idx + 1] == "\n":
					idx += 2
				else:
					idx += 1
				span_start = idx
				continue
		idx += 1

	var tail_field: String = ""
	if has_chunks:
		if length > span_start:
			field_chunks.append(text.substr(span_start, length - span_start))
		tail_field = "".join(field_chunks)
	elif length > span_start:
		tail_field = text.substr(span_start, length - span_start)

	if not tail_field.is_empty() or has_chunks or not current_row.is_empty():
		current_row.append(tail_field)
		rows.append(current_row)

	return rows


static func strip_notion_hash(raw_name: String) -> String:
	var clean: String = raw_name.strip_edges()
	if clean.is_empty():
		return ""

	var ext: String = ""
	var stem: String = clean
	var dot_idx: int = clean.rfind(".")
	if dot_idx > 0 and dot_idx < clean.length() - 1:
		var candidate_ext: String = clean.substr(dot_idx)
		if candidate_ext.length() <= 6 and not candidate_ext.contains(" "):
			ext = candidate_ext
			stem = clean.substr(0, dot_idx)

	var stripped_stem: String = _strip_trailing_32_hex(stem)
	if stripped_stem.is_empty():
		return clean
	return stripped_stem + ext


static func parse_markdown_properties(raw_text: String) -> Dictionary:
	var date_value: String = ""
	var tags: Array[String] = []
	var seen_tags: Dictionary = {}
	var meta: Dictionary = {}

	var clean_text: String = strip_bom(raw_text).replace("\r\n", "\n").replace("\r", "\n")
	var lines: PackedStringArray = clean_text.split("\n")
	var idx: int = 0

	# Ignora linhas vazias iniciais
	while idx < lines.size() and lines[idx].strip_edges().is_empty():
		idx += 1

	if idx < lines.size() and lines[idx].strip_edges() == "---":
		# Frontmatter simples delimitado por ---
		idx += 1
		while idx < lines.size():
			var fm_line: String = lines[idx].strip_edges()
			if fm_line == "---":
				break
			if not fm_line.is_empty():
				date_value = _consume_property_line(fm_line, date_value, tags, seen_tags, meta)
			idx += 1
	else:
		# Se iniciar com um título H1 estilo export do Notion, avança para propriedades imediatamente abaixo
		if idx < lines.size() and lines[idx].strip_edges().begins_with("# "):
			idx += 1
			if idx < lines.size() and lines[idx].strip_edges().is_empty():
				idx += 1

		while idx < lines.size():
			var line: String = lines[idx].strip_edges()
			if line.is_empty() or line.begins_with("#"):
				break
			if not _is_valid_property_line(line):
				break
			date_value = _consume_property_line(line, date_value, tags, seen_tags, meta)
			idx += 1

	return {
		"date": date_value,
		"tags": tags,
		"meta": meta,
	}


static func map_csv_row_to_fields(
	headers: PackedStringArray,
	row: PackedStringArray,
	row_index_1based: int
) -> Dictionary:
	var row_key: String = ""
	var title: String = ""
	var date_text: String = ""
	var note: String = ""
	var tags: Array[String] = []
	var seen_tags: Dictionary = {}
	var meta: Dictionary = {}
	var first_non_empty: String = ""

	for col_idx: int in range(headers.size()):
		var raw_header: String = headers[col_idx].strip_edges()
		if raw_header.is_empty():
			continue
		var cell_value: String = row[col_idx].strip_edges() if col_idx < row.size() else ""
		if first_non_empty.is_empty() and not cell_value.is_empty():
			first_non_empty = cell_value

		var norm_header: String = normalize_header_key(raw_header)
		if ID_HEADERS.has(norm_header):
			if row_key.is_empty() and not cell_value.is_empty():
				row_key = cell_value
		elif TITLE_HEADERS.has(norm_header):
			if title.is_empty() and not cell_value.is_empty():
				title = cell_value
		elif DATE_HEADERS.has(norm_header):
			if date_text.is_empty() and not cell_value.is_empty():
				date_text = cell_value
		elif NOTE_HEADERS.has(norm_header):
			if note.is_empty() and not cell_value.is_empty():
				note = cell_value
		elif TAG_HEADERS.has(norm_header):
			for tag: String in parse_tags_cell(cell_value):
				if not seen_tags.has(tag):
					seen_tags[tag] = true
					tags.append(tag)
		else:
			if not cell_value.is_empty():
				meta[raw_header] = cell_value

	if row_key.is_empty():
		row_key = str(row_index_1based)
	elif row_key.begins_with("row:"):
		row_key = row_key.substr(4).strip_edges()
		if row_key.is_empty():
			row_key = str(row_index_1based)

	if title.is_empty():
		title = first_non_empty if not first_non_empty.is_empty() else "Linha %d" % row_index_1based

	return {
		"row_key": row_key,
		"title": title,
		"date": date_text,
		"note": note,
		"tags": tags,
		"meta": meta,
	}


static func format_csv_row_as_text(headers: PackedStringArray, row: PackedStringArray) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var total_cols: int = maxi(headers.size(), row.size())
	for col_idx: int in range(total_cols):
		var col_name: String = headers[col_idx].strip_edges() if col_idx < headers.size() else "Coluna %d" % (col_idx + 1)
		if col_name.is_empty():
			col_name = "Coluna %d" % (col_idx + 1)
		var cell_val: String = row[col_idx].strip_edges() if col_idx < row.size() else ""
		lines.append("%s: %s" % [col_name, cell_val if not cell_val.is_empty() else "(vazio)"])
	return "\n".join(lines)


static func is_csv_row_empty(row: PackedStringArray) -> bool:
	for cell: String in row:
		if not cell.strip_edges().is_empty():
			return false
	return true


static func normalize_header_key(raw: String) -> String:
	return _fold_accents(raw.strip_edges().to_lower())


static func touch_updated_at(snapshot: CatalogSnapshot) -> void:
	if snapshot == null:
		return
	snapshot.updated_at = Time.get_datetime_string_from_system(true, false) + "Z"


static func _extract_first_csv_line(text: String) -> String:
	var in_quotes: bool = false
	var length: int = text.length()
	var idx: int = 0
	while idx < length:
		var ch: String = text[idx]
		if ch == "\"":
			if in_quotes and idx + 1 < length and text[idx + 1] == "\"":
				idx += 2
				continue
			in_quotes = not in_quotes
		elif not in_quotes and (ch == "\n" or ch == "\r"):
			return text.substr(0, idx)
		idx += 1
	return text


static func _strip_trailing_32_hex(stem: String) -> String:
	var trimmed: String = stem.strip_edges()
	if trimmed.length() <= 32:
		return trimmed

	var tail: String = trimmed.substr(trimmed.length() - 32)
	if not _is_hex_string(tail):
		return trimmed

	var prefix: String = trimmed.substr(0, trimmed.length() - 32)
	var last_char: String = prefix[prefix.length() - 1]
	if last_char != " " and last_char != "_" and last_char != "-":
		return trimmed

	while not prefix.is_empty() and (prefix.ends_with(" ") or prefix.ends_with("_") or prefix.ends_with("-")):
		prefix = prefix.substr(0, prefix.length() - 1)
	return prefix.strip_edges()


static func _is_hex_string(value: String) -> bool:
	if value.is_empty():
		return false
	for idx: int in range(value.length()):
		var code: int = value.unicode_at(idx)
		var is_digit: bool = code >= 48 and code <= 57
		var is_upper_hex: bool = code >= 65 and code <= 70
		var is_lower_hex: bool = code >= 97 and code <= 102
		if not (is_digit or is_upper_hex or is_lower_hex):
			return false
	return true


static func _is_valid_property_line(line: String) -> bool:
	if line.begins_with("- ") or line.begins_with("* ") or line.begins_with(">"):
		return false
	var colon_idx: int = line.find(":")
	if colon_idx <= 0 or colon_idx > 48:
		return false
	var key_part: String = line.substr(0, colon_idx).strip_edges()
	if key_part.is_empty():
		return false
	var lowered: String = key_part.to_lower()
	if lowered == "http" or lowered == "https":
		return false
	if key_part.contains(".") or key_part.contains("?") or key_part.contains("!"):
		return false
	return true


static func _consume_property_line(
	line: String,
	current_date: String,
	tags: Array[String],
	seen_tags: Dictionary,
	meta: Dictionary
) -> String:
	var colon_idx: int = line.find(":")
	if colon_idx <= 0:
		return current_date
	var raw_key: String = line.substr(0, colon_idx).strip_edges()
	var raw_val: String = line.substr(colon_idx + 1).strip_edges()
	if raw_key.is_empty() or raw_val.is_empty():
		return current_date

	var norm_key: String = normalize_header_key(raw_key)
	if DATE_HEADERS.has(norm_key):
		return raw_val if current_date.is_empty() else current_date
	if TAG_HEADERS.has(norm_key):
		for tag: String in parse_tags_cell(raw_val):
			if not seen_tags.has(tag):
				seen_tags[tag] = true
				tags.append(tag)
		return current_date

	meta[raw_key] = raw_val
	return current_date


static func _fold_accents(value: String) -> String:
	var folded: String = value
	var pairs: Array[PackedStringArray] = [
		PackedStringArray(["á", "a"]),
		PackedStringArray(["à", "a"]),
		PackedStringArray(["ã", "a"]),
		PackedStringArray(["â", "a"]),
		PackedStringArray(["ä", "a"]),
		PackedStringArray(["é", "e"]),
		PackedStringArray(["è", "e"]),
		PackedStringArray(["ê", "e"]),
		PackedStringArray(["ë", "e"]),
		PackedStringArray(["í", "i"]),
		PackedStringArray(["ì", "i"]),
		PackedStringArray(["î", "i"]),
		PackedStringArray(["ï", "i"]),
		PackedStringArray(["ó", "o"]),
		PackedStringArray(["ò", "o"]),
		PackedStringArray(["õ", "o"]),
		PackedStringArray(["ô", "o"]),
		PackedStringArray(["ö", "o"]),
		PackedStringArray(["ú", "u"]),
		PackedStringArray(["ù", "u"]),
		PackedStringArray(["û", "u"]),
		PackedStringArray(["ü", "u"]),
		PackedStringArray(["ç", "c"]),
		PackedStringArray(["ñ", "n"]),
	]
	for pair: PackedStringArray in pairs:
		folded = folded.replace(pair[0], pair[1])
	return folded