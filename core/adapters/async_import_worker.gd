class_name AsyncImportWorker
extends RefCounted

var _mutex: Mutex = Mutex.new()
var _task_id: int = -1
var _running: bool = false
var _cancelled: bool = false
var _finished: bool = false
var _result: ImportResult = null
var _result_snapshot: CatalogSnapshot = null
var _active_job: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		var tid: int = -1
		if _mutex != null:
			_mutex.lock()
			_cancelled = true
			tid = _task_id
			_task_id = -1
			_running = false
			_finished = false
			_mutex.unlock()
		else:
			_cancelled = true
			tid = _task_id
			_task_id = -1
		if tid >= 0:
			WorkerThreadPool.wait_for_task_completion(tid)
		_active_job.clear()
		_result = null
		_result_snapshot = null


func start_import(
	snapshot: CatalogSnapshot,
	raw_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> bool:
	if snapshot == null or raw_path.strip_edges().is_empty():
		return false
	if is_running():
		return false

	# Se houver task anterior concluída ainda não coletada, limpa antes de iniciar outra.
	var stale_tid: int = -1
	_mutex.lock()
	stale_tid = _task_id
	_mutex.unlock()
	if stale_tid >= 0:
		wait_and_cleanup()

	var safe_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var job: Dictionary = {
		"snapshot": safe_snapshot,
		"raw_path": raw_path.strip_edges(),
		"custom_title": custom_title,
		"dominant_color": dominant_color,
		"done": false,
		"cancelled": false,
		"result": null,
		"result_snapshot": null,
	}

	_mutex.lock()
	_running = true
	_cancelled = false
	_finished = false
	_result = null
	_result_snapshot = null
	_active_job = job
	_mutex.unlock()

	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_worker_task").bind(job),
		false,
		"AsyncImportWorker"
	)
	if task_id < 0:
		_mutex.lock()
		_task_id = -1
		_running = false
		_finished = false
		_active_job = {}
		_mutex.unlock()
		return false

	_mutex.lock()
	_task_id = task_id
	_mutex.unlock()
	return true


func _worker_task(job: Dictionary) -> void:
	# Executado exclusivamente em WorkerThreadPool: apenas CPU/IO puro (zero Node/SceneTree/Texture2D).
	var snap: CatalogSnapshot = job.get("snapshot", null) as CatalogSnapshot
	var raw_path: String = str(job.get("raw_path", ""))
	var custom_title: String = str(job.get("custom_title", ""))
	var dominant_color: String = str(job.get("dominant_color", ""))

	if is_cancelled():
		var cancelled_early: ImportResult = ImportResult.failure(
			"CANCELLED",
			"Importação cancelada pelo usuário."
		)
		_store_worker_outcome(job, cancelled_early, null, true)
		return

	var res: ImportResult = CatalogImporter.import_path(
		snap,
		raw_path,
		custom_title,
		dominant_color
	)

	if is_cancelled():
		var cancelled_late: ImportResult = ImportResult.failure(
			"CANCELLED",
			"Importação cancelada pelo usuário."
		)
		_store_worker_outcome(job, cancelled_late, null, true)
		return

	var out_snapshot: CatalogSnapshot = res.snapshot if (res != null and res.ok) else null
	_store_worker_outcome(job, res, out_snapshot, false)


func _store_worker_outcome(
	job: Dictionary,
	res: ImportResult,
	out_snapshot: CatalogSnapshot,
	was_cancelled: bool
) -> void:
	_mutex.lock()
	job["done"] = true
	job["cancelled"] = was_cancelled
	job["result"] = res
	job["result_snapshot"] = out_snapshot
	_result = res
	_result_snapshot = out_snapshot
	_finished = true
	_mutex.unlock()


func cancel() -> void:
	_mutex.lock()
	_cancelled = true
	_mutex.unlock()


func is_running() -> bool:
	_mutex.lock()
	var running: bool = _running
	_mutex.unlock()
	return running


func is_cancelled() -> bool:
	_mutex.lock()
	var cancelled: bool = _cancelled
	_mutex.unlock()
	return cancelled


func poll_result() -> Dictionary:
	_mutex.lock()
	var tid: int = _task_id
	var finished: bool = _finished
	_mutex.unlock()

	if tid < 0 and not finished:
		return {"done": false}

	if tid >= 0:
		if not WorkerThreadPool.is_task_completed(tid):
			return {"done": false}
		# Nunca segurar _mutex ao aguardar a conclusão da task.
		WorkerThreadPool.wait_for_task_completion(tid)

	_mutex.lock()
	var was_cancelled: bool = _cancelled or bool(_active_job.get("cancelled", false))
	var final_result: ImportResult = _result
	var final_snapshot: CatalogSnapshot = _result_snapshot
	_task_id = -1
	_running = false
	_finished = false
	_active_job = {}
	_result = null
	_result_snapshot = null
	_mutex.unlock()

	if was_cancelled:
		final_snapshot = null
		final_result = ImportResult.failure(
			"CANCELLED",
			"Importação cancelada pelo usuário."
		)

	return {
		"done": true,
		"cancelled": was_cancelled,
		"result": final_result,
		"snapshot": final_snapshot,
	}


func wait_and_cleanup() -> void:
	cancel()
	_mutex.lock()
	var tid: int = _task_id
	_mutex.unlock()

	if tid >= 0:
		WorkerThreadPool.wait_for_task_completion(tid)

	_mutex.lock()
	_task_id = -1
	_running = false
	_finished = false
	_active_job = {}
	_result = null
	_result_snapshot = null
	_mutex.unlock()
