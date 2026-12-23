extends RefCounted

## 阶段1 残破书信 API（兼容旧调用）；阶段2 全文见 letter_catalog。


const LETTER_FLAG := "letter_torn_read"
const LETTER_ID := "letter_torn"


static func title() -> String:
	return str(preload("res://scripts/story/letter_catalog.gd").by_id(LETTER_ID).get("title", "残破书信"))


static func body() -> String:
	return str(preload("res://scripts/story/letter_catalog.gd").by_id(LETTER_ID).get("body", ""))


static func is_read() -> bool:
	return Meta.has_dialogue_flag(LETTER_FLAG)


static func mark_read() -> void:
	preload("res://scripts/story/letter_catalog.gd").mark_read(LETTER_ID)
