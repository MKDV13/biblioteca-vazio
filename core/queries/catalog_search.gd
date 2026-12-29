class_name CatalogSearch
extends RefCounted

const COLOR_FILTER_PREFIXES: Array[String] = [
	"cor:", "color:", "farbe:", "couleur:", "colore:", "kolor:", "цвет:", "колір:", "renk:",
]

const TYPE_FILTER_PREFIXES: Array[String] = [
	"tipo:", "type:", "typ:", "formato:", "format:", "тип:", "tur:",
]

const COLOR_ALIASES: Dictionary = {
	"amarelo": "yellow",
	"amarela": "yellow",
	"amarillo": "yellow",
	"amarilla": "yellow",
	"yellow": "yellow",
	"gelb": "yellow",
	"jaune": "yellow",
	"giallo": "yellow",
	"gialla": "yellow",
	"zolty": "yellow",
	"zolta": "yellow",
	"желтый": "yellow",
	"желтая": "yellow",
	"жовтий": "yellow",
	"жовта": "yellow",
	"sari": "yellow",
	"rosa": "pink",
	"pink": "pink",
	"rose": "pink",
	"rozowy": "pink",
	"rozowa": "pink",
	"розовый": "pink",
	"розовая": "pink",
	"рожевий": "pink",
	"рожева": "pink",
	"pembe": "pink",
	"azul": "blue",
	"blue": "blue",
	"blau": "blue",
	"bleu": "blue",
	"blu": "blue",
	"azzurro": "blue",
	"niebieski": "blue",
	"синий": "blue",
	"синяя": "blue",
	"голубой": "blue",
	"синій": "blue",
	"синя": "blue",
	"блакитний": "blue",
	"mavi": "blue",
	"verde": "green",
	"green": "green",
	"grun": "green",
	"vert": "green",
	"zielony": "green",
	"зеленый": "green",
	"зелена": "green",
	"зелений": "green",
	"yesil": "green",
	"branco": "white",
	"branca": "white",
	"blanco": "white",
	"blanca": "white",
	"white": "white",
	"weiss": "white",
	"blanc": "white",
	"bianco": "white",
	"bianca": "white",
	"bialy": "white",
	"biala": "white",
	"белый": "white",
	"белая": "white",
	"білий": "white",
	"біла": "white",
	"beyaz": "white",
}

const TYPE_ALIASES: Dictionary = {
	"pdf": "pdf",
	"pdf_doc": "pdf",
	"docx": "docx",
	"doc": "docx",
	"docx_doc": "docx",
	"xlsx": "xlsx",
	"xlsm": "xlsx",
	"xls": "xlsx",
	"excel": "xlsx",
	"planilha": "xlsx",
	"spreadsheet": "xlsx",
	"hoja": "xlsx",
	"tabelle": "xlsx",
	"feuille": "xlsx",
	"foglio": "xlsx",
	"arkusz": "xlsx",
	"таблица": "xlsx",
	"таблиця": "xlsx",
	"tablo": "xlsx",
	"xlsx_workbook": "xlsx",
	"pptx": "pptx",
	"ppt": "pptx",
	"slide": "pptx",
	"slides": "pptx",
	"pptx_deck": "pptx",
	"imagem": "imagem",
	"imagens": "imagem",
	"imagen": "imagem",
	"image": "imagem",
	"img": "imagem",
	"bild": "imagem",
	"photo": "imagem",
	"foto": "imagem",
	"immagine": "imagem",
	"obraz": "imagem",
	"изображение": "imagem",
	"зображення": "imagem",
	"resim": "imagem",
	"gorsel": "imagem",
	"image_file": "imagem",
	"texto": "texto",
	"text": "texto",
	"texte": "texto",
	"testo": "texto",
	"tekst": "texto",
	"текст": "texto",
	"metin": "texto",
	"txt": "texto",
	"md": "texto",
	"text_doc": "texto",
	"text_note": "texto",
	"csv": "csv",
	"csv_table": "csv",
	"pasta": "pasta",
	"folder": "pasta",
	"carpeta": "pasta",
	"ordner": "pasta",
	"dossier": "pasta",
	"cartella": "pasta",
	"katalog": "pasta",
	"папка": "pasta",
	"klasor": "pasta",
	"album": "pasta",
	"image_folder": "pasta",
	"notebook_scan": "pasta",
	"notion": "notion",
	"zip": "notion",
	"notion_zip": "notion",
	"notion_table": "notion",
	"obsidian": "obsidian",
	"vault": "obsidian",
	"obsidian_vault": "obsidian",
	"cofre": "obsidian",
}


static func normalize_text(raw: String) -> String:
	var value: String = raw.strip_edges().replace("İ", "i").replace("I\u0307", "i").replace("i\u0307", "i").to_lower()
	if value.is_empty():
		return ""
	var pairs: Array[PackedStringArray] = [
		PackedStringArray(["á", "a"]),
		PackedStringArray(["à", "a"]),
		PackedStringArray(["ã", "a"]),
		PackedStringArray(["â", "a"]),
		PackedStringArray(["ä", "a"]),
		PackedStringArray(["ą", "a"]),
		PackedStringArray(["é", "e"]),
		PackedStringArray(["è", "e"]),
		PackedStringArray(["ê", "e"]),
		PackedStringArray(["ë", "e"]),
		PackedStringArray(["ę", "e"]),
		PackedStringArray(["í", "i"]),
		PackedStringArray(["ì", "i"]),
		PackedStringArray(["î", "i"]),
		PackedStringArray(["ï", "i"]),
		PackedStringArray(["ı", "i"]),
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
		PackedStringArray(["ć", "c"]),
		PackedStringArray(["ñ", "n"]),
		PackedStringArray(["ń", "n"]),
		PackedStringArray(["ł", "l"]),
		PackedStringArray(["ś", "s"]),
		PackedStringArray(["ş", "s"]),
		PackedStringArray(["ź", "z"]),
		PackedStringArray(["ż", "z"]),
		PackedStringArray(["ğ", "g"]),
		PackedStringArray(["ß", "ss"]),
		PackedStringArray(["ё", "е"]),
	]
	for pair: PackedStringArray in pairs:
		value = value.replace(pair[0], pair[1])
	return value


static func _starts_with_any_prefix(text: String, prefixes: Array[String]) -> bool:
	for prefix: String in prefixes:
		if text.begins_with(prefix):
			return true
	return false


static func parse_query(raw_query: String) -> Dictionary:
	var terms: Array[String] = []
	var tags: Array[String] = []
	var colors: Array[String] = []
	var types: Array[String] = []
	var seen_terms: Dictionary = {}
	var seen_tags: Dictionary = {}
	var seen_colors: Dictionary = {}
	var seen_types: Dictionary = {}

	var tokens: Array[String] = _tokenize_query(raw_query)
	for raw_tok: String in tokens:
		var tok: String = raw_tok.strip_edges()
		if tok.is_empty():
			continue

		if tok.begins_with("#") and tok.length() > 1:
			var norm_tag: String = normalize_text(CatalogRepository.normalize_tag(tok))
			if not norm_tag.is_empty() and not seen_tags.has(norm_tag):
				seen_tags[norm_tag] = true
				tags.append(norm_tag)
			continue

		var lowered: String = normalize_text(tok)
		if _starts_with_any_prefix(lowered, COLOR_FILTER_PREFIXES):
			var c_val: String = lowered.substr(lowered.find(":") + 1).strip_edges()
			if not c_val.is_empty():
				var canonical_color: String = str(COLOR_ALIASES.get(c_val, c_val))
				if not seen_colors.has(canonical_color):
					seen_colors[canonical_color] = true
					colors.append(canonical_color)
			continue

		if _starts_with_any_prefix(lowered, TYPE_FILTER_PREFIXES):
			var t_val: String = lowered.substr(lowered.find(":") + 1).strip_edges()
			if not t_val.is_empty():
				var canonical_type: String = str(TYPE_ALIASES.get(t_val, t_val))
				if not seen_types.has(canonical_type):
					seen_types[canonical_type] = true
					types.append(canonical_type)
			continue

		if not lowered.is_empty() and not seen_terms.has(lowered):
			seen_terms[lowered] = true
			terms.append(lowered)

	var is_empty: bool = terms.is_empty() and tags.is_empty() and colors.is_empty() and types.is_empty()
	return {
		"raw": raw_query,
		"terms": terms,
		"tags": tags,
		"colors": colors,
		"types": types,
		"is_empty": is_empty,
	}


static func search(
	snapshot: CatalogSnapshot,
	raw_query: String,
	limit: int = 40,
	extra_fulltext_hits: Array = []
) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if snapshot == null or limit <= 0:
		return results

	var parsed: Dictionary = parse_query(raw_query)
	if bool(parsed.get("is_empty", true)):
		return results

	var terms: Array[String] = parsed["terms"] as Array[String]
	var tags: Array[String] = parsed["tags"] as Array[String]
	var colors: Array[String] = parsed["colors"] as Array[String]
	var types: Array[String] = parsed["types"] as Array[String]
	var require_color: bool = not colors.is_empty()

	# Pré-computa índices por fonte em 1 única passada.
	var source_tags: Dictionary = {}
	var source_collection: Dictionary = {}
	var source_row: Dictionary = {}
	var source_locator_to_index: Dictionary = {}
	var source_item_counters: Dictionary = {}
	var anchor_by_src_loc: Dictionary = {}

	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		var sid: String = anchor.source_id
		if not source_tags.has(sid):
			source_tags[sid] = {}
		var tag_set: Dictionary = source_tags[sid] as Dictionary
		for raw_t: String in anchor.tags:
			var nt: String = normalize_text(CatalogRepository.normalize_tag(raw_t))
			if not nt.is_empty():
				tag_set[nt] = true

		if not anchor.meta.is_empty():
			if not source_collection.has(sid):
				var col_title: String = str(anchor.meta.get("shelf_collection_title", anchor.meta.get("shelf_collection", ""))).strip_edges()
				if not col_title.is_empty():
					source_collection[sid] = col_title
			if not source_row.has(sid):
				var row_title: String = str(anchor.meta.get("shelf_row", "")).strip_edges()
				if not row_title.is_empty():
					source_row[sid] = row_title

		var loc_key: String = sid + "\u001F" + anchor.locator.strip_edges()
		if not PostitQuery.is_postit(anchor):
			if not source_locator_to_index.has(sid):
				source_locator_to_index[sid] = {}
				source_item_counters[sid] = 0
			var loc_map: Dictionary = source_locator_to_index[sid] as Dictionary
			if not loc_map.has(anchor.locator):
				loc_map[anchor.locator] = int(source_item_counters[sid])
				source_item_counters[sid] = int(source_item_counters[sid]) + 1
			if not anchor_by_src_loc.has(loc_key):
				anchor_by_src_loc[loc_key] = anchor

	# 1. Fontes (sources)
	if not require_color:
		for source: SourceRecord in snapshot.sources:
			if source == null:
				continue
			if not _matches_type_filter(source, types):
				continue
			var src_tag_set: Dictionary = source_tags.get(source.id, {}) as Dictionary
			if not _matches_tag_filter(src_tag_set, tags):
				continue

			var col_label: String = str(source_collection.get(source.id, ""))
			var row_label: String = str(source_row.get(source.id, ""))
			var norm_title: String = normalize_text(source.title)
			var norm_desc: String = normalize_text(source.description)
			var norm_path: String = normalize_text(source.path)
			var norm_col: String = normalize_text(col_label)
			var norm_row: String = normalize_text(row_label)
			var norm_tag_blob: String = " ".join(src_tag_set.keys())

			var term_score: int = 0
			var all_terms_hit: bool = true
			for term: String in terms:
				var hit_pts: int = 0
				if norm_title.contains(term):
					hit_pts += 120 if norm_title == term else 85
				if norm_col.contains(term) or norm_row.contains(term):
					hit_pts += 45
				if norm_desc.contains(term):
					hit_pts += 35
				if norm_tag_blob.contains(term):
					hit_pts += 30
				if norm_path.contains(term):
					hit_pts += 20
				if hit_pts == 0:
					all_terms_hit = false
					break
				term_score += hit_pts

			if not all_terms_hit:
				continue

			var base_score: int = term_score + (tags.size() * 25) + (types.size() * 10) + 10
			var subtitle_parts: PackedStringArray = PackedStringArray()
			if not source.type.is_empty():
				subtitle_parts.append(source.type)
			if not col_label.is_empty():
				subtitle_parts.append(col_label)
			elif not row_label.is_empty():
				subtitle_parts.append(row_label)
			results.append({
				"source_id": source.id,
				"anchor_id": "",
				"locator": "",
				"item_index": 0,
				"match_kind": "source",
				"title": source.title if not source.title.is_empty() else source.id,
				"subtitle": " · ".join(subtitle_parts),
				"snippet": _make_snippet(source.description if not source.description.is_empty() else source.path),
				"postit_color": "",
				"score": base_score,
			})

	# 2. Âncoras (páginas normais e post-its)
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		var source: SourceRecord = snapshot.get_source(anchor.source_id)
		if not _matches_type_filter(source, types):
			continue

		var is_pi: bool = PostitQuery.is_postit(anchor)
		if require_color and not is_pi:
			continue

		var pi_color: String = PostitQuery.extract_color(anchor) if is_pi else ""
		if require_color and not colors.has(pi_color):
			continue

		var anc_tag_set: Dictionary = {}
		for raw_t: String in anchor.tags:
			var nt: String = normalize_text(CatalogRepository.normalize_tag(raw_t))
			if not nt.is_empty():
				anc_tag_set[nt] = true
		if not _matches_tag_filter(anc_tag_set, tags):
			continue

		var src_title: String = source.title if source != null else anchor.source_id
		var norm_title: String = normalize_text(anchor.title)
		var norm_note: String = normalize_text(anchor.note)
		var norm_loc: String = normalize_text(anchor.locator)
		var norm_src_title: String = normalize_text(src_title)
		var norm_tag_blob: String = " ".join(anc_tag_set.keys())
		var norm_aliases: Array[String] = _extract_normalized_aliases(anchor)

		var term_score: int = 0
		var all_terms_hit: bool = true
		for term: String in terms:
			var hit_pts: int = 0
			if is_pi and norm_note.contains(term):
				hit_pts += 95
			if norm_title.contains(term):
				hit_pts += 75
			for norm_alias: String in norm_aliases:
				if norm_alias == term:
					hit_pts += 85
					break
				elif norm_alias.contains(term):
					hit_pts += 70
					break
			if not is_pi and norm_note.contains(term):
				hit_pts += 55
			if norm_tag_blob.contains(term):
				hit_pts += 40
			if norm_loc.contains(term):
				hit_pts += 30
			if norm_src_title.contains(term):
				hit_pts += 15
			if hit_pts == 0:
				all_terms_hit = false
				break
			term_score += hit_pts

		if not all_terms_hit:
			continue

		var loc_map_var: Variant = source_locator_to_index.get(anchor.source_id, {})
		var item_idx: int = 0
		if loc_map_var is Dictionary and (loc_map_var as Dictionary).has(anchor.locator):
			item_idx = int((loc_map_var as Dictionary)[anchor.locator])

		var kind_bonus: int = 12 if is_pi else 5
		var score: int = term_score + (tags.size() * 30) + (colors.size() * 25) + (types.size() * 10) + kind_bonus
		var display_title: String = anchor.title.strip_edges()
		if display_title.is_empty():
			display_title = Localization.t("search.postit_at", {"locator": anchor.locator}) if is_pi else anchor.locator

		var subtitle: String = "%s · %s" % [src_title, anchor.locator]
		if is_pi:
			var color_key: String = "preview.color_" + pi_color
			var localized_color: String = Localization.t(color_key)
			if localized_color == color_key:
				localized_color = pi_color
			subtitle = Localization.t("search.postit_subtitle", {
				"source": src_title,
				"locator": anchor.locator,
				"color": localized_color,
			})

		results.append({
			"source_id": anchor.source_id,
			"anchor_id": anchor.id,
			"locator": anchor.locator,
			"item_index": item_idx,
			"match_kind": "postit" if is_pi else "page",
			"title": display_title,
			"subtitle": subtitle,
			"snippet": _make_snippet(anchor.note),
			"postit_color": pi_color,
			"score": score,
		})

	# 3. Fusão opcional de hits full-text (FTS5 do sidecar)
	if not require_color and not extra_fulltext_hits.is_empty():
		var ft_idx: int = 0
		for raw_hit: Variant in extra_fulltext_hits:
			if not (raw_hit is Dictionary):
				continue
			var hit: Dictionary = raw_hit as Dictionary
			var sid: String = str(hit.get("source_id", "")).strip_edges()
			if sid.is_empty():
				continue
			var source: SourceRecord = snapshot.get_source(sid)
			if not _matches_type_filter(source, types):
				continue

			var loc: String = str(hit.get("locator", "")).strip_edges()
			var loc_key: String = sid + "\u001F" + loc
			var linked_anchor: AnchorRecord = anchor_by_src_loc.get(loc_key, null) as AnchorRecord
			if not tags.is_empty():
				var tag_pool: Dictionary = {}
				if linked_anchor != null:
					for rt: String in linked_anchor.tags:
						tag_pool[normalize_text(CatalogRepository.normalize_tag(rt))] = true
				elif source_tags.has(sid):
					tag_pool = source_tags[sid] as Dictionary
				if not _matches_tag_filter(tag_pool, tags):
					continue

			var item_idx: int = 0
			if source_locator_to_index.has(sid):
				var lmap: Dictionary = source_locator_to_index[sid] as Dictionary
				if lmap.has(loc):
					item_idx = int(lmap[loc])

			var src_title: String = source.title if source != null else sid
			var hit_title: String = str(hit.get("title", "")).strip_edges()
			if hit_title.is_empty():
				hit_title = linked_anchor.title if linked_anchor != null and not linked_anchor.title.is_empty() else loc
			var hit_snippet: String = _make_snippet(str(hit.get("snippet", "")))
			var bm25_rank: float = float(hit.get("rank", 0.0))
			# No SQLite FTS5, bm25() retorna valores mais negativos para melhores matches.
			var ft_score: int = 60 + clampi(int(round(-bm25_rank * 10.0)), 0, 40) - mini(ft_idx, 15)
			ft_idx += 1

			results.append({
				"source_id": sid,
				"anchor_id": linked_anchor.id if linked_anchor != null else "",
				"locator": loc,
				"item_index": item_idx,
				"match_kind": "fulltext",
				"title": hit_title,
				"subtitle": Localization.t("search.fulltext_subtitle", {"source": src_title, "locator": loc}),
				"snippet": hit_snippet,
				"postit_color": "",
				"score": ft_score,
			})

	results.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var sa: int = int(a.get("score", 0))
			var sb: int = int(b.get("score", 0))
			if sa != sb:
				return sa > sb
			var ta: String = normalize_text(str(a.get("title", "")))
			var tb: String = normalize_text(str(b.get("title", "")))
			if ta != tb:
				return ta < tb
			var src_a: String = str(a.get("source_id", ""))
			var src_b: String = str(b.get("source_id", ""))
			if src_a != src_b:
				return src_a < src_b
			var loc_a: String = str(a.get("locator", ""))
			var loc_b: String = str(b.get("locator", ""))
			if loc_a != loc_b:
				return loc_a < loc_b
			return str(a.get("anchor_id", "")) < str(b.get("anchor_id", ""))
	)

	if results.size() > limit:
		results.resize(limit)
	return results


static func collect_matching_source_ids(results: Array[Dictionary]) -> Dictionary:
	var matched: Dictionary = {}
	for entry: Dictionary in results:
		var sid: String = str(entry.get("source_id", "")).strip_edges()
		if not sid.is_empty():
			matched[sid] = true
	return matched


static func _matches_tag_filter(available_tags: Dictionary, required_tags: Array[String]) -> bool:
	for req: String in required_tags:
		var prefix: String = req + "/"
		var found: bool = available_tags.has(req)
		if not found:
			for avail_var: Variant in available_tags.keys():
				var avail: String = str(avail_var)
				if avail == req or avail.begins_with(prefix):
					found = true
					break
		if not found:
			return false
	return true


static func _extract_normalized_aliases(anchor: AnchorRecord) -> Array[String]:
	var out: Array[String] = []
	if anchor == null or anchor.meta.is_empty():
		return out
	var raw_aliases: Variant = anchor.meta.get("aliases", [])
	if raw_aliases is Array:
		for al_var: Variant in (raw_aliases as Array):
			var norm_al: String = normalize_text(str(al_var))
			if not norm_al.is_empty():
				out.append(norm_al)
	elif raw_aliases is String:
		var norm_single: String = normalize_text(raw_aliases as String)
		if not norm_single.is_empty():
			out.append(norm_single)
	return out


static func _matches_type_filter(source: SourceRecord, required_types: Array[String]) -> bool:
	if required_types.is_empty():
		return true
	if source == null:
		return false
	var categories: Array[String] = _classify_source_types(source)
	for req: String in required_types:
		if categories.has(req):
			return true
	return false


static func _classify_source_types(source: SourceRecord) -> Array[String]:
	var out: Array[String] = []
	var stype: String = source.type.strip_edges().to_lower()
	var ext: String = source.path.get_extension().to_lower()

	if stype == "pdf_doc" or ext == "pdf":
		out.append("pdf")
	if stype == "docx_doc" or ext == "docx":
		out.append("docx")
	if stype == "xlsx_workbook" or ext == "xlsx" or ext == "xlsm":
		out.append("xlsx")
	if stype == "pptx_deck" or ext == "pptx":
		out.append("pptx")
	if stype == "image_file" or OnDemandMediaLoader.IMAGE_EXTENSIONS.has(ext):
		out.append("imagem")
	if stype == "text_doc" or stype == "text_note" or OnDemandMediaLoader.TEXT_EXTENSIONS.has(ext):
		out.append("texto")
	if stype == "csv_table" or stype == "notion_table" or ext == "csv":
		out.append("csv")
	if stype == "image_folder" or stype == "notebook_scan":
		out.append("pasta")
	if stype == "notion_zip" or stype == "notion_table" or ext == "zip":
		out.append("notion")
	if stype == "obsidian_vault":
		out.append("obsidian")

	if not stype.is_empty() and not out.has(stype):
		out.append(stype)
	return out


static func _tokenize_query(raw_query: String) -> Array[String]:
	var tokens: Array[String] = []
	var text: String = raw_query.strip_edges()
	var length: int = text.length()
	var idx: int = 0

	while idx < length:
		while idx < length and (text[idx] == " " or text[idx] == "\t" or text[idx] == "\n" or text[idx] == "\r"):
			idx += 1
		if idx >= length:
			break
		if text[idx] == "\"":
			idx += 1
			var end_q: int = text.find("\"", idx)
			if end_q == -1:
				var tail: String = text.substr(idx).strip_edges()
				if not tail.is_empty():
					tokens.append(tail)
				break
			var phrase: String = text.substr(idx, end_q - idx).strip_edges()
			if not phrase.is_empty():
				tokens.append(phrase)
			idx = end_q + 1
		else:
			var start: int = idx
			while idx < length and text[idx] != " " and text[idx] != "\t" and text[idx] != "\n" and text[idx] != "\r":
				idx += 1
			var word: String = text.substr(start, idx - start).strip_edges()
			if not word.is_empty():
				tokens.append(word)

	return tokens


static func _make_snippet(raw: String, max_len: int = 160) -> String:
	var collapsed: String = raw.replace("\r", " ").replace("\n", " ").strip_edges()
	while collapsed.contains("  "):
		collapsed = collapsed.replace("  ", " ")
	if collapsed.length() <= max_len:
		return collapsed
	return collapsed.substr(0, max_len - 3).strip_edges() + "..."
