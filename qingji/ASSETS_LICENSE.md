Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | 角色/敌人/音效/挥砍与爆炸特效
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | 地块(ruins_atlas)与技能特效帧
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | Backgrounds/Tilesets/TilesetFloor.png → assets/art/tiles/tileset_floor.png（地面变体源）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | Backgrounds/Tilesets/TilesetRelief.png → assets/art/tiles/tileset_relief.png（墙源）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | Items/Object CrateEmpty/Pot/Skull/Scroll → assets/art/decor/*.png（房间装饰）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | Items Treasure/Object → assets/art/ui/icon_*.png（HUD/卡片图标）
Fusion Pixel Font 12px proportional zh_hans | TakWolf | OFL 1.1 | 2026-12-14 | assets/fonts/fusion_pixel_12_zh_hans.woff2 + OFL.txt（中文 UI）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Particle/Spark.png → assets/art/fx/hit_spark.png（命中火花）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Magic/Circle/SpriteSheetSpark.png → assets/art/fx/hit_spark_sheet.png（火花备用）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Attack/CircularSlash → assets/art/fx/skill_circular.png（旋斩/战吼环）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Smoke/Smoke → assets/art/fx/skill_smoke.png（影步/尘土）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Elemental/Plant → assets/art/fx/skill_plant.png（荆棘刺）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Projectile/PlantSpike.png → assets/art/fx/skill_plant_spike.png（飞棘备用）
Project | qingji | CC0 | 2026-12-14 | assets/art/ui/icon_relic_*.png / icon_weapon_*.png（遗物/武器自制像素图标）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Environment Fog/Raylight → assets/art/fx/env/（雾/光柱）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | FX/Particle Leaf/Snow/Fire/Spark/RockGray → assets/art/fx/ambient/（飘落/火星）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | TilesetFloorDetail/ReliefDetail/FloorB → assets/art/tiles/（细节源，C8 备用）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | Items Object/Treasure → assets/art/props/（门/水洼/宝箱等道具）
Project | qingji | CC0 | 2026-12-14 | scripts/combat/attack_warn.gd 程序几何圈/瞄准线/蓄光（无新贴图）
Project | qingji | CC0 | 2026-12-14 | assets/art/tiles/ruins_atlas.png / pillar_block.png（房间地砖/墙/柱程序像素）

## H1 候选包（未导入 res://assets，仅 _assets_src 探针）

> 完整来源/下载/许可备份见 `doc/asset_sources.md` 与 `_assets_src/LICENSES/`。下列包**尚未**进入正式场景；H2 选用后再逐文件上表。

Kenney Tiny Dungeon | Kenney | CC0 | 2026-12-14 | `_assets_src/kenney/tiny-dungeon/`（候选；未进游戏）
Kenney Roguelike/RPG Pack | Kenney | CC0 | 2026-12-14 | `_assets_src/kenney/roguelike-rpg-pack/`（候选；未进游戏）
Kenney Tiny Town / Fantasy UI Borders / Impact·RPG·Interface Sounds | Kenney | CC0 | 2026-12-14 | `_assets_src/kenney/*`（备选 UI/音频；未进游戏）
Buch Dungeon tileset | Buch | CC0 | 2026-12-14 | `_assets_src/buch/dungeon_tiles*.png`（候选；未进游戏）
0x72 DungeonTileset II v1.7 | 0x72 | CC0 | 2026-12-14 | **未下载**（itch 需人工；见 asset_sources「需人工」）
Ninja Adventure（未用图集探针拷贝） | Pixel-Boy | CC0 | 2026-12-14 | `_assets_src/ninja/Tilesets/*` Nature/Temple/Abandoned/Dungeon 等（候选；未进游戏）

## H2 正式导入（房间 TileSet v2）

Kenney Tiny Dungeon | Kenney | CC0 | 2026-12-14 | 地面 base / 墙顶墙面角边 / 门柱火盆等 → `assets/art/tiles/thorn_atlas_v2.png`（`tools/build_tileset_v2.gd` 合成）
Ninja Adventure TilesetFloor/Relief | Pixel-Boy | CC0 | 2026-12-14 | 地面变体源与墙补充 → 同上图集；TileSet `data/tilesets/thorn_v2.tres`

## H5 区1 内容（复用已登记素材 + 特征色）

Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | 复用 `bandit/archer/shield_frames` + 特征色区分棘刺犬/投矛民兵/棘铠队长（无新角色图）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | `assets/art/decor/pot.png` `crate.png` → 可破坏陶罐/木箱；`pillar_block.png` → Boss 可破坏柱/碎柱
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | `scroll_fire.png` → 火盆机关；`skill_plant_spike.png` → 投矛投射物
Project | qingji | CC0 | 2026-12-14 | 机关预警复用 `attack_warn.gd` 程序几何（无新贴图）

## H6 区2 寒霜冰窖

Ninja Adventure / Project | Pixel-Boy + qingji | CC0 | 2026-12-14 | `assets/art/tiles/frost_atlas_v2.png` + `data/tilesets/frost_v2.tres`（冷色重绘图集，非区1滤镜）
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | 复用 servant/archer/bandit/lancer/boss_frames + 特征色 → 冰奴/霜弓/裂冰傀/冰棱骑士/深窖守望者
Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | `scroll_ice.png` / 雪粒子 → 落冰预警与冰面视觉
Ninja Adventure Musics | Pixel-Boy | CC0 | 2026-12-14 | `40 - Crypt.ogg` → `assets/audio/bgm/crypt.ogg`（区2战斗，loop）
Ninja Adventure Musics | Pixel-Boy | CC0 | 2026-12-14 | `29 - Lament.ogg` → `assets/audio/bgm/lament.ogg`（区2商店/事件，loop）
Ninja Adventure Musics | Pixel-Boy | CC0 | 2026-12-14 | `24 - Final Area.ogg` → `assets/audio/bgm/final_area.ogg`（区2 Boss，loop）
Ninja Adventure Musics | Pixel-Boy | CC0 | 2026-12-14 | `28 - Tension.ogg` → `assets/audio/bgm/tension.ogg`（区1 Boss，loop）
Project | qingji | CC0 | 2026-12-14 | 冰面滑行区 / 落冰机关程序几何（`ice_slip_zone.gd` / `hazard_falling_ice.gd`）

## H7 祝福 UI 图标（复用已登记 CC0）

Ninja Adventure | Pixel-Boy | CC0 | 2026-12-14 | 复用 `skill_plant` / `scroll_ice` / `pillar_block` / `icon_*` 作为 Patron/Boon 图标（无新图）

## v3.0 美术呈现（刀光/祝福 FX / UI 边框）

Ninja Adventure FX/Slash | Pixel-Boy | CC0 | 2026-12-15 | `slash_01/02/03.png` `slash_arc.png` `slash_multi.png` `slash_circular_sheet.png` → 轻击三段/重击/冲刺斩刀光
Ninja Adventure FX/Elemental+Magic | Pixel-Boy | CC0 | 2026-12-15 | `assets/art/fx/boon/*`（霜/棘/岩/烬/野/蓄力光环）祝福·遗物触发脉冲
Ninja Adventure FX/Smoke | Pixel-Boy | CC0 | 2026-12-15 | `dash_smoke_sheet.png` / `dash_smoke_circular.png` → 冲刺斩烟尘
Kenney Fantasy UI Borders | Kenney | CC0 | 2026-12-15 | `panel_border.png` `panel_border_gold.png` → UI 面板九宫格边框

## H8 叙事肖像 / 残信

Ninja Adventure Actors（裁切半身） | Pixel-Boy | CC0 | 2026-12-15 | `assets/art/portraits/npc_friend.png` `npc_smith.png` `npc_boon.png` → 营地三 NPC 半身像
Ninja Adventure Items | Pixel-Boy | CC0 | 2026-12-15 | `assets/art/decor/scroll.png` → 残破书信 UI 图标
Project | qingji | CC0 | 2026-12-15 | `npc_rock/light/rival/wanderer.png` 程序像素半身像（阶段2/3 NPC 去复用）

## 设定向美术（武器/宝箱）

Project | qingji | CC0 | 2026-12-15 | `icon_weapon_sword/dagger/axe.png` 程序像素重绘（青棘/荒野/岩山）
Project | qingji | CC0 | 2026-12-15 | `icon_weapon_spear.png` 青棘投矛图标（v1.1 V1）
Project | qingji | CC0 | 2026-12-15 | `chest_thorn.png` / `chest_frost.png` 区感宝箱单帧


