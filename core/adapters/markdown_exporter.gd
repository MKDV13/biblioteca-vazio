class_name MarkdownExporter
extends RefCounted


static func export_source_postits_markdown(
	snapshot: CatalogSnapshot,
	source_id: String,
	color_labels: Dictionary = {}
) -> String:
	if snapshot == null:
		return ""

	var clean_source_id: String = source_id.strip_edges()
	var source: SourceRecord = snapshot.get_source(clean_source_id)
	if source == null:
		return ""

	var resolved_labels: Dictionary = UserSettings.DEFAULT_POSTIT_COLOR_LABELS.duplicate(true)
	for key_var: Variant in color_labels.keys():
		var color_key: String = str(key_var).strip_edges().to_lower()
		var label_text: String = str(color_labels[key_var]).strip_edges()
		if not color_key.is_empty() and not label_text.is_empty():
			resolved_labels[color_key] = label_text

	var groups: Dictionary = {}
	var total_postits: int = 0
	for anchor: AnchorRecord in snapshot.anchors:
		if not PostitQuery.is_postit(anchor):
			continue
		if anchor.source_id.strip_edges() != clean_source_id:
			continue
		var loc: String = anchor.locator.strip_edges()
		if loc.is_empty():
			loc = "(sem locator)"
		if not groups.has(loc):
			groups[loc] = []
		(groups[loc] as Array).append(anchor)
		total_postits += 1

	var title_text: String = source.title.strip_edges()
	if title_text.is_empty():
		title_text = source.id

	var lines: PackedStringArray = PackedStringArray()
	lines.append("# %s" % title_text)
	lines.append("")
	lines.append("- **Origem:** `%s`" % source.path)
	lines.append("- **Tipo:** `%s`" % source.type)
	lines.append("- **Total de post-its:** %d" % total_postits)
	lines.append("")

	if total_postits == 0:
		lines.append("_Nenhum post-it registrado neste volume._")
		return "\n".join(lines) + "\n"

	var ordered_locators: Array[String] = []
	for loc_var: Variant in groups.keys():
		ordered_locators.append(str(loc_var))
	ordered_locators.sort_custom(
		func(a: String, b: String) -> bool:
			var cmp: int = a.naturalnocasecmp_to(b)
			if cmp != 0:
				return cmp < 0
			return a < b
	)

	for loc: String in ordered_locators:
		lines.append("## %s" % loc)
		lines.append("")
		var entries: Array = groups[loc] as Array
		for entry_var: Variant in entries:
			var anc: AnchorRecord = entry_var as AnchorRecord
			var color_key: String = PostitQuery.extract_color(anc)
			var label: String = str(resolved_labels.get(color_key, color_key))
			var header: String = "- **[%s · `%s`]**" % [label, color_key]
			if not anc.tags.is_empty():
				var tag_tokens: PackedStringArray = PackedStringArray()
				for raw_tag: String in anc.tags:
					var norm_tag: String = CatalogRepository.normalize_tag(raw_tag)
					if not norm_tag.is_empty():
						tag_tokens.append("#" + norm_tag)
				if not tag_tokens.is_empty():
					header += " " + " ".join(tag_tokens)
			lines.append(header)

			var note_clean: String = anc.note.replace("\r\n", "\n").replace("\r", "\n").strip_edges()
			if note_clean.is_empty():
				lines.append("  > _(sem texto)_")
			else:
				for note_line: String in note_clean.split("\n", true):
					lines.append("  > %s" % note_line)
			lines.append("")

	return "\n".join(lines).strip_edges(false, true) + "\n"


static func export_source_postits_to_file(
	snapshot: CatalogSnapshot,
	source_id: String,
	output_path: String,
	color_labels: Dictionary = {}
) -> int:
	if snapshot == null:
		return ERR_INVALID_PARAMETER
	var clean_output: String = output_path.strip_edges()
	if clean_output.is_empty():
		return ERR_INVALID_PARAMETER
	var clean_source_id: String = source_id.strip_edges()
	if clean_source_id.is_empty() or snapshot.get_source(clean_source_id) == null:
		return ERR_DOES_NOT_EXIST

	var markdown: String = export_source_postits_markdown(snapshot, clean_source_id, color_labels)
	return CatalogRepository.write_text_file_atomic(clean_output, markdown, false)
