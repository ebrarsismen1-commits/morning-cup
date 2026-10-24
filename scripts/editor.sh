#!/usr/bin/env bash
# Editör Masası'nı bu bilgisayarda açar (tools/editor/index.html).
#
# Adres ve herkese açık (publishable) anahtar MorningCup/Resources/Backend.plist'ten okunur; uygulama
# hangi Supabase'e bağlıysa panel de ona bağlanır. Panel yalnızca 127.0.0.1'de açılır, internete konmaz.
#
#     scripts/editor.sh            # http://127.0.0.1:8787, kapatmak için Ctrl+C
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PLIST="$ROOT/MorningCup/Resources/Backend.plist"
PORT=8787

if [ ! -f "$PLIST" ]; then
  echo "Backend.plist yok: supabase/Backend.example.plist'i MorningCup/Resources/Backend.plist olarak kopyalayıp doldur." >&2
  exit 1
fi
URL=$(/usr/libexec/PlistBuddy -c "Print :url" "$PLIST")
KEY=$(/usr/libexec/PlistBuddy -c "Print :publishableKey" "$PLIST")
case "$KEY" in
  sb_publishable_*) ;;
  *) echo "Backend.plist'te publishable anahtar bekleniyordu; gizli anahtar panele konmaz." >&2; exit 1 ;;
esac

DIR="$(mktemp -d)"
trap 'rm -rf "$DIR"' EXIT
sed -e "s|__SUPABASE_URL__|$URL|" -e "s|__PUBLISHABLE_KEY__|$KEY|" "$ROOT/tools/editor/index.html" > "$DIR/index.html"

echo "Editör Masası: http://127.0.0.1:$PORT  ($URL)"
echo "Kapatmak için bu pencerede Ctrl+C."
(sleep 1; open "http://127.0.0.1:$PORT") &
cd "$DIR"
python3 -m http.server "$PORT" --bind 127.0.0.1 >/dev/null 2>&1
