#!/usr/bin/env python3
"""Önümüzdeki günlerde sayının çıkıp çıkmayacağını denetler (Supabase `pool_readiness`).

Bir sayı 2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, 1 Today I Learned ve 1 soru ister.
Biri boş kalırsa o gün kimseye sayı çıkmaz ve okurlar "gecikti" ekranını görür. Bu betik o günleri
önceden bulur; editör paneli aynı bilgiyi açılışta üstte gösterir.

Kullanım:
    python3 scripts/check_readiness.py              # bugünden itibaren 7 gün
    python3 scripts/check_readiness.py --days 3
    python3 scripts/check_readiness.py --strict     # 3'ten az adaylı ("ince") günlerde de hata ver

SUPABASE_URL ve SUPABASE_SECRET_KEY ister (ortam değişkeni ya da scripts/.env).

Çıkış kodu: 0 her gün hazır, 1 en az bir günde sayı çıkmayacak (ya da --strict ile ince gün var),
2 bağlantı hatası. Her sabah bir zamanlanmış görevden (cron, launchd, CI) çalıştırılıp çıkış
kodu 0 değilse editöre haber verilebilir.
"""
import argparse
import json
import os
import pathlib
import sys
import urllib.error
import urllib.request

import quality

ROOT = pathlib.Path(__file__).resolve().parent.parent

COLUMNS = [
    ("development", "Gelişme"),
    ("interest", "Sana göre"),
    ("curiosity", "Merak"),
    ("culture", "Kültür"),
    ("today_i_learned", "TIL"),
    ("questions", "Soru"),
]


def load_env():
    # draft_stories.py ve check_content.py ile aynı ayar dosyası.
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
    return url.rstrip("/"), key


def fetch(url, key, days, language="tr"):
    request = urllib.request.Request(
        f"{url}/rest/v1/rpc/pool_readiness",
        data=json.dumps({"p_days": days, "p_language": language}).encode(),
        headers={"apikey": key, "Authorization": f"Bearer {key}", "Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.loads(response.read())


def report(rows):
    header = f"{'Gün':<12}" + "".join(f"{label:>11}" for _, label in COLUMNS) + "  Durum"
    lines = [header, "-" * len(header)]
    for row in rows:
        if row["missing"]:
            status = "SAYI ÇIKMAZ: " + ", ".join(row["missing"])
        elif row["thin"]:
            status = "ince: " + ", ".join(row["thin"])
        else:
            status = "hazır"
        lines.append(f"{row['day']:<12}" + "".join(f"{row[key]:>11}" for key, _ in COLUMNS) + "  " + status)
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--days", type=int, default=7, help="Bugünden itibaren kaç gün (1–60)")
    parser.add_argument("--strict", action="store_true", help="İnce günlerde de 1 ile çık")
    parser.add_argument("--language", default="tr", choices=sorted(quality.LANGUAGES) + ["all"],
                        help="İçerik dili (varsayılan tr); all: bütün diller")
    args = parser.parse_args()

    url, key = load_env()
    languages = list(quality.LANGUAGES) if args.language == "all" else [args.language]
    failing = False
    for language in languages:
        try:
            rows = fetch(url, key, args.days, language)
        except (urllib.error.URLError, TimeoutError) as error:
            print(f"Hazırlık alınamadı ({language}): {error}", file=sys.stderr)
            return 2

        print(f"\n== {quality.LANGUAGES[language]} ({language})")
        print(report(rows))
        blocked = [r for r in rows if r["missing"]]
        thin = [r for r in rows if not r["missing"] and r["thin"]]
        if blocked:
            print(f"\n{len(blocked)} günde sayı çıkmayacak. İlk: {blocked[0]['day']} ({', '.join(blocked[0]['missing'])}).")
        elif thin:
            print(f"\nHer gün sayı çıkıyor; {len(thin)} günde bazı yerlerde 3'ten az aday var.")
        else:
            print("\nÖnümüzdeki günlerin hepsi hazır.")
        failing = failing or bool(blocked or (args.strict and thin))
    return 1 if failing else 0


if __name__ == "__main__":
    sys.exit(main())
