extends Node

## 启动器：在 root 挂常驻驱动后再切 hub，避免 change_scene 卸掉自身。


func _ready() -> void:
	var driver := Node.new()
	driver.name = "ExportSmokeDriver"
	driver.set_script(load("res://tests/export_smoke_driver.gd"))
	get_tree().root.add_child.call_deferred(driver)
	queue_free()
