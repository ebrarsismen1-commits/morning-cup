#!/usr/bin/env python3
"""Editörün verdiği linklerden yapay zekâ ile story taslağı üretip Supabase'e `draft` olarak ekler.

Kullanım:
    scripts/.venv/bin/python scripts/draft_stories.py URL [URL ...]
    scripts/.venv/bin/python scripts/draft_stories.py --dry-run URL      # yalnızca göster, ekleme
    scripts/.venv/bin/python scripts/draft_stories.py --from-json taslaklar.json
    scripts/.venv/bin/python scripts/draft_stories.py --urls-file scripts/drafts/candidates-2026-10-18.txt

`--urls-file`, collect_candidates.py'nin yazdığı ve editörün ayıkladığı aday listesidir: her satırda
bir link; `#` ile başlayan satırlar ve boş satırlar yok sayılır.

`--from-json`, Claude API'si çağrılmadan önceden hazırlanmış taslakları (ör. Claude Code oturumunda
yazılanları) aynı denetimlerden geçirip ekler. Dosya, DRAFT_SCHEMA biçiminde tek bir taslak ya da
taslak listesidir. Bu yolda kaynakların okunduğu doğrulanamaz; editör kontrolünde bakılmalıdır.

Ortam değişkenleri (ya da gitignore'daki scripts/.env dosyası):
    ANTHROPIC_API_KEY     Claude API anahtarı (`--from-json` ile gerekmez)
    SUPABASE_URL          ör. https://<ref>.supabase.co
    SUPABASE_SECRET_KEY   Supabase secret (servis) anahtarı; yalnızca bu betikte, asla uygulamada

Taslaklar her zaman `draft` ve `ai_drafted = true` olarak girer. Servis hesabı onaylayamaz;
yayına girmeleri için bir editörün kontrol edip onaylaması gerekir (veritabanında zorunlu).
"""
import argparse
import datetime
import json
import os
import pathlib
import re
import sys
import urllib.error
import urllib.request
from zoneinfo import ZoneInfo

import anthropic

import quality

ROOT = pathlib.Path(__file__).resolve().parent.parent
MODEL = "claude-opus-5-5"

KINDS = ["development", "interest", "curiosity", "culture"]
TAGS = quality.TAG_LIST

SYSTEM_PROMPT = """Morning Cup için story taslağı yazıyorsun. Morning Cup, okuru günde 7-10 dakikada gerçekten \
yeni bir şey öğrenmiş hissettiren, Türkçe, kişisel bir günlük okuma uygulaması.

Görevin: Kullanıcının verdiği linki web_fetch ile oku. Gerekirse sayfanın kendi kaynak listesindeki \
güvenilir kaynakları da oku. Sonra tek bir story taslağı yaz.

Kurallar:
- Yalnızca okuduğun kaynaklarda açıkça yazan bilgileri kullan. Kendi bilginden olgu, rakam ya da iddia ekleme. \
Emin olmadığın bir bilgiyi yazma; editor_notes'a not düş.
- sources listesine yalnızca gerçekten okuduğun ve bilgi aldığın sayfaları koy. Başlığı sayfadaki gibi yaz.
- Sağlık konularında teşhis ya da tedavi önerisi verme; kaynakta olmayan hastalık ya da durum ekleme.
- Dil: sade, sıcak, merak uyandıran Türkçe. Her alan 2-4 cümle; key_idea tek cümle. Okurun konuyu \
bilmediğini varsay, ama onu küçümseme.
- Okurun işine yaramayan ayrıntıları (bağlamsız ülke istatistikleri, kurum adları yığını) koyma.
- what_happened: ne oldu / konu ne. context: anlamak için gereken arka plan. why_it_matters: okura neden \
önemli. key_idea: akılda kalacak tek fikir.
- kind: development = önemli bir güncel gelişme; interest = okurun ilgi alanına göre kişisel konu; \
curiosity = şaşırtıcı bir bilgi; culture = kültür, sanat, tarih.
- tags: konuyla gerçekten ilgili 1-3 etiket.
- is_evergreen: belirli bir güne bağlı değilse true; güncel bir habere bağlıysa false.
- reading_seconds: metnin tahmini okuma süresi (genelde 60-120).
- id: başlıktan türeyen kısa, küçük harfli, Türkçe karakter ve boşluk içermeyen, tireli bir kimlik.
- usable: kaynak okunamadıysa, güvenilir değilse ya da story için yeterli bilgi yoksa false yap ve \
nedenini editor_notes'a yaz.
- editor_notes: editörün özellikle kontrol etmesi gereken yerler, yorum içeren cümleler, belirsizlikler. \
Türkçe ve kısa."""

def system_prompt(language):
    """Türkçe dışındaki diller için taslak dili ve kimlik kuralı eklenir; editör notları Türkçe kalır."""
    if language == "tr":
        return SYSTEM_PROMPT
    name = quality.LANGUAGES[language]
    return SYSTEM_PROMPT + f"""

Bu taslak Türkçe değil, {name} yazılacak (Morning Cup'ın {name} sürümü için):
- title, what_happened, context, why_it_matters ve key_idea alanlarını {name} yaz; o dilin okuruna \
doğal gelen, sade ve sıcak bir üslup kullan. Türkçe bir metni çevirme; kaynağı o dilin okuru için anlat.
- id İngilizce harflerle başlıktan türesin ve sonu -{language} ile bitsin (ör. sleep-and-memory-{language}).
- editor_notes yine Türkçe olsun."""


DRAFT_SCHEMA = {
    "type": "object",
    "properties": {
        "usable": {"type": "boolean"},
        "id": {"type": "string"},
        "kind": {"type": "string", "enum": KINDS},
        "title": {"type": "string"},
        "what_happened": {"type": "string"},
        "context": {"type": "string"},
        "why_it_matters": {"type": "string"},
        "key_idea": {"type": "string"},
        "tags": {"type": "array", "items": {"type": "string", "enum": TAGS}},
        "reading_seconds": {"type": "integer"},
        "is_evergreen": {"type": "boolean"},
        "sources": {
            "type": "array",
            "items": {
                "type": "object",
                "properties": {"title": {"type": "string"}, "url": {"type": "string"}},
                "required": ["title", "url"],
                "additionalProperties": False,
            },
        },
        "editor_notes": {"type": "string"},
    },
    "required": [
        "usable", "id", "kind", "title", "what_happened", "context", "why_it_matters", "key_idea",
        "tags", "reading_seconds", "is_evergreen", "sources", "editor_notes",
    ],
    "additionalProperties": False,
}


class DraftError(Exception):
    pass


def load_env_file():
    """scripts/.env varsa okur; ortamda zaten tanımlı değişkenleri ezmez."""
    path = ROOT / "scripts/.env"
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def require_env(name):
    value = os.environ.get(name)
    if not value:
        raise SystemExit(f"{name} tanımlı değil (ortam değişkeni ya da scripts/.env).")
    return value


def normalize_url(url):
    return re.sub(r"^https?://(www\.)?", "", url.strip()).rstrip("/").lower()


def fetched_urls(content):
    """Yanıttaki başarılı web_fetch sonuçlarının adresleri."""
    urls = set()
    for block in content:
        if block.type != "web_fetch_tool_result":
            continue
        result = block.content
        if getattr(result, "type", None) == "web_fetch_result":
            urls.add(normalize_url(result.url))
    return urls


def generate_draft(client, url, language="tr"):
    """Claude'dan tek bir link için yapılandırılmış taslak alır. (taslak, okunan adresler, kullanım) döner."""
    messages = [{"role": "user", "content": f"Bu kaynaktan bir Morning Cup story taslağı hazırla: {url}"}]
    all_content = []
    usage = {"input_tokens": 0, "output_tokens": 0}

    # Sunucu araçları uzun sürerse yanıt `pause_turn` ile durur; aynı konuşmayla devam ettirilir.
    for _ in range(5):
        with client.beta.messages.stream(
            model=MODEL,
            max_tokens=32000,
            betas=["server-side-fallback-2026-07-01"],
            fallbacks="default",
            system=system_prompt(language),
            output_config={"effort": "high", "format": {"type": "json_schema", "schema": DRAFT_SCHEMA}},
            tools=[{"type": "web_fetch_20260209", "name": "web_fetch", "max_uses": 5}],
            messages=messages,
        ) as stream:
            response = stream.get_final_message()

        all_content.extend(response.content)
        usage["input_tokens"] += response.usage.input_tokens
        usage["output_tokens"] += response.usage.output_tokens

        if response.stop_reason == "pause_turn":
            messages = messages + [{"role": "assistant", "content": response.content}]
            continue
        if response.stop_reason == "refusal":
            raise DraftError("Model bu isteği reddetti.")
        if response.stop_reason == "max_tokens":
            raise DraftError("Yanıt yarıda kesildi (max_tokens).")
        break
    else:
        raise DraftError("Kaynak okuma çok uzun sürdü (pause_turn sınırı).")

    text = next((b.text for b in reversed(response.content) if b.type == "text"), None)
    if text is None:
        raise DraftError("Modelden taslak gelmedi.")
    return json.loads(text), fetched_urls(all_content), usage


def from_file(draft):
    """Dosyadan gelen taslak: kaynaklar okunmuş kabul edilir, API kullanımı yoktur."""
    missing = [key for key in DRAFT_SCHEMA["required"] if key not in draft]
    if missing:
        raise DraftError(f"Eksik alanlar: {', '.join(missing)}")
    fetched = {normalize_url(s["url"]) for s in draft["sources"]}
    return draft, fetched, None


def validate(draft, fetched, publish_on, language="tr"):
    """Taslağı veritabanı kurallarına göre denetler ve eklenecek satırı döner."""
    if not draft["usable"]:
        raise DraftError(f"Kaynak story için uygun bulunmadı: {draft['editor_notes']}")

    story_id = draft["id"].strip().lower()
    # Kimlikler diller arasında da tekil: Türkçe dışındaki taslaklar dil ekiyle biter.
    if language != "tr" and not story_id.endswith(f"-{language}"):
        story_id = f"{story_id}-{language}"
    if not re.fullmatch(r"[a-z0-9-]+", story_id):
        raise DraftError(f"Geçersiz id: {story_id!r}")

    # Yalnızca gerçekten okunan sayfalar kaynak olabilir; uydurma kaynak taslağa giremez.
    sources = [s for s in draft["sources"] if normalize_url(s["url"]) in fetched]
    dropped = [s["url"] for s in draft["sources"] if s not in sources]
    if not sources:
        raise DraftError("Okunan bir kaynak yok; taslak kaynaksız eklenmez.")

    tags = list(dict.fromkeys(draft["tags"]))[:3]
    if not tags:
        raise DraftError("En az bir etiket gerekli.")

    row = {
        "id": story_id,
        "kind": draft["kind"],
        "title": draft["title"].strip(),
        "what_happened": draft["what_happened"].strip(),
        "context": draft["context"].strip(),
        "why_it_matters": draft["why_it_matters"].strip(),
        "key_idea": draft["key_idea"].strip(),
        "sources": sources,
        "tags": tags,
        "reading_seconds": min(max(draft["reading_seconds"], 15), 600),
        "is_evergreen": draft["is_evergreen"],
        "publish_on": None if draft["is_evergreen"] else publish_on,
        "ai_drafted": True,
        "status": "draft",
        "language": language,
    }
    # Mini seri bölümü: seri ve sıra birlikte gelir; bölüm zamansızdır (bkz. quality.check_story).
    if draft.get("series_id"):
        row["series_id"] = draft["series_id"]
        row["series_position"] = draft.get("series_position")
        row["is_evergreen"], row["publish_on"] = True, None

    # Uygulamanın ve veritabanının engelleyici kuralları: bu taslak onaylanamayacağı için eklenmez.
    findings = quality.check_story(row)
    if quality.is_blocked(findings):
        problems = "; ".join(message for severity, message in findings if severity == quality.BLOCKING)
        raise DraftError(f"Kalite kontrolünden geçmedi: {problems}")
    warnings = [message for severity, message in findings if severity == quality.WARNING]
    return row, dropped, warnings


def insert_draft(supabase_url, secret_key, row):
    request = urllib.request.Request(
        f"{supabase_url.rstrip('/')}/rest/v1/stories",
        data=json.dumps(row, ensure_ascii=False).encode("utf-8"),
        method="POST",
        headers={
            "apikey": secret_key,
            "Content-Type": "application/json",
            "Prefer": "return=minimal",
        },
    )
    try:
        with urllib.request.urlopen(request) as response:
            return response.status
    except urllib.error.HTTPError as error:
        body = error.read().decode("utf-8", "replace")
        if error.code == 409:
            raise DraftError(f"'{row['id']}' kimliğiyle bir story zaten var.") from None
        raise DraftError(f"Supabase hatası {error.code}: {body}") from None


def print_draft(row, notes, dropped, warnings, usage):
    print(f"\n── {row['id']}  ({row['kind']}, {', '.join(row['tags'])}, {row['reading_seconds']} sn)")
    print(f"   {row['title']}\n")
    for label, key in [("Ne oldu?", "what_happened"), ("Arka plan", "context"),
                       ("Neden önemli?", "why_it_matters"), ("Akılda kalacak fikir", "key_idea")]:
        print(f"   {label}: {row[key]}\n")
    for source in row["sources"]:
        print(f"   Kaynak: {source['title']} — {source['url']}")
    if dropped:
        print(f"   Okunmadığı için çıkarılan kaynaklar: {', '.join(dropped)}")
    if notes:
        print(f"\n   Editör notu: {notes}")
    for warning in warnings:
        print(f"   Kalite uyarısı: {warning}")
    if usage:
        print(f"\n   Kullanım: {usage['input_tokens']} girdi, {usage['output_tokens']} çıktı token")


def main():
    parser = argparse.ArgumentParser(description="Linklerden story taslağı üretir ve draft olarak ekler.")
    parser.add_argument("urls", nargs="*", help="Kaynak linkleri")
    parser.add_argument("--from-json", type=pathlib.Path, help="Claude API yerine bu dosyadaki hazır taslakları kullan")
    parser.add_argument("--urls-file", type=pathlib.Path, help="Her satırda bir link (collect_candidates.py çıktısı)")
    parser.add_argument("--dry-run", action="store_true", help="Taslağı göster, veritabanına ekleme")
    parser.add_argument("--publish-on", help="Güne bağlı taslaklar için yayın günü (YYYY-AA-GG); varsayılan bugün")
    parser.add_argument("--language", default="tr", choices=sorted(quality.LANGUAGES),
                        help="Taslağın dili (varsayılan tr). Her dilin havuzu ayrıdır.")
    args = parser.parse_args()
    if args.urls_file:
        lines = args.urls_file.read_text(encoding="utf-8").splitlines()
        args.urls += [line.strip() for line in lines if line.strip() and not line.lstrip().startswith("#")]
    if bool(args.urls) == bool(args.from_json):
        parser.error("Ya link(ler) / --urls-file ya da --from-json verin.")

    load_env_file()
    if not args.dry_run:
        supabase_url = require_env("SUPABASE_URL")
        secret_key = require_env("SUPABASE_SECRET_KEY")
    publish_on = args.publish_on or datetime.datetime.now(ZoneInfo("Europe/Istanbul")).date().isoformat()

    if args.from_json:
        drafts = json.loads(args.from_json.read_text(encoding="utf-8"))
        jobs = [(d.get("id", "?"), lambda d=d: from_file(d)) for d in (drafts if isinstance(drafts, list) else [drafts])]
    else:
        client = anthropic.Anthropic(api_key=require_env("ANTHROPIC_API_KEY"))
        jobs = [(url, lambda url=url: generate_draft(client, url, args.language)) for url in args.urls]

    failed = 0
    for label, produce in jobs:
        print(f"\n{label} hazırlanıyor…")
        try:
            draft, fetched, usage = produce()
            row, dropped, warnings = validate(draft, fetched, publish_on, args.language)
            print_draft(row, draft["editor_notes"], dropped, warnings, usage)
            if args.dry_run:
                print("   (--dry-run: eklenmedi)")
            else:
                insert_draft(supabase_url, secret_key, row)
                print("   ✓ Taslak olarak eklendi. Editör onayı bekliyor.")
        except (DraftError, anthropic.APIError, json.JSONDecodeError) as error:
            failed += 1
            print(f"   ✗ {error}", file=sys.stderr)

    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
