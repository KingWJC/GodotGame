# qingji · 工程约定（Cursor）

工程根 = 本文件所在目录（E:\godot\qingji）。

## 设计真源层级
- **L0 流程/尺寸/祝福/叙事**：`doc/21-类哈迪斯重构设计定稿.md`（2026-12-14 已确认；**附录 A = v1.1**）
- **L1 战斗数值/帧数据/架构硬约束**：`doc/13-Roguelike重构方案.md`（与 L0 冲突时：流程与尺寸以 L0 为准）
- **L2 本文件 + `.cursor/rules/qingji.mdc`**：工程硬约束与测试契约
- **L3**：`doc/20`（H1~H9 提示词）、`doc/14`/`doc/15`/`doc/16`（验收与资源）
- **v1.1 大版本里程碑入口**：`doc/22-大版本迭代提示词.md`（V0~V8；一次只做一个 V）
- 没写的先问，不要自己发明数值或系统。

## 引擎与显示
- 引擎：Godot 4.7.2 + GDScript（禁止 C# / Godot 3 语法 / 未经批准引入插件）
- 命令：`$godot = 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe'`，在工程根执行
- 渲染：gl_compatibility；纹理 Nearest；不改 `project.godot` 除非任务明确要求并同步 `verify_project`
- 显示基线：逻辑 **960×540**，窗口初始 **1920×1080**（2× 整数缩放）；1 格 = **32px**

## 硬约束（不可破）
- Autoload 固定四个、顺序固定：Events → Meta → Run → Game；**不新增**。
- 所有玩法随机来自 `Run.seed` 派生的 RandomNumberGenerator；禁止全局 `randi()`/`randf()`；表现层随机不得消耗玩法 RNG；map/wave/reward/content/combat/sigil **分流水线**（见 doc/21）。
- 玩家与敌人刚体互不碰撞；伤害只走 Hitbox(Area2D) → Hurtbox(Area2D)。
- 无耐力、无负重、无跳跃；翻滚 2 充能；死亡保留徽记；**不做中途存档**。
- 换房间只换 `run.tscn` 的 RoomHost 子节点；禁止用 `change_scene` 切房间；`run_manager.gd` 源码不含 `change_scene`。
- 新增素材登记 `ASSETS_LICENSE.md`；禁止来源不明/商业拆包/Hades 素材；代码里只用 `res://` 路径。
- 2D 物理层严格按 doc/13 §10.4；不随表现改动碰撞层。

## 流程与尺寸（doc/21，代码落地前仍可能跑旧 7 层）
- 目标：2 区域 × 约 10 房有向图 + 区 Boss；大档房间（战斗大 40×24、Boss 48×30 等）。
- `Run.continue_to_next_floor()`：**保留函数名**；新语义为「沿当前节点出度字典序第 0 条边前进」（H4 落地）。迁移完成前旧测仍可能按 7 层 option 0 断言——改代码时按 doc/21 §9 迁移清单改测，**不删测试文件**。
- 目标构筑增量：冲刺攻击 + 4 Patron × 5 Boon；不改 `Damage.compute` 基础公式。

## 测试契约（迁移期）
- 保留：HUD 节点名/文本格式（HpLabel/ResolveLabel/SigilLabel/Skill0Label/Skill1Label 等）、
  RewardPicker.Card0/1/2、Run.try_cast 同步契约、player.crit_mode 的测试用途；
  hub 的 UI/WeaponRack、SkillStone、RelicTable、DepartDoor、Player 与 `_open_shop`/`_depart`。
- 地图结构断言（7 层等）：H4 起改为区域图等价/更强断言（`smoke_biome` 等）；不为过测试删/放宽断言。
- 里程碑入口：doc/21 §9.4（H1~H9）；**v1.1 起另见 doc/22（V1~V8）**；每阶段全量旧 smoke + 新测 + acceptance。

## 工作纪律
- 多文件改动先 Plan 后执行；一次一个里程碑（H1→H9 或 v1.1 的 V1→V8）；不顺手重构、不改无关数值、不删用户内容。
- 没运行过 = 没做完：必须跑相关 smoke/acceptance 并贴真实输出；失败修到 PASS。
- 每个里程碑通过后 git commit（用户要求时）；更新 log.md。
- 关卡/界面类里程碑必须人工走流程（含门/商店/暂停），不能只靠无头测试。
- 缺参数给默认值并标「占位」，写进 `data/config/*.tres` 或数据资源，不散落魔数。
- 改完用 `tests/capture_shots.tscn` 等出截图自检（非 headless）；手感/画面仍需人工验收。

## 常用验收
```powershell
$godot = 'D:\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --path . --check-only --script res://tests/verify_project.gd
& $godot --headless --path . res://tests/smoke_move.tscn
& $godot --headless --path . res://tests/smoke_combat.tscn
& $godot --headless --path . res://tests/smoke_enemies.tscn
& $godot --headless --path . res://tests/smoke_run.tscn
& $godot --headless --path . res://tests/smoke_reward.tscn
& $godot --headless --path . res://tests/smoke_boss.tscn
& $godot --headless --path . res://tests/smoke_meta.tscn
& $godot --headless --path . res://tests/smoke_assets.tscn
& $godot --headless --path . res://tests/acceptance.tscn
& $godot --headless --path . --quit-after 120
```
（H 阶段另加本阶段 `smoke_*`；全量见 doc/21。）
