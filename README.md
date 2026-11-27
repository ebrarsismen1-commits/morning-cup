# Morning Cup

Her gün ilgi alanlarına göre seçilmiş, 7–10 dakikada tamamlanan ve gerçekten yeni bir şey öğreten kişisel günlük sayı.

## Durum

Platform: **iOS (SwiftUI, iOS 17+)**.

- **Faz 1:** Welcome → Interests → Today’s Cup → Reader → End of Issue, elle hazırlanmış örnek sayıyla.
- **Faz 2 (uygulama tarafı):** alt menü, Kaydedilenler (story ve derin okuma), “Daha fazla / Daha az buna benzer” geri bildirimi, Go Deeper, cihazda ölçüm kaydı, ortak içerik havuzu ve kişisel sayı seçimi. Havuz, editör onayı ve ölçüm Supabase'de; editörler şimdilik Supabase panelini kullanıyor.
- **İçerik hattı:** seçilmiş kaynak listesinden aday toplama, yapay zekâ taslağı, kalite kontrolü ve editör onayı (bkz. [İçerik hattı](#içerik-hattı)).
- **Faz 3'ten:** ana ekran ve kilit ekranı widget'ı (günün sayısının durumu, okumaya devam bağlantısı).

## Kişisel sayı nasıl seçilir?

İçerik, ortak havuzda (`ContentPool.json`) bir kez hazırlanır. Her story'nin bir türü (önemli gelişme, sana göre, merak, kültür), konu etiketleri, kaynakları ve yayın durumu (`draft`, `approved`, `withdrawn`) vardır. Yalnızca editörün onayladığı (`approved`) içerik seçilebilir.

`IssueComposer` sayıyı şu yerlere doldurur: 2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, Today I Learned ve günün sorusu. Her aday şöyle puanlanır:

- İlgi alanıyla eşleşme (en çok “Sana göre” yerinde)
- “Daha fazla / Daha az” geri bildirimlerinin etiket bazındaki toplamı; kaydedilen içerikler yarım ağırlıkla “daha fazla” sayılır. Eski sinyaller 60 günde yarıya iner, böylece okurun güncel ilgisi öne çıkar (aynı gün içinde ağırlık değişmez).
- Güne bağlı içerik zamansız içerikten önce gelir; havuz yetersizse zamansız içerik boşluğu doldurur
- Daha önce okunan story sona düşer
- Sayıda zaten seçilmiş bir etiket puan kaybettirir (konu çeşitliliği)

Onaylı olsa bile kalite kontrolünün engelleyici kurallarına takılan içerik (boş bölüm, kaynaksız ya da geçersiz kaynaklı story) seçilmez.

Puanı eşit adaylar, gün ve kimlikten üretilen sabit bir değerle sıralanır. Sayı ilk açılışta oluşturulup kaydedilir (`DailyIssueStore`) ve aynı gün tekrar açıldığında değişmez. Kayıt yalnızca kimlikleri tuttuğu için editörün düzeltmeleri açık sayılara da yansır, yayından kaldırılan story sayıdan çıkar. Bir yer için onaylı içerik yoksa sayı çıkarılmaz ve “Bugünün sayısı biraz gecikti” ekranı gösterilir.

## Geliştirme

Gereken: Xcode 16 veya üstü. `MorningCup.xcodeproj` dosyasını açıp `MorningCup` şemasını çalıştır. Proje klasör senkronizasyonu kullanır; `MorningCup/` altına eklenen dosyalar otomatik olarak derlemeye dahil olur.

Testler:

```bash
xcodebuild test -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17'
```

```
MorningCup/
  App/            Uygulama girişi, kök gezinme, AppModel, widget özeti
  Models/         Issue, Story, ContentPool, Interest
  Backend/        Supabase istemcisi (anonim oturum, RPC)
  Data/           İçerik havuzu, sayı seçimi (IssueComposer, IssueService), kalite kontrolü, günlük kayıt; ilerleme, kayıt, geri bildirim ve olay depoları
  Features/       Onboarding, TodaysCup, Reader, GoDeeper, Saved, EndOfIssue
  Resources/      ContentPool.json (örnek havuz), Assets, Fonts (Inter — OFL; başlıklar iOS'un New York fontuyla)
Common/           Uygulama ve widget'ın paylaştığı kod: Palette, WidgetSnapshot
MorningCupWidget/ Widget uzantısı (WidgetKit)
Config/           Entitlements (App Group) ve Info.plist ekleri
MorningCupTests/  Seçim kuralları, havuz içeriği, günlük kayıt, depo ve backend istemcisi testleri
supabase/         Şema (migrations), güvenlik testleri (tests), örnek veri (seed.sql)
```

Örnek içeriği değiştirmek için `MorningCup/Resources/ContentPool.json` dosyasını düzenle. Testler, onaylı her story'nin kaynaklı olduğunu, etiketlerin ilgi alanlarıyla eşleştiğini ve her ilgi alanı birleşiminde bir hafta boyunca 7–10 dakikalık tam bir sayı çıkabildiğini kontrol eder.

## Widget

Ana ekranda küçük ve orta boy, kilit ekranında dikdörtgen widget: günün sayısının durumu (hazır, devam ediyor, bitti, gecikti), okuma ilerlemesi ve sıradaki bölüm. Widget'a dokununca uygulama açılır ve okuma kaldığı yerden devam eder (`morningcup://today/continue`).

Widget içerik havuzuna ya da sunucuya hiç erişmez. Uygulama, sayı yüklendiğinde, sayfa değiştikçe ve arka plana geçerken küçük bir özeti (`WidgetSnapshot`) `group.com.ebrarsismen.MorningCup` App Group'una yazar; widget yalnızca onu okur. Gece yarısı widget kendiliğinden “Bugünün fincanı seni bekliyor” durumuna geçer. Widget olmadan da uygulama eksiksiz çalışır.

Gerçek cihazda çalıştırmak için Apple Developer hesabında App Group'u tanımlayıp iki hedefin de (uygulama ve `MorningCupWidgetExtension`) imzalama ayarlarında ekibini seç.

## İçerik hattı

```bash
python3 scripts/collect_candidates.py                       # 1. seçilmiş akışlardan günün adayları
# 2. scripts/drafts/candidates-<gün>.txt dosyasından istemediğin satırları sil
scripts/.venv/bin/python scripts/draft_stories.py --urls-file scripts/drafts/candidates-<gün>.txt   # 3. yapay zekâ taslakları
python3 scripts/check_content.py --supabase                 # 4. taslakların kalite raporu
# 5. Editör Masası'nda (scripts/editor.sh) düzelt ve onayla
python3 scripts/check_readiness.py                          # 6. önümüzdeki 7 günde sayı çıkacak mı?
```

**Günlük üretim (Claude ile).** İçerik her gün Claude ile bir sohbet oturumunda hazırlanır; API anahtarı gerekmez. Claude adayları toplar (`collect_candidates.py`), kaynak sayfaları gerçekten okuyarak taslakları yazar ve `scripts/drafts/<gün>-<dil>.json` olarak kaydeder (`scripts/quality.py` kurallarından geçmiş, okuma süresi onaylı havuzla aynı ölçüde). Editör Masası'nda **Taslak içe aktar** ile dosyayı seçersin: satırlar kendi editör oturumunla taslak olarak eklenir, engelleyici sorunu olan satır eklenmez, var olan kimliklere dokunulmaz ve Claude'un "bakman gereken yerler" notları gösterilir. Okuyup düzeltir ve onaylarsın. Dosya biçimi: `{"language": "tr", "stories": [...], "today_i_learned": [...], "question_templates": [...], "notes": {"<id>": "..."}}`, satırlar veritabanı alan adlarıyla (snake_case).

**Diller.** Uygulama 10 dilde (Türkçe, İngilizce, Almanca, Fransızca, İspanyolca, İtalyanca, Portekizce (Brezilya), Felemenkçe, Arapça, Japonca). Her dilin içerik havuzu ayrıdır: okur uygulamanın dilinde içerik görür, boş kalan yer başka dilden doldurulmaz. Taslağı başka dilde üretmek için `draft_stories.py --language de`, hazırlığı görmek için `check_readiness.py --language de` (ya da `all`); Editör Masası'nda üstteki "İçerik dili" seçimi listeyi, yeni taslakları, hazırlık uyarısını ve içerik durumunu o dile göre gösterir. Türkçe dışındaki kimlikler dil ekiyle biter (ör. `sleep-and-memory-de`).

- **Kaynak listesi:** `scripts/sources.json`. Yalnızca buradaki akışlar okunur; editör ekler ya da çıkarır. Daha önce önerilen linkler `scripts/drafts/seen.json` dosyasında tutulur ve tekrar önerilmez; `--supabase` ile zaten bir story'de kullanılan kaynaklar da elenir.
- **Taslak:** `draft_stories.py` her linki Claude ile okuyup story taslağı yazar, okunmayan kaynakları atar ve kalite kontrolünden geçmeyen taslağı eklemez. Taslaklar her zaman `draft` girer; onay editörde.
- **Kalite kontrolü:** aynı kurallar üç yerde: `scripts/quality.py` (taslak ve rapor), `ContentQuality.swift` (uygulama seçmeden önce) ve veritabanı (onay anında). Engelleyici: boş bölüm, etiketsiz story, kaynaksız ya da http(s) dışı kaynak, kaynaksız/bölümsüz derin okuma, 15–600 sn dışı okuma süresi. Uyarı: uzun başlık ya da bölüm, birden fazla cümlelik “Akılda kalsın”, metinle uyuşmayan okuma süresi, tekrarlanan ya da https olmayan kaynak. `python3 scripts/check_content.py` paketteki örnek havuzu denetler.
- **Yayın hazırlığı:** bir sayı 2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, 1 Today I Learned ve 1 soru ister; biri boşsa o gün kimseye sayı çıkmaz. `pool_readiness` her gün için onaylı aday sayısını verir. Editör Masası açılışta ve her kayıttan sonra boş kalacak günleri üstte kırmızıyla, 3'ten az adaylı yerleri sarıyla gösterir; "İçerik durumu" sekmesinde gün gün tablo vardır. `scripts/check_readiness.py` aynı kontrolü yapar ve eksik gün varsa 1 ile çıkar; her sabah bir zamanlanmış görevden çalıştırılabilir. Uygulama da sayı çıkmayan günü `issue_delayed` olayıyla bildirir (`analytics.daily_delays`).

## Backend (Supabase)

Şema, güvenlik kuralları ve örnek veri `supabase/` klasöründe. Uygulama, `MorningCup/Resources/Backend.plist` varsa sunucuya bağlanır; yoksa paketteki örnek havuzla ve cihazdaki ölçüm kaydıyla çalışır. Bu dosya repoda yoktur; örnek: `supabase/Backend.example.plist`.

- **İçerik:** `stories`, `today_i_learned`, `question_templates`. Okuyucular yalnızca onaylı ve yayın günü gelmiş içeriği görür. Günün havuzu `get_daily_pool(p_day)` ile uygulamanın beklediği biçimde döner.
- **Editör onayı:** Yalnızca `editors` tablosundaki kullanıcılar içeriği onaylayabilir ve onaylı içeriği düzeltebilir. Yapay zekâ taslaklarını ekleyen servis hesabı taslak ekleyebilir ama onaylayamaz ve onaylı içeriği değiştiremez. Kaynaksız story onaylanamaz. Silme yoktur; içerik `withdrawn` yapılarak yayından kaldırılır.
- **Okuyucu kimliği:** Uygulama anonim oturum açar; oturum Keychain'de saklanır. Hesaplar Faz 3'te bağlanacak.
- **Ölçüm:** Olaylar cihazda kuyruğa yazılır, `record_events` ile toplu ve tekrarsız gönderilir. Bağlantı yokken kuyrukta bekler. Kullanıcılar olayları okuyamaz; analiz `analytics.weekly_learners` (ana ölçüt), `analytics.weekly_issue_funnel`, `analytics.weekly_membership` (ücretsizden ücretliye dönüşüm), `analytics.onboarding_answers` (onboarding'de seçilen konular ve profil), `analytics.daily_delays` (sayı çıkmayan günler) ve `analytics.weekly_reminders` (sabah hatırlatması) görünümlerinden panelde okunur.
- **Bağlantı yokken:** Aynı günün havuzu cihazda saklanır; başlanan sayı çevrimdışı okunmaya devam eder. Hiç kayıt yoksa “İnternet bağlantısı yok” mesajı gösterilir.

Yerel geliştirme (Docker gerekir):

```bash
supabase start -x studio,logflare,vector,imgproxy,edge-runtime,storage-api,realtime,mailpit,supavisor,postgres-meta
```

```bash
supabase test db
```

`supabase start` çıktısındaki `API_URL` ve `PUBLISHABLE_KEY` değerlerini `Backend.plist` dosyasına yaz. Örnek içerik değişirse seed dosyasını yeniden üret:

```bash
python3 scripts/generate_seed.py > supabase/seed.sql
```

## Belgeler

- [MVP Scope](docs/mvp-scope.md) — ilk sürümün sınırı, özellikler, içerik modeli, planlar, yayına hazır olma ölçütleri ve teslim sırası

## Teslim sırası

1. **Okuma deneyimi** — elle hazırlanmış örnek sayı, Interests, Today’s Cup, Reader, End of Issue
2. **Çalışan pilot** — ortak havuz, editör onayı, temel kişiselleştirme, Go Deeper, Saved, ölçüm
3. **Ücretli MVP** — ücretsiz kota, abonelik, satın alma geri yükleme, Widget, yayın operasyonu
