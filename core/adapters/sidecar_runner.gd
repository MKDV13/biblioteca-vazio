class_name SidecarRunner
extends RefCounted

const VENV_PYTHON_RES_PATH: String = "res://sidecar/.venv/Scripts/python.exe"
const SIDECAR_SCRIPT_RES_PATH: String = "res://sidecar/extract_doc.py"
const DEFAULT_MAX_CHARS: int = 12000
const DEFAULT_RENDER_MAX_SIDE: int = 1600
const DAEMON_IDLE_TIMEOUT_SEC: int = 180
const DAEMON_HANDSHAKE_TIMEOUT_MS: int = 5000
const DAEMON_REQUEST_TIMEOUT_MS: int = 15000
const DAEMON_BATCH_TIMEOUT_MS: int = 60000
const DAEMON_CONNECT_TIMEOUT_MS: int = 3000
const DAEMON_SHUTDOWN_WAIT_MS: int = 500
const DAEMON_MAX_HEADER_BYTES: int = 16 * 1024 * 1024
const DAEMON_MAX_BINARY_BYTES: int = 64 * 1024 * 1024
const CLI_DIAG_MAX_CHARS: int = 240

static var _temp_counter_mutex: Mutex = Mutex.new()
static var _temp_counter: int = 0

static var _daemon_mutex: Mutex = Mutex.new()
static var _daemon_enabled: bool = true
static var _daemon_alive_hint: bool = false
static var _daemon_pid: int = -1
static var _daemon_port: int = -1
static var _daemon_token: String = ""
static var _daemon_python: String = ""
static var _daemon_handshake_fs: String = ""
static var _daemon_tcp: StreamPeerTCP = null


static func resolve_python_executable(python_override: String = "") -> String:
	var is_standalone: bool = OS.has_feature("standalone")
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	return resolve_python_executable_for_env(python_override, is_standalone, exe_dir)


static func resolve_python_executable_for_env(
	python_override: String = "",
	is_standalone: bool = false,
	exe_dir: String = ""
) -> String:
	var override_clean: String = python_override.strip_edges()
	if not override_clean.is_empty():
		return _validate_python_candidate(override_clean)

	var clean_exe_dir: String = exe_dir.strip_edges()
	if is_standalone and not clean_exe_dir.is_empty():
		var runtime_dir: String = clean_exe_dir.path_join("sidecar_runtime")
		for exe_name: String in ["python.exe", "pythonw.exe"]:
			var bundled_py: String = AdapterUtils.normalize_slashes(runtime_dir.path_join(exe_name))
			if FileAccess.file_exists(bundled_py):
				return bundled_py

	var venv_fs_path: String = ProjectSettings.globalize_path(VENV_PYTHON_RES_PATH)
	if FileAccess.file_exists(venv_fs_path):
		return venv_fs_path

	var fallback_bins: Array[String] = ["python", "py"]
	for bin_name: String in fallback_bins:
		if _probe_python_in_path(bin_name):
			return bin_name

	return ""


static func resolve_sidecar_script_path(
	is_standalone: bool = false,
	exe_dir: String = ""
) -> String:
	var clean_exe_dir: String = exe_dir.strip_edges()
	if is_standalone:
		if not clean_exe_dir.is_empty():
			var bundled_script: String = AdapterUtils.normalize_slashes(
				clean_exe_dir.path_join("sidecar").path_join("extract_doc.py")
			)
			if FileAccess.file_exists(bundled_script):
				return bundled_script
		return ""
	var dev_script: String = ProjectSettings.globalize_path(SIDECAR_SCRIPT_RES_PATH)
	if not dev_script.is_empty() and FileAccess.file_exists(dev_script):
		return dev_script
	return ""


static func cleanup_stale_temp_files() -> int:
	var active_handshake: String = ""
	_daemon_mutex.lock()
	active_handshake = _daemon_handshake_fs
	_daemon_mutex.unlock()

	var removed: int = 0
	var user_dir: DirAccess = DirAccess.open("user://")
	if user_dir == null or user_dir.list_dir_begin() != OK:
		return 0

	var to_remove: Array[String] = []
	while true:
		var entry: String = user_dir.get_next()
		if entry.is_empty():
			break
		if user_dir.current_is_dir():
			continue
		var is_sidecar_tmp: bool = entry.begins_with("sidecar_tmp_") and entry.ends_with(".json")
		var is_batch_tmp: bool = entry.begins_with("sidecar_batch_in_") and entry.ends_with(".json")
		var is_daemon_tmp: bool = entry.begins_with("sidecar_daemon_") and (
			entry.ends_with(".json") or entry.contains(".json.tmp.")
		)
		var is_pdf_png_tmp: bool = entry.begins_with("tmp_pdf_page_") and entry.ends_with(".png")
		if is_sidecar_tmp or is_batch_tmp or is_daemon_tmp or is_pdf_png_tmp:
			var fs_candidate: String = ProjectSettings.globalize_path("user://" + entry)
			if not active_handshake.is_empty() and AdapterUtils.normalize_path_key(fs_candidate) == AdapterUtils.normalize_path_key(active_handshake):
				continue
			to_remove.append(fs_candidate)
	user_dir.list_dir_end()

	for fs_path: String in to_remove:
		if FileAccess.file_exists(fs_path) and DirAccess.remove_absolute(fs_path) == OK:
			removed += 1
	return removed


static func is_daemon_running() -> bool:
	if _daemon_mutex.try_lock():
		var alive: bool = _daemon_pid > 0 and OS.is_process_running(_daemon_pid) and _daemon_port > 0
		_daemon_alive_hint = alive
		_daemon_mutex.unlock()
		return alive
	return _daemon_alive_hint


static func shutdown_daemon() -> void:
	_daemon_mutex.lock()
	_shutdown_daemon_locked()
	_daemon_mutex.unlock()


static func inspect(file_path: String, python_override: String = "") -> Dictionary:
	var clean_path: String = AdapterUtils.normalize_slashes(file_path)
	if clean_path.is_empty():
		return _make_error("EMPTY_PATH", "Caminho do documento vazio.")

	var pre_err: Dictionary = _validate_override_or_empty(python_override)
	if not pre_err.is_empty():
		return pre_err

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	if _can_use_daemon_for_override(python_override):
		var daemon_res: Dictionary = _daemon_call(
			{"cmd": "inspect", "path": fs_doc_path},
			DAEMON_REQUEST_TIMEOUT_MS
		)
		if bool(daemon_res.get("_transport_ok", false)):
			var header: Variant = daemon_res.get("header", {})
			if header is Dictionary:
				return header as Dictionary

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

	var pre_err: Dictionary = _validate_override_or_empty(python_override)
	if not pre_err.is_empty():
		return pre_err

	var fs_paths: Array[String] = []
	for raw_path: String in file_paths:
		var clean_path: String = AdapterUtils.normalize_slashes(raw_path)
		fs_paths.append(AdapterUtils.to_filesystem_path(clean_path))

	if _can_use_daemon_for_override(python_override):
		var daemon_res: Dictionary = _daemon_call(
			{"cmd": "inspect_batch", "paths": fs_paths},
			DAEMON_BATCH_TIMEOUT_MS
		)
		if bool(daemon_res.get("_transport_ok", false)):
			var header: Variant = daemon_res.get("header", {})
			if header is Dictionary:
				return header as Dictionary

	var manifest_fs_path: String = _next_temp_fs_path("sidecar_batch_in_", ".json")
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

	var clean_locator: String = locator
	if clean_locator.begins_with("sheet:"):
		clean_locator = "sheet:" + clean_locator.substr(6)
	else:
		clean_locator = clean_locator.strip_edges()
	if clean_locator.strip_edges().is_empty():
		return _make_error("LOCATOR_NOT_FOUND", "Locator vazio para leitura no sidecar.")

	var pre_err: Dictionary = _validate_override_or_empty(python_override)
	if not pre_err.is_empty():
		return pre_err

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var safe_max_chars: int = maxi(max_chars, 1)

	if _can_use_daemon_for_override(python_override):
		var daemon_res: Dictionary = _daemon_call(
			{
				"cmd": "read",
				"path": fs_doc_path,
				"locator": clean_locator,
				"max_chars": safe_max_chars,
			},
			DAEMON_REQUEST_TIMEOUT_MS
		)
		if bool(daemon_res.get("_transport_ok", false)):
			var header: Variant = daemon_res.get("header", {})
			if header is Dictionary:
				return header as Dictionary

	var sub_args: PackedStringArray = PackedStringArray([
		"read",
		"--path",
		fs_doc_path,
		"--locator",
		clean_locator,
		"--max-chars",
		str(safe_max_chars),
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

	var pre_err: Dictionary = _validate_override_or_empty(python_override)
	if not pre_err.is_empty():
		return pre_err

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var fs_out_png: String = AdapterUtils.to_filesystem_path(clean_out_png)
	var safe_max_side: int = maxi(max_side, 64)

	if _can_use_daemon_for_override(python_override):
		var daemon_res: Dictionary = _daemon_call(
			{
				"cmd": "render",
				"path": fs_doc_path,
				"locator": clean_locator,
				"out_png": fs_out_png,
				"max_side": safe_max_side,
			},
			DAEMON_REQUEST_TIMEOUT_MS
		)
		if bool(daemon_res.get("_transport_ok", false)):
			var header: Variant = daemon_res.get("header", {})
			if header is Dictionary:
				return header as Dictionary

	var sub_args: PackedStringArray = PackedStringArray([
		"render",
		"--path",
		fs_doc_path,
		"--locator",
		clean_locator,
		"--out-png",
		fs_out_png,
		"--max-side",
		str(safe_max_side),
	])
	return _run_sidecar(sub_args, python_override)


static func read_pdf_page(
	path: String,
	page: int,
	prefer_image: bool = false,
	max_side: int = DEFAULT_RENDER_MAX_SIDE,
	allow_auto_image_fallback: bool = true,
	max_chars: int = DEFAULT_MAX_CHARS,
	python_override: String = ""
) -> Dictionary:
	var clean_path: String = AdapterUtils.normalize_slashes(path)
	if clean_path.is_empty():
		return _make_error("EMPTY_PATH", "Caminho do arquivo PDF vazio.")
	if page < 1:
		return _make_error("LOCATOR_NOT_FOUND", "Página inválida: %d." % page)

	var pre_err: Dictionary = _validate_override_or_empty(python_override)
	if not pre_err.is_empty():
		return pre_err

	var fs_doc_path: String = AdapterUtils.to_filesystem_path(clean_path)
	var safe_max_side: int = maxi(max_side, 64)
	var safe_max_chars: int = maxi(max_chars, 1)

	if _can_use_daemon_for_override(python_override):
		var daemon_res: Dictionary = _daemon_call(
			{
				"cmd": "pdf_page",
				"path": fs_doc_path,
				"page": page,
				"prefer_image": prefer_image,
				"allow_auto_image_fallback": allow_auto_image_fallback,
				"max_side": safe_max_side,
				"max_chars": safe_max_chars,
				"raw_rgba": true,
			},
			DAEMON_REQUEST_TIMEOUT_MS
		)
		if bool(daemon_res.get("_transport_ok", false)):
			var header_var: Variant = daemon_res.get("header", {})
			if header_var is Dictionary:
				var header: Dictionary = header_var as Dictionary
				if not bool(header.get("ok", false)):
					return header
				var kind: String = str(header.get("kind", ""))
				if kind == "image":
					var width: int = int(header.get("width", 0))
					var height: int = int(header.get("height", 0))
					var raw_bytes: PackedByteArray = daemon_res.get("binary", PackedByteArray()) as PackedByteArray
					var expected_bytes: int = width * height * 4
					if width <= 0 or height <= 0 or raw_bytes.size() != expected_bytes:
						return _make_error(
							"INVALID_SIDECAR_OUTPUT",
							"Buffer RGBA8 inválido recebido do daemon (%d bytes, esperado %d)." % [raw_bytes.size(), expected_bytes]
						)
					var img: Image = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, raw_bytes)
					if img == null or img.is_empty():
						return _make_error(
							"IMAGE_DECODE_ERROR",
							"Falha ao criar Image RGBA8 a partir do buffer do daemon."
						)
					header["image"] = img
					header["text"] = ""
					header["content"] = ""
					return header
				var text_val: String = str(header.get("content", header.get("text", "")))
				header["kind"] = "text"
				header["image"] = null
				header["text"] = text_val
				header["content"] = text_val
				return header

	# Fallback limpo para o fluxo CLI quando o daemon não estiver disponível.
	var locator: String = "page:%d" % page
	if prefer_image:
		return _read_pdf_page_cli_image(clean_path, locator, safe_max_side, false, python_override)

	var text_data: Dictionary = read(clean_path, locator, safe_max_chars, python_override)
	if not bool(text_data.get("ok", false)):
		return text_data

	var is_empty_scanned: bool = false
	var meta_var: Variant = text_data.get("meta", {})
	if meta_var is Dictionary:
		is_empty_scanned = bool((meta_var as Dictionary).get("empty_scanned_page", false))
	var content: String = str(text_data.get("content", "")).strip_edges()

	if allow_auto_image_fallback and (is_empty_scanned or content.is_empty()):
		return _read_pdf_page_cli_image(clean_path, locator, safe_max_side, true, python_override)

	text_data["kind"] = "text"
	text_data["image"] = null
	text_data["text"] = str(text_data.get("content", ""))
	text_data["auto_scanned"] = false
	text_data["page_count"] = int(text_data.get("item_count", 0))
	return text_data


static func index_texts(
	items: Array,
	replace: bool = false,
	db_path: String = ""
) -> Dictionary:
	var fs_db: String = AdapterUtils.to_filesystem_path(db_path) if not db_path.strip_edges().is_empty() else ""
	var daemon_res: Dictionary = _daemon_call(
		{
			"cmd": "index_texts",
			"items": items,
			"replace": replace,
			"db_path": fs_db,
		},
		DAEMON_BATCH_TIMEOUT_MS
	)
	if bool(daemon_res.get("_transport_ok", false)):
		var header: Variant = daemon_res.get("header", {})
		if header is Dictionary:
			return header as Dictionary
	return _make_error("DAEMON_UNAVAILABLE", "Daemon do sidecar indisponível para indexação FTS5.")


static func search_text(
	query: String,
	limit: int = 20,
	source_id: String = "",
	db_path: String = ""
) -> Dictionary:
	var fs_db: String = AdapterUtils.to_filesystem_path(db_path) if not db_path.strip_edges().is_empty() else ""
	var daemon_res: Dictionary = _daemon_call(
		{
			"cmd": "search_text",
			"query": query,
			"limit": maxi(limit, 1),
			"source_id": source_id,
			"db_path": fs_db,
		},
		DAEMON_REQUEST_TIMEOUT_MS
	)
	if bool(daemon_res.get("_transport_ok", false)):
		var header: Variant = daemon_res.get("header", {})
		if header is Dictionary:
			return header as Dictionary
	return _make_error("DAEMON_UNAVAILABLE", "Daemon do sidecar indisponível para busca FTS5.")


# --- Fallback CLI ---


static func _read_pdf_page_cli_image(
	clean_path: String,
	locator: String,
	max_side: int,
	auto_scanned: bool,
	python_override: String
) -> Dictionary:
	var tmp_png_fs: String = _next_temp_fs_path("tmp_pdf_page_", ".png")
	var render_data: Dictionary = render_pdf_page(clean_path, locator, tmp_png_fs, max_side, python_override)
	if not bool(render_data.get("ok", false)):
		_cleanup_temp_file(tmp_png_fs)
		return render_data

	var loaded_image: Image = Image.load_from_file(tmp_png_fs)
	_cleanup_temp_file(tmp_png_fs)
	if loaded_image == null or loaded_image.is_empty():
		return _make_error(
			"IMAGE_DECODE_ERROR",
			"Falha ao decodificar PNG renderizado para '%s' (%s)." % [clean_path, locator]
		)

	if loaded_image.get_format() != Image.FORMAT_RGBA8:
		loaded_image.convert(Image.FORMAT_RGBA8)

	render_data["kind"] = "image"
	render_data["image"] = loaded_image
	render_data["text"] = ""
	render_data["content"] = ""
	render_data["auto_scanned"] = auto_scanned
	render_data["page_count"] = int(render_data.get("item_count", 0))
	return render_data


static func _run_sidecar(sub_args: PackedStringArray, python_override: String) -> Dictionary:
	var script_fs_path: String = resolve_sidecar_script_path(
		OS.has_feature("standalone"),
		OS.get_executable_path().get_base_dir()
	)
	if script_fs_path.is_empty() or not FileAccess.file_exists(script_fs_path):
		return _make_error(
			"SIDECAR_SCRIPT_NOT_FOUND",
			"Script do sidecar não encontrado: %s" % script_fs_path
		)

	var python_bin: String = resolve_python_executable(python_override)
	if python_bin.is_empty():
		return _make_error(
			"PYTHON_NOT_FOUND",
			"Executável Python não encontrado (esperado %s ou 'python'/'py' no PATH)." % VENV_PYTHON_RES_PATH
		)

	var tmp_fs_path: String = _next_temp_fs_path("sidecar_tmp_", ".json")
	var args: PackedStringArray = PackedStringArray([script_fs_path])
	for arg: String in sub_args:
		args.append(arg)
	args.append("--out")
	args.append(tmp_fs_path)

	var output: Array = []
	var exit_code: int = OS.execute(python_bin, args, output, true, false)

	if exit_code != 0:
		_cleanup_temp_file(tmp_fs_path)
		var diag: String = _summarize_cli_output(output)
		var msg: String = "Sidecar Python encerrou com código %d." % exit_code
		if not diag.is_empty():
			msg += " Detalhe: %s" % diag
		return _make_error("SIDECAR_EXEC_FAILED", msg)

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


static func _summarize_cli_output(output: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for entry: Variant in output:
		var text: String = str(entry).strip_edges().replace("\r", " ").replace("\n", " ")
		if not text.is_empty():
			parts.append(text)
	var joined: String = " | ".join(parts)
	while joined.contains("  "):
		joined = joined.replace("  ", " ")
	if joined.length() > CLI_DIAG_MAX_CHARS:
		return joined.substr(0, CLI_DIAG_MAX_CHARS - 3) + "..."
	return joined


# --- Cliente Daemon TCP Loopback (100% protegido por _daemon_mutex) ---


static func _can_use_daemon_for_override(python_override: String) -> bool:
	var clean_override: String = python_override.strip_edges()
	if clean_override.is_empty():
		return _daemon_enabled
	var resolved_override: String = resolve_python_executable(clean_override)
	if resolved_override.is_empty():
		return false
	var matches: bool = false
	_daemon_mutex.lock()
	if _daemon_enabled and _daemon_pid > 0 and OS.is_process_running(_daemon_pid) and not _daemon_python.is_empty():
		matches = AdapterUtils.normalize_path_key(resolved_override) == AdapterUtils.normalize_path_key(_daemon_python)
	_daemon_mutex.unlock()
	return matches


static func _validate_override_or_empty(python_override: String) -> Dictionary:
	var clean_override: String = python_override.strip_edges()
	if clean_override.is_empty():
		return {}
	if resolve_python_executable(clean_override).is_empty():
		return _make_error(
			"PYTHON_NOT_FOUND",
			"Executável Python não encontrado: %s" % clean_override
		)
	return {}


static func _daemon_call(request: Dictionary, timeout_ms: int) -> Dictionary:
	_daemon_mutex.lock()
	var res: Dictionary = _daemon_call_locked(request, timeout_ms)
	_daemon_mutex.unlock()
	return res


static func _daemon_call_locked(request: Dictionary, timeout_ms: int) -> Dictionary:
	if not _daemon_enabled:
		return {"_transport_ok": false}

	for attempt: int in range(2):
		if not _ensure_daemon_connected_locked():
			if attempt == 0:
				_shutdown_daemon_locked()
				continue
			return {"_transport_ok": false}

		var payload: Dictionary = request.duplicate()
		payload["token"] = _daemon_token
		var wire_text: String = JSON.stringify(payload) + "\n"
		var wire_bytes: PackedByteArray = wire_text.to_utf8_buffer()
		var deadline_msec: int = Time.get_ticks_msec() + maxi(timeout_ms, 1000)

		if not _tcp_send_all_locked(wire_bytes, deadline_msec):
			_disconnect_tcp_locked()
			if attempt == 0:
				continue
			return {"_transport_ok": false}

		var header_bytes: PackedByteArray = _tcp_read_line_locked(deadline_msec)
		if header_bytes.is_empty():
			_disconnect_tcp_locked()
			if attempt == 0:
				continue
			return {"_transport_ok": false}

		var header_text: String = header_bytes.get_string_from_utf8()
		var json: JSON = JSON.new()
		if json.parse(header_text) != OK or not (json.data is Dictionary):
			_disconnect_tcp_locked()
			return {"_transport_ok": false}

		var header: Dictionary = json.data as Dictionary
		var bin_len: int = int(header.get("binary_bytes", 0))
		var binary: PackedByteArray = PackedByteArray()
		if bin_len > 0:
			if bin_len > DAEMON_MAX_BINARY_BYTES:
				_disconnect_tcp_locked()
				return {"_transport_ok": false}
			binary = _tcp_read_exact_locked(bin_len, deadline_msec)
			if binary.size() != bin_len:
				_disconnect_tcp_locked()
				if attempt == 0:
					continue
				return {"_transport_ok": false}

		return {
			"_transport_ok": true,
			"header": header,
			"binary": binary,
		}

	return {"_transport_ok": false}


static func _ensure_daemon_connected_locked() -> bool:
	if _daemon_pid > 0 and not OS.is_process_running(_daemon_pid):
		_reset_daemon_state_locked()

	if _daemon_pid <= 0 or _daemon_port <= 0 or _daemon_token.is_empty():
		if not _start_daemon_process_locked():
			return false

	if _daemon_tcp != null:
		_daemon_tcp.poll()
		if _daemon_tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			return true
		_disconnect_tcp_locked()

	var peer: StreamPeerTCP = StreamPeerTCP.new()
	var err: Error = peer.connect_to_host("127.0.0.1", _daemon_port)
	if err != OK:
		return false

	var deadline_msec: int = Time.get_ticks_msec() + DAEMON_CONNECT_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline_msec:
		peer.poll()
		var st: StreamPeerTCP.Status = peer.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			peer.set_no_delay(true)
			_daemon_tcp = peer
			return true
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			return false
		OS.delay_msec(5)

	peer.disconnect_from_host()
	return false


static func _start_daemon_process_locked() -> bool:
	_disconnect_tcp_locked()

	var is_standalone: bool = OS.has_feature("standalone")
	var exe_dir: String = OS.get_executable_path().get_base_dir()
	var script_fs: String = resolve_sidecar_script_path(is_standalone, exe_dir)
	if script_fs.is_empty() or not FileAccess.file_exists(script_fs):
		return false

	var python_bin: String = resolve_python_executable_for_env("", is_standalone, exe_dir)
	if python_bin.is_empty():
		return false

	var crypto: Crypto = Crypto.new()
	var token: String = crypto.generate_random_bytes(16).hex_encode().strip_edges()
	var handshake_fs: String = _next_temp_fs_path("sidecar_daemon_", ".json")
	_cleanup_temp_file(handshake_fs)

	var args: PackedStringArray = PackedStringArray([
		script_fs,
		"--daemon",
		"--parent-pid",
		str(OS.get_process_id()),
		"--token",
		token,
		"--handshake-file",
		handshake_fs,
		"--idle-timeout",
		str(DAEMON_IDLE_TIMEOUT_SEC),
	])

	var pid: int = OS.create_process(python_bin, args, false)
	if pid <= 0:
		_cleanup_temp_file(handshake_fs)
		return false

	_daemon_handshake_fs = handshake_fs
	var deadline_msec: int = Time.get_ticks_msec() + DAEMON_HANDSHAKE_TIMEOUT_MS
	var port: int = -1

	while Time.get_ticks_msec() < deadline_msec:
		if FileAccess.file_exists(handshake_fs):
			var f: FileAccess = FileAccess.open(handshake_fs, FileAccess.READ)
			if f != null:
				var text: String = f.get_as_text()
				f.close()
				var json: JSON = JSON.new()
				if json.parse(text) == OK and (json.data is Dictionary):
					var hs: Dictionary = json.data as Dictionary
					if bool(hs.get("ok", false)):
						port = int(hs.get("port", -1))
						break
		if not OS.is_process_running(pid):
			break
		OS.delay_msec(10)

	_cleanup_temp_file(handshake_fs)
	_daemon_handshake_fs = ""

	if port <= 0:
		if OS.is_process_running(pid):
			OS.kill(pid)
		_reset_daemon_state_locked()
		return false

	# Mantém o PID retornado por OS.create_process() para que OS.is_process_running()/OS.kill()
	# rastreiem corretamente o launcher do .venv no Windows.
	_daemon_pid = pid
	_daemon_port = port
	_daemon_token = token
	_daemon_python = python_bin
	_daemon_alive_hint = true
	return true


static func _tcp_send_all_locked(data: PackedByteArray, deadline_msec: int) -> bool:
	if _daemon_tcp == null:
		return false
	var total: int = data.size()
	var offset: int = 0
	while offset < total:
		_daemon_tcp.poll()
		if _daemon_tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return false
		var chunk: PackedByteArray = data.slice(offset, total)
		var res: Array = _daemon_tcp.put_partial_data(chunk)
		var err: int = int(res[0])
		var sent: int = int(res[1])
		if err != OK:
			return false
		offset += sent
		if offset < total:
			if Time.get_ticks_msec() >= deadline_msec:
				return false
			OS.delay_msec(2)
	return true


static func _tcp_read_line_locked(deadline_msec: int) -> PackedByteArray:
	var buf: PackedByteArray = PackedByteArray()
	if not _daemon_rx_leftover.is_empty():
		var leftover_nl: int = _daemon_rx_leftover.find(10)
		if leftover_nl != -1:
			if leftover_nl > 0:
				buf.append_array(_daemon_rx_leftover.slice(0, leftover_nl))
			if leftover_nl + 1 < _daemon_rx_leftover.size():
				_daemon_rx_leftover = _daemon_rx_leftover.slice(leftover_nl + 1, _daemon_rx_leftover.size())
			else:
				_daemon_rx_leftover = PackedByteArray()
			return buf
		buf.append_array(_daemon_rx_leftover)
		_daemon_rx_leftover = PackedByteArray()
		if buf.size() > DAEMON_MAX_HEADER_BYTES:
			return PackedByteArray()
	if _daemon_tcp == null:
		return PackedByteArray()
	while Time.get_ticks_msec() < deadline_msec:
		_daemon_tcp.poll()
		var st: StreamPeerTCP.Status = _daemon_tcp.get_status()
		var avail: int = _daemon_tcp.get_available_bytes()
		if avail > 0:
			var res: Array = _daemon_tcp.get_partial_data(mini(avail, 4096))
			if int(res[0]) != OK:
				return PackedByteArray()
			var chunk: PackedByteArray = res[1] as PackedByteArray
			var nl_idx: int = chunk.find(10)
			if nl_idx != -1:
				if nl_idx > 0:
					buf.append_array(chunk.slice(0, nl_idx))
				# Empurra bytes extras? Não há porque usamos protocolo request/response estrito.
				# Porém, se o servidor já enviou parte do payload binário no mesmo pacote TCP,
				# não podemos descartá-lo — então lemos 1 byte por vez ao aproximar ou armazenamos sobra.
				if nl_idx + 1 < chunk.size():
					_daemon_leftover_append_locked(chunk.slice(nl_idx + 1, chunk.size()))
				return buf
			buf.append_array(chunk)
			if buf.size() > DAEMON_MAX_HEADER_BYTES:
				return PackedByteArray()
		else:
			if st != StreamPeerTCP.STATUS_CONNECTED:
				return PackedByteArray()
			OS.delay_msec(2)
	return PackedByteArray()


static var _daemon_rx_leftover: PackedByteArray = PackedByteArray()


static func _daemon_leftover_append_locked(extra: PackedByteArray) -> void:
	_daemon_rx_leftover.append_array(extra)


static func _tcp_read_exact_locked(expected: int, deadline_msec: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if expected <= 0:
		return out

	if not _daemon_rx_leftover.is_empty():
		var take_from_leftover: int = mini(_daemon_rx_leftover.size(), expected)
		out.append_array(_daemon_rx_leftover.slice(0, take_from_leftover))
		if take_from_leftover >= _daemon_rx_leftover.size():
			_daemon_rx_leftover = PackedByteArray()
		else:
			_daemon_rx_leftover = _daemon_rx_leftover.slice(take_from_leftover, _daemon_rx_leftover.size())

	if out.size() >= expected:
		return out
	if _daemon_tcp == null:
		return PackedByteArray()

	while out.size() < expected and Time.get_ticks_msec() < deadline_msec:
		_daemon_tcp.poll()
		var st: StreamPeerTCP.Status = _daemon_tcp.get_status()
		var avail: int = _daemon_tcp.get_available_bytes()
		if avail > 0:
			var remaining: int = expected - out.size()
			var res: Array = _daemon_tcp.get_partial_data(mini(avail, remaining))
			if int(res[0]) != OK:
				return PackedByteArray()
			var chunk: PackedByteArray = res[1] as PackedByteArray
			out.append_array(chunk)
		else:
			if st != StreamPeerTCP.STATUS_CONNECTED:
				return PackedByteArray()
			OS.delay_msec(2)
	return out


static func _disconnect_tcp_locked() -> void:
	_daemon_rx_leftover = PackedByteArray()
	if _daemon_tcp != null:
		_daemon_tcp.disconnect_from_host()
		_daemon_tcp = null


static func _shutdown_daemon_locked() -> void:
	var pid_to_stop: int = _daemon_pid
	var token_to_send: String = _daemon_token
	var handshake_to_clean: String = _daemon_handshake_fs

	if _daemon_tcp != null and not token_to_send.is_empty():
		_daemon_tcp.poll()
		if _daemon_tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			var msg: PackedByteArray = (
				JSON.stringify({"cmd": "shutdown", "token": token_to_send}) + "\n"
			).to_utf8_buffer()
			var deadline: int = Time.get_ticks_msec() + 250
			if _tcp_send_all_locked(msg, deadline):
				_tcp_read_line_locked(deadline)

	_disconnect_tcp_locked()

	if pid_to_stop > 0:
		var wait_deadline: int = Time.get_ticks_msec() + DAEMON_SHUTDOWN_WAIT_MS
		while Time.get_ticks_msec() < wait_deadline and OS.is_process_running(pid_to_stop):
			OS.delay_msec(15)
		if OS.is_process_running(pid_to_stop):
			OS.kill(pid_to_stop)

	if not handshake_to_clean.is_empty():
		_cleanup_temp_file(handshake_to_clean)

	_reset_daemon_state_locked()


static func _reset_daemon_state_locked() -> void:
	_disconnect_tcp_locked()
	_daemon_pid = -1
	_daemon_port = -1
	_daemon_token = ""
	_daemon_python = ""
	_daemon_handshake_fs = ""
	_daemon_alive_hint = false
	_daemon_rx_leftover = PackedByteArray()


# --- Utilitários ---


static func _next_temp_fs_path(prefix: String, suffix: String) -> String:
	_temp_counter_mutex.lock()
	_temp_counter += 1
	var seq: int = _temp_counter
	_temp_counter_mutex.unlock()
	var user_path: String = "user://%s%d_%d_%d%s" % [
		prefix,
		Time.get_ticks_usec(),
		OS.get_thread_caller_id(),
		seq,
		suffix,
	]
	return ProjectSettings.globalize_path(user_path)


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
	if not fs_path.is_empty() and FileAccess.file_exists(fs_path):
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
