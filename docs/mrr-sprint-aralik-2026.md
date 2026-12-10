# Aralık 2026 gelir sprinti

10 Aralık 2026'da dört başlıkta (gelir/ürün, büyüme/ASO, içerik/elde tutma, veri/finans) yapılan denetimin sonucu. Rakamların yanında kaynağı yazar: **doğrulandı** (kaynak), **tahmin** ya da **varsayım**.

## 1. Hedef gerçekçi mi?

Hayır: yalnızca Türkiye'den, reklam bütçesi olmadan 31 Aralık'a kadar 1.000 $ MRR gerçekçi değil.

| | Aylık brüt | Aylık net (%15 komisyon) |
|---|---|---|
| TR aylık ₺99,99 | 1,96 $ | 1,39 $ |
| TR yıllık ₺799,99 | 1,31 $ | 0,93 $ (peşin yaklaşık 11,1 $) |
| ABD aylık 7,99 $ | 7,99 $ | 6,79 $ |

- Kur 51 ₺/$ alındı (Aralık başı ortalaması yaklaşık 50,9; doğrulandı, poundsterlinglive.com).
- %15 komisyon Small Business Program'a kayıtlıysak geçerli (varsayım; App Store Connect'ten kontrol edilecek). %30'da TR aylık net 1,14 $ olur.
- 1.000 $ net MRR için yaklaşık 720 TR aylık abone, ya da 860 (yarı aylık, yarı yıllık) gerekir.
- İndirmeden ödemeye dönüşüm: freemium medyanı %2,1, Eğitim/iOS %3,1 (doğrulandı, RevenueCat State of Subscription Apps 2026). Türkiye için yaklaşık %1 (tahmin).
- Bu oranlarla 23.000–86.000 indirme gerekir. Deneme 7 gün sürdüğü için Aralık'ta ödemeye dönmesi gereken deneme en geç 24 Aralık'ta başlamalı.
- Organik çabayla 14 günde 1.000–4.000 indirme, 10–80 ödeyen, 15–110 $ MRR beklenir (tahmin).

Kendi rakamlarımız bilinmiyor: canlı Supabase projesine bu oturumdan erişilemedi. Gerçek indirme, deneme ve satın alma sayıları App Store Connect'ten ve `analytics.weekly_membership` görünümünden alınınca bu tablo güncellenmeli.

## 2. Strateji

Hedefi nakit ve ödeyen sayısı olarak yeniden kurmak:

1. **Aralık hedefi:** 31 Aralık'a kadar 1.000 $ net nakit (yaklaşık 90 yıllık satış) ve 50–100 ödeyen abone. 1.000 $ MRR hedefi 2027'nin ilk yarısına taşınır.
2. **Yılbaşı yıllık kampanyası:** "2027'de her sabah 10 dakika oku". Peşin ödemeli, ilk yılı indirimli teklif kodu (ör. `2027OKU`). Peşin teklif hemen tahsil edildiği için satış penceresi 24 Aralık'tan 31 Aralık'a uzar. Teklif kodları bağlantıyla kullanılır, uygulama güncellemesi gerekmez (doğrulandı, Apple yardım sayfası, 10 Aralık 2026).
3. **Dönüşüm sızıntılarını kapatmak:** bu daldaki kod değişiklikleri (bölüm 3).
4. **İçerik sürekliliği:** deneme haftasında "gecikti" ekranı görülmemeli (bölüm 4).
5. **ABD fiyatı:** `docs/app-store-submission.md` ABD fiyatının hâlâ otomatik eşitlemede (yaklaşık 1,99 $) olduğunu söylüyor. 7,99 $'a alınması abone başına geliri beş katına çıkarır; ama İngilizce içerik bir haftada tekrara düşüyor. Önce İngilizce günlük içerik, sonra fiyat.

## 3. Bu dalda yapılan kod değişiklikleri

| Değişiklik | Dosya |
|---|---|
| Satın alma olayı artık ürünü, ekranın açılma nedenini ve deneme/ödeme ayrımını yazar (`ürün\|neden\|trial/paid`); yeni olay adı ve migration yok | `Features/Membership/PaywallView.swift` |
| Ödeme ekranındaki açıklama cümlesi nedene göre değişir (dinleme, arşiv, Keşfet, kendi konun) | aynı dosya |
| Sayı sonu ekranında ücretsiz okura "Her sabah okumak için Premium'u dene" düğmesi; hakkı biten okura "yarın sabah hazır" yerine doğru cümle | `Features/EndOfIssue/EndOfIssueView.swift` |
| Üçüncü sayısını bitiren okurdan cihazda bir kez App Store puanı istenir ("Pek değil" diyen okura sorulmaz) | aynı dosya |
| Onboarding deneme teklifi, fiyatlar yüklenmeden "görüldü" sayılmaz | `Features/Onboarding/OnboardingFlow.swift` |
| Profil → Üyelik'te "Teklif kodu kullan" (App Store'un kendi kod ekranı) | `Features/Profile/ProfileView.swift` |
| Haftalık özetten açılan ödeme ekranı ayrı ölçülür | `Features/WeeklyRecap/WeeklyRecapView.swift` |

7 yeni metin 10 dilde kataloğa eklendi. Derleme ve bütün testler geçti. Yeni sürüm olarak App Review'dan geçmesi gerekir. Gerçek cihazda denenmedi; puan isteği ve kod ekranı simülatörde görünmez.

Sonraya bırakılanlar: satın alma başladı/iptal/hata olayları (migration gerekir), akşam "seri bozulmasın" bildirimi, deneme bitmeden değer özeti, paylaşım kartına bağlantı, onboarding'de hatırlatma izni.

## 4. Kurucunun yapması gerekenler

Öncelik sırasıyla:

1. **Bugün:** editör panelinde Türkçe "önemli gelişme" havuzunu kontrol et. `docs/launch-gaps.md`'ye göre tarihli yazılar 10 Aralık'ta bitiyor; onaylı yazı olmayan gün okur "gecikti" ekranını görür. `python3 scripts/check_readiness.py --language all` her sabah çalıştırılmalı.
2. App Store Connect'ten son 30 günün indirme, deneme başlatma ve ücretli abone sayılarını ve Small Business Program durumunu çıkar.
3. Yılbaşı teklif kodunun fiyatına karar ver ve teklifi App Store Connect'te oluştur.
4. Bu dalı 1.0.3 olarak incelemeye gönder.
5. Tanıtım metnini güncelle (inceleme gerektirmez) ve bir sonraki sürümle başlık/alt başlık/anahtar kelimeleri değiştir (bölüm 5).
6. Aşağıdaki paylaşımları kendi adınla yayınla; 15–20 kitap/kültür hesabına kod karşılığı iş birliği öner.

## 5. App Store metinleri (öneri)

- **Başlık (25):** `Morning Cup: Günlük Okuma`
- **Alt başlık (28):** `Sabah 10 dakika genel kültür`
- **Anahtar kelimeler (100):** `merak,bilgi,öğren,tarih,bilim,sanat,felsefe,psikoloji,uzay,kitap,makale,dergi,alışkanlık,ilginç,quiz`
- **Tanıtım metni (148):** `Her sabah 7–10 dakikada biten, sana göre seçilmiş bir sayı: büyük fikirler, merak, kültür. Haftada 3 sayı ücretsiz; Premium'u 1 hafta ücretsiz dene.`
- **İlk üç ekran görüntüsü başlığı:** "Her sabah 10 dakikada biten bir sayı" / "Sana göre seçilir, kaynaklarıyla gelir" / "Sayı biter. Sonsuz akış yok."

Anahtar kelime hacimleri ölçülmedi (tahmin).

## 6. Paylaşım taslakları (onay bekliyor, hiçbiri yayınlanmadı)

**X / LinkedIn**
> Sabah telefonu elime alınca 40 dakika kayboluyordum. Ben de biten bir şey yaptım: Morning Cup. Her sabah 7–10 dakikalık bir sayı: iki büyük fikir, bir merak yazısı, bir kültür molası, günün sorusu. Sayı bitince biter. Sonsuz akış yok. Haftada 3 sayı ücretsiz. [bağlantı]

**Reels / TikTok açıklaması**
> Bugün ne öğrendim? 30 saniyede anlatıyorum. Devamı bu sabahki Morning Cup sayısında: 10 dakika, kaynaklarıyla, editörden geçmiş. Kaydırmak yerine bitirmek isteyenlere. Good morning. [bağlantı]

**Topluluk (Ekşi, Reddit)**
> Tek kişilik bir ekip olarak bir okuma uygulaması yaptım, dürüst geri bildirim arıyorum. Morning Cup her sabah ilgi alanlarına göre 7–10 dakikalık bir sayı hazırlıyor; her yazının kaynağı var, "Bu yazı neden karşımda?" diye sorabiliyorsun. Haftada 3 sayı ücretsiz, reklam yok. Neyi eksik bulduğunuzu yazarsanız sevinirim. [bağlantı]

**Yılbaşı kampanyası**
> **2027'de her sabah 10 dakika oku.**
> Yeni yıl kararı büyük olmak zorunda değil. Her sabah bir kahve süresi kadar: iki büyük fikir, bir merak, bir kültür molası. Bitince biter.
> 31 Aralık'a kadar yıllık Premium'da ilk yıl ₺___. Kod: 2027OKU
> Your cup is ready. [kod bağlantısı]
