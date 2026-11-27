# Morning Cup — MVP Scope
6 Ekim 2026 · İlk sürüm kapsamı

**Ürün vaadi:** Kullanıcıya her gün ilgi alanlarına göre seçilmiş, 7–10 dakikada tamamlanan ve gerçekten yeni bir şey öğreten kişisel bir günlük sayı sunmak.

**Doğrulanacak hipotez:** Kullanıcılar ne okuyacaklarını seçmek zorunda kalmadan sunulan bu sayıyı tamamlar ve sonraki günlerde tekrar gelir.

## 1. İlk sürümün sınırı

Önerilen başlangıç: **Türkçe, tek mobil platform, sınırlı pilot kullanıcı grubu.** Platform seçimi henüz açık.

Günlük sayı için başlangıç yapısı:

- 2 önemli gelişme
- İlgi alanından 1 konu
- 1 gündem dışı merak içeriği
- 1 kültür molası
- Kısa “Today I Learned”
- Günün sorusu

Böylece **5 ana story + 2 kısa bölüm** sunulur. Ana okuma 7–10 dakika hedefler; isteğe bağlı Go Deeper bu süreye dahil değildir.

## 2. MVP’ye dahil özellikler

| Alan | Teslim edilecek kapsam |
|---|---|
| Welcome ve Interests | Ürün vaadini anlatan kısa giriş, ilgi alanı seçimi ve sonradan değiştirme |
| Today’s Cup | Tarih, tahmini okuma süresi, ilerleme ve okumaya başla/devam et |
| Story Reader | Dokunarak ilerleme, geri gitme, kaynak bağlantıları ve kaldığı yeri koruma |
| İçerik yapısı | Ne oldu, gerekli bağlam, neden önemli ve öğrenilecek temel fikir |
| Go Deeper | Seçili story’lerde önceden hazırlanmış ve onaylanmış 3–5 dakikalık derin okuma |
| Saved | İçeriği kaydetme, kaldırma ve yeniden okuma |
| Geri bildirim | “More like this” ve “Less like this”; sonraki sayı seçimlerine etki |
| End of Issue | Açık tamamlanma ekranı ve isteğe bağlı “Yeni bir şey öğrendin mi?” sorusu |
| Temel Widget | Günün sayısının durumu ve uygulamada okumaya devam bağlantısı |
| Hesap ve ayarlar | Tercihlerin, kayıtların ve üyeliğin korunması; çıkış ve hesap silme |
| Üyelik | Ücretsiz hak takibi, abonelik durumu ve satın alma geri yükleme |

**Temel akış:** Welcome → Interests → Today’s Cup → Story Reader → End of Issue. Go Deeper ve Saved, okumayı bölmeden erişilen yan akışlardır.

## 3. İçerik ve kişiselleştirme

İçerik, **ortak günlük havuzda bir kez hazırlanır**. Kullanıcıya uygun içerikler bu havuzdan seçilir.

İlk sürümde:

- Sınırlı, seçilmiş kaynak listesi kullanılır.
- Yapay zekâ taslaklarına yayın öncesi insan onayı verilir.
- Her story’nin kaynakları, konu etiketleri ve yayın durumu bulunur.
- Seçim; ilgi alanı, açık geri bildirim, konu çeşitliliği ve daha önce okunmuş içeriklere dayanır.
- Aynı gün tekrar açıldığında sayı değişmez.
- Editör içerik düzeltebilir veya yayından kaldırabilir.
- Havuz yetersizse uygun, onaylı zamansız içerik kullanılır; yeterli içerik yoksa yayın gecikmesi açıkça gösterilir.

Gelişmiş öneri algoritması ilk sürüm için gerekli değildir.

## 4. Ücretsiz ve ücretli plan

**Başlangıç önerisi:**

| Ücretsiz | Premium |
|---|---|
| Haftada 3 yeni sayı | Her gün 1 yeni sayı |
| İlk sayı hemen erişilebilir | Günlük kişiselleştirilmiş seçim |
| Erişilen sayılarda Go Deeper, Saved ve geri bildirim | Aynı özelliklere günlük erişim |

Hak, yeni sayıya ilk kez başlandığında tüketilir. Tekrar açılış hak harcamaz; başlanan sayı yarıda kilitlenmez. Kullanılmayan haklar devretmez.

**Lansman fiyatı (Türkiye): 99,99 TL/ay ya da 799,99 TL/yıl (aylığa göre %33 ucuz), ikisinde de 7 gün ücretsiz deneme.** Önce 29,90 TL, sonra 49,99 TL/ay düşünülmüştü. 26 Kasım 2026'da yükseltildi: 49,99 TL yaklaşık 1 dolardı, Spotify'ın (115 TL) ve yerli seçki ve öğrenme uygulamalarının (80–130 TL) altında kalıyordu (Project Scale 2027, Faz 01). Türkiye fiyatı elle belirlenir. Diğer ülkeler, o ülkenin dilinde içerik açılana kadar Apple'ın otomatik eşitlemesinde kalır, sonra elle fiyatlanır. Ücretsiz deneme abonelik grubunda okur başına bir kez kullanılır. Fiyat, ödeme isteği ölçüldükçe gözden geçirilir.

## 5. Kapsam dışı

Sonsuz akış, sosyal profil, yorumlar, kullanıcı içerikleri, AI sohbet, sesli okuma, çoklu dil, gelişmiş arşiv araması, streak/puan sistemi, kullanıcı başına yeniden içerik üretimi ve kapsamlı öneri modelleri sonraki sürümlere bırakılır.

## 6. Yayına hazır olma ölçütleri

- Kullanıcı ilgi seçip ilk sayısını baştan sona tamamlayabilir.
- Uygulamayı kapatıp açtığında aynı sayı ve okuma konumu korunur.
- Go Deeper’dan dönüşte ana okumaya kaldığı yerden devam edilir.
- Her yayımlanan story kaynaklı ve editör onaylıdır.
- Sayı bittiğinde otomatik yeni içerik başlamaz.
- Ücretsiz haklar çift tüketilmez; abonelik ve geri yükleme doğru çalışır.
- Yayın gecikmesi, bağlantı kesilmesi ve boş Saved durumları anlaşılırdır.
- Widget olmadan da temel deneyim eksiksiz tamamlanabilir.

## 7. Başarı ölçümü

**Ana ölçüt:** Haftada en az bir sayı tamamlayan ve yeni bir şey öğrendiğini belirten tekil kullanıcı sayısı. Geri bildirim yanıt oranı ayrıca izlenir.

Destekleyici ölçütler:

- İlk sayıyı tamamlama oranı
- Başlanan sayıların tamamlanma oranı
- İlk okumadan sonraki 7. gün geri dönüş
- Aktif ana okuma süresi
- Ücretsizden ücretliye dönüşüm
- İçerik hataları, yayın aksamaları ve toplam içerik maliyeti

Sayısal başarı eşikleri pilot öncesinde belirlenir; henüz ölçülmüş sonuç veya kabul edilmiş hedef yoktur.

## 8. Teslim sırası

**1 — Okuma deneyimi:** Elle hazırlanmış örnek sayı, Interests, Today’s Cup, Reader ve End of Issue.

**2 — Çalışan pilot:** Ortak havuz, editör onayı, temel kişiselleştirme, Go Deeper, Saved, ilerleme ve ölçüm.

**3 — Ücretli MVP:** Ücretsiz kota, abonelik, satın alma geri yükleme, temel Widget ve yayın operasyonu kontrolleri.

MVP’nin tamamlanması, bu üç aşamanın kabul ölçütleriyle birlikte çalışmasıdır.
