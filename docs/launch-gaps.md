# Morning Cup — Eksikler ve içerik hacmi
23 Ekim 2026, güncelleme 3 Aralık 2026 · `docs/mvp-scope.md` §6 "Yayına hazır olma ölçütleri"ne göre

App Store'a gönderim adımları ve App Store Connect metinleri: `docs/app-store-submission.md`.

## 0. Yayın sonrası eksikler (3 Aralık 2026)

Uygulama App Store'da. Aşağıdakiler canlı veritabanı ve depo kontrol edilerek çıkarıldı; ilk güncellemede ele alınacaklar.

**Kod (Ebrar)**

- [ ] **Editör paneli 1000 satırda kesiliyor.** `tools/editor/index.html` listede `.limit(1000)` kullanıyor; "İçerik durumu" sekmesindeki onaylı story sorgusunda sınır yok, Supabase'in varsayılan üst sınırı da 1000. Canlıda şu an 1180 story satırı var (bütün diller ve durumlar) ve günde ~20 taslak ekleniyor; tek bir dil ve durumun 1000'i geçmesi birkaç haftalık iş. Liste ve kapsam sayıları sessizce eksik çıkar. Sayfalama (`.range()`) ya da sayım için `count: "exact"` gerekiyor.
- [ ] **Diğer dillerde içerik ince.** 9–10 Aralık'ta her yabancı dile 100 kalem eklendi (52'si Türkçe havuzdan çeviri, 48'i yeni: 28 gelişme, 14 TIL, 6 soru); her dilde bugün 34 gelişme, 37 sana göre, 22 merak, 20 kültür, 21 TIL, 13 soru var. Okunan yazı dışlanmıyor, yalnızca geriye itiliyor (`alreadyRead`); gelişmeler günde 2 okunduğu için havuz ~17 gün yeter. Günlük üretim 10 dile genişletilmeli: Türkçe taslak her gün 9 dile çevrilir, `scripts/finalize_draft.py` ile denetlenir, editör içe aktarıp onaylar. Havuzun kaç gün yeteceğini `pool_runway` gösterir (aşağıda).
- [ ] **Veritabanı testleri hiç otomatik koşmuyor.** `supabase test db` Docker gerektirdiği için PR'larda koşmadı; PR #20'deki `public.is_editor()` hatası ancak canlıya yüklemeden önce elle okunarak bulundu. Depoda CI yok (`.github/workflows` yok). PR'larda `supabase test db` (ve mümkünse `xcodebuild test`) koşan bir GitHub Actions iş akışı eklenmeli.
- [ ] **İçerik pisti panelde yok.** `public.pool_runway` (migration `20261210120000`) her dil ve yer için, bugün başlayıp her şeyi okuyan okurun kaç gün yeni yazı bulacağını hesaplar; `scripts/check_readiness.py` bunu yazdırır ve 14 günden kısa pistte uyarır (`--strict` ile hata). Canlıya uygulanmalı (Sena). Editör panelinde gösterilmesi, `tools/editor/index.html`'e dokunan mini seri PR'ı (#44) birleşince eklenecek.
- [ ] **Yayın gecikmesi uyarısı elle.** `scripts/check_readiness.py --language all` her gün koşmalı ama zamanlanmış değil. GitHub Actions'ta günlük bir zamanlanmış iş (gizli anahtar repo secret'ı olarak) eksik gün varsa haber verebilir.
- [ ] **Hesap silme gerçek Apple hesabıyla denenmeli.** `delete-account` fonksiyonu canlıda (sürüm 2) ve Apple anahtarları Supabase secret'larında kurulu; uçtan uca bir silme (belirteç iptali dahil) TestFlight'ta denenip sonuç buraya yazılmalı.
- [ ] Açık PR'lar: #25 (onboarding metni) ve #26 (story kapakları ve Dynamic Type) inceleme bekliyor.

**Operasyon (Sena)**

- [ ] `20261203120000_story_show_until.sql` (PR #27) canlıya uygulanmadı. Uygulanmadan editör panelinde "Son gösterim günü" kaydedilemez ve `show_until` içeren taslaklar içe aktarılamaz. `supabase db push` ile yüklenecek.
- [x] Günlük taslak üretimi: her gün 18 etiketin her birinden bir yazı, 1 Today I Learned ve 1 soru (Claude zamanlanmış görevi, `scripts/drafts/<gün>-tr.json`). Editör panelinde "Taslak içe aktar" ile eklenip onaylanır.
- [ ] Önemli gelişme havuzu ince: 18 onaylı, tarihli olanlar 10 Aralık'ta bitiyor. Günlük taslaklardaki 4 gelişme yazısı her gün onaylanmalı.

## 1. Eksikler listesi

**Ürün (kod)**

| Eksik | Kapsam | Not |
|---|---|---|
| Apple ile girişi açmak | Yapıldı | Uygulama yayında. Apple Developer'da App ID'ye "Sign in with Apple" eklenmeli; Supabase'te Apple sağlayıcısı açılıp Bundle ID (`com.ebrarsismen.MorningCup`) "Client IDs"e yazılmalı. |
| Hesap silinirken Apple belirtecinin iptali | Kuruldu; uçtan uca denenmeli | App Store kuralı 5.1.1(v). Silmeden önce okur Apple ile yeniden doğrulanır; `supabase/functions/delete-account` kodu Apple'da belirtece çevirip iptal eder, sonra hesabı siler (iptal olmazsa hesap silinmez). Kurulum: Apple Developer'da "Sign in with Apple" yetkili bir anahtar (.p8) oluştur; `supabase secrets set APPLE_TEAM_ID=… APPLE_KEY_ID=… APPLE_BUNDLE_ID=com.ebrarsismen.MorningCup APPLE_PRIVATE_KEY="$(cat AuthKey_XXXX.p8)"`; `supabase functions deploy delete-account`. Gerçek bir Apple hesabıyla denenmedi. |
| Girişsiz okurun verisi | Bilinçli sınır | Giriş yapmayan okurun tercihleri, kayıtları ve ücretsiz kotası yalnızca cihazda; giriş yapınca hesaba taşınır. |
| Paywall'da Kullanım Koşulları ve Gizlilik Politikası bağlantıları | Yapıldı | Sayfalar github.com/morningcupapp/morningcupapp.github.io'ta, adresler `LegalLinks`'te. App Store Connect'e de gizlilik adresi girilmeli. |
| Gizlilik bildirimi (`PrivacyInfo.xcprivacy`) | Yapıldı | Uygulama ve widget için. App Store Connect'teki "App Privacy" cevapları bununla aynı olmalı: kullanıcı kimliği, ürün etkileşimi, satın alma geçmişi; izleme yok. |
| Uygulama ikonu | Yapıldı | `AppIcon.appiconset` içinde 1024×1024 ikon var. |
| Geliştirici ekibi (imzalama) | Yapıldı | `DEVELOPMENT_TEAM = BD7CG2C5RV`, otomatik imzalama. |
| App Store Connect'te abonelik ürünleri | Faz 3 | Aynı abonelik grubunda (aynı seviye) iki ürün: `com.ebrarsismen.MorningCup.premium.monthly` 99,99 TL/ay ve `com.ebrarsismen.MorningCup.premium.yearly` 799,99 TL/yıl (Türkiye fiyatı elle; diğer ülkeler o dilin içeriği açılana kadar Apple eşitlemesinde); ikisine de "Ücretsiz deneme, 1 hafta" tanıtım teklifi. Kodda ve `MorningCup.storekit`'te hazır. |
| StoreKit testleri | Faz 3 | Yazıldı, bu ortamda koşmadı; Xcode'da doğrulanmalı. |
| Supabase migration testleri | Faz 2–3 | `supabase test db` Docker olmadığı için koşmadı. |
| Onboarding cevaplarının ölçümü | Yapıldı; migration uygulanmalı | `onboarding_completed` olayı; oranlar `analytics.onboarding_answers`'ta. Migration `20261108120000` canlıya uygulanmadan sunucu bu olayı reddeder (uygulama olayı kuyrukta tutar, yeniden dener). `supabase test db` Docker olmadığı için koşmadı. |
| "Bu yazı neden karşımda?" | Yapıldı | Okuma ekranında yazının başlığının altında. Gerekçeler sayı oluşturulurken kaydedilir; güncellemeden önce oluşturulmuş sayılarda düğme görünmez. |
| Story görselleri | Ertelendi | Alan var (`imageName`), görsel yok. Kaynağı (editörün girdiği bağlantı mı, konuya göre çizim mi) kararlaştırılmadı. |
| Sabah bildirimi | Yapıldı (yerel) | Profil'den aç/kapa ve saat (varsayılan 08:00), sayı sonunda bir kez öneri. Sunucu ya da APNs gerekmez. Bitirilen gün ve ücretsiz hakkı biten haftalar atlanır. Gerçek cihazda denenmedi. |
| Explore ekranı | Konsept, MVP dışı | Konsept dokümanında var, kapsamda yok. |

**Operasyon**

| Eksik | Not |
|---|---|
| Editör paneli | Yapıldı: `scripts/editor.sh` (`tools/editor/index.html`) bu bilgisayarda açar; internete konmaz. Editör hesabıyla giriş; taslak, onay, düzeltme, geri çekme ve içerik durumu. Derin okuma panelden düzenlenmiyor. |
| Yayın gecikmesi uyarısı | Yapıldı: Editör Masası açılışta önümüzdeki 7 günde boş kalacak yerleri gösterir; `scripts/check_readiness.py` aynı kontrolü yapar (eksik varsa çıkış kodu 1), zamanlanmış bir göreve bağlanması gerekir. Gerçekleşen gecikmeler `analytics.daily_delays`'te. |
| 10 dil desteği | Yayında; içerik ince (bkz. §0) | Arayüz 10 dilde (String Catalog, Arapça sağdan sola denendi). Yayından önce: (1) `supabase/migrations/20261123120000_content_language.sql` canlıya uygulanmalı; uygulanmadan bu sürüm havuzu alamaz (`p_language` tanınmaz). (2) Her dil için en az bir haftalık onaylı içerik; yoksa o dilde okur "sayı gecikti" ekranını görür (`check_readiness.py --language all`). (3) App Store Connect'te her dil için ad, alt başlık, açıklama, anahtar kelimeler, ekran görüntüleri ve abonelik görünen adları. (4) Çeviriler ana dili konuşan biri tarafından gözden geçirilmeli. `supabase test db` Docker olmadığı için koşmadı. |
| Konsept dokümanındaki font | Doküman Instrument Serif diyor; uygulama New York kullanıyor. |

**İçerik (bugün)**

13 onaylı story (4 gelişme, 5 sana göre, 2 merak, 2 kültür), 2 Today I Learned, 2 soru kalıbı, 2 derin okuma. 18 kategorinin 4'ünde (`business`, `travel`, `arts`, `books`) hiç yazı yok. Bu havuz bir haftalık demo içindir; aşağıdaki hacim pilot ve lansman içindir. Güncel açığı görmek için:

```bash
python3 scripts/content_coverage.py --tier pilot
```

## 2. Ne kadar içerik hazırlanmalı

### Varsayımlar

- Premium okur günde 5 story okur (2 gelişme, 1 sana göre, 1 merak, 1 kültür); ücretsiz okur haftada 3 sayı.
- Okunan story bir daha gelmez. Today I Learned ve soru kalıpları herkese aynı gün aynıdır.
- Okur ortalama 3 konu seçer. 3 konulu okur bir konudan günde ~1/3 "sana göre" yazısı tüketir; tek konulu okur günde 1.
- Kişiselleştirmenin işlemesi için her yerde günde en az 3 aday olmalı; tek aday varsa herkes aynı yazıyı görür.
- Süre: gelişme ~90 sn, sana göre 90–120 sn, merak ~60 sn, kültür ~90 sn, Today I Learned ~20 sn, soru ~40 sn; toplam 7–10 dk.

### Hesap

| Tür | Kural | Pilot (14 gün, ≥3 konulu okur) | Lansman (30 gün koşu payı) |
|---|---|---|---|
| Önemli gelişme (güne bağlı) | Günde 4 (2 gündem + 2 bilim/sağlık/çevre/teknoloji) | 4/gün → **56** | 5/gün → **150/ay** |
| Önemli gelişme (zamansız yedek) | Haber az olduğu günler için | **10** | **20** |
| Sana göre | Konu başına koşu payı ÷ ortalama konu sayısı | 18 konu × 5 = **90** | 18 konu × 12 = **216** |
| Merak | Günde 1, her aileden aday | 5 aile × 4 = **20** | 5 aile × 8 = **40** |
| Kültür molası | Günde 1; kültür, tarih, sanat, kitaplar, yeme içme, seyahat | **20** | **40** |
| Today I Learned | Günde 1 | **14** | **30** |
| Soru kalıbı | Dönerek kullanılır | **7** | **14** |
| Derin okuma | Story'lerin ~üçte biri | **~40** | **~100** |
| **Toplam story** | | **~196** | **~316 zamansız + 150/ay güne bağlı** |

### Sürekli üretim (lansman sonrası, haftalık)

| Tür | Haftalık |
|---|---|
| Önemli gelişme | 35 (günde 5) |
| Sana göre | ~42 (18 konu × 7 gün ÷ 3 konu) |
| Merak | 7 |
| Kültür molası | 7 |
| Today I Learned | 7 |
| Derin okuma | ~15 |
| **Toplam** | **~110 parça/hafta**, yani her gün ~15 parçanın editörce gözden geçirilmesi |

Yapay zekâ taslakları (`scripts/draft_stories.py`) yazma yükünü alır; onay, kaynak kontrolü ve düzeltme editörde kalır. Kapasite yetmezse önce "sana göre" bankası küçültülür ve okurdan en az 3 konu seçmesi istenir (tek konulu okur bankayı üç kat hızlı tüketir).

### Önce hangi kategoriler

Onboarding'de en sık seçilecek konular henüz ölçülmedi. Pilotta ilk iki hafta her konuya eşit (5'er) hazırlanır; sonra onboarding seçim oranlarına göre dağıtılır. Bunun için onboarding cevaplarının ölçülmesi (yukarıdaki eksik) önce gelir.
