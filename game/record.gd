extends RefCounted
## Points are stored separately from the previous best time in tenths.
const PATH := "user://best-score.dat"
var best := 0
var updated := false
var write_failed := false
var path: String

func _init(file := PATH):
	path = file
	if FileAccess.file_exists(path):
		var input := FileAccess.open(path,FileAccess.READ)
		if input and input.get_length()==8:
			best = maxi(0,input.get_64())

static func format(tenths: int) -> String:
	return "%02d:%02d.%d" % [tenths/600,tenths/10%60,tenths%10]

func finish(points: int):
	updated = points>best
	if not updated and not write_failed:
		return
	best = maxi(points,best)
	write_failed = true
	var temp := path+".tmp"
	var out := FileAccess.open(temp,FileAccess.WRITE)
	if not out or not out.store_64(best):
		return
	out.close()
	write_failed = DirAccess.rename_absolute(temp,path)!=OK
