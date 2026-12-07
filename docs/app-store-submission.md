# Morning Cup 1.0 — App Store incelemesine gönderim

26 Kasım 2026. Bu sürüm için kontrol listesi ve App Store Connect'e girilecek metinler. Eksiklerin genel listesi `docs/launch-gaps.md`'de.

> **Kurucu kararları (26 Kasım 2026, Project Scale 2027 Faz 01):**
> - 1.0, 10 dille çıkıyor (PR #20); gönderim bu yüzden ertelendi.
> - Birincil kategori Eğitim, ikincil Kitaplar.
> - Türkiye fiyatı 99,99 TL/ay ve 799,99 TL/yıl.
> - Açıklama artık "gündemden" haber vaat etmiyor.
>
> Aşağıdaki "Bugün denetlenenler" tablosu PR #20 birleşmeden önceki `main` içindir; birleşmeden sonra testler yeniden koşulmalı. Diğer dillerin mağaza metinleri `docs/app-store-metadata.md`'de.

## Bugün denetlenenler

| Konu | Sonuç |
|---|---|
| Testler (`xcodebuild test`, iPhone 17) | 156 geçti, 0 kaldı. StoreKit testleri ayrıca koşuldu. |
| Release derlemesi (generic iOS, imzasız) | Başarılı. Yalnızca iki Swift 6 eşzamanlılık uyarısı var (`Palette`, `AppModel.flushEvents`); davranışı etkilemiyor. |
| Canlı Supabase (`Backend.plist`'teki proje) | Anonim giriş ve Apple sağlayıcısı açık. `get_daily_pool` önümüzdeki 8 günün her biri için dolu havuz döndürüyor (288 sana göre, 167 kültür, 126 merak, 4 gelişme, 14 TIL, 7 soru). `record_events` çalışıyor. `pool_readiness` var, yani `20261108120000` migration'ı uygulanmış. `delete-account` fonksiyonu yayında ve anonim kullanıcıyı siliyor. |
| Kullanım Koşulları / Gizlilik Politikası | İki sayfa da açılıyor; gizlilik metni `PrivacyInfo.xcprivacy` ile uyumlu. |
| Paywall (kural 3.1.2) | Fiyat, dönem, deneme sonrası tutar, otomatik yenileme metni, geri yükleme, koşullar ve gizlilik bağlantıları ekranda. |
| Hesap silme (kural 5.1.1(v)) | Profil → Hesap → Hesabımı sil; Apple ile yeniden doğrulayıp belirteci iptal ediyor. |
| İkon | 1024×1024, alfa kanalı yok. |
| Şifreleme beyanı | `ITSAppUsesNonExemptEncryption = NO` Info.plist'te; App Store Connect yeniden sormaz. |
| Sürüm | `MARKETING_VERSION 1.0`, `CURRENT_PROJECT_VERSION 1`, uygulama ve widget'ta aynı. Takım `BD7CG2C5RV`. |

Buradan denetlenemeyenler: `delete-account` için Apple anahtarı sırları (`APPLE_TEAM_ID`, `APPLE_KEY_ID`, `APPLE_PRIVATE_KEY`, `APPLE_BUNDLE_ID`) ayarlı mı; Apple ile girmiş gerçek bir hesabın silinmesi; App Store Connect'teki ürünler.

## Gönderimden önce (sırayla)

0. **10 dil hazırlığı (PR #20):**
   - PR #20 güncel `main` ile birleşip testleri geçsin.
   - Migration'ları canlıya bu sırayla uygula: önce `supabase/migrations/20261123120000_content_language.sql`, sonra `20261126120000_open_content_languages.sql`. Uygulanmazsa yeni sürüm günün havuzunu alamaz. Eski sürüm etkilenmez.
   - 1.0'da açılacak her dil için onaylı en az bir haftalık içerik olsun: `scripts/check_readiness.py --language <dil>` çıkış kodu 0 vermeli.
   - Hazır dili Editör Masası'nda **"Okura açık"** anahtarıyla aç. Uygulama açık diller listesini sunucudan alır; dil açmak ya da kapatmak yeni sürüm gerektirmez. Açık olmayan dilin okuru Türkçe içerik alır. İngilizce bir inceleme cihazı da Türkçe okur.
   - O dilin mağaza metni "yazılar şimdilik Türkçe" demeli (`docs/app-store-metadata.md`).
   - **Paid Apps sözleşmesi, vergi ve banka bilgisi** App Store Connect → Business'ta etkin olmalı. Değilse abonelikler incelemede yüklenmez.
1. **Arşivi güncel `main`'den ve `Backend.plist` olan kopyadan al.** `Backend.plist` gitignore'da; yalnızca ana klasörde (`~/Developer/morning-cup`) var. O klasör `origin/main`'in 3 commit gerisinde (takım imzası ve sabah bildirimi eksik). Önce:
   ```bash
   git -C ~/Developer/morning-cup pull --ff-only
   ```
   `Backend.plist` olmadan arşivlenen uygulama sunucuya hiç bağlanmaz: Apple ile giriş ve hesap silme görünmez, içerik paketteki 13 yazıyla sınırlı kalır.
2. **Apple ile girişi bir kez gerçek cihazda dene** (Profil → Hesap → Apple ile giriş, sonra Hesabımı sil). Silme hata verirse `delete-account` sırları eksiktir:
   ```bash
   supabase secrets set APPLE_TEAM_ID=BD7CG2C5RV APPLE_KEY_ID=… APPLE_BUNDLE_ID=com.ebrarsismen.MorningCup APPLE_PRIVATE_KEY="$(cat AuthKey_XXXX.p8)"
   ```
3. **Xcode → Product → Archive** (şema MorningCup, hedef "Any iOS Device"). Otomatik imzalama App ID'ye Sign in with Apple ve App Group yeteneklerini ekler. Organizer → Distribute App → App Store Connect → Upload.
4. **App Store Connect → Abonelikler**: tek grup içinde aynı seviyede üç ürün:
   - `com.ebrarsismen.MorningCup.premium.monthly`: 99,99 TL / ay, tanıtım teklifi "Ücretsiz deneme, 1 hafta"
   - `com.ebrarsismen.MorningCup.premium.yearly`: 799,99 TL / yıl, aynı deneme
   - `com.ebrarsismen.MorningCup.premium.weekly`: 29,99 TL / hafta, **deneme yok** (8 Aralık 2026 kararı)

   Fiyatlandırmada temel ülke **Türkiye**, fiyat elle girilir. Diğer ülkeler şimdilik Apple'ın otomatik eşitlemesinde kalır; ABD yaklaşık 1,99 $/ay olur. Bir ülkenin dilinde içerik açılınca o ülke elle fiyatlanır: ABD 7,99 $ / 59,99 $, İngiltere 6,99 £ / 49,99 £, Almanya 7,99 € / 59,99 € (Faz 01 fiyat matrisi).
   Her ürüne görünen ad, açıklama ve **inceleme ekran görüntüsü** (paywall) gerekir; durum "Gönderime hazır" olmalı.
5. **Sürüm sayfasındaki "Uygulama İçi Satın Alımlar ve Abonelikler" bölümünden iki aboneliği seç.** İlk abonelikler uygulamanın ilk sürümüyle birlikte gönderilmek zorunda; seçilmezse ürünler incelemede yüklenmez ve uygulama reddedilir.
6. Aşağıdaki metinleri gir, yüklenen build'i seç, **Gönder**.

## App Store Connect alanları

**Uygulama bilgileri**
- Ad: Morning Cup
- Alt başlık (en çok 30 karakter): Her sabah 7–10 dakikalık sayı
- Kategori: Eğitim (birincil), Kitaplar (ikincil)
- Gizlilik Politikası URL'si: https://morningcupapp.github.io/gizlilik.html
- Destek URL'si: https://morningcupapp.github.io (destek e-postası: morningcupapp@gmail.com)
- Yaş sınırı: anketteki her cevap "Yok" → 4+. Çocuk kategorisini seçme.

**Açıklama (taslak)**

> Morning Cup her sabah sana özel, 7–10 dakikada bitecek kısa bir sayı hazırlar: dünyayı anlamana yardım eden iki büyük fikir ya da önemli gelişme, ilgi alanlarına göre seçilmiş bir yazı, bir merak durağı, bir kültür molası, günün bilgisi ve üzerine düşünmen için bir soru.
>
> Her yazı editörden geçer ve kaynaklarıyla gelir. Sayı bittiğinde bitti: sonsuz akış yok.
>
> • İlgi alanlarını seç; Morning Cup ne okuduğuna ve "daha fazla / daha az böyle" geri bildirimine göre seçkiyi ayarlar.
> • "Bu yazı neden karşımda?" ile bir yazının neden seçildiğini gör.
> • Merak ettiğin konuda derin okumaya geç, sonra kaldığın yerden devam et.
> • Beğendiklerini kaydet; ana ekran aracıyla günün sayısına tek dokunuşla dön.
> • İstersen her sabah seçtiğin saatte hatırlatma al.
>
> Ücretsiz planda haftada 3 sayı okuyabilirsin. Premium ile her gün yeni bir sayı gelir; aylık ve yıllık planlar bir hafta ücretsiz denemeyle başlar. Abonelik otomatik yenilenir; yenilemeden en az 24 saat önce App Store hesap ayarlarından iptal edebilirsin.
>
> Kullanım Koşulları: https://morningcupapp.github.io/kosullar.html
> Gizlilik Politikası: https://morningcupapp.github.io/gizlilik.html

- Anahtar kelimeler (en çok 100 karakter): `genel kültür,merak,bilgi,kültür,okuma,öğren,kitap,tarih,bilim,sanat,felsefe,günlük,psikoloji,uzay`. Ad ve alt başlıktaki kelimeler (morning, cup, sabah, sayı) tekrar edilmez, çünkü Apple onları zaten arar.
- Tanıtım metni: Her sabah 7–10 dakikada biten, sana göre seçilmiş bir sayı.

**App Privacy (gizlilik etiketleri)**: `PrivacyInfo.xcprivacy` ile aynı olmalı.
- Veri toplanıyor mu: Evet
- **Kullanıcı Kimliği** → Uygulama İşlevselliği, Analiz · kimliğe bağlı · izleme yok
- **Ürün Etkileşimi** (Kullanım Verileri altında) → Uygulama İşlevselliği, Analiz · kimliğe bağlı · izleme yok
- **Satın Alma Geçmişi** → Uygulama İşlevselliği, Analiz · kimliğe bağlı · izleme yok
- Başka tür seçilmez. İzleme: Hayır.

**Ekran görüntüleri**: 6.9" (iPhone 17 Pro Max, 1320×2868) zorunlu; küçük boyutlar ondan türetilir. Önerilen sıra: Bugün sekmesi, okuma ekranı, "Bu yazı neden karşımda?", sayı sonu, Kaydedilenler, widget.

**İnceleme bilgileri**
- Giriş gerekiyor mu: Hayır (demo hesap gerekmez).
- İletişim: kendi adın, telefonun ve e-postan.
- Notlar (İngilizce, olduğu gibi yapıştır):

```
Morning Cup is a daily reading issue (7–10 minutes). The interface is available in 10 languages.
Stories are written in Turkish; [LIST THE CONTENT LANGUAGES OPENED IN THIS BUILD] are also
available and can be chosen under Profil (Profile) → Okuma dili (Reading language). A reader whose
language has no content yet reads the Turkish edition. No login is required: the app creates an
anonymous session on first launch, so no demo account is needed.

How to review:
1. Pick a few interests on the welcome screens; today's issue appears on the "Bugün" (Today) tab.
2. Tap the issue to read it page by page. "Bu yazı neden karşımda?" under a story title explains
   why it was picked. The issue ends on an end-of-issue screen; no new content starts automatically.

Subscriptions: the free plan allows 3 new issues per week (weeks start on Monday). The paywall
opens once those are used, or any time from Profil (Profile) → Üyelik → "Premium'a geç". Monthly and yearly
auto-renewable plans, each with a one-week free trial. "Satın alımları geri yükle" (Restore
Purchases), Terms of Use and Privacy Policy links are on the paywall.

Sign in with Apple is optional (Profil → Hesap) and only syncs reading data across devices.
Account deletion: Profil → Hesap → "Hesabımı sil". It re-authenticates with Apple, revokes the
Apple token, then deletes the account and its data on our server.

Morning reminders are local notifications and off by default; they can be turned on under
Profil, and are offered once on the end-of-issue screen.

All stories are written and approved by our editors and show their sources in the app.
```

## Gönderdikten sonra

- İnceleme sürerken her gün sayı çıkmalı: `scripts/check_readiness.py`'ı her sabah çalıştır (editör anahtarı `scripts/.env`'de) ya da Editör Masası'nın açılış uyarısına bak. Bunu açık her dil için `--language <dil>` ile yap. Şu an güne bağlı gelişme yazısı yok; 4 zamansız gelişme yazısı dönerek kullanılıyor, okur birkaç gün içinde tekrar görür.
- Supabase'te **e-posta ile kayıt** açık; uygulama bunu kullanmıyor. Authentication → Providers → Email kapatılırsa publishable anahtarla dışarıdan hesap açılamaz.
