class_name TestLote33cUpdateChecker
extends RefCounted

const UPDATE_KEYS: Array[String] = [
	"update.section",
	"update.current_version",
	"update.check",
	"update.checking",
	"update.latest",
	"update.available",
	"update.error",
	"update.rate_limited",
	"update.open_release",
]


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_semver_parsing_and_invalid_inputs", "callable": Callable(self, "test_semver_parsing_and_invalid_inputs")},
		{"name": "test_semver_comparison_and_update_detection", "callable": Callable(self, "test_semver_comparison_and_update_detection")},
		{"name": "test_github_release_payload_validation", "callable": Callable(self, "test_github_release_payload_validation")},
		{"name": "test_update_translation_keys_in_all_locales", "callable": Callable(self, "test_update_translation_keys_in_all_locales")},
		{"name": "test_settings_update_controls_initial_state_and_teardown", "callable": Callable(self, "test_settings_update_controls_initial_state_and_teardown")},
	]


func test_semver_parsing_and_invalid_inputs() -> bool:
	var plain: Dictionary = UpdateChecker.parse_semver(" 1.2.3 ")
	var prefixed: Dictionary = UpdateChecker.parse_semver("v2.4.6")
	var prerelease: Dictionary = UpdateChecker.parse_semver("1.2.3-beta.1")
	var build: Dictionary = UpdateChecker.parse_semver("v1.2.3+build.7")
	var invalid_versions: Array[String] = ["", "v", "1.2", "1.2.3.4", "01.2.3", "1.02.3", "1.2.03", "1.2.3-beta.01", "v1.2.3 extra"]
	var ok: bool = true
	if not bool(plain.get("valid", false)) or int(plain.get("major", -1)) != 1 or int(plain.get("minor", -1)) != 2 or int(plain.get("patch", -1)) != 3:
		printerr("  [33C] SemVer simples não foi interpretado corretamente.")
		ok = false
	if not bool(prefixed.get("valid", false)) or int(prefixed.get("major", -1)) != 2:
		printerr("  [33C] Prefixo v não foi aceito.")
		ok = false
	if not bool(prerelease.get("valid", false)) or prerelease.get("prerelease", []) != ["beta", "1"]:
		printerr("  [33C] Pré-release não foi interpretada corretamente.")
		ok = false
	if not bool(build.get("valid", false)) or build.get("prerelease", []) != []:
		printerr("  [33C] Metadados de build válidos foram rejeitados.")
		ok = false
	for version: String in invalid_versions:
		if bool(UpdateChecker.parse_semver(version).get("valid", true)):
			printerr("  [33C] Versão inválida aceita: '%s'." % version)
			ok = false
	return ok


func test_semver_comparison_and_update_detection() -> bool:
	var comparisons: Array[Dictionary] = [
		{"a": "2.0.0", "b": "1.9.9", "expected": 1},
		{"a": "1.3.0", "b": "1.2.9", "expected": 1},
		{"a": "1.2.4", "b": "1.2.3", "expected": 1},
		{"a": "1.2.0-beta.2", "b": "1.2.0-beta.10", "expected": -1},
		{"a": "1.2.0-beta", "b": "1.2.0-beta.1", "expected": -1},
		{"a": "1.2.0", "b": "1.2.0-beta.1", "expected": 1},
		{"a": "v1.2.3", "b": "1.2.3", "expected": 0},
		{"a": "1.2.3+one", "b": "1.2.3+two", "expected": 0},
		{"a": "invalid", "b": "1.2.3", "expected": 0},
	]
	for comparison: Dictionary in comparisons:
		var actual: int = UpdateChecker.compare_semver(str(comparison["a"]), str(comparison["b"]))
		if actual != int(comparison["expected"]):
			printerr("  [33C] compare_semver(%s, %s) retornou %d." % [comparison["a"], comparison["b"], actual])
			return false
	if not UpdateChecker.is_update_available("0.1.0", "v0.2.0"):
		printerr("  [33C] Uma versão mais recente deveria estar disponível.")
		return false
	if UpdateChecker.is_update_available("0.2.0", "0.2.0-beta.1") or UpdateChecker.is_update_available("bad", "1.0.0"):
		printerr("  [33C] Versão igual, inferior ou inválida foi indicada como atualização.")
		return false
	if UpdateChecker.get_current_version() != "0.1.0":
		printerr("  [33C] Fallback de versão esperado: 0.1.0.")
		return false
	return true


func test_github_release_payload_validation() -> bool:
	var valid_payload: String = "{\"tag_name\":\"v1.2.3\",\"html_url\":\"https://github.com/MKDV13/biblioteca-vazio/releases/tag/v1.2.3\",\"name\":\"Release 1.2.3\"}"
	var parsed: Dictionary = UpdateChecker.parse_github_release_payload(valid_payload)
	if not bool(parsed.get("valid", false)) or str(parsed.get("tag_name", "")) != "v1.2.3" or str(parsed.get("name", "")) != "Release 1.2.3":
		printerr("  [33C] Payload válido de release não foi extraído.")
		return false
	if bool(UpdateChecker.parse_github_release_payload("{broken").get("valid", true)):
		printerr("  [33C] JSON malformado foi aceito.")
		return false
	if bool(UpdateChecker.parse_github_release_payload("{\"tag_name\":\"1.2.3\"}").get("valid", true)):
		printerr("  [33C] Payload sem html_url foi aceito.")
		return false
	if bool(UpdateChecker.parse_github_release_payload("{\"tag_name\":\"not-semver\",\"html_url\":\"https://github.com/MKDV13/biblioteca-vazio/releases/tag/not-semver\"}").get("valid", true)):
		printerr("  [33C] Tag incompatível com SemVer foi aceita.")
		return false
	return true


func test_update_translation_keys_in_all_locales() -> bool:
	var ok: bool = true
	for locale: String in Localization.get_supported_locales():
		Localization.set_locale(locale)
		var keys: Array[String] = Localization.get_keys_for_locale(locale)
		for key: String in UPDATE_KEYS:
			if not keys.has(key) or Localization.t(key, {"version": "0.1.0", "tag": "v0.2.0"}).strip_edges().is_empty():
				printerr("  [33C/%s] Chave de atualização ausente ou vazia: '%s'." % [locale, key])
				ok = false
		if locale == "ru" or locale == "uk":
			var translated: String = Localization.t("update.check", {})
			if translated == "update.check" or not _contains_cyrillic(translated):
				printerr("  [33C/%s] Tradução de atualização não contém cirílico." % locale)
				ok = false
	Localization.set_locale("pt_br")
	return ok


func test_settings_update_controls_initial_state_and_teardown() -> bool:
	var orphan_count_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var panel: SettingsPanel = SettingsPanel.new()
	panel._ready()
	var ok: bool = true
	if panel.is_inside_tree():
		printerr("  [33C] SettingsPanel recém-instanciado não deveria estar dentro da árvore.")
		ok = false
	if panel._update_check_button == null or panel._update_check_button.text != Localization.t("update.check"):
		printerr("  [33C] Botão de atualização não foi criado com rótulo inicial.")
		ok = false
	if panel._update_check_button != null and panel._update_check_button.disabled:
		printerr("  [33C] Botão de atualização deveria iniciar habilitado.")
		ok = false
	if panel._update_status_label == null or not panel._update_status_label.text.is_empty():
		printerr("  [33C] O status inicial deveria estar vazio.")
		ok = false
	if panel._update_request == null or panel._update_request.timeout != 8.0:
		printerr("  [33C] Requisição HTTP não foi configurada com timeout de 8 segundos.")
		ok = false
	if panel._update_check_in_progress:
		printerr("  [33C] A verificação não deve iniciar automaticamente.")
		ok = false
	panel.free()
	var orphan_count_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_count_after > orphan_count_before:
		printerr("  [33C] Nós órfãos após liberar SettingsPanel: %d -> %d." % [orphan_count_before, orphan_count_after])
		ok = false
	return ok


func _contains_cyrillic(text: String) -> bool:
	for index: int in range(text.length()):
		var code: int = text.unicode_at(index)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false
