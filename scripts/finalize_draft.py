#!/usr/bin/env python3
"""Claude'un sohbette hazırladığı taslak dosyasını içe aktarmaya hazırlar ve denetler.

    python3 scripts/finalize_draft.py scripts/drafts/2026-12-11-en.json [daha fazla dosya]

Dosya biçimi editör panelinin "Taslak içe aktar" düğmesininkiyle aynıdır:
    {"language", "stories", "today_i_learned", "question_templates", "notes"}

Betik dosyayı yerinde düzeltir:
- her satıra dosyanın dilini yazar, sistem alanlarını (status, approved_*, *_at, ai_drafted) siler,
- reading_seconds'ı onaylı havuza göre dakikada ~75 kelimeden hesaplar (quality.word_count, 5'e yuvarlanır),
- eksik is_evergreen / publish_on / show_until alanlarını varsayılanla doldurur.

Sonra denetler: Türkçe dışındaki dillerde kimlik "-<dil>" ile bitmeli, quality.py hiçbir uyarı ya da
engel vermemeli, quiz biçimi `stories_quiz_shape` ile uyumlu olmalı, kimlikler tekrar etmemeli.
Çıkış kodu 0: hepsi temiz, 1: en az bir dosyada sorun var.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import quality  # noqa: E402

SYSTEM_FIELDS = ["status", "approved_by", "approved_at", "created_at", "updated_at", "ai_drafted"]
STORY_TEXT = ["title", "what_happened", "context", "why_it_matters", "key_idea"]
WORDS_PER_MINUTE = 75


def seconds(words, lowest):
    return max(lowest, min(quality.READING_SECONDS[1], int(round(words / WORDS_PER_MINUTE * 60 / 5)) * 5))


def quiz_problems(quiz):
    if not quiz:
        return []
    options = quiz.get("options") or []
    if not (quiz.get("question") and 2 <= len(options) <= 4 and all(isinstance(o, str) and o.strip() for o in options)):
        return [(quality.BLOCKING, "quiz: soru ve 2–4 seçenek gerekli")]
    if not (isinstance(quiz.get("answerIndex"), int) and 0 <= quiz["answerIndex"] < len(options)):
        return [(quality.BLOCKING, "quiz: answerIndex seçeneklerin dışında")]
    return []


def finalize(path):
    doc = json.loads(Path(path).read_text(encoding="utf-8"))
    language = doc.get("language")
    if language not in quality.LANGUAGES:
        print(f"{path}: bilinmeyen dil {language!r}")
        return False

    for story in doc.get("stories", []):
        for field in SYSTEM_FIELDS:
            story.pop(field, None)
        story["language"] = language
        for field in STORY_TEXT:
            if story.get(field):
                story[field] = story[field].strip()
        words = sum(quality.word_count(story.get(field) or "") for field in STORY_TEXT)
        story["reading_seconds"] = seconds(words, 30)
        story.setdefault("is_evergreen", True)
        story.setdefault("publish_on", None)
        story.setdefault("show_until", None)
    for til in doc.get("today_i_learned", []):
        for field in SYSTEM_FIELDS:
            til.pop(field, None)
        til["language"] = language
        til.setdefault("is_evergreen", True)
        til.setdefault("publish_on", None)
        til["reading_seconds"] = seconds(quality.word_count(til.get("body", "")), 15)
    for question in doc.get("question_templates", []):
        for field in SYSTEM_FIELDS:
            question.pop(field, None)
        question["language"] = language
        question.setdefault("reading_seconds", 40)

    clean = True
    ids = []
    tables = [
        ("stories", lambda r: quality.check_story(r) + quiz_problems(r.get("quiz"))),
        ("today_i_learned", quality.check_til),
        ("question_templates", lambda r: [] if (r.get("prompt") or "").strip() and (r.get("detail") or "").strip()
         else [(quality.BLOCKING, "prompt ya da detail boş")]),
    ]
    for table, check in tables:
        for row in doc.get(table, []):
            ids.append(row["id"])
            if language != "tr" and not row["id"].endswith(f"-{language}"):
                print(f"  KİMLİK {row['id']}: '-{language}' ile bitmeli")
                clean = False
            for severity, message in check(row):
                print(f"  {severity.upper()} {row['id']}: {message}")
                clean = False
    duplicates = sorted({i for i in ids if ids.count(i) > 1})
    if duplicates:
        print(f"  TEKRAR KİMLİK: {', '.join(duplicates)}")
        clean = False

    Path(path).write_text(json.dumps(doc, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    counts = (len(doc.get("stories", [])), len(doc.get("today_i_learned", [])), len(doc.get("question_templates", [])))
    print(f"{path}: {counts[0]} story, {counts[1]} TIL, {counts[2]} soru — {'TEMİZ' if clean else 'SORUNLU'}")
    return clean


def main(paths):
    if not paths:
        print(__doc__)
        return 2
    results = [finalize(path) for path in paths]
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
