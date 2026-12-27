class_name TestLote31cContextHintAnchor
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_hint_bottom_anchor_captured_without_book", "callable": Callable(self, "test_hint_bottom_anchor_captured_without_book")},
		{"name": "test_hint_bottom_anchor_captured_with_desk_book_open", "callable": Callable(self, "test_hint_bottom_anchor_captured_with_desk_book_open")},
		{"name": "test_hint_layout_consistency_between_modes_and_clean_teardown", "callable": Callable(self, "test_hint_layout_consistency_between_modes_and_clean_teardown")},
	]


func _snapshot_hint_layout(banner: Control) -> Dictionary:
	return {
		"anchor_top": banner.anchor_top,
		"anchor_bottom": banner.anchor_bottom,
		"offset_top": banner.offset_top,
		"offset_bottom": banner.offset_bottom,
		"grow_vertical": banner.grow_vertical,
	}


func _layouts_match(a: Dictionary, b: Dictionary) -> bool:
	return (
		is_equal_approx(float(a["anchor_top"]), float(b["anchor_top"]))
		and is_equal_approx(float(a["anchor_bottom"]), float(b["anchor_bottom"]))
		and is_equal_approx(float(a["offset_top"]), float(b["offset_top"]))
		and is_equal_approx(float(a["offset_bottom"]), float(b["offset_bottom"]))
		and int(a["grow_vertical"]) == int(b["grow_vertical"])
	)


func test_hint_bottom_anchor_captured_without_book() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var ok: bool = true

	var hint_text: String = "Clique: reabrir livro recente"
	hud.set_walk_mode_captured(true)
	hud.set_interaction_hint(hint_text)

	if not hud.is_hint_visible() or hud.get_interaction_hint() != hint_text:
		printerr("  Dica contextual não ficou visível ou texto divergiu.")
		ok = false

	# Retícula central intacta no modo mira travada
	var crosshair: Control = hud._crosshair_container
	if crosshair == null or not crosshair.visible:
		printerr("  Retícula central deveria permanecer visível no modo mira travada.")
		ok = false
	elif not is_equal_approx(crosshair.anchor_top, 0.5) or not is_equal_approx(crosshair.anchor_bottom, 0.5):
		printerr("  Retícula central perdeu a âncora 0.5 (top=%.2f, bottom=%.2f)." % [crosshair.anchor_top, crosshair.anchor_bottom])
		ok = false
	if hud._crosshair_ring == null or not hud._crosshair_ring.visible:
		printerr("  Anel da retícula deveria ficar visível com dica ativa.")
		ok = false

	# Dica contextual sempre na âncora inferior, nunca no centro
	var banner: Control = hud._interaction_hint_banner
	if banner == null:
		printerr("  _interaction_hint_banner nulo.")
		hud.free()
		return false
	if banner.anchor_top < 0.75 or not is_equal_approx(banner.anchor_top, 1.0) or not is_equal_approx(banner.anchor_bottom, 1.0):
		printerr("  Dica em mira travada sem livro deveria ancorar em 1.0 (top=%.2f, bottom=%.2f)." % [banner.anchor_top, banner.anchor_bottom])
		ok = false
	if not is_equal_approx(banner.offset_bottom, -24.0) or not is_equal_approx(banner.offset_top, -50.0) or banner.offset_top >= banner.offset_bottom:
		printerr("  Offsets inesperados sem livro (top=%.1f, bottom=%.1f)." % [banner.offset_top, banner.offset_bottom])
		ok = false
	if banner.grow_vertical != Control.GROW_DIRECTION_BEGIN:
		printerr("  grow_vertical esperado GROW_DIRECTION_BEGIN, obtido %d." % banner.grow_vertical)
		ok = false

	hud.free()
	return ok


func test_hint_bottom_anchor_captured_with_desk_book_open() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var ok: bool = true

	hud.set_desk_book_mode(true, "Caderno de Teste", "2 / 10", true, true, false)
	hud.set_walk_mode_captured(true)
	hud.set_interaction_hint("Clique: próxima página")

	var desk_anchor: Control = hud.find_child("DeskBookBottomAnchor", true, false) as Control
	var banner: Control = hud._interaction_hint_banner
	if desk_anchor == null or banner == null:
		printerr("  DeskBookBottomAnchor ou _interaction_hint_banner ausente.")
		hud.free()
		return false

	if not hud.is_desk_bar_visible() or not hud.is_hint_visible():
		printerr("  Barra do livro e dica contextual deveriam estar visíveis.")
		ok = false

	if not is_equal_approx(banner.anchor_top, 1.0) or not is_equal_approx(banner.anchor_bottom, 1.0):
		printerr("  Dica com livro aberto em mira travada deveria ancorar em 1.0 (top=%.2f, bottom=%.2f)." % [banner.anchor_top, banner.anchor_bottom])
		ok = false
	if banner.grow_vertical != Control.GROW_DIRECTION_BEGIN:
		printerr("  grow_vertical com livro aberto deveria ser GROW_DIRECTION_BEGIN.")
		ok = false
	if banner.offset_bottom > desk_anchor.offset_top - 2.0:
		printerr("  Dica sobrepõe barra de leitura (hint_bottom=%.1f, desk_top=%.1f)." % [banner.offset_bottom, desk_anchor.offset_top])
		ok = false
	if banner.offset_top >= banner.offset_bottom:
		printerr("  offset_top deveria ser menor que offset_bottom (top=%.1f, bottom=%.1f)." % [banner.offset_top, banner.offset_bottom])
		ok = false
	if 720.0 + banner.offset_top < 480.0:
		printerr("  Dica subiu além do terço inferior em 720p (y=%.1f)." % (720.0 + banner.offset_top))
		ok = false

	# Ao fechar o livro ainda em mira travada, a dica desce para o rodapé (-24.0)
	hud.set_desk_book_mode(false)
	if not is_equal_approx(banner.anchor_top, 1.0) or not is_equal_approx(banner.offset_bottom, -24.0):
		printerr("  Ao fechar livro em mira travada, dica deveria voltar ao rodapé (anchor_top=%.2f, offset_bottom=%.1f)." % [banner.anchor_top, banner.offset_bottom])
		ok = false

	hud.free()
	return ok


func test_hint_layout_consistency_between_modes_and_clean_teardown() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var ok: bool = true

	var banner: Control = hud._interaction_hint_banner
	if banner == null:
		printerr("  _interaction_hint_banner nulo.")
		hud.free()
		return false

	hud.set_interaction_hint("Clique: pegar livro")

	# Sem livro aberto: cursor livre vs mira travada
	hud.set_walk_mode_captured(false)
	var free_no_book: Dictionary = _snapshot_hint_layout(banner)
	if hud._crosshair_container == null or hud._crosshair_container.visible:
		printerr("  Retícula deveria estar oculta no modo cursor livre.")
		ok = false

	hud.set_walk_mode_captured(true)
	var captured_no_book: Dictionary = _snapshot_hint_layout(banner)
	if not _layouts_match(free_no_book, captured_no_book):
		printerr("  Layout da dica divergiu entre cursor livre e mira travada sem livro: %s vs %s." % [str(free_no_book), str(captured_no_book)])
		ok = false

	# Com livro aberto: cursor livre vs mira travada
	hud.set_desk_book_mode(true, "Diário", "1 / 4", false, true, false)
	hud.set_walk_mode_captured(false)
	var free_with_book: Dictionary = _snapshot_hint_layout(banner)
	hud.set_walk_mode_captured(true)
	var captured_with_book: Dictionary = _snapshot_hint_layout(banner)
	if not _layouts_match(free_with_book, captured_with_book):
		printerr("  Layout da dica divergiu entre cursor livre e mira travada com livro: %s vs %s." % [str(free_with_book), str(captured_with_book)])
		ok = false

	hud.free()

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	return ok
