# Morning Cup

Her gün ilgi alanlarına göre seçilmiş, 7–10 dakikada tamamlanan ve gerçekten yeni bir şey öğreten kişisel günlük sayı.

## Durum

Platform: **iOS (SwiftUI, iOS 17+)**.

- **Faz 1:** Welcome → Interests → Today’s Cup → Reader → End of Issue, elle hazırlanmış örnek sayıyla.
- **Faz 2 (uygulama tarafı):** alt menü, Kaydedilenler (story ve derin okuma), “Daha fazla / Daha az buna benzer” geri bildirimi, Go Deeper, cihazda ölçüm kaydı, ortak içerik havuzu ve kişisel sayı seçimi. Havuz, editör onayı ve ölçüm Supabase'de; editörler şimdilik Supabase panelini kullanıyor.

## Kişisel sayı nasıl seçilir?

İçerik, ortak havuzda (`ContentPool.json`) bir kez hazırlanır. Her story'nin bir türü (önemli gelişme, sana göre, merak, kültür), konu etiketleri, kaynakları ve yayın durumu (`draft`, `approved`, `withdrawn`) vardır. Yalnızca editörün onayladığı (`approved`) içerik seçilebilir.

`IssueComposer` sayıyı şu yerlere doldurur: 2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, Today I Learned ve günün sorusu. Her aday şöyle puanlanır:

- İlgi alanıyla eşleşme (en çok “Sana göre” yerinde)
- “Daha fazla / Daha az” geri bildirimlerinin etiket bazındaki toplamı
- Güne bağlı içerik zamansız içerikten önce gelir; havuz yetersizse zamansız içerik boşluğu doldurur
- Daha önce okunan story sona düşer
- Sayıda zaten seçilmiş bir etiket puan kaybettirir (konu çeşitliliği)

Puanı eşit adaylar, gün ve kimlikten üretilen sabit bir değerle sıralanır. Sayı ilk açılışta oluşturulup kaydedilir (`DailyIssueStore`) ve aynı gün tekrar açıldığında değişmez. Kayıt yalnızca kimlikleri tuttuğu için editörün düzeltmeleri açık sayılara da yansır, yayından kaldırılan story sayıdan çıkar. Bir yer için onaylı içerik yoksa sayı çıkarılmaz ve “Bugünün sayısı biraz gecikti” ekranı gösterilir.

## Geliştirme

Gereken: Xcode 16 veya üstü. `MorningCup.xcodeproj` dosyasını açıp `MorningCup` şemasını çalıştır. Proje klasör senkronizasyonu kullanır; `MorningCup/` altına eklenen dosyalar otomatik olarak derlemeye dahil olur.

Testler:

```bash
xcodebuild test -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17'
```

```
MorningCup/
  App/            Uygulama girişi, kök gezinme, AppModel
  Models/         Issue, Story, ContentPool, Interest
  Backend/        Supabase istemcisi (anonim oturum, RPC)
  Data/           İçerik havuzu, sayı seçimi (IssueComposer, IssueService), günlük kayıt; ilerleme, kayıt, geri bildirim ve olay depoları
  Features/       Onboarding, TodaysCup, Reader, GoDeeper, Saved, EndOfIssue
  Resources/      ContentPool.json (örnek havuz), Assets, Fonts (Inter — OFL; başlıklar iOS'un New York fontuyla)
MorningCupTests/  Seçim kuralları, havuz içeriği, günlük kayıt, depo ve backend istemcisi testleri
supabase/         Şema (migrations), güvenlik testleri (tests), örnek veri (seed.sql)
```

Örnek içeriği değiştirmek için `MorningCup/Resources/ContentPool.json` dosyasını düzenle. Testler, onaylı her story'nin kaynaklı olduğunu, etiketlerin ilgi alanlarıyla eşleştiğini ve her ilgi alanı birleşiminde bir hafta boyunca 7–10 dakikalık tam bir sayı çıkabildiğini kontrol eder.

## Backend (Supabase)

Şema, güvenlik kuralları ve örnek veri `supabase/` klasöründe. Uygulama, `MorningCup/Resources/Backend.plist` varsa sunucuya bağlanır; yoksa paketteki örnek havuzla ve cihazdaki ölçüm kaydıyla çalışır. Bu dosya repoda yoktur; örnek: `supabase/Backend.example.plist`.

- **İçerik:** `stories`, `today_i_learned`, `question_templates`. Okuyucular yalnızca onaylı ve yayın günü gelmiş içeriği görür. Günün havuzu `get_daily_pool(p_day)` ile uygulamanın beklediği biçimde döner.
- **Editör onayı:** Yalnızca `editors` tablosundaki kullanıcılar içeriği onaylayabilir ve onaylı içeriği düzeltebilir. Yapay zekâ taslaklarını ekleyen servis hesabı taslak ekleyebilir ama onaylayamaz ve onaylı içeriği değiştiremez. Kaynaksız story onaylanamaz. Silme yoktur; içerik `withdrawn` yapılarak yayından kaldırılır.
- **Okuyucu kimliği:** Uygulama anonim oturum açar; oturum Keychain'de saklanır. Hesaplar Faz 3'te bağlanacak.
- **Ölçüm:** Olaylar cihazda kuyruğa yazılır, `record_events` ile toplu ve tekrarsız gönderilir. Bağlantı yokken kuyrukta bekler. Kullanıcılar olayları okuyamaz; analiz `analytics.weekly_learners` (ana ölçüt), `analytics.weekly_issue_funnel` ve `analytics.weekly_membership` (ücretsizden ücretliye dönüşüm) görünümlerinden panelde okunur.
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
