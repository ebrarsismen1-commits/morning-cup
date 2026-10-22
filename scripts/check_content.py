#!/usr/bin/env python3
"""İçeriği kalite kurallarından (`quality.py`) geçirip rapor verir.

Kullanım:
    python3 scripts/check_content.py                 # paketteki örnek havuz (ContentPool.json)
    python3 scripts/check_content.py --supabase      # Supabase'de editör onayı bekleyen taslaklar

`--supabase`, SUPABASE_URL ve SUPABASE_SECRET_KEY ister (ortam değişkeni ya da scripts/.env).
Editör onaylamadan önce bu raporla taslakları gözden geçirir; engelleyici sorunu olan taslak
veritabanında da onaylanamaz.

Onaylı içerikte engelleyici sorun varsa çıkış kodu 1'dir.
"""
import argparse
import json
import os
import pathlib
import sys
import urllib.request

import quality

ROOT = pathlib.Path(__file__).resolve().parent.parent


def bundled_items():
    pool = json.loads((ROOT / "MorningCup/Resources/ContentPool.json").read_text(encoding="utf-8"))
    for entry in pool["stories"]:
        yield entry["story"]["id"], entry["status"], quality.check_story(entry["story"])
    for entry in pool["todayILearned"]:
        yield entry["id"], entry["status"], quality.check_til(entry["item"])


def supabase_drafts():
    # draft_stories.py ile aynı ayar dosyası.
    env = ROOT / "scripts/.env"
    if env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if "=" in line and not line.lstrip().startswith("#"):
                key, value = line.split("=", 1)
                os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))
    url = os.environ.get("SUPABASE_URL")
    key = os.environ.get("SUPABASE_SECRET_KEY")
    if not url or not key:
        raise SystemExit("SUPABASE_URL ve SUPABASE_SECRET_KEY tanımlı olmalı (ortam değişkeni ya da scripts/.env).")

    def get(table):
        request = urllib.request.Request(
            f"{url.rstrip('/')}/rest/v1/{table}?status=eq.draft&order=created_at",
            headers={"apikey": key, "Authorization": f"Bearer {key}"},
        )
        with urllib.request.urlopen(request) as response:
            return json.loads(response.read())

    for row in get("stories"):
        yield row["id"], row["status"], quality.check_story(row)
    for row in get("today_i_learned"):
        yield row["id"], row["status"], quality.check_til(row)


def main():
    parser = argparse.ArgumentParser(description="İçerik kalite raporu.")
    parser.add_argument("--supabase", action="store_true", help="Supabase'deki taslakları denetle")
    args = parser.parse_args()

    items = list(supabase_drafts() if args.supabase else bundled_items())
    blocked_approved = 0
    clean = 0
    for item_id, status, findings in items:
        if not findings:
            clean += 1
            continue
        blocked = quality.is_blocked(findings)
        if blocked and status == "approved":
            blocked_approved += 1
        mark = "✗" if blocked else "!"
        print(f"{mark} {item_id} ({status})")
        for severity, message in findings:
            print(f"    {'engelleyici' if severity == quality.BLOCKING else 'uyarı'}: {message}")

    print(f"\n{len(items)} içerik denetlendi; {clean} sorunsuz.")
    if blocked_approved:
        print(f"{blocked_approved} onaylı içerikte engelleyici sorun var: uygulama bunları seçmez.", file=sys.stderr)
    sys.exit(1 if blocked_approved else 0)


if __name__ == "__main__":
    main()
