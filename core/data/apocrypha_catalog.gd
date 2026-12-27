class_name ApocryphaCatalog
extends RefCounted

const CATEGORY_HISTORY: String = "history"
const CATEGORY_CURIOSITIES: String = "curiosities"
const CATEGORY_EVENTS: String = "events"
const CATEGORY_MISC: String = "misc"

const ALL_CATEGORIES: Array[String] = [
	CATEGORY_HISTORY,
	CATEGORY_CURIOSITIES,
	CATEGORY_EVENTS,
	CATEGORY_MISC,
]

const CATEGORY_LABELS: Dictionary = {
	CATEGORY_HISTORY: "Ø · Crônicas",
	CATEGORY_CURIOSITIES: "Ø · Curiosidades",
	CATEGORY_EVENTS: "Ø · Anomalias",
	CATEGORY_MISC: "Ø · Avulsos",
}

const SOURCE_ID_PREFIX: String = "apocrypha:"
const EXPECTED_BOOK_COUNT: int = 8
const BUILTIN_BOOK_COUNT: int = 8
const EXTERNAL_BOOKS_PATHS: Array[String] = ["res://data/apocrypha_dreams.json"]
const I18N_APOCRYPHA_DIR: String = "res://data/i18n/apocrypha"

static var _cached_books: Array[Dictionary] = []
static var _cached_by_id: Dictionary = {}
static var _catalog_loaded: bool = false
static var _builtin_book_count: int = 0
static var _external_book_count: int = 0
static var _locale_overlay_cache: Dictionary = {}


static func is_apocryphal_source_id(source_id: String) -> bool:
	return source_id.strip_edges().begins_with(SOURCE_ID_PREFIX)


static func extract_book_id_from_source_id(source_id: String) -> String:
	var clean_id: String = source_id.strip_edges()
	if not clean_id.begins_with(SOURCE_ID_PREFIX):
		return ""
	return clean_id.substr(SOURCE_ID_PREFIX.length()).strip_edges()


static func make_source_id(book_id: String) -> String:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty():
		return ""
	return SOURCE_ID_PREFIX + clean_id


static func get_all_categories() -> Array[String]:
	var result: Array[String] = []
	for cat: String in ALL_CATEGORIES:
		result.append(cat)
	return result


static func get_locale_file_path(locale: String) -> String:
	var norm: String = Localization.normalize_locale(locale)
	if norm == Localization.DEFAULT_LOCALE:
		return ""
	return "%s/%s.json" % [I18N_APOCRYPHA_DIR, norm]


static func clear_i18n_cache() -> void:
	_locale_overlay_cache.clear()


static func get_category_label(cat: String) -> String:
	var clean_cat: String = cat.strip_edges().to_lower()
	var fallback: String = str(CATEGORY_LABELS.get(clean_cat, ""))
	var locale: String = Localization.get_locale()
	if locale != Localization.DEFAULT_LOCALE:
		var overlay: Dictionary = _get_locale_overlay(locale)
		var cats_var: Variant = overlay.get("categories", null)
		if cats_var is Dictionary:
			var cats_dict: Dictionary = cats_var as Dictionary
			if cats_dict.has(clean_cat):
				var translated: String = str(cats_dict[clean_cat]).strip_edges()
				if not translated.is_empty() and translated.begins_with("Ø · "):
					return translated
	return fallback


static func get_all_books() -> Array[Dictionary]:
	_ensure_catalog()
	var locale: String = Localization.get_locale()
	var copy: Array[Dictionary] = []
	for book_def: Dictionary in _cached_books:
		copy.append(_apply_locale_to_book(book_def, locale))
	return copy


static func get_book_by_id(book_id: String) -> Dictionary:
	_ensure_catalog()
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or not _cached_by_id.has(clean_id):
		return {}
	return _apply_locale_to_book(_cached_by_id[clean_id] as Dictionary, Localization.get_locale())


static func get_books_by_category(cat: String) -> Array[Dictionary]:
	_ensure_catalog()
	var clean_cat: String = cat.strip_edges().to_lower()
	var result: Array[Dictionary] = []
	if not ALL_CATEGORIES.has(clean_cat):
		return result
	var locale: String = Localization.get_locale()
	for book_def: Dictionary in _cached_books:
		if str(book_def.get("category", "")) == clean_cat:
			result.append(_apply_locale_to_book(book_def, locale))
	return result


static func get_book_count() -> int:
	_ensure_catalog()
	return _cached_books.size()


static func get_builtin_book_count() -> int:
	_ensure_catalog()
	return _builtin_book_count


static func get_external_book_count() -> int:
	_ensure_catalog()
	return _external_book_count


static func load_books_from_json_text(json_text: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if json_text.strip_edges().is_empty():
		return result

	var json: JSON = JSON.new()
	if json.parse(json_text) != OK:
		return result
	if not (json.data is Dictionary):
		return result

	var root: Dictionary = json.data as Dictionary
	var books_var: Variant = root.get("books", null)
	if not (books_var is Array):
		return result

	var seen_ids: Dictionary = {}
	var books_arr: Array = books_var as Array
	for item_var: Variant in books_arr:
		if not (item_var is Dictionary):
			continue
		var entry: Dictionary = item_var as Dictionary
		var p_id: String = str(entry.get("id", "")).strip_edges()
		if p_id.is_empty() or seen_ids.has(p_id):
			continue
		var p_category: String = str(entry.get("category", "")).strip_edges().to_lower()
		if not ALL_CATEGORIES.has(p_category):
			continue
		var pages_var: Variant = entry.get("pages", null)
		if not (pages_var is Array):
			continue
		var raw_pages: Array = pages_var as Array
		if raw_pages.is_empty():
			continue

		var normalized_pages: Array[Dictionary] = []
		for page_var: Variant in raw_pages:
			if not (page_var is Dictionary):
				continue
			var p_dict: Dictionary = page_var as Dictionary
			var heading: String = str(p_dict.get("heading", "")).strip_edges()
			var body: String = str(p_dict.get("body", ""))
			var footnote: String = str(p_dict.get("footnote", "")).strip_edges()
			var diagram: String = str(p_dict.get("diagram", "")).strip_edges()
			if heading.is_empty() and body.strip_edges().is_empty():
				continue
			normalized_pages.append(_make_page(heading, body, footnote, diagram))
		if normalized_pages.is_empty():
			continue

		var p_title: String = str(entry.get("title", "")).strip_edges()
		if p_title.is_empty():
			p_title = p_id
		var p_subtitle: String = str(entry.get("subtitle", "")).strip_edges()
		var p_series_id: String = str(entry.get("series_id", "")).strip_edges()
		var p_series_label: String = str(entry.get("series_label", "")).strip_edges()
		var p_series_order: int = maxi(_read_int(entry.get("series_order", 0)), 0)
		var p_cover_color_hex: String = str(entry.get("cover_color_hex", "#3A2322")).strip_edges()
		if p_cover_color_hex.is_empty():
			p_cover_color_hex = "#3A2322"
		var p_cover_style: String = str(entry.get("cover_style", "linen")).strip_edges().to_lower()
		if p_cover_style.is_empty():
			p_cover_style = "linen"
		var p_spawn_mode: String = str(entry.get("spawn_mode", "shelf_or_drop")).strip_edges().to_lower()
		if p_spawn_mode.is_empty():
			p_spawn_mode = "shelf_or_drop"
		var p_min_tension: float = clampf(_read_float(entry.get("min_tension", 0.0)), 0.0, 1.0)
		var p_on_open_event_id: String = str(entry.get("on_open_event_id", "")).strip_edges()
		var p_on_last_page_event_id: String = str(entry.get("on_last_page_event_id", "")).strip_edges()
		var p_on_last_page_action: String = str(entry.get("on_last_page_action", "")).strip_edges()
		var p_ambient_profile: String = str(entry.get("ambient_reading_profile", "")).strip_edges().to_lower()

		seen_ids[p_id] = true
		result.append(_make_book(
			p_id,
			p_title,
			p_subtitle,
			p_category,
			p_series_id,
			p_series_label,
			p_series_order,
			p_cover_color_hex,
			p_cover_style,
			p_spawn_mode,
			p_min_tension,
			p_on_open_event_id,
			p_on_last_page_event_id,
			p_on_last_page_action,
			normalized_pages,
			p_ambient_profile
		))
	return result


static func _read_int(value: Variant) -> int:
	if value is int:
		return value as int
	if value is float:
		return int(value as float)
	return 0


static func _read_float(value: Variant) -> float:
	if value is float:
		return value as float
	if value is int:
		return float(value as int)
	return 0.0


static func _make_page(
	heading: String,
	body: String,
	footnote: String = "",
	diagram: String = ""
) -> Dictionary:
	return {
		"heading": heading,
		"body": body,
		"footnote": footnote,
		"diagram": diagram,
	}


static func _make_book(
	p_id: String,
	p_title: String,
	p_subtitle: String,
	p_category: String,
	p_series_id: String,
	p_series_label: String,
	p_series_order: int,
	p_cover_color_hex: String,
	p_cover_style: String,
	p_spawn_mode: String,
	p_min_tension: float,
	p_on_open_event_id: String,
	p_on_last_page_event_id: String,
	p_on_last_page_action: String,
	p_pages: Array[Dictionary],
	p_ambient_reading_profile: String = ""
) -> Dictionary:
	var pages_copy: Array[Dictionary] = []
	for page: Dictionary in p_pages:
		pages_copy.append(page.duplicate(true))
	return {
		"id": p_id,
		"title": p_title,
		"subtitle": p_subtitle,
		"category": p_category,
		"series_id": p_series_id,
		"series_label": p_series_label,
		"series_order": p_series_order,
		"cover_color_hex": p_cover_color_hex,
		"cover_style": p_cover_style,
		"spawn_mode": p_spawn_mode,
		"min_tension": p_min_tension,
		"on_open_event_id": p_on_open_event_id,
		"on_last_page_event_id": p_on_last_page_event_id,
		"on_last_page_action": p_on_last_page_action,
		"ambient_reading_profile": p_ambient_reading_profile.strip_edges().to_lower(),
		"pages": pages_copy,
	}


static func _get_locale_overlay(locale: String) -> Dictionary:
	var clean_locale: String = Localization.normalize_locale(locale)
	if clean_locale == Localization.DEFAULT_LOCALE:
		return {}
	if _locale_overlay_cache.has(clean_locale):
		var cached_var: Variant = _locale_overlay_cache[clean_locale]
		if cached_var is Dictionary:
			return cached_var as Dictionary

	var file_path: String = "%s/%s.json" % [I18N_APOCRYPHA_DIR, clean_locale]
	var loaded: Dictionary = {}
	if not FileAccess.file_exists(file_path):
		push_error("ApocryphaCatalog: missing locale overlay file '%s'." % file_path)
		_locale_overlay_cache[clean_locale] = loaded
		return loaded

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("ApocryphaCatalog: failed to open '%s' (err=%d)." % [file_path, FileAccess.get_open_error()])
		_locale_overlay_cache[clean_locale] = loaded
		return loaded

	var text: String = file.get_as_text()
	file.close()

	var parser: JSON = JSON.new()
	var parse_err: Error = parser.parse(text)
	if parse_err != OK or not (parser.data is Dictionary):
		push_error("ApocryphaCatalog: invalid JSON in '%s' (line %d: %s)." % [
			file_path,
			parser.get_error_line(),
			parser.get_error_message(),
		])
		_locale_overlay_cache[clean_locale] = loaded
		return loaded

	loaded = parser.data as Dictionary
	_locale_overlay_cache[clean_locale] = loaded
	return loaded


static func _apply_locale_to_book(canonical_book: Dictionary, locale: String) -> Dictionary:
	var result: Dictionary = canonical_book.duplicate(true)
	var clean_locale: String = Localization.normalize_locale(locale)
	if clean_locale == Localization.DEFAULT_LOCALE:
		return result

	var overlay: Dictionary = _get_locale_overlay(clean_locale)
	var books_var: Variant = overlay.get("books", null)
	if not (books_var is Dictionary):
		return result
	var books_dict: Dictionary = books_var as Dictionary
	var book_id: String = str(result.get("id", "")).strip_edges()
	if book_id.is_empty() or not books_dict.has(book_id):
		return result
	var trans_var: Variant = books_dict[book_id]
	if not (trans_var is Dictionary):
		return result
	var trans: Dictionary = trans_var as Dictionary

	var t_title: String = str(trans.get("title", "")).strip_edges()
	if not t_title.is_empty():
		result["title"] = t_title
	if trans.has("subtitle"):
		var t_sub: String = str(trans.get("subtitle", "")).strip_edges()
		if not t_sub.is_empty():
			result["subtitle"] = t_sub
	var canon_series_label: String = str(result.get("series_label", "")).strip_edges()
	if not canon_series_label.is_empty() and trans.has("series_label"):
		var t_series: String = str(trans.get("series_label", "")).strip_edges()
		if not t_series.is_empty():
			result["series_label"] = t_series

	var canon_pages_var: Variant = result.get("pages", null)
	var trans_pages_var: Variant = trans.get("pages", null)
	if canon_pages_var is Array and trans_pages_var is Array:
		var canon_pages: Array = canon_pages_var as Array
		var trans_pages: Array = trans_pages_var as Array
		if trans_pages.size() == canon_pages.size():
			for i: int in range(canon_pages.size()):
				if not (canon_pages[i] is Dictionary) or not (trans_pages[i] is Dictionary):
					continue
				var c_page: Dictionary = canon_pages[i] as Dictionary
				var t_page: Dictionary = trans_pages[i] as Dictionary
				var t_heading: String = str(t_page.get("heading", "")).strip_edges()
				if not t_heading.is_empty():
					c_page["heading"] = t_heading
				var t_body: String = str(t_page.get("body", ""))
				if not t_body.strip_edges().is_empty():
					c_page["body"] = t_body
				if t_page.has("footnote"):
					c_page["footnote"] = str(t_page.get("footnote", "")).strip_edges()

	return result


static func _register(book_def: Dictionary) -> void:
	_cached_books.append(book_def)
	_cached_by_id[str(book_def["id"])] = book_def


static func _ensure_catalog() -> void:
	if _catalog_loaded:
		return
	_cached_books.clear()
	_cached_by_id.clear()
	_builtin_book_count = 0
	_external_book_count = 0

	# 1. Serie taygeta_ledger (category = history, 3 volumes ordenados)
	_register(_make_book(
		"apoc_ledger_01",
		"Inventário do Primeiro Anel",
		"Registro técnico de conferência métrica · Tomo I",
		CATEGORY_HISTORY,
		"taygeta_ledger",
		"Crônicas de Taygeta",
		1,
		"#3A2322",
		"leather",
		"desk_drop",
		0.0,
		"",
		"",
		"",
		[
			_make_page(
				"I. MEDICAO INTERNA",
				"A conferência do primeiro anel registrou perímetro útil superior à projeção do piso. Cada vão comporta mais lombadas do que a planta original declara.\n\nNão houve acréscimo de alvenaria. As estantes simplesmente mantêm distância constante da mesa.",
				"Ref. Ø-01 · Arquivo sem assinante",
				""
			),
			_make_page(
				"II. INDICE DESLOCADO",
				"Ao recontar os blocos em sentido horário, o último módulo ocupa posição já registrada no início da volta.\n\nRecomenda-se registrar apenas o identificador de série e ignorar o número absoluto da baia.",
				"Desvio observado: +1 módulo",
				"ring_metric_caliper"
			),
			_make_page(
				"III. NOTA DE FECHAMENTO",
				"Os volumes encontrados fora do catálogo principal não possuem arquivo-fonte correspondente em disco.\n\nDevem permanecer agrupados por série em ala separada, identificada pelo sinal Ø.",
				"Fim do Tomo I · Continua em Ø-02",
				""
			),
		]
	))

	_register(_make_book(
		"apoc_ledger_02",
		"Planta das Galerias Sem Escada",
		"Levantamento vertical das faixas superiores · Tomo II",
		CATEGORY_HISTORY,
		"taygeta_ledger",
		"Crônicas de Taygeta",
		2,
		"#25323E",
		"linen",
		"shelf_or_drop",
		0.35,
		"",
		"",
		"",
		[
			_make_page(
				"I. NIVEIS SEM ACESSO",
				"Acima da cota de alcance humano persistem anéis completos de prateleiras. Não há escadas, passarelas ou corrimãos ligando o piso central às galerias elevadas.\n\nO inventário confirma que todos os volumes superiores permanecem em posição vertical estável.",
				"Ref. Ø-02 · Levantamento ótico",
				""
			),
			_make_page(
				"II. CONVOCACAO LATERAL",
				"Quando uma estante distante é solicitada, o deslocamento ocorre em eixo vertical e radial simultâneo. O módulo frontal cede lugar sem colisão física.\n\nA geometria do vazio absorve a troca sem alterar a iluminação da mesa.",
				"Diagrama esquemático dos anéis",
				"concentric_galleries"
			),
			_make_page(
				"III. OBSERVACAO",
				"Nenhuma medição registrou o fundo real do tambor abaixo da plataforma da mesa. A névoa mantém visibilidade controlada para preservar o foco da leitura.",
				"Fim do Tomo II · Continua em Ø-03",
				""
			),
		]
	))

	_register(_make_book(
		"apoc_ledger_03",
		"Relatório de Contagem Divergente",
		"Auditoria após extinção temporária da luminária · Tomo III",
		CATEGORY_HISTORY,
		"taygeta_ledger",
		"Crônicas de Taygeta",
		3,
		"#2C3629",
		"leather",
		"shelf_or_drop",
		0.50,
		"",
		"nycto_filament_sigh",
		"",
		[
			_make_page(
				"I. DIVERGENCIA NOTURNA",
				"Três auditorias sucessivas foram realizadas imediatamente após o desligamento da luminária da mesa.\n\nEm todas elas, o total de lombadas aumentou em exatamente uma unidade sem alteração de arquivo.",
				"Ref. Ø-03 · Protocolo de luz baixa",
				""
			),
			_make_page(
				"II. COMPORTAMENTO DO INDICE",
				"O volume excedente nunca aparece no mesmo slot duas vezes consecutivas. Sua encadernação acompanha o padrão escuro da sala.\n\nA reconciliação automática o exclui do catálogo principal ao amanhecer da sessão.",
				"Status: inconsistência recorrente",
				"phantom_spine_count"
			),
			_make_page(
				"III. REGISTRO DE ENCERRAMENTO",
				"Caso a luminária oscile ao concluir esta leitura, não há falha elétrica confirmada. O filamento apenas acompanha o fechamento da contagem.",
				"Fim da série Taygeta Ledger",
				""
			),
		]
	))

	# 2. Categoria curiosities (2 volumes)
	_register(_make_book(
		"apoc_curio_menger",
		"Caderno de Subdivisões Cúbicas",
		"Notas sobre a Esponja de Menger e vazios periódicos",
		CATEGORY_CURIOSITIES,
		"",
		"",
		0,
		"#443424",
		"matte_board",
		"desk_drop",
		0.0,
		"",
		"",
		"",
		[
			_make_page(
				"I. REGRA DE CORTE",
				"Divide-se um cubo em 27 subcubos iguais. Removem-se o cubo central e os seis cubos situados no centro de cada face.\n\nRestam 20 sólidos idênticos. O procedimento repete-se indefinidamente em cada peça remanescente.",
				"Dimensão de Hausdorff: ~2,7268",
				""
			),
			_make_page(
				"II. SECAO RECURSIVA",
				"Em cada iteração n, o volume tende a (20/27)^n e converge para zero. No mesmo limite, a área superficial cresce sem teto.\n\nTrata-se de uma estrutura com fronteira infinita encerrada em espaço finito.",
				"Seção transversal nível 3",
				"menger_isometric"
			),
			_make_page(
				"III. COROLARIO ARQUITETONICO",
				"Uma biblioteca esculpida como esponja de Menger armazenaria corredores intermináveis dentro de um único bloco cúbico, mantendo sempre mais superfície do que matéria.",
				"Nota geométrica · Sem fonte externa",
				""
			),
		]
	))

	_register(_make_book(
		"apoc_curio_borges",
		"Notas Sobre Catálogos Incompletos",
		"Paradoxos de auto-referência em arquivos fechados",
		CATEGORY_CURIOSITIES,
		"",
		"",
		0,
		"#2F2739",
		"linen",
		"shelf_or_drop",
		0.25,
		"",
		"",
		"",
		[
			_make_page(
				"I. O INDICE DO INDICE",
				"Todo catálogo que inclui a si mesmo como entrada exige uma linha adicional para registrar a própria revisão.\n\nEnquanto a tabela cresce, o arquivo permanece estruturalmente atrasado em relação ao acervo real.",
				"Ref. Ø-C2 · Nota bibliográfica",
				""
			),
			_make_page(
				"II. LACUNA DELIBERADA",
				"Por economia formal, certos sistemas mantém um compartimento não listado até que o primeiro elemento correspondente seja manuseado.\n\nAntes da coleta, a ausência é indistinguível da inexistência.",
				"Esquema de célula reservada",
				"recursive_index_card"
			),
			_make_page(
				"III. CONCLUSAO",
				"Um índice completo de todos os volumes sem origem jamais poderia constar na lista que ele próprio administra.",
				"Fim da nota · Categoria Curiosidades",
				""
			),
		]
	))

	# 3. Categoria events (2 volumes com ganchos ativos)
	_register(_make_book(
		"apoc_event_blackout",
		"Protocolo de Extinção da Luminária",
		"Procedimento de leitura em ciclo de sombra controlada",
		CATEGORY_EVENTS,
		"",
		"",
		0,
		"#1E242B",
		"matte_board",
		"desk_drop",
		0.40,
		"cog_hud_count_flicker",
		"nycto_blackout_blink",
		"",
		[
			_make_page(
				"I. FINALIDADE",
				"Este documento descreve o comportamento esperado quando um volume não registrado é consultado diretamente sob o cone de luz da mesa.\n\nA leitura ativa uma reconciliação imediata no contador de índice.",
				"Ref. Ø-E1 · Evento vinculado",
				""
			),
			_make_page(
				"II. SEQUENCIA",
				"Ao avançar entre folhas, a luminária mantém tensão elétrica nominal. Não há comando manual necessário durante o exame.\n\nO pulso de extinção ocorre apenas após o último parágrafo.",
				"Duração nominal: transitória",
				"lamp_extinction_curve"
			),
			_make_page(
				"III. EXECUCAO",
				"Encerrado o exame deste protocolo, o sistema realiza uma interrupção breve de iluminação para reestabelecer o nível base da sala.",
				"Registro concluído",
				""
			),
		]
	))

	_register(_make_book(
		"apoc_event_menger_gate",
		"Apêndice IV: Passagem Sem Parede",
		"Adendo espacial vinculado ao corte cúbico",
		CATEGORY_EVENTS,
		"anomalies_spatial",
		"Anomalias Espaciais",
		1,
		"#3E2028",
		"leather",
		"desk_drop",
		0.65,
		"",
		"mega_abyss_infrasound",
		"noclip_menger",
		[
			_make_page(
				"I. DISCONTINUIDADE",
				"Em determinados pontos da fronteira periférica, a superfície sólida reduz-se a uma grade fina de arestas. A profundidade aparente deixa de coincidir com o limite da arena.",
				"Ref. Ø-E2 · Adendo IV",
				""
			),
			_make_page(
				"II. PERFIL DA ABERTURA",
				"O modelo adotado corresponde à seção recursiva de nível três. Os vazios centrais alinham-se em eixo ortogonal contínuo.\n\nA abertura não consta no mapa arquitetônico padrão.",
				"Código interno: noclip_menger",
				"vanishing_corridor"
			),
			_make_page(
				"III. CONDICAO DE GATILHO",
				"Concluir a leitura deste apêndice registra o marcador espacial correspondente para processamento posterior do ambiente.",
				"Gancho armado · Ação registrada",
				""
			),
		]
	))

	# 4. Categoria misc (1 volume avulso)
	_register(_make_book(
		"apoc_misc_margin",
		"Folha Solta Sem Encadernação",
		"Fragmento avulso sem série declarada",
		CATEGORY_MISC,
		"",
		"",
		0,
		"#3C3831",
		"matte_board",
		"desk_drop",
		0.0,
		"",
		"",
		"",
		[
			_make_page(
				"I. ANOTACAO AVULSA",
				"Pagina recuperada sem capa, sem carimbo e sem referência cruzada. Contém apenas linhas de conferência traçadas a lápis duro.",
				"Ref. Ø-M1 · Avulso",
				"folded_loose_sheet"
			),
			_make_page(
				"II. MARGEM",
				"\"Não arquivar junto ao acervo principal. Conservar apenas a ordem em que foi encontrado sobre o piso.\"",
				"Sem data · Sem assinatura",
				""
			),
			_make_page(
				"III. VERSO",
				"O verso encontra-se em branco, salvo duas marcas curtas no canto inferior direito indicando que o papel foi dobrado ao meio.",
				"Fim do fragmento",
				""
			),
		]
	))

	_builtin_book_count = _cached_books.size()
	for ext_path: String in EXTERNAL_BOOKS_PATHS:
		if not FileAccess.file_exists(ext_path):
			continue
		var file: FileAccess = FileAccess.open(ext_path, FileAccess.READ)
		if file == null:
			continue
		var raw_text: String = file.get_as_text()
		file.close()
		var loaded_books: Array[Dictionary] = load_books_from_json_text(raw_text)
		for ext_book: Dictionary in loaded_books:
			var ext_id: String = str(ext_book.get("id", "")).strip_edges()
			if ext_id.is_empty() or _cached_by_id.has(ext_id):
				continue
			_register(ext_book)
			_external_book_count += 1
	_catalog_loaded = true
