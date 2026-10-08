# Morning Cup

Her gün ilgi alanlarına göre seçilmiş, 7–10 dakikada tamamlanan ve gerçekten yeni bir şey öğreten kişisel günlük sayı.

## Durum

Platform: **iOS (SwiftUI, iOS 17+)**. Faz 1 iskeleti hazır: Welcome → Interests → Today’s Cup → Reader → End of Issue, elle hazırlanmış örnek sayıyla.

## Geliştirme

Gereken: Xcode 16 veya üstü. `MorningCup.xcodeproj` dosyasını açıp `MorningCup` şemasını çalıştır. Proje klasör senkronizasyonu kullanır; `MorningCup/` altına eklenen dosyalar otomatik olarak derlemeye dahil olur.

Testler:

```bash
xcodebuild test -project MorningCup.xcodeproj -scheme MorningCup -destination 'platform=iOS Simulator,name=iPhone 17'
```

```
MorningCup/
  App/            Uygulama girişi, kök gezinme, AppModel
  Models/         Issue, Story, Interest
  Data/           IssueProvider (Faz 1: paketten örnek sayı), tercih ve okuma ilerlemesi depoları
  Features/       Onboarding, TodaysCup, Reader, EndOfIssue
  Resources/      SampleIssue.json, Assets
MorningCupTests/  İlerleme kalıcılığı ve örnek sayı yapısı testleri
```

Örnek sayıyı değiştirmek için `MorningCup/Resources/SampleIssue.json` dosyasını düzenle. Testler, sayının 5 ana story + 2 kısa bölüm yapısına, 7–10 dakika hedefine ve her story'nin kaynaklı olmasına uyduğunu kontrol eder.

## Belgeler

- [MVP Scope](docs/mvp-scope.md) — ilk sürümün sınırı, özellikler, içerik modeli, planlar, yayına hazır olma ölçütleri ve teslim sırası

## Teslim sırası

1. **Okuma deneyimi** — elle hazırlanmış örnek sayı, Interests, Today’s Cup, Reader, End of Issue
2. **Çalışan pilot** — ortak havuz, editör onayı, temel kişiselleştirme, Go Deeper, Saved, ölçüm
3. **Ücretli MVP** — ücretsiz kota, abonelik, satın alma geri yükleme, Widget, yayın operasyonu
