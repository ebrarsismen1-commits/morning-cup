#!/usr/bin/env python3
"""İçerik hattının ilk adımı: seçilmiş kaynak listesindeki (`sources.json`) akışlardan günün aday
linklerini toplar. Editör listeyi ayıklar, kalanlar yapay zekâ taslağına gider.

Akış:
    1. python3 scripts/collect_candidates.py                      # adayları scripts/drafts/ altına yazar
    2. Editör dosyadan istemediği satırları siler.
    3. scripts/.venv/bin/python scripts/draft_stories.py --urls-file scripts/drafts/candidates-<gün>.txt
    4. python3 scripts/check_content.py --supabase                # taslakların kalite raporu
    5. Editör Supabase panelinde düzeltir ve onaylar.

Seçenekler:
    --hours 36        Bu kadar saatten eski yazılar alınmaz
    --per-feed 5      Her akıştan en çok bu kadar aday
    --supabase        Zaten bir story'nin kaynağı olan linkleri ele (SUPABASE_URL / SUPABASE_SECRET_KEY)

Daha önce listelenen linkler `scripts/drafts/seen.json` dosyasında tutulur ve tekrar önerilmez.
"""
import argparse
import datetime
import email.utils
import json
import os
import pathlib
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from zoneinfo import ZoneInfo

ROOT = pathlib.Path(__file__).resolve().parent.parent
DRAFTS = ROOT / "scripts/drafts"
SEEN = DRAFTS / "seen.json"
MAX_FEED_BYTES = 5_000_000
ATOM = "{http://www.w3.org/2005/Atom}"


def normalize_url(url):
    """draft_stories.py ile aynı karşılaştırma biçimi."""
    return re.sub(r"^https?://(www\.)?", "", url.strip()).rstrip("/").lower()


def clean_link(url):
    """Akışların eklediği takip parametrelerini (utm_*, at_*) atar; story kaynağına temiz link gider."""
    parts = urllib.parse.urlsplit(url.strip())
    query = [(k, v) for k, v in urllib.parse.parse_qsl(parts.query, keep_blank_values=True)
             if not k.lower().startswith(("utm_", "at_"))]
    return urllib.parse.urlunsplit(parts._replace(query=urllib.parse.urlencode(query)))


def parse_date(text):
    if not text:
        return None
    text = text.strip()
    try:
        parsed = email.utils.parsedate_to_datetime(text)  # RSS: RFC 822
    except (TypeError, ValueError):
        try:
            parsed = datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))  # Atom: ISO 8601
        except ValueError:
            return None
    return parsed if parsed.tzinfo else parsed.replace(tzinfo=datetime.timezone.utc)


def parse_feed(data):
    """RSS 2.0 ya da Atom akışından (başlık, link, tarih) listesi."""
    root = ET.fromstring(data)
    items = []
    for item in root.iter("item"):
        items.append((
            (item.findtext("title") or "").strip(),
            (item.findtext("link") or "").strip(),
            parse_date(item.findtext("pubDate") or item.findtext("{http://purl.org/dc/elements/1.1/}date")),
        ))
    for entry in root.iter(f"{ATOM}entry"):
        link = next(
            (l.get("href") for l in entry.findall(f"{ATOM}link") if l.get("rel", "alternate") == "alternate"),
            None,
        )
        items.append((
            (entry.findtext(f"{ATOM}title") or "").strip(),
            (link or "").strip(),
            parse_date(entry.findtext(f"{ATOM}published") or entry.findtext(f"{ATOM}updated")),
        ))
    return [(title, clean_link(link), date) for title, link, date in items if link.startswith("https://")]


def fetch(url):
    request = urllib.request.Request(url, headers={"User-Agent": "MorningCup-candidates/1.0"})
    with urllib.request.urlopen(request, timeout=20) as response:
        data = response.read(MAX_FEED_BYTES + 1)
    if len(data) > MAX_FEED_BYTES:
        raise ValueError("akış çok büyük")
    return data


def existing_source_urls():
    """Supabase'de zaten bir story'nin kaynağı olan linkler."""
    url = os.environ.get("SUPABASE_URL")
    key = os.environ.get("SUPABASE_SECRET_KEY")
    if not url or not key:
        raise SystemExit("--supabase için SUPABASE_URL ve SUPABASE_SECRET_KEY tanımlı olmalı.")
    request = urllib.request.Request(
        f"{url.rstrip('/')}/rest/v1/stories?select=sources",
        headers={"apikey": key, "Authorization": f"Bearer {key}"},
    )
    with urllib.request.urlopen(request) as response:
        rows = json.loads(response.read())
    return {normalize_url(s["url"]) for row in rows for s in row["sources"] if s.get("url")}


def load_env_file():
    path = ROOT / "scripts/.env"
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            if "=" in line and not line.lstrip().startswith("#"):
                key, value = line.split("=", 1)
                os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def main():
    parser = argparse.ArgumentParser(description="Seçilmiş akışlardan aday link toplar.")
    parser.add_argument("--hours", type=float, default=36)
    parser.add_argument("--per-feed", type=int, default=5)
    parser.add_argument("--supabase", action="store_true", help="Zaten kullanılan kaynakları ele")
    parser.add_argument("--sources", type=pathlib.Path, default=ROOT / "scripts/sources.json")
    args = parser.parse_args()

    load_env_file()
    feeds = json.loads(args.sources.read_text(encoding="utf-8"))["feeds"]
    seen = set(json.loads(SEEN.read_text(encoding="utf-8"))) if SEEN.exists() else set()
    used = existing_source_urls() if args.supabase else set()
    cutoff = datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(hours=args.hours)

    today = datetime.datetime.now(ZoneInfo("Europe/Istanbul")).date().isoformat()
    lines = [
        f"# Morning Cup adayları · {today}",
        "# İstemediğin satırları sil; kalan linkler draft_stories.py --urls-file ile taslağa gider.",
        "",
    ]
    picked = []
    failed = 0
    for feed in feeds:
        try:
            items = parse_feed(fetch(feed["url"]))
        except (urllib.error.URLError, ET.ParseError, ValueError, TimeoutError) as error:
            failed += 1
            print(f"✗ {feed['name']}: {error}", file=sys.stderr)
            continue

        fresh = [
            (title, link, date) for title, link, date in items
            if (date is None or date >= cutoff) and normalize_url(link) not in seen | used
        ]
        # En yeni önce; tarihi olmayanlar sona.
        fresh.sort(key=lambda item: item[2] or datetime.datetime.min.replace(tzinfo=datetime.timezone.utc), reverse=True)
        fresh = fresh[: args.per_feed]
        print(f"✓ {feed['name']}: {len(items)} yazı, {len(fresh)} aday")
        if fresh:
            lines.append(f"## {feed['name']} ({', '.join(feed.get('tags', []))})")
            for title, link, _ in fresh:
                lines += [f"# {title}", link]
                picked.append(link)
            lines.append("")

    if not picked:
        print("Yeni aday yok.")
        sys.exit(1 if failed == len(feeds) else 0)

    DRAFTS.mkdir(parents=True, exist_ok=True)
    out = DRAFTS / f"candidates-{today}.txt"
    out.write_text("\n".join(lines), encoding="utf-8")
    SEEN.write_text(json.dumps(sorted(seen | {normalize_url(link) for link in picked}), indent=0), encoding="utf-8")
    print(f"\n{len(picked)} aday → {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
