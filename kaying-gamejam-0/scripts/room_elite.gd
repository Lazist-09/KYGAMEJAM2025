extends Node2D

# PuzzleRoom.gd
func _ready():
	var gm = get_node_or_null("/root/GameManager")
	if gm:
		gm.set_current_node_container($Node2D)
	gm.show_notification("同志，这片区域出现了高强度思绪能量反应，我们怀疑是他们吸收了思绪碎片的能量，要千万小心！")
	
