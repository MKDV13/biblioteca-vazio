class_name ObsidianMarkdownParser
extends RefCounted

const MAX_HEADING_HASHES: int = 6
const FENCE_MAX_LEADING_SPACES: int = 3
const INVALID_TAG_PREV_CHARS: Array[String] = [
	" ", "\t", "(", "[", "{", ",", ";", "\"", "'", ">",
]


static func parse(raw_text: String) -> Dictionary:
	var clean_text: String = AdapterUtils.strip_bom(raw_text).replace("\r\n", "\n").replace("\r", "\n")
	var text_chars: int = clean_text.length()

	var title: String = ""
	var date_value: String = ""
	var aliases: Array[String] = []
	var seen_aliases: Dictionary = {}
	var tags: Array[String] = []
	var seen_tags: Dictionary = {}
	var wikilinks: Array[Dictionary] = []
	var seen_wikilinks: Dictionary = {}
	var embeds: Array[Dictionary] = []
	var seen_embeds: Dictionary = {}

	var lines: PackedStringArray = clean_text.split("\n")
	var body_start_idx: int = 0

	var first_idx: int = 0
	while first_idx < lines.size() and lines[first_idx].strip_edges().is_empty():
		first_idx += 1

	if first_idx < lines.size() and lines[first_idx].strip_edges() == "---":
		var close_idx: int = -1
		for scan_idx: int in range(first_idx + 1, lines.size()):
			var fm_trimmed: String = lines[scan_idx].strip_edges()
			if fm_trimmed == "---" or fm_trimmed == "...":
				close_idx = scan_idx
				break
		if close_idx != -1:
			var fm_result: Dictionary = _parse_frontmatter(lines, first_idx + 1, close_idx)
			title = str(fm_result.get("title", ""))
			date_value = str(fm_result.get("date", ""))
			var fm_aliases: Array[String] = fm_result.get("aliases", []) as Array[String]
			for alias_item: String in fm_aliases:
				_append_unique_alias(alias_item, aliases, seen_aliases)
			var fm_tags: Array[String] = fm_result.get("tags", []) as Array[String]
			for tag_item: String in fm_tags:
				_append_unique_tag(tag_item, tags, seen_tags)
			body_start_idx = close_idx + 1
		else:
			body_start_idx = 0

	var in_fence: bool = false
	var fence_char: String = ""
	var fence_len: int = 0

	for line_idx: int in range(body_start_idx, lines.size()):
		var raw_line: String = lines[line_idx]

		if in_fence:
			if _is_closing_fence(raw_line, fence_char, fence_len):
				in_fence = false
				fence_char = ""
				fence_len = 0
			continue

		var open_fence: Dictionary = _detect_opening_fence(raw_line)
		if bool(open_fence.get("matched", false)):
			in_fence = true
			fence_char = str(open_fence.get("char", "`"))
			fence_len = int(open_fence.get("length", 3))
			continue

		_scan_body_line(
			raw_line,
			tags,
			seen_tags,
			wikilinks,
			seen_wikilinks,
			embeds,
			seen_embeds
		)

	return {
		"title": title,
		"date": date_value,
		"aliases": aliases,
		"tags": tags,
		"wikilinks": wikilinks,
		"embeds": embeds,
		"text_chars": text_chars,
	}


static func _parse_frontmatter(
	lines: PackedStringArray,
	start_idx: int,
	end_idx: int
) -> Dictionary:
	var title: String = ""
	var date_value: String = ""
	var aliases: Array[String] = []
	var seen_aliases: Dictionary = {}
	var tags: Array[String] = []
	var seen_tags: Dictionary = {}

	var active_list_key: String = ""
	var skip_indented_block: bool = false

	for idx: int in range(start_idx, end_idx):
		var raw_line: String = lines[idx]
		var trimmed: String = raw_line.strip_edges()
		if trimmed.is_empty() or trimmed.begins_with("#"):
			continue

		var indent: int = _count_leading_indent(raw_line)

		if skip_indented_block:
			if indent > 0:
				continue
			skip_indented_block = false

		if not active_list_key.is_empty():
			if trimmed.begins_with("- ") or trimmed == "-":
				var item_raw: String = trimmed.substr(1).strip_edges() if trimmed.length() > 1 else ""
				var item_val: String = _unquote_yaml_scalar(_strip_yaml_inline_comment(item_raw))
				if not item_val.is_empty():
					if active_list_key == "tags":
						_append_unique_tag(item_val, tags, seen_tags)
					elif active_list_key == "aliases":
						_append_unique_alias(item_val, aliases, seen_aliases)
				continue
			elif indent > 0:
				continue
			else:
				active_list_key = ""

		if indent > 0:
			continue

		var colon_idx: int = _find_yaml_key_colon(raw_line)
		if colon_idx <= 0:
			continue

		var raw_key: String = _unquote_yaml_scalar(raw_line.substr(0, colon_idx).strip_edges())
		var norm_key: String = AdapterUtils.normalize_header_key(raw_key)
		var val_raw: String = raw_line.substr(colon_idx + 1).strip_edges()
		var val: String = _strip_yaml_inline_comment(val_raw)

		if _is_yaml_block_scalar_indicator(val):
			skip_indented_block = true
			continue

		if val.is_empty():
			if norm_key == "tags" or norm_key == "tag":
				active_list_key = "tags"
			elif norm_key == "aliases" or norm_key == "alias":
				active_list_key = "aliases"
			else:
				skip_indented_block = true
			continue

		if norm_key == "title" or norm_key == "titulo":
			if title.is_empty():
				title = _unquote_yaml_scalar(val)
		elif norm_key == "date" or norm_key == "data":
			date_value = _unquote_yaml_scalar(val)
		elif norm_key == "created" or norm_key == "criado":
			if date_value.is_empty():
				date_value = _unquote_yaml_scalar(val)
		elif norm_key == "tags" or norm_key == "tag":
			if val.begins_with("["):
				if _has_balanced_outer_brackets(val):
					var parsed_inline_tags: Array[String] = _parse_yaml_inline_list(val)
					for item: String in parsed_inline_tags:
						_append_unique_tag(item, tags, seen_tags)
				else:
					skip_indented_block = true
			else:
				var split_tags: Array[String] = _split_csv_respecting_quotes(val)
				for item: String in split_tags:
					_append_unique_tag(_unquote_yaml_scalar(item), tags, seen_tags)
		elif norm_key == "aliases" or norm_key == "alias":
			if val.begins_with("["):
				if _has_balanced_outer_brackets(val):
					var parsed_inline_aliases: Array[String] = _parse_yaml_inline_list(val)
					for item: String in parsed_inline_aliases:
						_append_unique_alias(item, aliases, seen_aliases)
				else:
					skip_indented_block = true
			else:
				var single_alias: String = _unquote_yaml_scalar(val)
				_append_unique_alias(single_alias, aliases, seen_aliases)
		else:
			if (val.begins_with("{") and not _has_balanced_outer_braces(val)) or (
				val.begins_with("[") and not _has_balanced_outer_brackets(val)
			):
				skip_indented_block = true

	return {
		"title": title,
		"date": date_value,
		"aliases": aliases,
		"tags": tags,
	}


static func _scan_body_line(
	raw_line: String,
	tags: Array[String],
	seen_tags: Dictionary,
	wikilinks: Array[Dictionary],
	seen_wikilinks: Dictionary,
	embeds: Array[Dictionary],
	seen_embeds: Dictionary
) -> void:
	var length: int = raw_line.length()
	if length == 0:
		return

	var i: int = _skip_markdown_heading_prefix(raw_line)
	while i < length:
		var ch: String = raw_line[i]

		# Código inline (`...` ou ``...``)
		if ch == "`":
			var run_len: int = _count_char_run(raw_line, i, "`")
			var close_pos: int = _find_inline_code_close(raw_line, i + run_len, run_len)
			if close_pos != -1:
				i = close_pos + run_len
			else:
				i += run_len
			continue

		# Escapes antes de [ ou !
		if ch == "\\" and i + 1 < length:
			var next_esc: String = raw_line[i + 1]
			if next_esc == "[" or next_esc == "!" or next_esc == "#":
				i += 2
				continue

		# Embeds ![[...]]
		if ch == "!" and i + 2 < length and raw_line[i + 1] == "[" and raw_line[i + 2] == "[":
			var embed_end: int = raw_line.find("]]", i + 3)
			if embed_end != -1:
				var raw_inner_embed: String = raw_line.substr(i + 3, embed_end - (i + 3))
				var parsed_embed: Dictionary = _parse_wikilink_inner(raw_inner_embed)
				if not parsed_embed.is_empty():
					_append_unique_link(parsed_embed, embeds, seen_embeds)
				i = embed_end + 2
				continue

		# Wikilinks [[...]]
		if ch == "[" and i + 1 < length and raw_line[i + 1] == "[":
			var link_end: int = raw_line.find("]]", i + 2)
			if link_end != -1:
				var raw_inner_link: String = raw_line.substr(i + 2, link_end - (i + 2))
				var parsed_link: Dictionary = _parse_wikilink_inner(raw_inner_link)
				if not parsed_link.is_empty():
					_append_unique_link(parsed_link, wikilinks, seen_wikilinks)
				i = link_end + 2
				continue

		# Tags #tag e #tag/aninhada
		if ch == "#":
			var valid_prev: bool = (i == 0) or INVALID_TAG_PREV_CHARS.has(raw_line[i - 1])
			if valid_prev and i + 1 < length:
				var next_ch: String = raw_line[i + 1]
				if next_ch != " " and next_ch != "\t" and next_ch != "#" and next_ch != "/":
					var tag_end: int = i + 1
					while tag_end < length and _is_tag_body_char(raw_line[tag_end]):
						tag_end += 1
					var candidate: String = raw_line.substr(i + 1, tag_end - (i + 1))
					if not candidate.is_empty():
						_append_unique_tag(candidate, tags, seen_tags)
					i = tag_end
					continue

		i += 1


static func _parse_wikilink_inner(raw_inner: String) -> Dictionary:
	var trimmed: String = raw_inner.strip_edges()
	if trimmed.is_empty():
		return {}

	var pipe_idx: int = trimmed.find("|")
	var target_part: String = trimmed
	var alias: String = ""
	if pipe_idx != -1:
		target_part = trimmed.substr(0, pipe_idx).strip_edges()
		alias = trimmed.substr(pipe_idx + 1).strip_edges()

	var hash_idx: int = target_part.find("#")
	var target: String = target_part
	var subpath: String = ""
	if hash_idx != -1:
		target = target_part.substr(0, hash_idx).strip_edges()
		subpath = target_part.substr(hash_idx + 1).strip_edges()

	target = target.replace("\\", "/").strip_edges()
	while target.begins_with("./"):
		target = target.substr(2)
	while target.begins_with("/"):
		target = target.substr(1)
	if target.is_empty():
		return {}

	var is_block: bool = subpath.begins_with("^")
	return {
		"raw": trimmed,
		"target": target,
		"subpath": subpath,
		"alias": alias,
		"is_block": is_block,
	}


static func _append_unique_link(
	link_dict: Dictionary,
	out_links: Array[Dictionary],
	seen: Dictionary
) -> void:
	var key: String = "%s\u001F%s\u001F%s" % [
		str(link_dict.get("target", "")).to_lower(),
		str(link_dict.get("subpath", "")),
		str(link_dict.get("alias", "")),
	]
	if seen.has(key):
		return
	seen[key] = true
	out_links.append(link_dict)


static func _append_unique_tag(
	raw_tag: String,
	out_tags: Array[String],
	seen: Dictionary
) -> void:
	var norm: String = _normalize_obsidian_tag(raw_tag)
	if norm.is_empty() or seen.has(norm):
		return
	seen[norm] = true
	out_tags.append(norm)


static func _append_unique_alias(
	raw_alias: String,
	out_aliases: Array[String],
	seen: Dictionary
) -> void:
	var clean: String = raw_alias.strip_edges()
	if clean.is_empty():
		return
	var key: String = clean.to_lower()
	if seen.has(key):
		return
	seen[key] = true
	out_aliases.append(clean)


static func _normalize_obsidian_tag(raw_tag: String) -> String:
	var norm: String = CatalogRepository.normalize_tag(raw_tag)
	while norm.ends_with("/"):
		norm = norm.substr(0, norm.length() - 1)
	if norm.is_empty() or norm.begins_with("/") or norm.contains("//"):
		return ""

	var has_non_digit: bool = false
	var segments: PackedStringArray = norm.split("/", true)
	for seg: String in segments:
		if seg.is_empty():
			return ""
		for idx: int in range(seg.length()):
			var code: int = seg.unicode_at(idx)
			var is_digit: bool = code >= 48 and code <= 57
			if not is_digit:
				has_non_digit = true

	if not has_non_digit:
		return ""
	return norm


static func _is_tag_body_char(ch: String) -> bool:
	var code: int = ch.unicode_at(0)
	if (code >= 97 and code <= 122) or (code >= 65 and code <= 90) or (code >= 48 and code <= 57):
		return true
	if ch == "_" or ch == "-" or ch == "/":
		return true
	if code >= 128:
		if (
			ch == "\u00A0" or ch == "—" or ch == "–"
			or ch == "“" or ch == "”" or ch == "‘" or ch == "’"
			or ch == "«" or ch == "»" or ch == "•" or ch == "·"
			or ch == "…" or ch == "§" or ch == "°"
		):
			return false
		return true
	return false


static func _skip_markdown_heading_prefix(raw_line: String) -> int:
	var length: int = raw_line.length()
	var idx: int = 0
	var spaces: int = 0
	while idx < length and raw_line[idx] == " " and spaces < FENCE_MAX_LEADING_SPACES:
		idx += 1
		spaces += 1

	var hash_start: int = idx
	var hash_count: int = 0
	while idx < length and raw_line[idx] == "#":
		hash_count += 1
		idx += 1

	if hash_count >= 1 and hash_count <= MAX_HEADING_HASHES:
		if idx >= length or raw_line[idx] == " " or raw_line[idx] == "\t":
			return idx

	return hash_start


static func _detect_opening_fence(raw_line: String) -> Dictionary:
	var length: int = raw_line.length()
	var idx: int = 0
	var spaces: int = 0
	while idx < length and raw_line[idx] == " " and spaces < FENCE_MAX_LEADING_SPACES:
		idx += 1
		spaces += 1
	if idx >= length:
		return {"matched": false}
	var ch: String = raw_line[idx]
	if ch != "`" and ch != "~":
		return {"matched": false}
	var run_len: int = _count_char_run(raw_line, idx, ch)
	if run_len < 3:
		return {"matched": false}
	# Para backticks, info string de bloco cercado não pode conter outro backtick
	if ch == "`" and raw_line.find("`", idx + run_len) != -1:
		return {"matched": false}
	return {"matched": true, "char": ch, "length": run_len}


static func _is_closing_fence(raw_line: String, fence_char: String, min_len: int) -> bool:
	var length: int = raw_line.length()
	var idx: int = 0
	var spaces: int = 0
	while idx < length and raw_line[idx] == " " and spaces < FENCE_MAX_LEADING_SPACES:
		idx += 1
		spaces += 1
	if idx >= length or raw_line[idx] != fence_char:
		return false
	var run_len: int = _count_char_run(raw_line, idx, fence_char)
	if run_len < min_len:
		return false
	var tail: String = raw_line.substr(idx + run_len).strip_edges()
	return tail.is_empty()


static func _count_char_run(text: String, start_idx: int, target_ch: String) -> int:
	var count: int = 0
	var length: int = text.length()
	while start_idx + count < length and text[start_idx + count] == target_ch:
		count += 1
	return count


static func _find_inline_code_close(text: String, from_idx: int, run_len: int) -> int:
	var length: int = text.length()
	var idx: int = from_idx
	while idx < length:
		if text[idx] == "`":
			var found_len: int = _count_char_run(text, idx, "`")
			if found_len == run_len:
				return idx
			idx += found_len
			continue
		idx += 1
	return -1


static func _count_leading_indent(raw_line: String) -> int:
	var count: int = 0
	for idx: int in range(raw_line.length()):
		var ch: String = raw_line[idx]
		if ch == " ":
			count += 1
		elif ch == "\t":
			count += 2
		else:
			break
	return count


static func _find_yaml_key_colon(raw_line: String) -> int:
	var quote: String = ""
	for idx: int in range(raw_line.length()):
		var ch: String = raw_line[idx]
		if not quote.is_empty():
			if ch == "\\" and quote == "\"":
				continue
			if ch == quote:
				quote = ""
			continue
		if ch == "\"" or ch == "'":
			quote = ch
			continue
		if ch == ":":
			if idx + 1 >= raw_line.length() or raw_line[idx + 1] == " " or raw_line[idx + 1] == "\t":
				return idx
	return -1


static func _is_yaml_block_scalar_indicator(val: String) -> bool:
	if val.is_empty():
		return false
	var first: String = val[0]
	if first != "|" and first != ">":
		return false
	if val.length() == 1:
		return true
	for idx: int in range(1, val.length()):
		var ch: String = val[idx]
		if ch != "-" and ch != "+" and not (ch.unicode_at(0) >= 48 and ch.unicode_at(0) <= 57):
			return false
	return true


static func _strip_yaml_inline_comment(raw_val: String) -> String:
	var quote: String = ""
	var length: int = raw_val.length()
	var idx: int = 0
	while idx < length:
		var ch: String = raw_val[idx]
		if not quote.is_empty():
			if ch == "\\" and quote == "\"" and idx + 1 < length:
				idx += 2
				continue
			if ch == quote:
				if quote == "'" and idx + 1 < length and raw_val[idx + 1] == "'":
					idx += 2
					continue
				quote = ""
			idx += 1
			continue
		if ch == "\"" or ch == "'":
			quote = ch
		elif ch == "#" and idx > 0 and (raw_val[idx - 1] == " " or raw_val[idx - 1] == "\t"):
			return raw_val.substr(0, idx).strip_edges()
		idx += 1
	return raw_val.strip_edges()


static func _has_balanced_outer_brackets(val: String) -> bool:
	return _has_balanced_delimiters(val, "[", "]")


static func _has_balanced_outer_braces(val: String) -> bool:
	return _has_balanced_delimiters(val, "{", "}")


static func _has_balanced_delimiters(val: String, open_ch: String, close_ch: String) -> bool:
	var clean: String = val.strip_edges()
	if not clean.begins_with(open_ch) or not clean.ends_with(close_ch):
		return false
	var depth: int = 0
	var quote: String = ""
	var length: int = clean.length()
	var idx: int = 0
	while idx < length:
		var ch: String = clean[idx]
		if not quote.is_empty():
			if ch == "\\" and quote == "\"" and idx + 1 < length:
				idx += 2
				continue
			if ch == quote:
				if quote == "'" and idx + 1 < length and clean[idx + 1] == "'":
					idx += 2
					continue
				quote = ""
			idx += 1
			continue
		if ch == "\"" or ch == "'":
			quote = ch
		elif ch == open_ch:
			depth += 1
		elif ch == close_ch:
			depth -= 1
			if depth == 0 and idx < length - 1:
				return false
			if depth < 0:
				return false
		idx += 1
	return depth == 0 and quote.is_empty()


static func _parse_yaml_inline_list(raw_val: String) -> Array[String]:
	var out: Array[String] = []
	var clean: String = raw_val.strip_edges()
	if clean.length() < 2 or not clean.begins_with("[") or not clean.ends_with("]"):
		return out
	var inner: String = clean.substr(1, clean.length() - 2).strip_edges()
	if inner.is_empty():
		return out

	var parts: Array[String] = _split_csv_respecting_quotes(inner)
	for part: String in parts:
		var item: String = _unquote_yaml_scalar(part)
		if not item.is_empty():
			out.append(item)
	return out


static func _split_csv_respecting_quotes(raw_text: String) -> Array[String]:
	var out: Array[String] = []
	var quote: String = ""
	var bracket_depth: int = 0
	var brace_depth: int = 0
	var start: int = 0
	var length: int = raw_text.length()
	var idx: int = 0
	while idx < length:
		var ch: String = raw_text[idx]
		if not quote.is_empty():
			if ch == "\\" and quote == "\"" and idx + 1 < length:
				idx += 2
				continue
			if ch == quote:
				if quote == "'" and idx + 1 < length and raw_text[idx + 1] == "'":
					idx += 2
					continue
				quote = ""
			idx += 1
			continue
		if ch == "\"" or ch == "'":
			quote = ch
		elif ch == "[":
			bracket_depth += 1
		elif ch == "]":
			bracket_depth = maxi(bracket_depth - 1, 0)
		elif ch == "{":
			brace_depth += 1
		elif ch == "}":
			brace_depth = maxi(brace_depth - 1, 0)
		elif ch == "," and bracket_depth == 0 and brace_depth == 0:
			var piece: String = raw_text.substr(start, idx - start).strip_edges()
			if not piece.is_empty():
				out.append(piece)
			start = idx + 1
		idx += 1

	var tail: String = raw_text.substr(start).strip_edges()
	if not tail.is_empty():
		out.append(tail)
	return out


static func _unquote_yaml_scalar(raw_val: String) -> String:
	var clean: String = raw_val.strip_edges()
	if clean.length() >= 2:
		if clean.begins_with("\"") and clean.ends_with("\""):
			var inner_d: String = clean.substr(1, clean.length() - 2)
			return inner_d.replace("\\\"", "\"").replace("\\\\", "\\").strip_edges()
		if clean.begins_with("'") and clean.ends_with("'"):
			var inner_s: String = clean.substr(1, clean.length() - 2)
			return inner_s.replace("''", "'").strip_edges()
	return clean
