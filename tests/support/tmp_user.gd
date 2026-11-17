# File: res://tests/support/tmp_user.gd
# Throwaway files for tests, OUTSIDE user:// (the owner's game folder when a test is run without tools/gdtest.sh).
#   const TmpUser: Script = preload("res://tests/support/tmp_user.gd")
#   var path: String = TmpUser.file("settings.cfg")     # <system temp>/fptu_tests/<pid>/settings.cfg (the folder is made)
#   var dir: String = TmpUser.dir("sfx")                # <system temp>/fptu_tests/<pid>/sfx/ (made, with the trailing slash)
#   TmpUser.cleanup()                                   # removes this process's whole folder; call it on every exit path
# The paths are absolute OS paths: ConfigFile, FileAccess and DirAccess take them like user:// paths.
extends RefCounted


static func root_dir() -> String:
	return OS.get_temp_dir().path_join("fptu_tests").path_join(str(OS.get_process_id()))


static func file(name: String) -> String:
	DirAccess.make_dir_recursive_absolute(root_dir())
	return root_dir().path_join(name)


static func dir(name: String) -> String:
	var d: String = root_dir().path_join(name)
	DirAccess.make_dir_recursive_absolute(d)
	return d + "/"


static func cleanup() -> void:
	_remove_tree(root_dir())


static func _remove_tree(path: String) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	for sub: String in d.get_directories():
		_remove_tree(path.path_join(sub))
	for f: String in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(path)
