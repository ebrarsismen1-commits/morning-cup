# Morning Cup — Kişiselleştirme ve seçim algoritması
23 Ekim 2026 · `IssueComposer` (MorningCup/Data/IssueComposer.swift)

**Soru:** Hangi okurun karşısına hangi yazı çıkar?
**Kısa cevap:** Herkes editörün onayladığı aynı havuzdan okur. Her sabah, havuzdaki her aday okurun profiline göre puanlanır ve sabit düzendeki yerler (2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, Today I Learned, günün sorusu) sırayla en yüksek puanlı adayla doldurulur. Seçim cihazda, belirlenimci yapılır: aynı gün, aynı girdiler her zaman aynı sayıyı verir.

## 1. Kategoriler

18 konu, 5 aile. Konular story etiketleridir; ham değerler kalıcıdır (değiştirilmez, yalnızca eklenir).

| Aile | Konular (etiket) |
|---|---|
| Gündem | Dünya (`world`), Ekonomi ve para (`economy`), İş ve girişim (`business`) |
| Teknoloji ve bilim | Teknoloji (`technology`), Yapay zekâ (`ai`), Bilim (`science`), Uzay (`space`) |
| Doğa ve beden | Doğa ve hayvanlar (`nature`), İklim ve çevre (`environment`), Sağlık (`health`) |
| Zihin ve gündelik hayat | Psikoloji (`psychology`), Gündelik hayat (`lifestyle`), Yeme içme (`food`), Seyahat ve şehirler (`travel`) |
| Kültür | Kültür (`culture`), Tarih (`history`), Sanat ve tasarım (`arts`), Kitaplar (`books`) |

Bir story 1–3 etiket taşır. Aynı ailedeki konular **komşu** sayılır.

## 2. Okur profili (onboarding'deki 4 soru)

| Soru | Seçenekler | Seçime etkisi |
|---|---|---|
| Bir yazıda seni en çok ne yakalar? | Dünyada ne olup bittiği · Nasıl işlediği · Tuhaf bir bilgi · Hayatıma dokunan şeyler | Her seçeneğin sevdiği konular +0,75 (en çok 2 konu) |
| Hangi konular sabahını güzelleştirir? | 18 konudan çoklu seçim (en az 1, önerilen 3+) | Doğrudan eşleşme ve komşu konular |
| Gündemle aran nasıl? | Her şeyden haberdar · Önemli olan yeter · Biraz uzak | Dünya/ekonomi/iş etiketli yazılara +1,5 / 0 / −2 |
| Seni ne kadar şaşırtalım? | Seçtiklerimde kalsın · Arada yeni şeyler · Sık sık şaşırt | Komşu çarpanı 0,5 / 1 / 1,5; keşif puanı −1,5 / +0,5 / +2 |

Hedef karışım (yaklaşık): ilgi alanı / komşu / keşif = 85/10/5, 70/20/10, 50/30/20. Bu oranlar zorlanmaz, puanların ortaya çıkardığı eğilimdir; Profil'deki "Seçkini nasıl yapıyoruz?" ekranı bunu "yaklaşık" diye gösterir.

Son adımda okur, cevaplarına göre seçilmiş ilk sayının içindekiler sayfasını görür (kaydedilmeden seçilir; Bugün ekranında aynen açılır).

## 3. Akış

1. **Kaynak:** günün havuzu (`get_daily_pool` ya da paketteki havuz): onaylı, bugüne ait ya da zamansız içerik.
2. **Süzme:** yalnızca `approved`; her yer için yalnızca o türdeki story (`development`, `interest`, `curiosity`, `culture`); aynı story bir sayıda bir kez.
3. **Puanlama:** her aday için bileşenli puan (`ScoreBreakdown`, aşağıda).
4. **Seçim:** yerler sırayla, açgözlü: her yer en yüksek puanlıyı alır; seçilenlerin etiketleri sonraki yerlerin çeşitlilik cezasını belirler. Eşitlikte gün+kimlik karmasından gelen küçük, kararlı bir değer.
5. **Kayıt:** sayı kimliklerle saklanır (editör düzeltmeleri açık sayıya da yansır); aynı gün sayı değişmez.

## 4. Puan bileşenleri

`yer ağırlığı`: sana göre 3, merak ve kültür 1,5, gelişme 1. `keşif yeri`: merak ve kültür molası.

| Bileşen | Kural | Ağırlık |
|---|---|---|
| İlgi alanı | doğrudan eşleşen konu sayısı (en çok 2) × yer ağırlığı | — |
| Komşu | doğrudan eşleşme yoksa ve aynı aileden bir konu varsa | 0,75 × yer ağırlığı × komşu çarpanı |
| Keşif | ilgi alanı seçilmiş, story ne doğrudan ne komşu; yalnızca keşif yerlerinde | sürpriz düzeyine göre −1,5 / +0,5 / +2 |
| Okuma amacı | amacın sevdiği konular (en çok 2) | 0,75 |
| Gündem tonu | dünya/ekonomi/iş etiketi varsa | +1,5 / 0 / −2 |
| Geri bildirim | etiketlerin "daha fazla/az" toplamı | −3 … +3 |
| Kayıtlar | kaydedilen story'lerin etiket sayısı × 0,5 | en çok 1,5 |
| Tazelik | bugüne ait (zamansız değil) | +1 |
| Okunmuş | daha önce okunduysa | −10 |
| Çeşitlilik | sayıda seçilmiş her ortak etiket −1,5; her ortak aile −0,5 | — |
| Eşitlik bozucu | gün+kimlik karması | 0 … 0,5 |

Ağırlıklar tek yerde: `IssueComposer.Weights`. Davranışı değiştirmek için yeniden eğitim gerekmez; ağırlık ayarlanır, testler çalıştırılır.

## 5. Örnek okurlar (paketteki havuzla, `ReaderScenarioTests`)

| Okur | Profil | Ne çıkar, neden |
|---|---|---|
| Uzay meraklısı | Uzay + Bilim · nasıl işlediği · gündemden uzak · seçtiklerimde kalsın | "Sana göre": **Voyager 1** (iki doğrudan eşleşme × 3 + amaç) |
| Gündem takipçisi | Ekonomi + Dünya · dünyada ne olduğu · her şeyden haberdar | Gelişmelerde **Bulgaristan avroya geçti** (iki doğrudan eşleşme + amaç + gündem tonu + tazelik) |
| Hayatın içinden | Sağlık + Psikoloji · hayatıma dokunan · gündemden uzak | Gelişmede **sıtma aşısı** (sağlık); "sana göre"de uyku değil **erteleme**: sıtma yazısı sağlık ve bilimi zaten getirdiği için çeşitlilik cezası uyku yazısını geri iter |

## 6. Sınırlar ve sonraki adımlar

- Havuz küçük (13 onaylı story); bazı yerlerde aday sayısı 2–3, bu yüzden profil farkı özellikle "sana göre" ve gelişme yerlerinde görünür. Havuz büyüdükçe fark artar; yeni kategoriler (iş, yapay zekâ, seyahat, kitaplar…) için henüz yazı yok.
- Okuma süresi ve okumayı yarıda bırakma gibi örtük sinyaller henüz kullanılmıyor; olaylar (`page_viewed`, `reading_session`) zaten toplanıyor.
- Onboarding cevapları sunucuya gönderilmiyor; analiz için yeni olay adı ve migration gerekir.
- "Bu yazı neden karşımda?" açıklaması story düzeyinde gösterilmiyor; `ScoreBreakdown` buna hazır.
