class_name TestObsidianVaultCore
extends RefCounted

const TMP_BASE_USER: String = "user://test_lote_o1_obsidian"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_detect_obsidian_vault_vs_normal_folder", "callable": Callable(self, "test_detect_obsidian_vault_vs_normal_folder")},
		{"name": "test_yaml_frontmatter_and_body_parser", "callable": Callable(self, "test_yaml_frontmatter_and_body_parser")},
		{"name": "test_hierarchical_tags_prefix_match_and_search_aliases_type", "callable": Callable(self, "test_hierarchical_tags_prefix_match_and_search_aliases_type")},
		{"name": "test_wikilink_resolution_tiers_ambiguity_and_unresolved", "callable": Callable(self, "test_wikilink_resolution_tiers_ambiguity_and_unresolved")},
		{"name": "test_embeds_via_attachment_folder_path_and_media_loader", "callable": Callable(self, "test_embeds_via_attachment_folder_path_and_media_loader")},
		{"name": "test_obsidian_graph_query_backlinks_and_purity", "callable": Callable(self, "test_obsidian_graph_query_backlinks_and_purity")},
		{"name": "test_adaptive_topology_multi_shelf_and_large_flat_vault_over_500", "callable": Callable(self, "test_adaptive_topology_multi_shelf_and_large_flat_vault_over_500")},
		{"name": "test_folder_media_adapter_hierarchical_ignore_postits", "callable": Callable(self, "test_folder_media_adapter_hierarchical_ignore_postits")},
		{"name": "test_depth_guard_and_async_import_worker_thread_safety", "callable": Callable(self, "test_depth_guard_and_async_import_worker_thread_safety")},
	]


func _empty_snapshot() -> CatalogSnapshot:
	return CatalogSnapshot.new("1.0.0", "test-o1", "2026-12-29T00:00:00Z", [], [])


func _make_tmp_dir(suffix: String) -> String:
	var user_dir: String = "%s_%s" % [TMP_BASE_USER, suffix]
	_remove_user_dir(user_dir)
	var fs_dir: String = ProjectSettings.globalize_path(user_dir)
	DirAccess.make_dir_recursive_absolute(fs_dir)
	return user_dir


func _remove_user_dir(user_dir: String) -> void:
	var fs_dir: String = ProjectSettings.globalize_path(user_dir)
	if DirAccess.dir_exists_absolute(fs_dir):
		_remove_fs_dir_recursive(fs_dir)


func _remove_fs_dir_recursive(fs_path: String) -> void:
	var dir: DirAccess = DirAccess.open(fs_path)
	if dir == null:
		return
	dir.include_hidden = true
	dir.include_navigational = false
	if dir.list_dir_begin() == OK:
		while true:
			var entry: String = dir.get_next()
			if entry.is_empty():
				break
			var child_fs: String = fs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_fs_dir_recursive(child_fs)
			else:
				DirAccess.remove_absolute(child_fs)
		dir.list_dir_end()
	DirAccess.remove_absolute(fs_path)


func _write_text(user_path: String, content: String) -> bool:
	var fs_path: String = ProjectSettings.globalize_path(user_path)
	DirAccess.make_dir_recursive_absolute(fs_path.get_base_dir())
	var file: FileAccess = FileAccess.open(fs_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _write_png(user_path: String) -> bool:
	var fs_path: String = ProjectSettings.globalize_path(user_path)
	DirAccess.make_dir_recursive_absolute(fs_path.get_base_dir())
	var img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.28, 0.52, 0.44, 1.0))
	return img.save_png(fs_path) == OK


func _find_anchor_by_rel(snapshot: CatalogSnapshot, rel_path: String) -> AnchorRecord:
	for anc: AnchorRecord in snapshot.anchors:
		if anc == null or PostitQuery.is_postit(anc):
			continue
		if str(anc.meta.get("vault_rel_path", "")) == rel_path:
			return anc
	return null


func _assert_unique_source_paths(snapshot: CatalogSnapshot) -> bool:
	var seen: Dictionary = {}
	for src: SourceRecord in snapshot.sources:
		if src == null:
			continue
		var key: String = AdapterUtils.normalize_path_key(src.path)
		if seen.has(key):
			printerr("  source.path duplicado encontrado: %s" % src.path)
			return false
		seen[key] = true
	return true


func test_detect_obsidian_vault_vs_normal_folder() -> bool:
	var vault_dir: String = _make_tmp_dir("detect_vault")
	var normal_dir: String = _make_tmp_dir("detect_normal")
	var passed: bool = true

	# Vault com .obsidian/, .trash/, .git/, oculto e .excalidraw.md
	_write_text(vault_dir.path_join(".obsidian/workspace.json"), "{}")
	_write_text(vault_dir.path_join(".trash/apagada.md"), "lixo")
	_write_text(vault_dir.path_join(".git/config.md"), "git")
	_write_text(vault_dir.path_join(".oculta.md"), "oculta")
	_write_text(vault_dir.path_join("Diagrama.excalidraw.md"), "{\"type\":\"excalidraw\"}")
	_write_text(vault_dir.path_join("Nota Principal.md"), "# Nota Principal\n\nCorpo da nota #geral.")

	# Pasta comum (sem .obsidian/)
	_write_text(normal_dir.path_join("nota_comum.md"), "# Comum\n\nTexto normal.")

	if not ObsidianVaultAdapter.is_obsidian_vault(vault_dir):
		printerr("  Deveria detectar diretório com .obsidian/ como vault.")
		passed = false
	if ObsidianVaultAdapter.is_obsidian_vault(normal_dir):
		printerr("  Pasta comum não deveria ser detectada como vault.")
		passed = false

	var snap: CatalogSnapshot = _empty_snapshot()
	if passed:
		var vault_res: ImportResult = CatalogImporter.import_path(snap, vault_dir, "Meu Vault", "#3B6A5C")
		if not vault_res.ok or vault_res.snapshot == null:
			printerr("  Importação do vault falhou: %s (%s)" % [vault_res.error_code, vault_res.error_message])
			passed = false
		else:
			if CatalogRepository.SUPPORTED_SCHEMA_VERSION != "1.0.0":
				printerr("  SUPPORTED_SCHEMA_VERSION alterado!")
				passed = false
			if vault_res.snapshot.schema_version != "1.0.0":
				printerr("  schema_version do snapshot divergente.")
				passed = false
			if vault_res.added_sources != 1 or vault_res.added_anchors != 1:
				printerr("  Esperado 1 source e 1 âncora (apenas Nota Principal.md), obtido src=%d anc=%d." % [vault_res.added_sources, vault_res.added_anchors])
				passed = false
			var src: SourceRecord = vault_res.snapshot.sources[0] if not vault_res.snapshot.sources.is_empty() else null
			if passed and (src == null or src.type != "obsidian_vault" or src.locator_kind != "file"):
				printerr("  Tipo ou locator_kind do vault inválido.")
				passed = false
			var found_excalidraw_warn: bool = false
			for w: String in vault_res.warnings:
				if w.contains("Diagrama.excalidraw.md"):
					found_excalidraw_warn = true
					break
			if passed and not found_excalidraw_warn:
				printerr("  Aviso esperado para .excalidraw.md ausente: %s" % str(vault_res.warnings))
				passed = false
			var anc: AnchorRecord = vault_res.snapshot.anchors[0] if not vault_res.snapshot.anchors.is_empty() else null
			if passed and anc != null:
				if not anc.note.is_empty():
					printerr("  Corpo de texto não deve ser gravado em anchor.note.")
					passed = false
				if anc.meta.has("backlinks"):
					printerr("  Backlinks não devem ser persistidos no JSON.")
					passed = false
				if not anc.meta.has("file_mtime") or int(anc.meta.get("file_size", 0)) <= 0:
					printerr("  file_mtime/file_size ausentes ou inválidos: %s" % str(anc.meta))
					passed = false

			# Reimportação com post-it existente no mesmo locator deve ser idempotente (skip = 1)
			if passed and anc != null:
				var pi_res: AnchorMutationResult = CatalogEditor.create_postit(
					vault_res.snapshot,
					anc.source_id,
					anc.locator,
					"Anotação de teste",
					["revisar"],
					"yellow",
					0.4,
					0.4
				)
				if not pi_res.ok or pi_res.snapshot == null:
					printerr("  Falha ao criar post-it de teste.")
					passed = false
				else:
					var reimp: ImportResult = CatalogImporter.import_path(pi_res.snapshot, vault_dir, "Meu Vault", "#3B6A5C")
					if not reimp.ok or reimp.added_anchors != 0 or reimp.skipped_items != 1:
						printerr("  Reimportação do vault deveria pular 1 item e adicionar 0: add=%d skip=%d" % [reimp.added_anchors, reimp.skipped_items])
						passed = false

	# Pasta comum continua indo para FolderMediaAdapter (type = image_folder)
	if passed:
		var norm_res: ImportResult = CatalogImporter.import_path(snap, normal_dir, "Pasta Comum")
		if not norm_res.ok or norm_res.snapshot == null or norm_res.snapshot.sources.is_empty():
			printerr("  Importação de pasta comum falhou.")
			passed = false
		elif norm_res.snapshot.sources[0].type != "image_folder":
			printerr("  Pasta comum deveria usar FolderMediaAdapter (image_folder), obtido '%s'." % norm_res.snapshot.sources[0].type)
			passed = false

	_remove_user_dir(vault_dir)
	_remove_user_dir(normal_dir)
	return passed


func test_yaml_frontmatter_and_body_parser() -> bool:
	var md: String = (
		"---\n"
		+ "title: \"Arquitetura do Cofre\"\n"
		+ "created: 2026-12-01\n"
		+ "aliases:\n"
		+ "  - Cofre Central\n"
		+ "  - \"Vault, Principal\"\n"
		+ "tags: [\"projeto/alpha\", 'estudo/obsidian']\n"
		+ "metadata:\n"
		+ "  nested: [nao_vazar, nem_isso]\n"
		+ "summary: |\n"
		+ "  linha com [colchetes] e #nao_tag\n"
		+ "  outra linha: ignorada\n"
		+ "broken_inline: [a,\n"
		+ "  b]\n"
		+ "---\n"
		+ "# Heading Não É Tag\n"
		+ "## Outro Heading com [[Nota Heading]]\n"
		+ "\n"
		+ "Texto com #tags/aninhadas/nivel3 e #ciência/física além de #123 e #ok.\n"
		+ "Código inline `#nao_inline` e `[[nao_link_inline]]` e `![[nao_embed.png]]`.\n"
		+ "```markdown\n"
		+ "#nao_fence\n"
		+ "[[nao_link_fence]]\n"
		+ "![[nao_embed_fence.png]]\n"
		+ "```\n"
		+ "~~~\n"
		+ "#nao_tilde\n"
		+ "~~~\n"
		+ "Links: [[Nota]] [[Nota|Alias Visual]] [[Nota#Seção]] [[Nota#^bloco1]] [[pasta/Nota]]\n"
		+ "Embeds: ![[diagrama.png]] ![[Outra Nota#Resumo|Ver]]\n"
	)

	var parsed: Dictionary = ObsidianMarkdownParser.parse(md)
	if str(parsed.get("title", "")) != "Arquitetura do Cofre":
		printerr("  title inesperado: '%s'" % str(parsed.get("title", "")))
		return false
	if str(parsed.get("date", "")) != "2026-12-01":
		printerr("  date inesperada: '%s'" % str(parsed.get("date", "")))
		return false

	var aliases: Array = parsed.get("aliases", []) as Array
	if not aliases.has("Cofre Central") or not aliases.has("Vault, Principal") or aliases.size() != 2:
		printerr("  aliases inesperados: %s" % str(aliases))
		return false

	var tags: Array = parsed.get("tags", []) as Array
	for required_tag: String in ["projeto/alpha", "estudo/obsidian", "tags/aninhadas/nivel3", "ciência/física", "ok"]:
		if not tags.has(required_tag):
			printerr("  Tag obrigatória ausente '%s' em %s" % [required_tag, str(tags)])
			return false
	for forbidden_tag: String in ["heading", "nao_tag", "nao_inline", "nao_fence", "nao_tilde", "123", "nao_vazar"]:
		if tags.has(forbidden_tag):
			printerr("  Tag proibida vazou '%s' em %s" % [forbidden_tag, str(tags)])
			return false

	var wikilinks: Array = parsed.get("wikilinks", []) as Array
	if wikilinks.size() != 6:
		printerr("  Esperado 6 wikilinks (heading + 5 formatos), obtido %d: %s" % [wikilinks.size(), str(wikilinks)])
		return false

	var saw_alias: bool = false
	var saw_section: bool = false
	var saw_block: bool = false
	var saw_path: bool = false
	for wl_var: Variant in wikilinks:
		var wl: Dictionary = wl_var as Dictionary
		if str(wl.get("target", "")) == "Nota" and str(wl.get("alias", "")) == "Alias Visual":
			saw_alias = true
		elif str(wl.get("target", "")) == "Nota" and str(wl.get("subpath", "")) == "Seção" and not bool(wl.get("is_block", false)):
			saw_section = true
		elif str(wl.get("target", "")) == "Nota" and str(wl.get("subpath", "")) == "^bloco1" and bool(wl.get("is_block", false)):
			saw_block = true
		elif str(wl.get("target", "")) == "pasta/Nota":
			saw_path = true
	if not (saw_alias and saw_section and saw_block and saw_path):
		printerr("  Formatos de wikilink incompletos: alias=%s sec=%s blk=%s path=%s" % [str(saw_alias), str(saw_section), str(saw_block), str(saw_path)])
		return false

	var embeds: Array = parsed.get("embeds", []) as Array
	if embeds.size() != 2:
		printerr("  Esperado 2 embeds, obtido %d: %s" % [embeds.size(), str(embeds)])
		return false

	# Testa também tags multilinha YAML
	var md_multi: String = "---\ntags:\n  - livro/ficcao\n  - \"#leitura/2026\"\n---\nCorpo."
	var parsed_multi: Dictionary = ObsidianMarkdownParser.parse(md_multi)
	var m_tags: Array = parsed_multi.get("tags", []) as Array
	if not m_tags.has("livro/ficcao") or not m_tags.has("leitura/2026") or m_tags.size() != 2:
		printerr("  Tags multilinha YAML inesperadas: %s" % str(m_tags))
		return false

	return true


func test_hierarchical_tags_prefix_match_and_search_aliases_type() -> bool:
	var src_obs: SourceRecord = SourceRecord.new(
		"src_obs_1",
		"Vault Pesquisa",
		"obsidian_vault",
		2026,
		"2026-12-29",
		"user://fake_vault",
		2,
		"file",
		"#3B6A5C",
		"Cofre de teste"
	)
	var src_other: SourceRecord = SourceRecord.new(
		"src_pdf_1",
		"Outro PDF",
		"pdf_doc",
		2026,
		"2026-12-29",
		"user://outro.pdf",
		1,
		"page"
	)

	var a1: AnchorRecord = AnchorRecord.new(
		"anc_1",
		src_obs.id,
		"file:Atlas.md",
		"Atlas Cartográfico",
		"",
		"",
		["projeto/mapas/europa"],
		{
			"aliases": ["Mapa Antigo", "Bússola Secreta"],
			"vault_root": "user://fake_vault",
			"vault_rel_path": "Atlas.md",
			"file_mtime": 1700000000,
			"file_size": 420,
			"text_chars": 8000,
			"links": [{"raw": "Outra", "resolved": false}],
			"embeds": [],
			"obsidian_partition": "A–M",
			"obsidian_attachment": false,
		}
	)
	var a2: AnchorRecord = AnchorRecord.new(
		"anc_2",
		src_obs.id,
		"file:Lista.md",
		"Lista Geral",
		"",
		"",
		["projetos"],
		{}
	)
	var a3: AnchorRecord = AnchorRecord.new(
		"anc_3",
		src_other.id,
		"page:1",
		"Página 1",
		"",
		"",
		["projeto"],
		{}
	)
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "o1-tags", "", [src_obs, src_other], [a1, a2, a3])

	# ShelfQuery prefix-match: #projeto casa anc_1 (projeto/mapas/europa) e anc_3 (projeto), mas NÃO anc_2 (projetos)
	var proj_shelf: ShelfProjection = ShelfQuery.build_shelf_by_tag(snap, "projeto")
	if proj_shelf.items.size() != 2:
		printerr("  ShelfQuery '#projeto' deveria casar 2 itens (exato + hierárquico), obtido %d." % proj_shelf.items.size())
		return false

	# CatalogSearch prefix-match
	var search_tag: Array[Dictionary] = CatalogSearch.search(snap, "#projeto")
	var found_a1: bool = false
	var found_a2: bool = false
	for hit: Dictionary in search_tag:
		var aid: String = str(hit.get("anchor_id", ""))
		if aid == "anc_1":
			found_a1 = true
		elif aid == "anc_2":
			found_a2 = true
	if not found_a1 or found_a2:
		printerr("  CatalogSearch prefix-match '#projeto' falhou: a1=%s a2=%s" % [str(found_a1), str(found_a2)])
		return false

	# CatalogSearch busca em meta["aliases"] (accent-insensitive)
	var alias_hits: Array[Dictionary] = CatalogSearch.search(snap, "bussola")
	if alias_hits.is_empty() or str(alias_hits[0].get("anchor_id", "")) != "anc_1":
		printerr("  CatalogSearch não encontrou alias 'bussola': %s" % str(alias_hits))
		return false

	# CatalogSearch filtro tipo:obsidian e tipo:vault (retorna source + anchor matching; sem vazar PDF)
	var type_obs: Array[Dictionary] = CatalogSearch.search(snap, "tipo:obsidian #projeto")
	var type_vault: Array[Dictionary] = CatalogSearch.search(snap, "tipo:vault #projeto")
	var obs_has_a1: bool = false
	var obs_only_src: bool = not type_obs.is_empty()
	for h: Dictionary in type_obs:
		if str(h.get("source_id", "")) != "src_obs_1":
			obs_only_src = false
		if str(h.get("match_kind", "")) == "page" and str(h.get("anchor_id", "")) == "anc_1":
			obs_has_a1 = true
	if not obs_only_src or not obs_has_a1:
		printerr("  Filtro tipo:obsidian falhou: %s" % str(type_obs))
		return false

	var vault_has_a1: bool = false
	var vault_only_src: bool = not type_vault.is_empty()
	for h: Dictionary in type_vault:
		if str(h.get("source_id", "")) != "src_obs_1":
			vault_only_src = false
		if str(h.get("match_kind", "")) == "page" and str(h.get("anchor_id", "")) == "anc_1":
			vault_has_a1 = true
	if not vault_only_src or not vault_has_a1:
		printerr("  Filtro tipo:vault falhou: %s" % str(type_vault))
		return false

	# ShelfBookGroup: obsidian_vault elegível para espessura de volume texto + filtra chaves técnicas no preview
	if not ShelfBookGroup.TEXT_VOLUME_SOURCE_TYPES.has("obsidian_vault"):
		printerr("  obsidian_vault ausente de TEXT_VOLUME_SOURCE_TYPES.")
		return false
	var obs_proj: ShelfProjection = ShelfProjection.new(
		"source:" + src_obs.id,
		src_obs.title,
		"source",
		src_obs.id,
		[ShelfItem.new(a1, src_obs, src_obs.id, a1.locator, a1.title, src_obs.get_spine_color())]
	)
	var obs_group: ShelfBookGroup = ShelfBookGroup.group_projection_items(obs_proj)[0]
	if obs_group.effective_page_count != 4:
		printerr("  Espessura de volume texto obsidian_vault esperada 4 páginas (8000 chars), obtido %d." % obs_group.effective_page_count)
		return false

	var cover_item: ShelfItem = obs_group.build_cover_preview_item()
	for tech_key: String in ["vault_root", "vault_rel_path", "links", "embeds", "file_mtime", "file_size", "obsidian_attachment", "obsidian_partition"]:
		if cover_item.anchor.meta.has(tech_key):
			printerr("  Chave técnica '%s' não foi filtrada no preview." % tech_key)
			return false

	return true


func test_wikilink_resolution_tiers_ambiguity_and_unresolved() -> bool:
	var vault_dir: String = _make_tmp_dir("wikilinks")
	_write_text(vault_dir.path_join(".obsidian/app.json"), "{}")
	_write_text(vault_dir.path_join("dup.md"), "Raiz duplicada (menor profundidade)")
	_write_text(vault_dir.path_join("outro/dup.md"), "Outro duplicada (maior profundidade)")
	_write_text(vault_dir.path_join("sub/alvo_local.md"), "Local em sub")
	_write_text(vault_dir.path_join("outro/alvo_local.md"), "Local em outro")
	_write_text(vault_dir.path_join("unico/Estrela.md"), "---\naliases: [Astro Rei]\n---\nNota única")
	_write_text(
		vault_dir.path_join("sub/Origem.md"),
		"[[outro/alvo_local]] [[alvo_local]] [[Estrela]] [[Astro Rei]] [[dup]] [[NaoExiste]]"
	)

	var res: ImportResult = CatalogImporter.import_path(_empty_snapshot(), vault_dir, "Links Vault")
	var passed: bool = res.ok and res.snapshot != null
	if passed:
		var origin: AnchorRecord = _find_anchor_by_rel(res.snapshot, "sub/Origem.md")
		var anc_outro_local: AnchorRecord = _find_anchor_by_rel(res.snapshot, "outro/alvo_local.md")
		var anc_sub_local: AnchorRecord = _find_anchor_by_rel(res.snapshot, "sub/alvo_local.md")
		var anc_estrela: AnchorRecord = _find_anchor_by_rel(res.snapshot, "unico/Estrela.md")
		var anc_dup_root: AnchorRecord = _find_anchor_by_rel(res.snapshot, "dup.md")

		if origin == null or anc_outro_local == null or anc_sub_local == null or anc_estrela == null or anc_dup_root == null:
			printerr("  Âncoras esperadas não encontradas.")
			passed = false
		else:
			var by_target: Dictionary = {}
			for l_var: Variant in (origin.meta.get("links", []) as Array):
				var l: Dictionary = l_var as Dictionary
				by_target[str(l.get("target", ""))] = l

			# 1. Path relativo
			var l_rel: Dictionary = by_target.get("outro/alvo_local", {}) as Dictionary
			if not bool(l_rel.get("resolved", false)) or str(l_rel.get("target_anchor_id", "")) != anc_outro_local.id or bool(l_rel.get("ambiguous", true)):
				printerr("  Tier 1 (path relativo) falhou: %s" % str(l_rel))
				passed = false

			# 2. Mesma pasta
			var l_same: Dictionary = by_target.get("alvo_local", {}) as Dictionary
			if not bool(l_same.get("resolved", false)) or str(l_same.get("target_anchor_id", "")) != anc_sub_local.id or bool(l_same.get("ambiguous", true)):
				printerr("  Tier 2 (mesma pasta) falhou: %s" % str(l_same))
				passed = false

			# 3. Basename único
			var l_base: Dictionary = by_target.get("Estrela", {}) as Dictionary
			if not bool(l_base.get("resolved", false)) or str(l_base.get("target_anchor_id", "")) != anc_estrela.id or bool(l_base.get("ambiguous", true)):
				printerr("  Tier 3 (basename único) falhou: %s" % str(l_base))
				passed = false

			# 4. Alias único
			var l_alias: Dictionary = by_target.get("Astro Rei", {}) as Dictionary
			if not bool(l_alias.get("resolved", false)) or str(l_alias.get("target_anchor_id", "")) != anc_estrela.id or bool(l_alias.get("ambiguous", true)):
				printerr("  Tier 4 (alias) falhou: %s" % str(l_alias))
				passed = false

			# 5. Ambíguo (nenhum em sub/) -> menor profundidade (raiz dup.md) + flag ambiguous=true
			var l_dup: Dictionary = by_target.get("dup", {}) as Dictionary
			if not bool(l_dup.get("resolved", false)) or not bool(l_dup.get("ambiguous", false)) or str(l_dup.get("target_anchor_id", "")) != anc_dup_root.id:
				printerr("  Tier 5 (ambíguo menor profundidade) falhou: %s" % str(l_dup))
				passed = false

			# 6. Não resolvido
			var l_broken: Dictionary = by_target.get("NaoExiste", {}) as Dictionary
			if l_broken.is_empty() or bool(l_broken.get("resolved", true)):
				printerr("  Link quebrado deveria ser preservado com resolved=false: %s" % str(l_broken))
				passed = false

	_remove_user_dir(vault_dir)
	return passed


func test_embeds_via_attachment_folder_path_and_media_loader() -> bool:
	var vault_dir: String = _make_tmp_dir("attachments")
	_write_text(vault_dir.path_join(".obsidian/app.json"), "{\"attachmentFolderPath\": \"_midia/imgs\"}")
	_write_png(vault_dir.path_join("_midia/imgs/esquema.png"))
	_write_text(vault_dir.path_join("NotaComImagem.md"), "Veja ![[esquema.png]] abaixo.")

	var res: ImportResult = CatalogImporter.import_path(_empty_snapshot(), vault_dir, "Vault Midia")
	var passed: bool = res.ok and res.snapshot != null
	if passed and not _assert_unique_source_paths(res.snapshot):
		passed = false

	if passed:
		var note_anc: AnchorRecord = _find_anchor_by_rel(res.snapshot, "NotaComImagem.md")
		var att_anc: AnchorRecord = _find_anchor_by_rel(res.snapshot, "_midia/imgs/esquema.png")
		if note_anc == null or att_anc == null:
			printerr("  Nota ou anexo não indexado.")
			passed = false
		else:
			if not bool(att_anc.meta.get("obsidian_attachment", false)):
				printerr("  Anexo deveria ter meta['obsidian_attachment'] = true.")
				passed = false
			if att_anc.source_id == note_anc.source_id:
				printerr("  Anexos devem usar SourceRecord dedicado.")
				passed = false
			var embeds: Array = note_anc.meta.get("embeds", []) as Array
			if embeds.size() != 1:
				printerr("  Esperado 1 embed em NotaComImagem.md, obtido %d." % embeds.size())
				passed = false
			else:
				var emb: Dictionary = embeds[0] as Dictionary
				if not bool(emb.get("resolved", false)) or str(emb.get("target_anchor_id", "")) != att_anc.id:
					printerr("  Embed não resolveu para o anexo esperado: %s" % str(emb))
					passed = false

			# Carregamento real da imagem via OnDemandMediaLoader
			if passed:
				var att_src: SourceRecord = res.snapshot.get_source(att_anc.source_id)
				var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
				var media_res: MediaLoadResult = loader.load_item(att_src, att_anc.locator)
				if not media_res.ok or media_res.kind != "image" or media_res.image == null:
					printerr("  Falha ao carregar anexo via OnDemandMediaLoader: %s" % media_res.error_code)
					passed = false
				loader.clear_cache()

	_remove_user_dir(vault_dir)
	return passed


func test_obsidian_graph_query_backlinks_and_purity() -> bool:
	var vault_dir: String = _make_tmp_dir("graph")
	_write_text(vault_dir.path_join(".obsidian/app.json"), "{}")
	_write_text(vault_dir.path_join("A.md"), "Aponta para [[C]] e [[Fantasma]].")
	_write_text(vault_dir.path_join("B.md"), "Também aponta para [[C]].")
	_write_text(vault_dir.path_join("C.md"), "Alvo central sem saída.")

	var res: ImportResult = CatalogImporter.import_path(_empty_snapshot(), vault_dir, "Grafo")
	var passed: bool = res.ok and res.snapshot != null
	if passed:
		var before_json: String = JSON.stringify(res.snapshot.to_dict())
		var anc_a: AnchorRecord = _find_anchor_by_rel(res.snapshot, "A.md")
		var anc_b: AnchorRecord = _find_anchor_by_rel(res.snapshot, "B.md")
		var anc_c: AnchorRecord = _find_anchor_by_rel(res.snapshot, "C.md")

		if anc_a == null or anc_b == null or anc_c == null:
			passed = false
		else:
			var backlinks_c: Array[Dictionary] = ObsidianGraphQuery.get_backlinks(res.snapshot, anc_c.id)
			if backlinks_c.size() != 2:
				printerr("  C deveria ter 2 backlinks, obtido %d." % backlinks_c.size())
				passed = false
			elif str(backlinks_c[0].get("from_anchor_id", "")) != anc_a.id or str(backlinks_c[1].get("from_anchor_id", "")) != anc_b.id:
				printerr("  Ordem determinística dos backlinks inesperada: %s" % str(backlinks_c))
				passed = false

			var outgoing_a: Array[Dictionary] = ObsidianGraphQuery.get_outgoing_links(res.snapshot, anc_a.id)
			if outgoing_a.size() != 2:
				printerr("  A deveria ter 2 links de saída (1 resolvido + 1 quebrado), obtido %d." % outgoing_a.size())
				passed = false

			var graph_idx: Dictionary = ObsidianGraphQuery.build_graph_index(res.snapshot)
			var stats: Dictionary = graph_idx.get("stats", {}) as Dictionary
			if int(stats.get("node_count", 0)) != 3 or int(stats.get("edge_count", 0)) != 2 or int(stats.get("unresolved_count", 0)) != 1:
				printerr("  Estatísticas do grafo inesperadas: %s" % str(stats))
				passed = false

			var neighbors_a: Dictionary = ObsidianGraphQuery.get_neighbors(res.snapshot, anc_a.id)
			if (neighbors_a["outgoing"] as Array).size() != 1 or (neighbors_a["unresolved"] as Array).size() != 1:
				printerr("  get_neighbors(A) divergente: %s" % str(neighbors_a))
				passed = false

			var after_json: String = JSON.stringify(res.snapshot.to_dict())
			if before_json != after_json:
				printerr("  ObsidianGraphQuery mutou o snapshot!")
				passed = false

	_remove_user_dir(vault_dir)
	return passed


func test_adaptive_topology_multi_shelf_and_large_flat_vault_over_500() -> bool:
	var multi_dir: String = _make_tmp_dir("multi_shelf")
	var flat_dir: String = _make_tmp_dir("flat_520")
	var passed: bool = true

	# 1. Vault com 6 pastas N1 (> 5) -> 6 estantes distintas
	_write_text(multi_dir.path_join(".obsidian/app.json"), "{}")
	for i: int in range(1, 7):
		_write_text(multi_dir.path_join("Pasta_%d/nota_%d.md" % [i, i]), "# Nota %d" % i)

	var multi_res: ImportResult = CatalogImporter.import_path(_empty_snapshot(), multi_dir, "Mega Vault")
	if not multi_res.ok or multi_res.snapshot == null:
		printerr("  Importação multi-shelf falhou: %s" % multi_res.error_code)
		passed = false
	elif not _assert_unique_source_paths(multi_res.snapshot):
		passed = false
	else:
		var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(multi_res.snapshot, "by_source", 20)
		if shelves.size() != 6:
			printerr("  Vault com 6 pastas N1 deveria gerar 6 estantes, obtido %d." % shelves.size())
			passed = false

	# 2. Vault plano com 520 arquivos .md -> zero truncamento em MAX_FILES = 500 + particionamento
	if passed:
		_write_text(flat_dir.path_join(".obsidian/app.json"), "{}")
		for i: int in range(1, 521):
			_write_text(flat_dir.path_join("nota_%03d.md" % i), "Conteúdo %d" % i)

		var flat_res: ImportResult = CatalogImporter.import_path(_empty_snapshot(), flat_dir, "Plano 520")
		if not flat_res.ok or flat_res.snapshot == null:
			printerr("  Importação do vault plano >500 falhou: %s" % flat_res.error_code)
			passed = false
		elif flat_res.added_anchors != 520:
			printerr("  Vault plano truncou arquivos! Esperado 520 âncoras, obtido %d." % flat_res.added_anchors)
			passed = false
		elif not _assert_unique_source_paths(flat_res.snapshot):
			passed = false
		else:
			var partitions: Dictionary = {}
			for anc: AnchorRecord in flat_res.snapshot.anchors:
				var p_label: String = str(anc.meta.get("obsidian_partition", ""))
				if not p_label.is_empty():
					partitions[p_label] = true
			if partitions.size() < 2:
				printerr("  Vault plano de 520 arquivos deveria ser particionado em >=2 faixas, obtido %d." % partitions.size())
				passed = false

	_remove_user_dir(multi_dir)
	_remove_user_dir(flat_dir)
	return passed


func test_folder_media_adapter_hierarchical_ignore_postits() -> bool:
	var dir_user: String = _make_tmp_dir("fma_postit")
	_write_text(dir_user.path_join("01 Capitulo/pagina_01.txt"), "Conteúdo real da página.")

	var first: ImportResult = FolderMediaAdapter.import_folder(_empty_snapshot(), dir_user, "Livro Teste", "", true)
	var passed: bool = first.ok and first.snapshot != null and first.added_anchors == 1

	if passed:
		var anc: AnchorRecord = first.snapshot.anchors[0]
		# Remove apenas a âncora normal e deixa um post-it com o MESMO locator no snapshot
		var snap_only_postit: CatalogSnapshot = CatalogEditor.clone_snapshot(first.snapshot)
		snap_only_postit.anchors.clear()
		snap_only_postit.anchors.append(AnchorRecord.new(
			"anc_pi_only",
			anc.source_id,
			anc.locator,
			"Post-it",
			"",
			"Nota no post-it",
			[],
			PostitQuery.build_postit_meta("yellow", 0.5, 0.5)
		))

		var reimp: ImportResult = FolderMediaAdapter.import_folder(snap_only_postit, dir_user, "Livro Teste", "", true)
		if not reimp.ok or reimp.added_anchors != 1 or reimp.skipped_items != 0:
			printerr(
				"  FolderMediaAdapter hierárquico deveria usar ignore_postits=true e reimportar a âncora normal! add=%d skip=%d" % [
					reimp.added_anchors,
					reimp.skipped_items,
				]
			)
			passed = false

	_remove_user_dir(dir_user)
	return passed


func test_depth_guard_and_async_import_worker_thread_safety() -> bool:
	var deep_dir: String = _make_tmp_dir("deep_worker")
	_write_text(deep_dir.path_join(".obsidian/app.json"), "{}")
	_write_text(deep_dir.path_join("topo.md"), "Nota no topo.")

	# Cria hierarquia com profundidade 19 (> MAX_DIR_DEPTH = 16)
	var rel_parts: PackedStringArray = PackedStringArray()
	for d: int in range(1, 20):
		rel_parts.append("d%02d" % d)
	var deep_note_rel: String = "/".join(rel_parts) + "/funda.md"
	_write_text(deep_dir.path_join(deep_note_rel), "Muito funda.")

	var worker: AsyncImportWorker = AsyncImportWorker.new()
	var started: bool = worker.start_import(_empty_snapshot(), deep_dir, "Deep Vault")
	var passed: bool = started

	if passed:
		var poll: Dictionary = {}
		var start_ms: int = Time.get_ticks_msec()
		while Time.get_ticks_msec() - start_ms < 5000:
			poll = worker.poll_result()
			if bool(poll.get("done", false)):
				break
			OS.delay_msec(10)
		worker.wait_and_cleanup()

		if not bool(poll.get("done", false)):
			printerr("  AsyncImportWorker não concluiu no tempo limite.")
			passed = false
		else:
			var res: ImportResult = poll.get("result", null) as ImportResult
			if res == null or not res.ok or res.snapshot == null:
				printerr("  Importação assíncrona do vault falhou.")
				passed = false
			else:
				if res.added_anchors != 1:
					printerr("  Esperado apenas topo.md (1 âncora) com profundidade bloqueada, obtido %d." % res.added_anchors)
					passed = false
				var saw_depth_warn: bool = false
				for w: String in res.warnings:
					if w.contains("Profundidade máxima"):
						saw_depth_warn = true
						break
				if passed and not saw_depth_warn:
					printerr("  Aviso de profundidade máxima não emitido: %s" % str(res.warnings))
					passed = false

	_remove_user_dir(deep_dir)
	return passed
