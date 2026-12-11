# Morning Cup — Kişiselleştirme ve seçim algoritması
23 Ekim 2026, son güncelleme 11 Aralık 2026 · `IssueComposer` (MorningCup/Data/IssueComposer.swift)

**Soru:** Hangi okurun karşısına hangi yazı çıkar?
**Kısa cevap:** Herkes editörün onayladığı aynı havuzdan okur. Her sabah, havuzdaki her aday okurun profiline göre puanlanır ve sabit düzendeki yerler (2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, Today I Learned, günün sorusu) sırayla en yüksek puanlı adayla doldurulur. Seçim cihazda, belirlenimci yapılır: aynı gün, aynı girdiler her zaman aynı sayıyı verir.

## 1. Kategoriler

22 konu, 5 aile. Konular story etiketleridir; ham değerler kalıcıdır (değiştirilmez, yalnızca eklenir).

| Aile | Konular (etiket) |
|---|---|
| Gündem | Dünya (`world`), Ekonomi ve para (`economy`), İş ve girişim (`business`) |
| Teknoloji ve bilim | Teknoloji (`technology`), Yapay zekâ (`ai`), Bilim (`science`), Uzay (`space`) |
| Doğa ve beden | Doğa ve hayvanlar (`nature`), İklim ve çevre (`environment`), Sağlık (`health`) |
| Zihin ve gündelik hayat | Psikoloji (`psychology`), Gündelik hayat (`lifestyle`), Yeme içme (`food`), Seyahat ve şehirler (`travel`), Spor (`sports`), Felsefe ve fikirler (`philosophy`) |
| Kültür | Kültür (`culture`), Tarih (`history`), Sanat ve tasarım (`arts`), Kitaplar (`books`), Müzik (`music`), Sinema ve dizi (`film`) |

Bir story 1–3 etiket taşır. Aynı ailedeki konular **komşu** sayılır.

## 2. Okur profili (onboarding'deki 4 soru)

| Soru | Seçenekler | Seçime etkisi |
|---|---|---|
| Bir yazıda seni en çok ne yakalar? | Dünyada ne olup bittiği · Nasıl işlediği · Tuhaf bir bilgi · Hayatıma dokunan şeyler (çoklu seçim, geçilebilir) | Seçilen amaçların sevdiği konuların birleşimi +0,75 (en çok 2 konu) |
| Hangi konular sabahını güzelleştirir? | 22 konudan çoklu seçim (en az 1, önerilen 3+); premium okur "Diğer" ile en çok 3 kendi konusunu yazar | Doğrudan eşleşme ve komşu konular; kendi konusu §4'te |
| Gündemle aran nasıl? | Her şeyden haberdar · Önemli olan yeter · Biraz uzak | Dünya/ekonomi/iş etiketli yazılara +1,5 / 0 / −2 |
| Seni ne kadar şaşırtalım? | Seçtiklerimde kalsın · Arada yeni şeyler · Sık sık şaşırt | Komşu çarpanı 0,5 / 1 / 1,5; keşif puanı −1,5 / +0,5 / +2; yeni konu puanı 0 / +0,5 / +1. Başlangıç noktasıdır: okurun keşif yazılarıyla ne yaptığı bunu ±1 kaydırır (§6) |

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
| Okuma amacı | seçilen amaçların sevdiği konular (en çok 2) | 0,75 |
| Kendi konusu (premium) | story'nin `custom:<anahtar>` etiketi okurun "Diğer" ile yazdığı konuyla eşleşiyor | 2 × yer ağırlığı |
| Gündem tonu | dünya/ekonomi/iş etiketi varsa | +1,5 / 0 / −2 |
| Öğrenilmiş ilgi | etiketlerin öğrenilmiş eğilim toplamı (§5) | −3 … +3 |
| Yakın konuda öğrenilmiş ilgi | yazının konularıyla aynı aileden, yazıda geçmeyen konulardaki **pozitif** eğilimin toplamı × 0,25 (§6) | 0 … +1 |
| Keşif ayarı | keşif adayıysa (yukarıdaki "Keşif" koşulu), keşif yerlerinde: okurun keşif yazılarını bitirme/geçme oranı (§6) | −1 … +1 |
| Yeni konu | yazının konularından biri son 30 günün sayılarında hiç çıkmadıysa; yalnızca keşif yerlerinde, en az 7 geçmiş sayı varsa (§6) | sürpriz düzeyine göre 0 / +0,5 / +1 |
| Tazelik | bugüne ait (zamansız değil) | +1 |
| Yorgunluk | son 3 günün sayılarında etiketin her tekrarı (etiket başı en çok 3) | −0,3 her biri, toplam en çok −1,2 |
| Okunmuş | daha önce okunduysa | −10 |
| Çeşitlilik | sayıda seçilmiş her ortak etiket −1,5; her ortak aile −0,5 | — |
| Eşitlik bozucu | gün+kimlik karması | 0 … 0,5 |

**Kendi konusu:** premium okur ilgi alanlarında listede olmayan bir konuyu yazabilir ("Diğer", en çok 3). Liste sunucuya gider (`set_custom_interests`); editörler haftanın en çok istenenlerini `python3 scripts/custom_interests.py` ile görür ve bu konular için yazı hazırlar. Yazı normal bir konu etiketinin yanında `custom:<anahtar>` etiketini taşır (ör. `["culture", "custom:satranc"]`); anahtar büyük/küçük harf ve aksan farkı gözetmez (`CustomInterest.key`, `quality.custom_interest_key`). Premium bitince kendi konuları kayıtlı kalır ama seçime katılmaz.

**Soğuk başlangıç:** okur hiç ilgi alanı seçmediyse okuma amacının sevdiği konular yarım ağırlıkla ilgi alanı sayılır (ilgi alanı, komşu ve keşif bileşenleri buna göre hesaplanır).

Ağırlıklar tek yerde: `IssueComposer.Weights`. Davranışı değiştirmek için yeniden eğitim gerekmez; ağırlık ayarlanır, testler çalıştırılır.

## 5. Öğrenilmiş ilgi (`InterestModel`)

Okurun ne söylediği ve ne yaptığı, etiket başına tek bir eğilim puanında toplanır. Her sinyal zamanla söner: **yarı ömür 21 gün** (üç hafta önceki bir sinyal yarı etkilidir). Günler tam gün sayılır; aynı gün içinde ağırlık değişmez, sayı gün boyu sabit kalır. Böylece ilgisi değişen okurun seçkisi de değişir.

| Sinyal | Nereden | Ağırlık |
|---|---|---|
| Daha fazla buna benzer | Okuyucu alt çubuğu | +1 |
| Daha az buna benzer | Okuyucu alt çubuğu | −1,5 |
| Kaydetme | Kaydet (story ve derin okuma kaydı ayrı sayılır) | +0,5 |
| Derin okumayı açma | Go Deeper | +0,5 |
| Sonuna kadar okuma | Story sayfasında okuma süresinin %60'ı (en az 20 sn) kalmak | +0,3 |
| Hızla geçme | Story sayfasında 8 saniyeden az kalmak | −0,3 |
| Cümle vurgulama | Okuyucuda cümleye dokunup vurgulamak; aynı yazıdan günde bir kez sayılır | +0,75 |
| Vurguya not | O günkü vurgulardan birinde not varsa, vurgunun üstüne | +0,25 |

Vurgu sinyali ayrı bir depoda tutulmaz, doğrudan vurgulardan (`HighlightStore`, vurguyla saklanan `tags`) türetilir: vurgu kaldırılınca sinyal de kalkar. Etiket alanı eklenmeden önceki vurgular sayılmaz. "Öğrendiklerimizi sıfırla" kayıtlar gibi vurguları da silmez; onlar saymaya devam eder.

"Daha az" bilerek "daha fazla"dan ağırdır: istenmeyen konuyu göstermek, istenen konuyu kaçırmaktan daha çok güven kaybettirir.

**Öneri:** okurun seçmediği bir konuda eğilim 1,5'i geçerse Profil'de "Son zamanlarda ilgini çekenler" altında önerilir (en çok 3 konu); tek dokunuşla ilgi alanına eklenir. Öneri, "daha fazla" + kaydetme ya da birkaç kez sonuna kadar okuma gibi tekrar eden bir davranış ister; tek bir okuma yetmez.

Profil → "Seçkini nasıl yapıyoruz?" → "Öğrendiklerimizi sıfırla" geri bildirimleri ve okuma sinyallerini siler (kayıtlar kalır).

## 6. Keşif: seçki okurun bilmediğini nasıl bulur

Keşfet sekmesi kaldırıldı (11 Aralık 2026); keşif işini seçkinin kendisi yapar. Dört parça:

**Yakın konuya yayılım.** Öğrenilmiş eğilim yalnızca birebir aynı etikete işlemez: bir konudaki pozitif eğilimin %25'i aynı ailedeki diğer konulara yansır (toplamı en çok +1; `Weights.learnedSpill`, `learnedSpillLimit`). Uzay yazılarını bitiren okurda Bilim ve Teknoloji de yükselir. Negatif eğilim yayılmaz: "daha az" denen konu komşularını cezalandırmaz. Yayılım seçim sırasında hesaplanır; Profil'deki konu önerilerine (§5) girmez.

**Yeni konu.** Merak ve kültür molası yerlerinde, konularından biri okura son 30 günün sayılarında hiç gösterilmemiş yazı puan alır (`SurpriseLevel.noveltyWeight`). Geçmiş, cihazdaki sayı kayıtlarından okunur (`DailyIssueStore`, 30 gün). En az 7 geçmiş sayı gerekir (`IssueService.noveltyMinimumIssues`): yeni okura her konu yenidir, puan anlamsız olurdu. Sayı kaydı artık her yazının etiketlerini de saklar (`IssueRecord.tags`); bugüne ait bir yazı ertesi günün havuzunda olmadığı için yorgunluk ve yeni konu hesabı etiketleri kayıttan okur (eski kayıtlarda günün havuzundan).

**Kendini ayarlayan sürpriz.** Onboarding'deki "Seni ne kadar şaşırtalım?" cevabı başlangıç noktasıdır. Okurun keşif yerlerinde, ilgi alanlarının ve komşularının dışından gelen yazılarla son 30 günde ne yaptığı keşif puanını kaydırır (`InterestModel.discoveryAdjustment`):

`ayar = (bitirilen − hızla geçilen) / (bitirilen + hızla geçilen)`, en az 3 sonuç varsa; yoksa 0. Aralık −1 … +1.

"Sık sık şaşırt" deyip keşifleri hep geçen okurda keşif +2'den +1'e iner; "seçtiklerimde kalsın" deyip bitiren okurda −1,5'ten −0,5'e çıkar. Okurun cevabı değişmez, ekranda da aynı görünür. Hangi sinyalin keşif yerinden geldiği, sinyalle saklanan yer bilgisinden (`InterestSignal.slot`) anlaşılır; bu alan eklenmeden önceki sinyaller sayılmaz.

**Vurgular.** §5'teki tabloda.

Kullanılmayanlar ve nedeni: quiz sonucu (doğru bilmek ilgi göstermek değildir; soru başına sonuç da saklanmıyor), okuma saati (sayı günde bir kez ve sabit uzunlukta), benzer okurlara dayalı öneri (sunucuda yeni veri toplamak gerekir). Today I Learned kişisel değildir: konu etiketi yoktur, tazelik ve karma değeriyle seçilir.

Bu parçaların hiçbiri yeni analitik olay eklemez; hepsi cihazdaki depolardan türetilir. Sayı gün içinde bir kez oluşturulup saklandığı için gün içinde değişmez.

## 7. Örnek okurlar (paketteki havuzla, `ReaderScenarioTests`)

| Okur | Profil | Ne çıkar, neden |
|---|---|---|
| Uzay meraklısı | Uzay + Bilim · nasıl işlediği · gündemden uzak · seçtiklerimde kalsın | "Sana göre": **Voyager 1** (iki doğrudan eşleşme × 3 + amaç) |
| Gündem takipçisi | Ekonomi + Dünya · dünyada ne olduğu · her şeyden haberdar | Gelişmelerde **Bulgaristan avroya geçti** (iki doğrudan eşleşme + amaç + gündem tonu + tazelik) |
| Hayatın içinden | Sağlık + Psikoloji · hayatıma dokunan · gündemden uzak | Gelişmede **sıtma aşısı** (sağlık); "sana göre"de uyku değil **erteleme**: sıtma yazısı sağlık ve bilimi zaten getirdiği için çeşitlilik cezası uyku yazısını geri iter |

## 8. Sınırlar ve sonraki adımlar

- Havuz küçük (13 onaylı story); bazı yerlerde aday sayısı 2–3, bu yüzden profil farkı özellikle "sana göre" ve gelişme yerlerinde görünür. Havuz büyüdükçe fark artar; yeni kategoriler (iş, yapay zekâ, seyahat, kitaplar…) için henüz yazı yok.
- Keşif parçalarının (yeni konu, keşif ayarı) etkisi merak ve kültür yerlerindeki aday sayısına bağlıdır; ikişer adayla çoğu gün aynı yazı seçilir.
- Öğrenilmiş ilgi cihazda ve, okur Apple ile giriş yaptıysa, hesabında (`ReaderStateDocument`). Ağırlıklar tahmindir, pilot verisiyle ayarlanmalı (ör. hangi sinyal ertesi gün geri gelmeyi en iyi öngörüyor).
- İçerik hacmi ve açık: `docs/launch-gaps.md`, `scripts/content_coverage.py`.
- Onboarding cevapları `onboarding_completed` olayıyla sunucuya gider; konu ve profil oranları `analytics.onboarding_answers` görünümünde.
- "Bu yazı neden karşımda?": sayı oluşturulurken her seçilen story için puana gerçekten katkı veren bileşenler `SelectionReasons` olarak kayda yazılır (`IssueRecord.reasons`) ve okuma ekranında açılan sayfada sade cümlelerle gösterilir. Gerekçe seçildiği anın gerekçesidir; okur sonradan tercih değiştirse de değişmez. Bu özellikten önce oluşturulmuş sayılarda düğme görünmez. Yeni bileşenlerin gerekçeleri: vurgulanan konular (`highlighted`), ilgi gösterilen yakın konular (`learnedAdjacent`), son bir ayda gösterilmemiş konu (`novel`), keşfe açılan yer (`discoveryEarned`).
