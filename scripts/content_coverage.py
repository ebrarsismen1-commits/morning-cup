#!/usr/bin/env python3
"""İçerik havuzunun pilot ya da lansman hedeflerine göre açığını gösterir.

Hedefler ve varsayımlar: docs/launch-gaps.md §2.

    python3 scripts/content_coverage.py                    # paketteki havuz, pilot hedefi
    python3 scripts/content_coverage.py --tier launch
    python3 scripts/content_coverage.py --pool yol/havuz.json

Yalnızca onaylı (approved) içerik sayılır. Konu ve aile listesi
MorningCup/Models/Interest.swift ile aynıdır; yeni konu önce orada eklenir.
"""

import argparse
import json
import math
import sys
from collections import Counter
from pathlib import Path

FAMILIES = {
    "Gündem": ["world", "economy", "business"],
    "Teknoloji ve bilim": ["technology", "ai", "science", "space"],
    "Doğa ve beden": ["nature", "environment", "health"],
    "Zihin ve gündelik hayat": ["psychology", "lifestyle", "food", "travel", "sports", "philosophy"],
    "Kültür": ["culture", "history", "arts", "books", "music", "film"],
}
TOPICS = [topic for topics in FAMILIES.values() for topic in topics]
FAMILY_OF = {topic: family for family, topics in FAMILIES.items() for topic in topics}

TIERS = {
    "pilot": {
        "days": 14,
        "development": 4 * 14 + 10,
        "interest_per_topic": 5,
        "curiosity_per_family": 4,
        "culture": 20,
        "til": 14,
        "questions": 7,
        "deep_dives": 40,
    },
    "launch": {
        "days": 30,
        "development": 5 * 30 + 20,
        "interest_per_topic": 12,
        "curiosity_per_family": 8,
        "culture": 40,
        "til": 30,
        "questions": 14,
        "deep_dives": 100,
    },
}


def row(label, have, target):
    gap = max(target - have, 0)
    mark = "tamam" if gap == 0 else f"{gap} eksik"
    return f"  {label:<28} {have:>4} / {target:<4} {mark}"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--tier", choices=TIERS, default="pilot")
    parser.add_argument("--pool", default=str(Path(__file__).resolve().parent.parent / "MorningCup/Resources/ContentPool.json"))
    args = parser.parse_args()

    pool = json.loads(Path(args.pool).read_text(encoding="utf-8"))
    target = TIERS[args.tier]
    stories = [entry["story"] for entry in pool["stories"] if entry["status"] == "approved"]
    by_kind = Counter(story["kind"] for story in stories)

    print(f"Hedef: {args.tier} ({target['days']} gün) · havuz: {args.pool}\n")
    total_gap = 0

    print("Türler")
    for label, have, goal in [
        ("Önemli gelişme", by_kind["development"], target["development"]),
        ("Kültür molası", by_kind["culture"], target["culture"]),
        ("Today I Learned", sum(1 for t in pool["todayILearned"] if t["status"] == "approved"), target["til"]),
        ("Soru kalıbı", sum(1 for q in pool["questions"] if q["status"] == "approved"), target["questions"]),
        ("Derin okuma", sum(1 for s in stories if s.get("deepDive")), target["deep_dives"]),
    ]:
        print(row(label, have, goal))
        total_gap += max(goal - have, 0)

    print("\nSana göre, konu başına")
    interest_topics = Counter(tag for s in stories if s["kind"] == "interest" for tag in s["tags"])
    for topic in TOPICS:
        print(row(topic, interest_topics[topic], target["interest_per_topic"]))
        total_gap += max(target["interest_per_topic"] - interest_topics[topic], 0)

    print("\nMerak, aile başına")
    curiosity_families = Counter(
        family
        for s in stories if s["kind"] == "curiosity"
        for family in {FAMILY_OF[tag] for tag in s["tags"] if tag in FAMILY_OF}
    )
    for family in FAMILIES:
        print(row(family, curiosity_families[family], target["curiosity_per_family"]))
        total_gap += max(target["curiosity_per_family"] - curiosity_families[family], 0)

    unknown = sorted({tag for s in stories for tag in s["tags"] if tag not in FAMILY_OF})
    if unknown:
        print(f"\nBilinmeyen etiketler: {', '.join(unknown)}")

    print(f"\nToplam açık: yaklaşık {total_gap} parça.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
