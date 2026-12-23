# BGM 清单（H9）

淡入淡出：**0.2s**（`AudioManager.FADE_SEC`）。总线：Music → Master。无头静音。循环：OggVorbis.loop = true（整曲循环；包内无独立 loop 点标记）。

| Key | 场景 | 文件 | 源曲（Ninja Adventure · Pixel-Boy · CC0） |
| --- | --- | --- | --- |
| hub | 营地/标题后 | `hub.ogg` | 33 - Calm Village |
| r1_combat | 区1 普通战斗 | `temple.ogg` | 12 - Temple |
| r1_elite | 区1 精英 | `dark_castle.ogg` | 10 - Dark Castle |
| r1_boss | 区1 Boss | `tension.ogg` | 28 - Tension |
| r1_shop | 区1 商店/事件/宝箱 | `ruins.ogg` | 30 - Ruins |
| r2_combat / r2_elite | 区2 战斗/精英 | `crypt.ogg` | 40 - Crypt |
| r2_boss | 区2 Boss | `final_area.ogg` | 24 - Final Area |
| r2_shop | 区2 商店/事件 | `lament.ogg` | 29 - Lament |
| fallback | 未匹配 | `fight.ogg` | 17 - Fight |

代码入口：`AudioManager.BGM` / `cue_bgm_key`；房间切换：`Run._cue_room_bgm`。
