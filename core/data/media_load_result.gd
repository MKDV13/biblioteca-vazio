class_name MediaLoadResult
extends RefCounted

var ok: bool = false
var kind: String = "missing"
var resolved_path: String = ""
var text_content: String = ""
var image: Image = null
var error_code: String = ""
var error_message: String = ""


static func success_image(p_resolved_path: String, p_image: Image) -> MediaLoadResult:
	var result: MediaLoadResult = MediaLoadResult.new()
	result.ok = true
	result.kind = "image"
	result.resolved_path = p_resolved_path
	result.text_content = ""
	result.image = p_image
	result.error_code = ""
	result.error_message = ""
	return result


static func success_text(p_resolved_path: String, p_text_content: String) -> MediaLoadResult:
	var result: MediaLoadResult = MediaLoadResult.new()
	result.ok = true
	result.kind = "text"
	result.resolved_path = p_resolved_path
	result.text_content = p_text_content
	result.image = null
	result.error_code = ""
	result.error_message = ""
	return result


static func failure(
	p_kind: String,
	p_error_code: String,
	p_error_message: String,
	p_resolved_path: String = ""
) -> MediaLoadResult:
	var result: MediaLoadResult = MediaLoadResult.new()
	result.ok = false
	result.kind = p_kind
	result.resolved_path = p_resolved_path
	result.text_content = ""
	result.image = null
	result.error_code = p_error_code
	result.error_message = p_error_message
	return result