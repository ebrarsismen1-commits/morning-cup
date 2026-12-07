"""İçerik kalite kontrolü. Uygulamadaki `ContentQuality.swift` ile aynı kurallar.

- blocking: okura gösterilmemesi gereken eksik ya da bozuk içerik; taslak eklenmez, uygulama seçmez.
- warning: editörün bakması gereken ama yayını engellemeyen durumlar.

Satırlar uygulama biçiminde (camelCase: whatHappened) ya da veritabanı biçiminde (snake_case:
what_happened) olabilir.
"""
import re
import unicodedata
from urllib.parse import urlparse

# MorningCup/Models/Interest.swift ile aynı liste ve sıra; yeni konu önce orada eklenir.
TAG_LIST = [
    "world", "economy", "business",
    "technology", "ai", "science", "space",
    "nature", "environment", "health",
    "psychology", "lifestyle", "food", "travel", "sports", "philosophy",
    "culture", "history", "arts", "books", "music", "film",
]
TAGS = set(TAG_LIST)
MAX_TITLE = 90
MAX_SECTION = 600
MAX_KEY_IDEA = 160
READING_SECONDS = (15, 600)
WORDS_PER_MINUTE = (40.0, 250.0)

# Okurların "Diğer" ile yazdığı konular için hazırlanan yazının ek etiketi: custom:<anahtar>.
# Anahtar uygulamadaki `CustomInterest.key` ile aynı kuralla üretilir; ikisi birlikte değiştirilir.
CUSTOM_TAG_PREFIX = "custom:"


def custom_interest_key(text):
    """"Satranç " -> "satranc", "Formula 1" -> "formula-1": büyük/küçük harf ve aksan farkı gözetilmez."""
    lowered = text.replace("İ", "i").lower().replace("ı", "i")
    folded = "".join(c for c in unicodedata.normalize("NFKD", lowered) if not unicodedata.combining(c))
    words = re.split(r"[^\w]|_", folded)
    return "-".join(w for w in words if w)


def custom_interest_tag(text):
    return CUSTOM_TAG_PREFIX + custom_interest_key(text)


def is_custom_tag(tag):
    return tag.startswith(CUSTOM_TAG_PREFIX) and len(tag) > len(CUSTOM_TAG_PREFIX)


# İçerik dilleri: supabase `public.content_language` ve uygulamadaki `AppLocale.contentLanguages` ile aynı.
LANGUAGES = {
    "tr": "Türkçe", "en": "İngilizce", "de": "Almanca", "fr": "Fransızca", "es": "İspanyolca",
    "it": "İtalyanca", "pt": "Brezilya Portekizcesi", "nl": "Felemenkçe", "ar": "Arapça", "ja": "Japonca",
}

# Japonca ve Çincede kelimeler boşlukla ayrılmaz: bu karakterlerde iki karakter bir kelime sayılır.
# Aynı kural ContentQuality.swift ve tools/editor/index.html içinde.
CJK = re.compile(r"[\u3040-\u30ff\u3400-\u9fff\uf900-\ufaff]")


def word_count(text):
    cjk = len(CJK.findall(text))
    return len(CJK.sub(" ", text).split()) + cjk // 2

BLOCKING = "blocking"
WARNING = "warning"


def _field(row, camel, snake):
    return row.get(camel, row.get(snake)) or ""


def _sentence_count(text):
    """Cümle sonu: noktalama, boşluk ve büyük harf. "1.5 derece" gibi sayılar cümle saymaz."""
    if not text.strip():
        return 0
    return len(re.findall(r"[.!?…]+\s+[A-ZÇĞİÖŞÜ]", text)) + 1


def _check_sources(sources):
    findings = []
    seen = set()
    for source in sources:
        url = (source.get("url") or "").strip()
        scheme = urlparse(url).scheme.lower()
        if scheme == "http":
            findings.append((WARNING, f"Kaynak https değil: {url}"))
        elif scheme != "https" or not urlparse(url).netloc:
            findings.append((BLOCKING, f"Kaynak bağlantısı geçersiz: {url}"))
        if not (source.get("title") or "").strip():
            findings.append((WARNING, f"Kaynak başlığı boş: {url}"))
        if url.lower() in seen:
            findings.append((WARNING, f"Aynı kaynak iki kez: {url}"))
        seen.add(url.lower())
    return findings


def check_story(row):
    """Bir story için (önem, mesaj) listesi döner."""
    findings = []
    sections = [
        ("Başlık", _field(row, "title", "title")),
        ("Ne oldu?", _field(row, "whatHappened", "what_happened")),
        ("Bağlam", _field(row, "context", "context")),
        ("Neden önemli?", _field(row, "whyItMatters", "why_it_matters")),
        ("Akılda kalsın", _field(row, "keyIdea", "key_idea")),
    ]
    for name, text in sections:
        if not text.strip():
            findings.append((BLOCKING, f"{name} boş"))

    sources = row.get("sources") or []
    if not sources:
        findings.append((BLOCKING, "Kaynak yok"))
    findings += _check_sources(sources)

    tags = row.get("tags") or []
    if not tags:
        findings.append((BLOCKING, "Etiket yok"))
    seconds = row.get("readingSeconds", row.get("reading_seconds")) or 0
    if not READING_SECONDS[0] <= seconds <= READING_SECONDS[1]:
        findings.append((BLOCKING, f"Okuma süresi {seconds} sn; {READING_SECONDS[0]}–{READING_SECONDS[1]} arası olmalı"))

    title = sections[0][1]
    if len(title) > MAX_TITLE:
        findings.append((WARNING, f"Başlık {len(title)} karakter; en çok {MAX_TITLE}"))
    for name, text in sections[1:4]:
        if len(text) > MAX_SECTION:
            findings.append((WARNING, f"{name} {len(text)} karakter; en çok {MAX_SECTION}"))
    key_idea = sections[4][1]
    if len(key_idea) > MAX_KEY_IDEA:
        findings.append((WARNING, f"Akılda kalsın {len(key_idea)} karakter; tek kısa cümle olmalı"))
    if _sentence_count(key_idea) > 1:
        findings.append((WARNING, "Akılda kalsın birden fazla cümle"))

    unknown = sorted({t for t in tags if not is_custom_tag(t)} - TAGS)
    if unknown:
        findings.append((WARNING, f"Bilinmeyen etiket: {', '.join(unknown)}"))

    words = sum(word_count(text) for _, text in sections)
    if seconds > 0 and all(text for _, text in sections):
        wpm = words / seconds * 60
        if not WORDS_PER_MINUTE[0] <= wpm <= WORDS_PER_MINUTE[1]:
            findings.append((WARNING, f"Okuma süresi metinle uyuşmuyor ({words} kelime, {seconds} sn)"))

    # Mini seri bölümü: sıralı ve zamansız olmalı, "Sana göre" yerine girer. Uygulama biçiminde
    # series {id, position}, veritabanı biçiminde series_id ve series_position.
    series = row.get("series") or {}
    series_id = series.get("id") if isinstance(series, dict) else None
    series_id = series_id or row.get("series_id")
    position = (series.get("position") if isinstance(series, dict) else None) or row.get("series_position")
    if series_id or position:
        if not series_id or not isinstance(position, int) or position < 1:
            findings.append((BLOCKING, "Seri bölümünün serisi ya da sırası eksik"))
        if not row.get("isEvergreen", row.get("is_evergreen")):
            findings.append((BLOCKING, "Seri bölümü zamansız olmalı"))
        if (row.get("kind") or "interest") != "interest":
            findings.append((WARNING, 'Seri bölümünün türü "Sana göre" olmalı'))

    deep_dive = row.get("deepDive", row.get("deep_dive"))
    if deep_dive:
        if not deep_dive.get("sources"):
            findings.append((BLOCKING, "Derin okumanın kaynağı yok"))
        if not deep_dive.get("sections"):
            findings.append((BLOCKING, "Derin okumanın bölümü yok"))
        findings += _check_sources(deep_dive.get("sources") or [])
    return findings


def check_til(row):
    findings = []
    if not (row.get("title") or "").strip() or not (row.get("text", row.get("body")) or "").strip():
        findings.append((BLOCKING, "Başlık ya da metin boş"))
    return findings + _check_sources([row.get("source") or {}])


def is_blocked(findings):
    return any(severity == BLOCKING for severity, _ in findings)
