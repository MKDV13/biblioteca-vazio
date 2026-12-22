class_name AnchorMutationResult
extends RefCounted

var ok: bool = false
var error_code: String = ""
var error_message: String = ""
var anchor_id: String = ""
var snapshot: CatalogSnapshot = null


static func success(
	p_snapshot: CatalogSnapshot,
	p_anchor_id: String
) -> AnchorMutationResult:
	var result: AnchorMutationResult = AnchorMutationResult.new()
	result.ok = true
	result.error_code = ""
	result.error_message = ""
	result.anchor_id = p_anchor_id
	result.snapshot = p_snapshot
	return result


static func failure(
	p_error_code: String,
	p_error_message: String,
	p_anchor_id: String = ""
) -> AnchorMutationResult:
	var result: AnchorMutationResult = AnchorMutationResult.new()
	result.ok = false
	result.error_code = p_error_code
	result.error_message = p_error_message
	result.anchor_id = p_anchor_id
	result.snapshot = null
	return result