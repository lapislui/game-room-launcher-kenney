class_name CrashReport
extends RefCounted
## If the game stopped without closing properly last time, writes down what
## happened: your PC, the settings that matter, and the end of the log. It stays
## on your PC (user://reports); nothing is ever sent. Names, keys and tokens are
## taken out first (clean).
## How it knows: a small file is there while the game runs, and goes when it closes.

const LAST_LINES := 160
const KEEP := 10  # reports; the oldest go

var folder: String
var logs := "user://logs"
var secrets: Array[String] = []  # never to appear in a report, whatever happens


func _init(in_folder := "user://") -> void:
	folder = in_folder


func mark_path() -> String:
	return folder.path_join("running.json")


func reports_path() -> String:
	return folder.path_join("reports")


## Call once as the game starts. Returns the path of a new report if it
## stopped badly last time, or "".
func begin(about: Dictionary) -> String:
	var report := ""
	if FileAccess.file_exists(mark_path()):
		var last: Variant = JSON.parse_string(FileAccess.get_file_as_string(mark_path()))
		report = write("The game stopped without closing properly.", last if last is Dictionary else {}, _last_log())
	update(about)
	return report


## What the report would say about the run going on now (graphics, planet...).
func update(about: Dictionary) -> void:
	var file := FileAccess.open(mark_path(), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(about))


## Closed properly.
func end() -> void:
	if FileAccess.file_exists(mark_path()):
		DirAccess.remove_absolute(mark_path())


## A report of the run going on now, for something odd that didn't stop it.
func write_now(about: Dictionary) -> String:
	return write("Saved from Settings while the game was running.", about, logs.path_join("godot.log"))


func write(why: String, about: Dictionary, log_path: String) -> String:
	DirAccess.make_dir_recursive_absolute(reports_path())
	var lines: PackedStringArray = [why, "", "Written: %s" % Time.get_datetime_string_from_system(false, true)]
	lines.append("Godot: %s" % Engine.get_version_info()["string"])
	lines.append("System: %s %s" % [OS.get_name(), OS.get_version()])
	lines.append("Processor: %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()])
	lines.append("Memory: %.1f GB" % (float(OS.get_memory_info()["physical"]) / 1073741824.0))
	lines.append("Graphics: %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	for key: String in about:
		lines.append("%s: %s" % [key, about[key]])
	lines.append("")
	lines.append("--- the end of the log")
	if FileAccess.file_exists(log_path):
		var all := FileAccess.get_file_as_string(log_path).strip_edges().split("\n")
		lines.append_array(all.slice(maxi(0, all.size() - LAST_LINES)))
	else:
		lines.append("(no log was kept)")
	var path := reports_path().path_join("report_%s.txt" % Time.get_datetime_string_from_system().replace(":", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("CrashReport: couldn't write %s." % path)
		return ""
	file.store_string(clean("\n".join(lines)) + "\n")
	file.close()
	_tidy()
	return path


## Takes out your name, keys, tokens and mail addresses.
func clean(text: String) -> String:
	for secret in secrets:
		if secret.length() >= 4:
			text = text.replace(secret, "[removed]")
	for home: String in [OS.get_environment("USERPROFILE"), OS.get_environment("HOME")]:
		if home.length() > 3:
			text = text.replace(home, "~").replace(home.replace("\\", "/"), "~")
	for rule: Array in [
			["(?i)([A-Z]:[\\\\/]+Users[\\\\/]+|/home/|/Users/)[^\\\\/\\s\"']+", "$1[you]"],
			["(?i)(authorization[\"']?\\s*[:=]).*", "$1 [removed]"],
			["(?i)(bearer\\s+|(?:token|password|api_?key|secret)[\"']?\\s*[:=]\\s*[\"']?)[^\\s\"',&]+", "$1[removed]"],
			["[\\w.+-]+@[\\w-]+\\.[\\w.-]+", "[mail]"],
			["\\b[A-Za-z0-9_-]{32,}\\b", "[removed]"]]:
		text = RegEx.create_from_string(rule[0]).sub(text, rule[1], true)
	return text


## The log of the run before this one: Godot puts it aside, dated, at the start.
func _last_log() -> String:
	var best := ""
	var newest := 0
	for file in DirAccess.get_files_at(logs):
		var path := logs.path_join(file)
		if file != "godot.log" and file.get_extension() == "log" and FileAccess.get_modified_time(path) >= newest:
			newest = FileAccess.get_modified_time(path)
			best = path
	return best


func _tidy() -> void:
	var all: Array[String] = []
	for file in DirAccess.get_files_at(reports_path()):
		if file.begins_with("report_") and file.ends_with(".txt"):
			all.append(file)
	all.sort()
	while all.size() > KEEP:
		DirAccess.remove_absolute(reports_path().path_join(all.pop_front()))
