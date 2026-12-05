#!/usr/bin/env python3
"""Okurların "Diğer" ile yazdığı ilgi alanları: son günlerde en çok istenenler (`custom_interest_requests`).

Premium okur listede olmayan bir konuyu yazabilir (ör. "satranç"). Her hafta sonu bu liste alınır ve
en çok istenen konular için yazı hazırlanır. Böyle bir yazı normal konu etiketinin yanında
`custom:<anahtar>` etiketini taşır; uygulama bu etiketi okurun kendi konusuyla eşleştirir ve yazıyı
o okurun sayısında öne çıkarır. Anahtar aşağıdaki `etiket` sütunudur (`quality.custom_interest_tag`).

Kullanım:
    python3 scripts/custom_interests.py                 # son 7 gün, bütün diller
    python3 scripts/custom_interests.py --days 14 --language tr
    python3 scripts/custom_interests.py --json          # zamanlanmış görev için

SUPABASE_URL ve SUPABASE_SECRET_KEY ister (ortam değişkeni ya da scripts/.env).
"""
import argparse
import json
import sys
import urllib.error
import urllib.request

import quality
from check_readiness import load_env


def fetch(url, key, days, language):
    body = {"p_days": days, "p_language": language}
    request = urllib.request.Request(
        f"{url}/rest/v1/rpc/custom_interest_requests",
        data=json.dumps(body).encode(),
        headers={"apikey": key, "Authorization": f"Bearer {key}", "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--language", default=None, help="tr, en, … (boşsa hepsi)")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()

    url, key = load_env()
    try:
        rows = fetch(url, key, args.days, args.language)
    except (urllib.error.URLError, TimeoutError) as error:
        print(f"Sunucuya ulaşılamadı: {error}", file=sys.stderr)
        return 2

    for row in rows:
        row["tag"] = quality.custom_interest_tag(row["label"])

    if args.json:
        print(json.dumps(rows, ensure_ascii=False, indent=2))
        return 0
    if not rows:
        print(f"Son {args.days} günde okurların yazdığı bir konu yok.")
        return 0
    print(f"Son {args.days} günde okurların yazdığı konular:")
    for row in rows:
        print(f"  {row['readers']:>3} okur  [{row['language']}]  {row['label']}  →  {row['tag']}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
