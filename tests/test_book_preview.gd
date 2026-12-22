class_name TestBookPreview
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_build_preview_data_with_note_and_utf8_truncation", "callable": Callable(self, "test_build_preview_data_with_note_and_utf8_truncation")},
		{"name": "test_build_preview_data_empty_note_fallback", "callable": Callable(self, "test_build_preview_data_empty_note_fallback")},
		{"name": "test_build_preview_data_meta_fallback_and_tags", "callable": Callable(self, "test_build_preview_data_meta_fallback_and_tags")},
		{"name": "test_build_preview_data_handles_null_and_optional_fields", "callable": Callable(self, "test_build_preview_data_handles_null_and_optional_fields")},
	]


func test_build_preview_data_with_note_and_utf8_truncation() -> bool:
	var source: SourceRecord = SourceRecord.new(
		"src_caderno_2017_01",
		"Caderno de Rascunhos 2017",
		"notebook_scan",
		2017,
		"2017-08-14",
		"res://data/fake",
		48,
		"page",
		"#8C3B2B",
		""
	)
	var long_note: String = (
		"Anotação extensa com acentuação PT-BR: coração, névoa, articulação mecânica, "
		+ "estudo detalhado de placas hidráulicas e iluminação quente sobre a mesa do vazio eterno "
		+ "para garantir que o truncamento UTF-8 funcione sem corromper caracteres especiais."
	)
	var anchor: AnchorRecord = AnchorRecord.new(
		"anc_001",
		source.id,
		"page:12",
		"Articulação de ombro",
		"2017-08-19",
		long_note,
		["mecha", "estudo"],
		{}
	)
	var item: ShelfItem = ShelfItem.new(
		anchor,
		source,
		source.id,
		anchor.locator,
		anchor.title,
		source.get_spine_color()
	)

	var data: Dictionary = BookPreviewPanel.build_preview_data(item, 1, 3)
	if str(data.get("title", "")) != "Articulação de ombro":
		printerr("  title divergente: %s" % str(data.get("title", "")))
		return false
	if str(data.get("source_title", "")) != "Caderno de Rascunhos 2017":
		printerr("  source_title divergente.")
		return false
	if str(data.get("format_label", "")) != "CADERNO":
		printerr("  format_label divergente: %s" % str(data.get("format_label", "")))
		return false
	if str(data.get("locator", "")) != "page:12":
		printerr("  locator divergente.")
		return false
	if str(data.get("tags_text", "")) != "#mecha  #estudo":
		printerr("  tags_text divergente: %s" % str(data.get("tags_text", "")))
		return false
	if str(data.get("item_position", "")) != "2 / 3":
		printerr("  item_position divergente: %s" % str(data.get("item_position", "")))
		return false

	var excerpt: String = str(data.get("excerpt", ""))
	if excerpt.length() > BookPreviewPanel.EXCERPT_MAX_CHARS or not excerpt.ends_with("..."):
		printerr("  excerpt não foi truncado corretamente (len=%d): %s" % [excerpt.length(), excerpt])
		return false
	if not excerpt.contains("coração"):
		printerr("  excerpt perdeu acentuação UTF-8: %s" % excerpt)
		return false
	return true


func test_build_preview_data_empty_note_fallback() -> bool:
	var source: SourceRecord = SourceRecord.new(
		"src_pdf_01",
		"Manuscrito Handwrite",
		"pdf_doc",
		2026,
		"2026-12-22",
		"user://handwrite.pdf",
		3,
		"page",
		"#2E4A62",
		""
	)
	var anchor: AnchorRecord = AnchorRecord.new(
		"anc_pdf_1",
		source.id,
		"page:1",
		"Página 1",
		"",
		"   ",
		["pdf"],
		{}
	)
	var item: ShelfItem = ShelfItem.new(
		anchor,
		source,
		source.id,
		anchor.locator,
		anchor.title,
		source.get_spine_color()
	)

	var data: Dictionary = BookPreviewPanel.build_preview_data(item, 0, 3)
	if str(data.get("format_label", "")) != "PDF":
		printerr("  format_label esperado PDF, obtido: %s" % str(data.get("format_label", "")))
		return false
	if str(data.get("excerpt", "")) != BookPreviewPanel.EMPTY_NOTE_TEXT:
		printerr("  Esperado fallback '%s', obtido: '%s'" % [BookPreviewPanel.EMPTY_NOTE_TEXT, str(data.get("excerpt", ""))])
		return false
	if str(data.get("item_position", "")) != "1 / 3":
		printerr("  item_position esperado '1 / 3', obtido: %s" % str(data.get("item_position", "")))
		return false
	return true


func test_build_preview_data_meta_fallback_and_tags() -> bool:
	var source: SourceRecord = SourceRecord.new(
		"src_notion_01",
		"Diário de Sonhos",
		"notion_table",
		2025,
		"2025-11-03",
		"res://data/fake.csv",
		10,
		"row",
		"#2E4A62",
		""
	)
	var anchor: AnchorRecord = AnchorRecord.new(
		"anc_meta_1",
		source.id,
		"row:dream_042",
		"Hangar submerso",
		"2025-06-11",
		"",
		["mecha", "agua"],
		{"lucidez": 3, "observador_presente": true}
	)
	var item: ShelfItem = ShelfItem.new(
		anchor,
		source,
		source.id,
		anchor.locator,
		anchor.title,
		source.get_spine_color()
	)

	var data: Dictionary = BookPreviewPanel.build_preview_data(item, 0, 1)
	var excerpt: String = str(data.get("excerpt", ""))
	if not excerpt.contains("lucidez: 3") or not excerpt.contains("observador_presente: sim"):
		printerr("  Fallback de metadados divergente: %s" % excerpt)
		return false
	return true


func test_build_preview_data_handles_null_and_optional_fields() -> bool:
	var null_data: Dictionary = BookPreviewPanel.build_preview_data(null, -1, 0)
	if str(null_data.get("title", "")) != "Sem título" or str(null_data.get("excerpt", "")) != BookPreviewPanel.EMPTY_NOTE_TEXT:
		printerr("  Fallback para item null divergente: %s" % str(null_data))
		return false
	if str(null_data.get("item_position", "")) != "":
		printerr("  item_position deveria ser vazio quando total_items == 0.")
		return false

	var minimal_item: ShelfItem = ShelfItem.new(null, null, "src_min", "file:nota.txt", "", Color.GRAY)
	var min_data: Dictionary = BookPreviewPanel.build_preview_data(minimal_item, 0, 1)
	if str(min_data.get("source_title", "")) != "src_min" or str(min_data.get("tags_text", "")) != "Sem tags":
		printerr("  Fallback para item mínimo divergente: %s" % str(min_data))
		return false
	return true