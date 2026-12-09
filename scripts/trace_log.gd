extends RefCounted
## Append-only breadcrumb log. A native crash still leaves the last line on disk.

const PATH := "user://luminavials.log"
const MAX_BYTES := 262144


static func line(msg: String) -> void:
	var text := "%d %s" % [Time.get_ticks_msec(), msg]
	print("LUMINA ", text)
	var mode := FileAccess.WRITE
	if FileAccess.file_exists(PATH):
		var probe := FileAccess.open(PATH, FileAccess.READ)
		if probe != null and probe.get_length() < MAX_BYTES:
			mode = FileAccess.READ_WRITE
		if probe != null:
			probe.close()
	var handle := FileAccess.open(PATH, mode)
	if handle == null:
		push_warning("LUMINA log open failed: %s" % error_string(FileAccess.get_open_error()))
		return
	handle.seek_end()
	handle.store_line(text)
	handle.flush()
	handle.close()
