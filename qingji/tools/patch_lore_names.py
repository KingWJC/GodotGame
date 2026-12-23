# -*- coding: utf-8 -*-
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

SKILLS = {
    "sk_shot": "飞棘",
    "sk_whirl": "棘环旋斩",
    "sk_thrust": "荆棘突刺",
    "sk_blink": "荒野影步",
    "sk_guard": "荆棘之盾",
    "sk_roar": "青棘战吼",
}

RELICS = {
    "relic_ember": ("深渊余烬", "深渊余烬：命中附加灼烧。"),
    "relic_rage": ("战意怒焰", "战意怒焰：获得战意时额外加成。"),
    "relic_greed": ("徽记贪婪", "岩山商路徽记：获得徽记额外加成。"),
    "relic_plume": ("荒野轻羽", "荒野轻羽：翻滚最大充能 +1。"),
    "relic_eye": ("猎手之眼", "荒野猎手：暴击率提升。"),
    "relic_echo": ("残垣回响", "青棘残垣回响：第三段轻击强化。"),
    "relic_leech": ("吸血棘", "青棘吸血棘：击杀回血。"),
    "relic_thorns": ("荆棘甲", "荆棘甲：受击反伤。"),
}


def main() -> None:
    for kid, name in SKILLS.items():
        path = ROOT / "data" / "skills" / f"{kid}.tres"
        text = path.read_text(encoding="utf-8")
        text = re.sub(r'display_name = "[^"]+"', f'display_name = "{name}"', text)
        path.write_text(text, encoding="utf-8")
    for rid, (name, desc) in RELICS.items():
        path = ROOT / "data" / "relics" / f"{rid}.tres"
        text = path.read_text(encoding="utf-8")
        text = re.sub(r'display_name = "[^"]+"', f'display_name = "{name}"', text)
        text = re.sub(r'description = "[^"]*"', f'description = "{desc}"', text)
        path.write_text(text, encoding="utf-8")
    print("lore names patched")


if __name__ == "__main__":
    main()
