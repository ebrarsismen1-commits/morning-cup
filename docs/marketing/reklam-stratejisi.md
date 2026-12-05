# Morning Cup — reklam, içerik ve marka stratejisi (taslak)

5 Aralık 2026. Kurucu onayı bekliyor: hiçbir hesap açılmadı, hiçbir şey yayınlanmadı, para harcanmadı. Rakamların yanındaki etiketler: **[doğrulandı]** kaynağı var, **[varsayım]** test verisiyle değişecek.

## 1. Sonuç: önce ölç, sonra büyüt

Ücretli reklam, bugünkü dönüşüm kurulumuyla büyük olasılıkla kendini ödemez. Aşağıdaki hesap Türkiye fiyatıyla (₺99,99 / ₺799,99); diğer pazarlar 8. bölümde ve sonuç aynı. Hesap:

| | |
|---|---|
| Fiyattan ele geçen | %71 (KDV %20 düşülür, Apple %15 alır) **[varsayım: Küçük İşletme Programı'na kayıtlısın; değilsen %58]** |
| Net gelir | aylık ₺70,83 · yıllık ₺566,66 |
| Ödeyen abone başına ilk 12 ay geliri | ₺425 **[varsayım: yarısı yıllık alır, aylık abone 4 ay kalır]** |

Bir yükleme için ödenebilecek en yüksek tutar (başabaş CPI) = ₺425 × yükleme→ödeyen oranı:

| Yükleme → ödeyen | Başabaş CPI | Hedef CPI |
|---|---|---|
| %1 | ₺4,25 | ₺2,97 |
| %2,1 (freemium uygulamaların medyanı **[doğrulandı]**, RevenueCat 2026) | ₺8,92 | ₺6,25 |
| %4 | ₺17,00 | ₺11,90 |
| %8 | ₺34,00 | ₺23,80 |

Karşılaştırma: dünya geneli iOS yükleme maliyeti 3,03 $ **[doğrulandı]** (Singular, 2026 2. çeyrek). Türkiye ucuz ülke grubunda **[doğrulandı]** (Mapendo) ama Türkiye'ye özel güncel Meta rakamı bulamadım; kendi testimiz gösterecek. Türkiye bunun üçte biri bile olsa başabaş için yükleyenlerin %8–10'unun abone olması gerekir, yani medyanın dört katı.

Bu yüzden plan üç adım:

1. **Ücretsiz kanallar** (ASO, organik sosyal, uygulama içi paylaşım) hemen.
2. **Küçük ölçüm testi** (14 gün, ~₺6.300): amaç kâr değil, gerçek CPI ve dönüşüm oranını öğrenmek.
3. **Ölçek**, yalnızca ölçülen CPI başabaşın altındaysa. Değilse para reklama değil dönüşümü artırmaya (paywall, deneme, fiyatı yüksek pazarlar) gider.

Kendi rakamlarınla yeniden hesaplamak için: `python3 scripts/ad_budget.py --budget 6300 --cpi 25 --paid-rate 0.035`

## 2. Marka

**Tek cümle:** Sabah kahvenle biten, sana özel 8 dakikalık okuma.

**Karşısında durduğumuz şey:** sonsuz akış. Rakip başka bir haber uygulaması değil, sabah ilk açılan Instagram/X.

**Üç mesaj sütunu** (her reklam ve gönderi bunlardan birine dayanır):

| Sütun | Söz | Kanıt (uygulamada gerçekten var) |
|---|---|---|
| Biter | "Sayı bitince gerçekten biter." | Sabit düzen, 7–10 dakika, bitiş ekranı |
| Sana özel | "Okudukça sana daha çok benzer." | 22 ilgi alanı, "Bu yazı neden karşımda?" |
| Güvenilir | "Her yazı editörden geçer, kaynağı yanında." | Editör onayı, kaynak zorunluluğu |

**Ses:** sakin, kısa cümleler, "sen" hitabı. Ünlem, sayaç, "son şans" yok. Görsel dil uygulamayla aynı: New York başlık, krem zemin, konu ailesi renklerinde kapaklar.

**Söylemeyeceklerimiz:** "haber uygulaması", "gündemi kaçırma" (App Store metni bunu vaat etmiyor), kanıtsız sayı ("10.000 okur"), sahte yorum. Reklamdaki her vaat App Store sayfasıyla aynı olmalı; aksi hem Apple hem Meta reddine yol açar.

## 3. Kime

| Kitle | Kim | Açılış cümlesi |
|---|---|---|
| A. Akıştan yorulan | 22–35, sabah telefonla uyanan, "ekran sürem çok" diyen | "Sabah 40 dakika kaydırdın. Aklında ne kaldı?" |
| B. Meraklı okur | 25–45, podcast/bülten/kitap özeti tüketen | "Her sabah bir şey öğren. 8 dakika." |
| C. Öğrenci ve genç profesyonel | 18–28, genel kültürünü geliştirmek isteyen | "Sohbette anlatacak bir şeyin olsun." |

Testte A ve B ayrı reklam setleri olur; C organik içerikle denenir.

## 4. Ücretsiz kanallar (önce bunlar)

**App Store sayfası.** Reklamın her tıklaması buraya düşer; sayfa dönüştürmüyorsa reklam parası yanar. İlk üç ekran görüntüsü üç sütunu anlatmalı ("8 dakikada biter" / "Sana özel" / "Kaynağı yanında"). App Store Connect'te ücretsiz A/B testi var (Product Page Optimization); reklam için ayrı Custom Product Page açılabilir.

**Organik sosyal: içerik zaten hazır.** Her gün onayladığın havuz bir içerik makinesi. Yeni yazı üretmeden:

| Gün | Biçim | Kaynak |
|---|---|---|
| Her gün | "Bugün ne öğrendim" kartı (1080×1350 görsel) | O günün onaylı TIL'i |
| Pzt, Çar, Cum | 15–20 sn Reels/TikTok: tek merak yazısından bir bilgi, ekran kaydı üstünde metin | Merak yazısı |
| Salı | "Günün sorusu" hikâyesi, anket çıkartmasıyla | Günün sorusu |
| Pazar | "Bu hafta öğrendiklerimiz" kaydırmalı 5 kart | Haftanın TIL'leri |

Hesaplar: Instagram + TikTok, aynı video ikisine de gider. Her gönderinin sonunda tek satır: "Tamamı Morning Cup'ta. Her sabah, 8 dakika." Kaynak her kartta yazılır (marka sözü). İyi tutan organik gönderi, sonradan reklam olarak kullanılır; bu en ucuz kreatif testidir.

**Uygulama içi paylaşım** (kod işi, sonraki güncelleme adayı): TIL ve bitiş ekranı için "paylaş" kartı. Her paylaşım ücretsiz bir reklamdır.

## 5. Ücretli test (14 gün)

| Kanal | Günlük | 14 gün | Neden |
|---|---|---|---|
| Apple Search Ads — marka + tam eşleşme anahtar kelimeler ("günlük okuma", "genel kültür", "bugün ne öğrendim") | ₺150 | ₺2.100 | Arayan kişi zaten niyetli; SDK gerekmez; Türkiye dokunma maliyeti düşük (0,85 $ **[doğrulandı]**, Adapty 2026, tüm kategoriler) |
| Meta (Instagram Reels + Hikâye), Türkiye, iOS 17+, A ve B kitleleri | ₺300 | ₺4.200 | Kreatif ve mesaj testi; hangi sütun tıklatıyor |
| **Toplam** | ₺450 | **₺6.300** | **[varsayım: önerdiğim tutar; sen belirlersin]** |

**Meta kurulumu.** 1 kampanya, 2 reklam seti (A, B), her sette 3 kreatif. Kitleyi daraltma; yaş 18–45 + Türkiye + iOS yeter, gerisini algoritma bulur. Bütçe düşük olduğundan kreatif sayısını 3'te tut.

**Altı kreatif fikri** (hepsi 9:16, 12–20 sn, ilk 2 saniyede söz):

1. **Kaydırma karşıtı.** Sonsuz akış bulanık kayar, durur. "40 dakika. Aklında ne kaldı?" → Morning Cup sayısı, son sayfa: "Bitti." (Sütun: Biter)
2. **8 dakika sayacı.** Kahve dolarken sayı açılır, kahve bitince sayı biter. Söz yok, altyazı: "Kahven bitene kadar." (Biter)
3. **Bugün ne öğrendim.** Tek şaşırtıcı bilgi tam ekran, 3 sn sonra: "Her sabah bir tane." (Sana özel / merak)
4. **Neden karşımda?** "Bu yazı neden karşımda?" sayfasının ekran kaydı. "Algoritma saklamıyor: nedenini söylüyor." (Sana özel)
5. **Kaynağı yanında.** Yazı → kaynak listesi açılır. "Editörden geçti. Kaynağı burada." (Güvenilir)
6. **Kurucu sesi.** Senin sesinle 15 sn: neden yaptın. Küçük markalarda genelde en ucuz tıklamayı bu getirir **[varsayım]**.

Reklam metni örneği (A kitlesi): *"Sabah ilk iş telefonu açıyorsan, bari bitsin. Morning Cup: sana özel, 8 dakikalık okuma. Haftada 3 sayı ücretsiz."*

**Durdur / devam kuralları** (her kreatif ₺400 harcadıktan sonra bakılır):

- Tıklama oranı %0,8'in altındaysa kapat.
- Yükleme maliyeti hedefin 3 katını geçtiyse kapat.
- 14 gün sonunda: ölçülen CPI ≤ başabaş CPI ise bütçeyi haftada en çok %30 artır. Değilse ücretli reklamı durdur; öğrenilen en iyi mesaj App Store sayfasına ve organik içeriğe taşınır.

## 6. Ölçüm: Meta SDK eklendi

Karar (5 Aralık 2026): Meta SDK 2. güncellemeye giriyor. Kod hazır (`MorningCup/Backend/AdAttribution.swift`), derleniyor ve testler geçiyor; gerçek bir Meta uygulama kimliğiyle henüz denenmedi çünkü Meta uygulaması açılmadı.

- **Giden olaylar, yalnızca dördü:** onboarding bitti, paywall görüldü, deneme başladı, abone oldu (son ikisi ürün, fiyat ve para birimiyle). Okurun ne okuduğu, ilgi alanları ve cevapları Meta'ya gitmez.
- **İzin penceresi yok.** Uygulama izleme izni (ATT) istemiyor ve reklam kimliğini toplamıyor; ölçüm Apple'ın SKAdNetwork'ü ve Meta'nın toplu olay ölçümüyle yapılır. Bedeli: Meta'nın raporları kişi bazında değil toplu ve 1–3 gün gecikmeli gelir.
- **Kapalıyken sıfır veri.** `MorningCup/Resources/MetaAds.plist` yoksa SDK hiç başlatılmaz. Örnek: `Config/MetaAds.example.plist`.

Yayından önce senin yapman gerekenler:

1. Meta for Developers'ta uygulama oluştur, Uygulama Kimliği ve İstemci Belirteci'ni `MetaAds.plist`'e yaz.
2. Meta Events Manager'da iOS uygulamasını bağla; SKAdNetwork dönüşüm şemasında "StartTrial" ve "Subscribe" olaylarını önceliklendir.
3. Meta panelinde otomatik uygulama içi satın alma kaydını kapat; denemeyi ve aboneliği uygulama kendisi bildiriyor, açık kalırsa çift sayılır.
4. App Store Connect → Uygulama Gizliliği etiketlerini güncelle (satın alma ve kullanım verisi, üçüncü taraf reklam ölçümü için) ve gizlilik politikası sayfasına Meta'yı ekle. Etiketler yanlış kalırsa Apple reddeder.

Apple Search Ads ve App Store Connect kampanya bağlantıları SDK'dan bağımsız çalışır. Morning Cup'ın Supabase projesi bu oturuma bağlı hesapta görünmediği için bugünkü paywall → satın alma oranını okuyamadım; `analytics.weekly_membership` test boyunca haftalık bakılacak.

## 7. Dönüşümü artıran işler (reklamdan daha ucuz)

Başabaş CPI doğrudan yükleme→ödeyen oranıyla çarpılıyor; oranı ikiye katlamak reklam bütçesini ikiye katlamaktan ucuz.

1. Onboarding'in sonunda, ilk sayıdan önce bir kez deneme teklifi (şu an paywall ancak haftalık hak bitince görünüyor). Freemium medyanı %2,1, zorunlu paywall medyanı %10,7 **[doğrulandı]** (RevenueCat 2026); aradaki fark teklifin ne zaman gösterildiği.
2. Yıllık planı varsayılan seçili göster (LTV'yi ₺283'ten ₺567'ye taşır).
3. Fiyatı yüksek pazarlar: Almanca/İngilizce içerik açıldığında aynı reklam emeği yaklaşık 4–5 kat gelir getirir **[varsayım, kur bağımlı]**. Ölçek bütçesi Türkiye'den çok oraya gitmeli.

## 8. Diğer 9 dil

Uygulama 10 dilde ve bütün ülkelerde satışta, o yüzden reklam yalnızca Türkiye'ye bağlı değil. İki kural:

- **Reklam yalnızca içeriği "Okura açık" olan dilde verilir.** Almanca reklamı görüp Türkçe sayı açan okur abone olmaz, kötü yorum bırakır.
- **Fiyat o ülkede elle ayarlanmış olmalı.** Karar: dil açılınca ABD 7,99 $, İngiltere 6,99 £, Almanya 7,99 €. Yıllık fiyatlar henüz belirlenmedi; aşağıda aylığın 8 katı (63,99) varsaydım **[varsayım]**.

| Pazar | Net aylık | Abone başına ilk 12 ay | Başabaş CPI (%2,1 / %4 / %8) |
|---|---|---|---|
| Türkiye | ₺70,83 | ₺425 | ₺8,92 / ₺17,00 / ₺34,00 |
| ABD | 6,79 $ | 41 $ | 0,86 $ / 1,63 $ / 3,26 $ |
| Almanya | 5,71 € | 34 € | 0,72 € / 1,37 € / 2,74 € |

Dünya geneli iOS yükleme maliyeti 3,03 $ **[doğrulandı]**; ABD bunun üstünde, Batı Avrupa ve Japonya hemen altında, Türkiye ve Brezilya ucuz grupta **[doğrulandı]** (Mapendo). Sonuç her pazarda aynı: abone başına gelir yükseldikçe yükleme maliyeti de yükseliyor, başabaş için yükleyenlerin kabaca %7–8'inin abone olması gerekiyor. Zengin pazar kendiliğinden kârlı değil; farkı dönüşüm oranı yaratıyor.

**MRR için kaba kural** (aynı varsayımlarla, her pazarda): 6. ayın sonunda net MRR, aylık reklam harcamasının %20–90'ı kadar olur; alt uç medyan dönüşüm (%2,1), üst uç %8. Örnek: ABD'de ayda 1.000 $ harcama → 6. ayda 190–720 $ MRR.

**Hangi dilden başlanır.** Önerim testi iki pazarda aynı anda yapmak: Türkiye (içerik en güçlü, maliyet en düşük) ve içeriği ilk açılan bir avro pazarı (Almanca ya da Felemenkçe; orta maliyet, 7,99 € fiyat). Aynı altı kreatif çevrilir, 14 gün sonra iki pazarın "yükleme maliyeti ÷ başabaş maliyeti" oranı karşılaştırılır ve bütçe düşük olana gider. İngilizce en pahalı ve en kalabalık pazar; en sona kalmalı **[varsayım]**.

Başka pazar için hesap: `python3 scripts/ad_budget.py --currency € --monthly 7.99 --yearly 63.99 --vat 0.19`

## 9. Bilgisayarda hazır olanlar

| Araç | Durum | Ne için |
|---|---|---|
| ffmpeg 9.1 | bugün kuruldu | Ekran kaydını 9:16 / 4:5 / 1:1 reklam videosuna çevirmek, altyazı gömmek |
| ImageMagick 7.1 | bugün kuruldu | TIL kartlarını ve görselleri toplu boyutlandırmak |
| `scripts/ad_budget.py` | bugün yazıldı | Başabaş CPI ve ROAS hesabı |
| Xcode Simulator | vardı | Uygulamanın temiz ekran kaydı (`xcrun simctl io booted recordVideo`) |
| Canva, Pixelmator Pro, Motion, iMovie, Compressor | vardı | Kreatif tasarım ve kurgu |

Senin açman gerekenler (hesap açma ve ödeme yöntemi benim yapabileceğim işler değil): Meta Business hesabı + reklam hesabı + Instagram profesyonel hesap, Apple Search Ads hesabı, TikTok hesabı.

## 10. Sıra

| Ne zaman | İş |
|---|---|
| Şimdi → 2. güncelleme | Meta uygulaması açılır, `MetaAds.plist` doldurulur, gizlilik etiketleri güncellenir. Reklam hesapları açılır. App Store ekran görüntüleri üç sütuna göre yenilenir. Organik takvim başlar. 6 kreatif üretilir. |
| 2. güncelleme yayında, 1–14. gün | Test: ASA + Meta, ₺450/gün. Haftalık rapor. |
| 15. gün | Karar toplantısı: ölçülen CPI ve dönüşüm → `ad_budget.py` → ölçek ya da dur. |

## Kaynaklar

- RevenueCat, State of Subscription Apps 2026: https://www.revenuecat.com/state-of-subscription-apps-2026/
- Singular, Quarterly Trends Report Q2 2026: https://www.singular.net/quarterly-report-2026-q2/
- Mapendo, Mobile apps CPI 2026: https://mapendo.co/blog/mobile-apps-cpi-2026-the-ultimate-report-for-app-marketers
- Adapty, Apple Ads benchmarks 2026: https://adapty.io/blog/apple-ads-benchmarks-2026/
