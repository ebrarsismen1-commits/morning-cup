#!/usr/bin/env python3
"""Reklam birim ekonomisi: bir yükleme için en çok kaç TL ödenebilir?

Bütün girdiler varsayımdır; gerçek test verisi geldikçe bayraklarla değiştir.

    python3 scripts/ad_budget.py
    python3 scripts/ad_budget.py --paid-rate 0.035 --yearly-share 0.6 --budget 6300 --cpi 22
    # ABD (fiyata vergi dahil değil): --currency $ --monthly 7.99 --yearly 63.99 --vat 0
    # Almanya: --currency € --monthly 7.99 --yearly 63.99 --vat 0.19
"""
import argparse


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--monthly", type=float, default=99.99, help="aylık fiyat (TL, KDV dahil)")
    p.add_argument("--yearly", type=float, default=799.99, help="yıllık fiyat (TL, KDV dahil)")
    p.add_argument("--vat", type=float, default=0.20, help="KDV oranı")
    p.add_argument("--commission", type=float, default=0.15, help="Apple komisyonu (Küçük İşletme Programı: 0.15, yoksa 0.30)")
    p.add_argument("--yearly-share", type=float, default=0.5, help="ödeyenlerin yıllık plan seçen payı")
    p.add_argument("--monthly-months", type=float, default=4.0, help="aylık abonenin ortalama ödediği ay sayısı")
    p.add_argument("--paid-rate", type=float, nargs="*", default=[0.01, 0.021, 0.04, 0.08],
                   help="yükleme → ödeyen abone oranı senaryoları")
    p.add_argument("--currency", default="₺", help="para birimi simgesi (başka pazar için: $, €)")
    p.add_argument("--budget", type=float, help="test bütçesi (TL)")
    p.add_argument("--cpi", type=float, help="ölçülen yükleme başı maliyet (TL)")
    a = p.parse_args()
    c = a.currency

    net = (1 - a.commission) / (1 + a.vat)
    monthly_net = a.monthly * net
    yearly_net = a.yearly * net
    ltv = a.yearly_share * yearly_net + (1 - a.yearly_share) * monthly_net * a.monthly_months

    print(f"Net ele geçen: aylık {c}{monthly_net:.2f}, yıllık {c}{yearly_net:.2f} (fiyatın %{net * 100:.0f}'i)")
    print(f"Ödeyen abone başına ilk 12 ay geliri (LTV12): {c}{ltv:.0f}\n")
    print(f"{'yükleme→ödeyen':>15} {'başabaş CPI':>12} {'hedef CPI (%70)':>16}")
    for r in a.paid_rate:
        print(f"{r * 100:>14.1f}% {c + '%.2f' % (ltv * r):>12} {c + '%.2f' % (ltv * r * 0.7):>16}")

    if a.budget and a.cpi:
        installs = a.budget / a.cpi
        print(f"\n{c}{a.budget:.0f} bütçe, {c}{a.cpi:.2f} CPI → {installs:.0f} yükleme")
        for r in a.paid_rate:
            subs = installs * r
            revenue = subs * ltv
            print(f"  %{r * 100:.1f}: {subs:.1f} abone, {c}{revenue:.0f} gelir, ROAS {revenue / a.budget:.2f}")
        print(f"  Başabaş için gereken oran: %{a.cpi / ltv * 100:.1f}")


if __name__ == "__main__":
    main()
