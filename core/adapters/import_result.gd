class_name ImportResult
extends RefCounted

var ok: bool = false
var error_code: String = ""
var error_message: String = ""
var added_sources: int = 0
var updated_sources: int = 0
var added_anchors: int = 0
var skipped_items: int = 0
var warnings: Array[String] = []
var snapshot: CatalogSnapshot = null


static func success(
	p_snapshot: CatalogSnapshot,
	p_added_sources: int = 0,
	p_updated_sources: int = 0,
	p_added_anchors: int = 0,
	p_skipped_items: int = 0,
	p_warnings: Array[String] = []
) -> ImportResult:
	var result: ImportResult = ImportResult.new()
	result.ok = true
	result.error_code = ""
	result.error_message = ""
	result.added_sources = p_added_sources
	result.updated_sources = p_updated_sources
	result.added_anchors = p_added_anchors
	result.skipped_items = p_skipped_items
	result.warnings = p_warnings.duplicate()
	result.snapshot = p_snapshot
	return result


static func failure(
	p_error_code: String,
	p_error_message: String,
	p_warnings: Array[String] = []
) -> ImportResult:
	var result: ImportResult = ImportResult.new()
	result.ok = false
	result.error_code = p_error_code
	result.error_message = p_error_message
	result.added_sources = 0
	result.updated_sources = 0
	result.added_anchors = 0
	result.skipped_items = 0
	result.warnings = p_warnings.duplicate()
	result.snapshot = null
	return result


func has_changes() -> bool:
	return added_sources > 0 or updated_sources > 0 or added_anchors > 0