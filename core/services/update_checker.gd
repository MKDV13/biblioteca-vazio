class_name UpdateChecker
extends RefCounted

const GITHUB_API_URL: String = "https://api.github.com/repos/MKDV13/biblioteca-vazio/releases/latest"
const CURRENT_VERSION_FALLBACK: String = "0.1.0"
const RELEASES_URL_PREFIX: String = "https://github.com/MKDV13/biblioteca-vazio/releases/"


static func get_current_version() -> String:
	var configured_value: Variant = ProjectSettings.get_setting("application/config/version", "")
	var configured_version: String = str(configured_value).strip_edges()
	return configured_version if not configured_version.is_empty() else CURRENT_VERSION_FALLBACK


static func parse_semver(version_str: String) -> Dictionary:
	var invalid_result: Dictionary = {
		"major": 0,
		"minor": 0,
		"patch": 0,
		"prerelease": [],
		"valid": false,
	}
	var clean_version: String = version_str.strip_edges()
	var semver_regex: RegEx = RegEx.new()
	if semver_regex.compile(
		"^[vV]?(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)"
		+ "(?:-([0-9A-Za-z-]+(?:\\.[0-9A-Za-z-]+)*))?"
		+ "(?:\\+[0-9A-Za-z-]+(?:\\.[0-9A-Za-z-]+)*)?$"
	) != OK:
		return invalid_result
	var match: RegExMatch = semver_regex.search(clean_version)
	if match == null:
		return invalid_result

	var major_text: String = match.get_string(1)
	var minor_text: String = match.get_string(2)
	var patch_text: String = match.get_string(3)
	if major_text.length() > 18 or minor_text.length() > 18 or patch_text.length() > 18:
		return invalid_result

	var prerelease: Array[String] = []
	var prerelease_text: String = match.get_string(4)
	if not prerelease_text.is_empty():
		for identifier: String in prerelease_text.split("."):
			if _is_numeric_identifier(identifier) and identifier.length() > 1 and identifier.begins_with("0"):
				return invalid_result
			prerelease.append(identifier)

	return {
		"major": int(major_text),
		"minor": int(minor_text),
		"patch": int(patch_text),
		"prerelease": prerelease,
		"valid": true,
	}


static func compare_semver(a: String, b: String) -> int:
	var parsed_a: Dictionary = parse_semver(a)
	var parsed_b: Dictionary = parse_semver(b)
	if not bool(parsed_a["valid"]) or not bool(parsed_b["valid"]):
		return 0

	for component: String in ["major", "minor", "patch"]:
		var value_a: int = int(parsed_a[component])
		var value_b: int = int(parsed_b[component])
		if value_a < value_b:
			return -1
		if value_a > value_b:
			return 1

	var prerelease_a: Array = parsed_a["prerelease"] as Array
	var prerelease_b: Array = parsed_b["prerelease"] as Array
	if prerelease_a.is_empty() and prerelease_b.is_empty():
		return 0
	if prerelease_a.is_empty():
		return 1
	if prerelease_b.is_empty():
		return -1

	var shared_size: int = mini(prerelease_a.size(), prerelease_b.size())
	for index: int in range(shared_size):
		var identifier_a: String = str(prerelease_a[index])
		var identifier_b: String = str(prerelease_b[index])
		var numeric_a: bool = _is_numeric_identifier(identifier_a)
		var numeric_b: bool = _is_numeric_identifier(identifier_b)
		if numeric_a and numeric_b:
			if identifier_a.length() < identifier_b.length():
				return -1
			if identifier_a.length() > identifier_b.length():
				return 1
			if identifier_a < identifier_b:
				return -1
			if identifier_a > identifier_b:
				return 1
		elif numeric_a != numeric_b:
			return -1 if numeric_a else 1
		else:
			if identifier_a < identifier_b:
				return -1
			if identifier_a > identifier_b:
				return 1

	if prerelease_a.size() < prerelease_b.size():
		return -1
	if prerelease_a.size() > prerelease_b.size():
		return 1
	return 0


static func is_update_available(current_version: String, latest_tag: String) -> bool:
	var current: Dictionary = parse_semver(current_version)
	var latest: Dictionary = parse_semver(latest_tag)
	return bool(current["valid"]) and bool(latest["valid"]) and compare_semver(current_version, latest_tag) < 0


static func parse_github_release_payload(json_text: String) -> Dictionary:
	var result: Dictionary = {
		"tag_name": "",
		"html_url": "",
		"name": "",
		"valid": false,
	}
	var parser: JSON = JSON.new()
	if parser.parse(json_text) != OK or not (parser.data is Dictionary):
		return result

	var payload: Dictionary = parser.data as Dictionary
	var tag_value: Variant = payload.get("tag_name", null)
	var url_value: Variant = payload.get("html_url", null)
	var name_value: Variant = payload.get("name", null)
	if not (tag_value is String) or not (url_value is String):
		return result

	var tag_name: String = (tag_value as String).strip_edges()
	var html_url: String = (url_value as String).strip_edges()
	if tag_name.is_empty() or html_url.is_empty() or not bool(parse_semver(tag_name)["valid"]):
		return result
	if not html_url.begins_with(RELEASES_URL_PREFIX):
		return result
	if name_value != null and not (name_value is String):
		return result

	result["tag_name"] = tag_name
	result["html_url"] = html_url
	result["name"] = tag_name if name_value == null else str(name_value)
	result["valid"] = true
	return result


static func _is_numeric_identifier(identifier: String) -> bool:
	if identifier.is_empty():
		return false
	for index: int in range(identifier.length()):
		var character_code: int = identifier.unicode_at(index)
		if character_code < 48 or character_code > 57:
			return false
	return true
