class_name SidecarRunner
extends RefCounted

const VENV_PYTHON_RES_PATH: String = "res://sidecar/.venv/Scripts/python.exe"
const SIDECAR_SCRIPT_RES_PATH: String = "res://sidecar/extract_doc.py"
const DEFAULT_MAX_CHARS: int = 12000
const DEFAULT_RENDER_MAX_SIDE: int = 1600


static func resolve_python_executable(python_override: String = "") -> String:
	var override_clean: String = python_override.strip_edges()
	if not override_clean.is_empty():
		return _validate_python_candidate(override_clean)

	var venv_fs_path: String = ProjectSettings.globalize_path(VENV_PYTHON_RES_PATH)
	if FileAccess.file_exists(venv_fs_path):
		return venv_fs_path

	var fallback_bins: Array[String] = ["python", "py"]
	for bin_name: String in fallback_bins:
		if _probe_python_in_path(bin_name):
			return bin_name

	return ""


static func inspect(file_path: String, python_override: String = "") -> Dictionary:
	var clean_path: String = AdapterUtils.normalize_slashes(file_path)
	if clean_path.is_empty():
		return _make_error("EMPTY_PATH", "Caminho do documento vazio.")

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var sub_args: PackedStringArray = PackedStringArray([
		"inspect",
		"--path",
		fs_doc_path,
	])
	return _run_sidecar(sub_args, python_override)


static func inspect_batch(file_paths: Array[String], python_override: String = "") -> Dictionary:
	if file_paths.is_empty():
		return {
			"ok": true,
			"error_code": "",
			"error_message": "",
			"format": "batch",
			"title": "inspect_batch",
			"locator_kind": "",
			"item_count": 0,
			"warnings": [],
			"results": [],
		}

	var fs_paths: Array[String] = []
	for raw_path: String in file_paths:
		var clean_path: String = AdapterUtils.normalize_slashes(raw_path)
		fs_paths.append(AdapterUtils.to_filesystem_path(clean_path))

	var manifest_user_path: String = "user://sidecar_batch_in_%d_%d.json" % [Time.get_ticks_usec(), randi()]
	var manifest_fs_path: String = ProjectSettings.globalize_path(manifest_user_path)

	var manifest_file: FileAccess = FileAccess.open(manifest_fs_path, FileAccess.WRITE)
	if manifest_file == null:
		return _make_error(
			"MANIFEST_WRITE_FAILED",
			"Falha ao gravar manifesto temporário de inspeção em lote (código %d)." % FileAccess.get_open_error()
		)
	manifest_file.store_string(JSON.stringify({"paths": fs_paths}))
	manifest_file.close()

	var sub_args: PackedStringArray = PackedStringArray([
		"inspect-batch",
		"--manifest",
		manifest_fs_path,
	])
	var payload: Dictionary = _run_sidecar(sub_args, python_override)
	_cleanup_temp_file(manifest_fs_path)
	return payload


static func read(
	file_path: String,
	locator: String,
	max_chars: int = DEFAULT_MAX_CHARS,
	python_override: String = ""
) -> Dictionary:
	var clean_path: String = AdapterUtils.normalize_slashes(file_path)
	if clean_path.is_empty():
		return _make_error("EMPTY_PATH", "Caminho do documento vazio.")

	var clean_locator: String = locator.strip_edges()
	if clean_locator.is_empty():
		return _make_error("LOCATOR_NOT_FOUND", "Locator vazio para leitura no sidecar.")

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var sub_args: PackedStringArray = PackedStringArray([
		"read",
		"--path",
		fs_doc_path,
		"--locator",
		clean_locator,
		"--max-chars",
		str(maxi(max_chars, 1)),
	])
	return _run_sidecar(sub_args, python_override)


static func render_pdf_page(
	file_path: String,
	locator: String,
	out_png_path: String,
	max_side: int = DEFAULT_RENDER_MAX_SIDE,
	python_override: String = ""
) -> Dictionary:
	var clean_path: String = AdapterUtils.normalize_slashes(file_path)
	if clean_path.is_empty():
		return _make_error("EMPTY_PATH", "Caminho do arquivo PDF vazio.")

	var clean_locator: String = locator.strip_edges()
	if clean_locator.is_empty():
		return _make_error("LOCATOR_NOT_FOUND", "Locator vazio para renderização no sidecar.")

	var clean_out_png: String = out_png_path.strip_edges()
	if clean_out_png.is_empty():
		return _make_error("INVALID_OUTPUT_PATH", "Caminho de saída PNG vazio.")

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var fs_out_png: String = AdapterUtils.to_filesystem_path(clean_out_png)
	var sub_args: PackedStringArray = PackedStringArray([
		"render",
		"--path",
		fs_doc_path,
		"--locator",
		clean_locator,
		"--out-png",
		fs_out_png,
		"--max-side",
		str(maxi(max_side, 64)),
	])
	return _run_sidecar(sub_args, python_override)


static func _run_sidecar(sub_args: PackedStringArray, python_override: String) -> Dictionary:
	var script_fs_path: String = ProjectSettings.globalize_path(SIDECAR_SCRIPT_RES_PATH)
	if not FileAccess.file_exists(script_fs_path):
		return _make_error(
			"SIDECAR_SCRIPT_NOT_FOUND",
			"Script do sidecar não encontrado: %s" % SIDECAR_SCRIPT_RES_PATH
		)

	var python_bin: String = resolve_python_executable(python_override)
	if python_bin.is_empty():
		return _make_error(
			"PYTHON_NOT_FOUND",
			"Executável Python não encontrado (esperado %s ou 'python'/'py' no PATH)." % VENV_PYTHON_RES_PATH
		)

	var tmp_user_path: String = "user://sidecar_tmp_%d_%d.json" % [Time.get_ticks_usec(), randi()]
	var tmp_fs_path: String = ProjectSettings.globalize_path(tmp_user_path)

	var args: PackedStringArray = PackedStringArray([script_fs_path])
	for arg: String in sub_args:
		args.append(arg)
	args.append("--out")
	args.append(tmp_fs_path)

	var output: Array = []
	var exit_code: int = OS.execute(python_bin, args, output, false, false)

	if exit_code != 0:
		_cleanup_temp_file(tmp_fs_path)
		return _make_error(
			"SIDECAR_EXEC_FAILED",
			"Sidecar Python encerrou com código %d." % exit_code
		)

	if not FileAccess.file_exists(tmp_fs_path):
		return _make_error(
			"INVALID_SIDECAR_OUTPUT",
			"Sidecar não gerou o arquivo JSON temporário de saída."
		)

	var file: FileAccess = FileAccess.open(tmp_fs_path, FileAccess.READ)
	if file == null:
		var open_err: Error = FileAccess.get_open_error()
		_cleanup_temp_file(tmp_fs_path)
		return _make_error(
			"INVALID_SIDECAR_OUTPUT",
			"Falha ao ler saída temporária do sidecar (código %d)." % open_err
		)

	var raw_json: String = file.get_as_text()
	file.close()
	_cleanup_temp_file(tmp_fs_path)

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw_json)
	if parse_err != OK or not (json.data is Dictionary):
		return _make_error(
			"INVALID_SIDECAR_OUTPUT",
			"Saída do sidecar não é um objeto JSON válido."
		)

	var payload: Dictionary = json.data as Dictionary
	if not payload.has("ok") or not (payload["ok"] is bool):
		return _make_error(
			"INVALID_SIDECAR_OUTPUT",
			"Saída JSON do sidecar sem campo booleano 'ok'."
		)

	return payload


static func _validate_python_candidate(candidate: String) -> String:
	var looks_like_path: bool = (
		candidate.contains("/")
		or candidate.contains("\\")
		or candidate.begins_with("res://")
		or candidate.begins_with("user://")
	)
	if looks_like_path:
		var fs_path: String = AdapterUtils.to_filesystem_path(candidate)
		if FileAccess.file_exists(fs_path):
			return fs_path
		return ""
	if _probe_python_in_path(candidate):
		return candidate
	return ""


static func _probe_python_in_path(bin_name: String) -> bool:
	var probe_out: Array = []
	var exit_code: int = OS.execute(bin_name, PackedStringArray(["--version"]), probe_out, false, false)
	return exit_code == 0


static func _cleanup_temp_file(fs_path: String) -> void:
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)


static func _make_error(error_code: String, error_message: String) -> Dictionary:
	return {
		"ok": false,
		"error_code": error_code,
		"error_message": error_message,
		"format": "",
		"title": "",
		"locator_kind": "",
		"item_count": 0,
		"warnings": [],
	}