#!/usr/bin/env python3
"""Uygulamadaki örnek havuzdan (ContentPool.json) Supabase başlangıç verisini üretir.

Kullanım:  python3 scripts/generate_seed.py > supabase/seed.sql

Örnek içerik belirli bir yayın gününe bağlı olmadığı için hepsi zamansız (`is_evergreen`)
olarak eklenir. Gerçek günlük içerik, yayın günüyle (`publish_on`) taslak olarak gelir ve
editör onayından geçer.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
pool = json.loads((ROOT / "MorningCup/Resources/ContentPool.json").read_text(encoding="utf-8"))


def lit(value):
    """SQL metin değişmezi; None → null."""
    if value is None:
        return "null"
    return "'" + str(value).replace("'", "''") + "'"


def jsonb(value):
    if value is None:
        return "null"
    return lit(json.dumps(value, ensure_ascii=False)) + "::jsonb"


def text_array(values):
    return "array[" + ", ".join(lit(v) for v in values) + "]::text[]"


lines = [
    "-- Bu dosya scripts/generate_seed.py ile üretilir; elle düzenleme.",
    "-- Örnek içerik: hepsi zamansız; onaylılar postgres rolüyle (insan editör yerine) onaylanır.",
    "",
]

# Mini seriler bölümlerden önce eklenir; bölümler aşağıda seriye bağlanır.
for series in pool.get("series") or []:
    lines.append(
        "insert into public.series (id, title, summary, tags, status) values ("
        + ", ".join([lit(series["id"]), lit(series["title"]), lit(series["summary"]), text_array(series["tags"]), lit("approved")])
        + ");"
    )

for entry in pool["stories"]:
    s = entry["story"]
    lines.append(
        "insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, "
        "sources, tags, reading_seconds, image_name, image_url, deep_dive, quiz, status, is_evergreen) values ("
        + ", ".join([
            lit(s["id"]), lit(s["kind"]), lit(s["title"]), lit(s["whatHappened"]), lit(s["context"]),
            lit(s["whyItMatters"]), lit(s["keyIdea"]), jsonb(s["sources"]), text_array(s["tags"]),
            str(s["readingSeconds"]), lit(s.get("imageName")), lit(s.get("imageURL")), jsonb(s.get("deepDive")), jsonb(s.get("quiz")),
            lit(entry["status"]), "true",
        ])
        + ");"
    )

for entry in pool["stories"]:
    series = entry["story"].get("series")
    if series:
        lines.append(
            f"update public.stories set series_id = {lit(series['id'])}, series_position = {series['position']} "
            f"where id = {lit(entry['story']['id'])};"
        )

lines.append("")
for entry in pool["todayILearned"]:
    t = entry["item"]
    lines.append(
        "insert into public.today_i_learned (id, title, body, source, reading_seconds, status, is_evergreen) values ("
        + ", ".join([
            lit(entry["id"]), lit(t["title"]), lit(t["text"]), jsonb(t["source"]),
            str(t["readingSeconds"]), lit(entry["status"]), "true",
        ])
        + ");"
    )

lines.append("")
for q in pool["questions"]:
    lines.append(
        "insert into public.question_templates (id, prompt, detail, reading_seconds, status) values ("
        + ", ".join([lit(q["id"]), lit(q["prompt"]), lit(q.get("detail")), str(q["readingSeconds"]), lit(q["status"])])
        + ");"
    )

print("\n".join(lines))
