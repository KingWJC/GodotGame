class_name DialogueDef
extends Resource

## 一段对话：按 lines 顺序播放；trigger 匹配 Meta 事件。

@export var id: String = ""
@export var npc_id: String = ""
@export var trigger: String = "hub_visit" ## first_meet / hub_visit / death / victory / first_depart / unlock_weapon / first_boon
@export var once: bool = false ## true 则写入 dialogue_flags 后不再播
@export var lines: PackedStringArray = PackedStringArray()
@export var unlock_keepsake: String = "" ## 播完可解锁的纪念品 id
@export var choice_a_label: String = "" ## 非空则末句后出双选
@export var choice_a_flag: String = "" ## 写入 dialogue_flags / 或 ending_path=
@export var choice_b_label: String = ""
@export var choice_b_flag: String = ""
