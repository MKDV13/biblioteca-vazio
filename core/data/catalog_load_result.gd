class_name CatalogLoadResult
extends RefCounted

var ok: bool = false
var snapshot: CatalogSnapshot = null
var origin_path: String = ""
var is_sample_fallback: bool = false
var error_code: String = ""
var error_message: String = ""


static func success(
	p_snapshot: CatalogSnapshot,
	p_origin_path: String,
	p_is_sample_fallback: bool = false
) -> CatalogLoadResult:
	var result: CatalogLoadResult = CatalogLoadResult.new()
	result.ok = true
	result.snapshot = p_snapshot
	result.origin_path = p_origin_path
	result.is_sample_fallback = p_is_sample_fallback
	result.error_code = ""
	result.error_message = ""
	return result


static func failure(
	p_error_code: String,
	p_error_message: String,
	p_origin_path: String = "",
	p_is_sample_fallback: bool = false
) -> CatalogLoadResult:
	var result: CatalogLoadResult = CatalogLoadResult.new()
	result.ok = false
	result.snapshot = null
	result.origin_path = p_origin_path
	result.is_sample_fallback = p_is_sample_fallback
	result.error_code = p_error_code
	result.error_message = p_error_message
	return result