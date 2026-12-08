# Normalize generated IDs in one text pass; geometry buffers are copied only once.
extends RefCounted
static func normalize(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path)
	var resources := RegEx.new()
	resources.compile('(?m)^\\[(ext_resource|sub_resource)[^\\n]*\\bid="([^"]+)"')
	var counts := {"ext_resource": 0, "sub_resource": 0}
	var ids := {}
	for match in resources.search_all(text):
		var kind := match.get_string(1)
		var previous := match.get_string(2)
		counts[kind] += 1
		ids[previous] = ("ext" if kind == "ext_resource" else "sub") + "_%03d" % counts[kind]
	var tokens := RegEx.new()
	tokens.compile('id="([^"]+)"|(ExtResource|SubResource)\\("([^"]+)"\\)| unique_id=[0-9]+')
	var pieces := PackedStringArray()
	var cursor := 0
	for token in tokens.search_all(text):
		pieces.append(text.substr(cursor, token.get_start() - cursor))
		var original := token.get_string()
		if original.begins_with(" unique_id="):
			pass
		elif token.get_string(2) != "":
			var previous := token.get_string(3)
			pieces.append('%s("%s")' % [token.get_string(2), ids.get(previous, previous)])
		else:
			var previous := token.get_string(1)
			pieces.append('id="%s"' % ids.get(previous, previous))
		cursor = token.get_end()
	pieces.append(text.substr(cursor))
	var output := FileAccess.open(path, FileAccess.WRITE)
	if output == null:
		push_error("Cannot normalize generated scene: " + path)
		return false
	output.store_string("".join(pieces))
	output.flush()
	var saved := output.get_error() == OK
	output.close()
	return saved
