begin;
select plan(40);

-- Test kullanıcıları: bir okuyucu, bir başka okuyucu ve bir editör.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'reader@test.local'),
  ('00000000-0000-0000-0000-00000000000b', 'other@test.local'),
  ('00000000-0000-0000-0000-00000000000e', 'editor@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-00000000000e');

-- Günlük içerik: biri bugün, biri yarın yayımlanacak (ikisi de onaylı).
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, publish_on)
values
  ('test-today', 'development', 'Bugün', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{world}', 90, 'approved', public.istanbul_today()),
  ('test-tomorrow', 'development', 'Yarın', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{world}', 90, 'approved', public.istanbul_today() + 1);

-- ---------------------------------------------------------------- API yüzeyi
select is(
  (select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef),
  0, 'API''ye açık public şemasında security definer fonksiyon yok'
);
select ok(not has_function_privilege('anon', 'private.record_events(jsonb)', 'EXECUTE'), 'Oturumsuz kullanıcı olay kaydını doğrudan çalıştıramaz');
select ok(not has_schema_privilege('anon', 'private', 'USAGE'), 'Oturumsuz kullanıcı private şemasına erişemez');

-- ---------------------------------------------------------------- Okuyucu
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

select ok(
  (select count(*) from public.stories where status <> 'approved') = 0,
  'Okuyucu taslak ve kaldırılmış story görmez'
);
select ok(exists (select 1 from public.stories where id = 'eu-ai-act'), 'Okuyucu onaylı örnek story''yi görür');
select ok(not exists (select 1 from public.stories where id = 'goldfish-memory'), 'Yayından kaldırılan story görünmez');
select ok(not exists (select 1 from public.stories where id = 'draft-example'), 'Taslak story görünmez');
select ok(exists (select 1 from public.stories where id = 'test-today'), 'Bugün yayımlanan story görünür');
select ok(not exists (select 1 from public.stories where id = 'test-tomorrow'), 'Yarın yayımlanacak story bugün görünmez');

select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen)
     values ('reader-insert', 'curiosity', 'x', '-', '-', '-', '-', 60, true) $$,
  '42501', null, 'Okuyucu story ekleyemez'
);

update public.stories set title = 'Değiştirildi' where id = 'eu-ai-act';
reset role;
select is((select title from public.stories where id = 'eu-ai-act'), 'Yapay zekâ için ilk kapsamlı yasa adım adım yürürlüğe giriyor', 'Okuyucu story düzeltemez');
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';

-- Günün havuzu
select is(jsonb_array_length(public.get_daily_pool(public.istanbul_today()) -> 'stories'), 14, 'Havuz 13 onaylı örnek + bugünkü story''yi içerir');
select ok(
  not (public.get_daily_pool(public.istanbul_today()) -> 'stories') @> '[{"story":{"id":"test-tomorrow"}}]',
  'Yarının içeriği bugün istenemez'
);
select is(
  public.get_daily_pool(public.istanbul_today()) #>> '{stories,0,story,whatHappened}' is not null, true,
  'Havuz uygulamanın beklediği alan adlarını kullanır'
);
select is(jsonb_array_length(public.get_daily_pool(public.istanbul_today()) -> 'todayILearned'), 2, 'İki kısa bilgi döner');
select is(jsonb_array_length(public.get_daily_pool(public.istanbul_today()) -> 'questions'), 2, 'İki soru kalıbı döner');

-- Olaylar
select is(
  public.record_events('[{"client_event_id":"11111111-1111-1111-1111-111111111111","name":"issue_started","issue_id":"issue-x","occurred_at":"2026-10-13T08:00:00Z"},
                         {"client_event_id":"11111111-1111-1111-1111-111111111112","name":"issue_completed","issue_id":"issue-x","occurred_at":"2026-10-13T08:09:00Z"}]'),
  2, 'Okuyucu olaylarını toplu gönderir'
);
select is(
  public.record_events('[{"client_event_id":"11111111-1111-1111-1111-111111111111","name":"issue_started","issue_id":"issue-x","occurred_at":"2026-10-13T08:00:00Z"}]'),
  0, 'Tekrar gönderilen olay çift kaydedilmez'
);
select throws_ok(
  $$ select public.record_events('[{"client_event_id":"33333333-3333-3333-3333-333333333333","name":"made_up_event","occurred_at":"2026-10-13T08:00:00Z"}]') $$,
  '23514', null, 'Bilinmeyen olay adı reddedilir'
);
select throws_ok($$ select * from public.events $$, '42501', null, 'Okuyucu olayları okuyamaz');
select throws_ok(
  $$ insert into public.events (client_event_id, name, occurred_at) values ('44444444-4444-4444-4444-444444444444', 'issue_started', now()) $$,
  '42501', null, 'Tabloya doğrudan yazılamaz'
);
reset role;
select is(
  (select array_agg(distinct user_id) from public.events where client_event_id::text like '11111111-%'),
  array['00000000-0000-0000-0000-00000000000a'::uuid],
  'Olaylar gönderen kullanıcıya yazılır'
);
set local role anon;
set local request.jwt.claims = '{"role":"anon"}';
select throws_ok($$ select public.record_events('[]') $$, '42501', null, 'Oturumsuz olay gönderilemez');

-- ---------------------------------------------------------------- Servis hesabı (yapay zekâ taslakları)
reset role;
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';

select lives_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, publish_on, ai_drafted)
     values ('ai-draft', 'development', 'Taslak', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{world}', 90, public.istanbul_today(), true) $$,
  'Servis hesabı taslak ekleyebilir'
);
select throws_ok(
  $$ update public.stories set status = 'approved' where id = 'ai-draft' $$,
  '42501', 'Yalnızca editörler içerik onaylayabilir', 'Servis hesabı içerik onaylayamaz'
);
select throws_ok(
  $$ update public.stories set title = 'Otomatik düzeltme' where id = 'eu-ai-act' $$,
  '42501', 'Onaylı içeriği yalnızca editörler değiştirebilir', 'Servis hesabı onaylı içeriği değiştiremez'
);
select lives_ok(
  $$ update public.stories set image = '{"url":"https://upload.wikimedia.org/a.jpg","credit":"Fotoğrafçı","license":"CC BY 4.0","sourceUrl":"https://commons.wikimedia.org/wiki/File:A.jpg"}'
     where id = 'ai-draft' $$,
  'Servis hesabı taslağa görsel ekleyebilir'
);
select throws_ok(
  $$ update public.stories set image = '{"url":"http://example.org/a.jpg","credit":"Fotoğrafçı"}' where id = 'ai-draft' $$,
  '23514', null, 'Görsel adresi https olmalı'
);
select throws_ok(
  $$ update public.stories set image = '{"url":"https://upload.wikimedia.org/a.jpg","credit":" "}' where id = 'ai-draft' $$,
  '23514', null, 'Hak sahibi yazılmadan görsel eklenemez'
);

-- ---------------------------------------------------------------- Editör
reset role;
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000e","role":"authenticated"}';

select ok(exists (select 1 from public.stories where id = 'ai-draft'), 'Editör taslakları görür');
update public.stories set status = 'approved' where id = 'ai-draft';
select is(
  (select approved_by from public.stories where id = 'ai-draft'),
  '00000000-0000-0000-0000-00000000000e'::uuid,
  'Onaylayan editör kaydedilir'
);
update public.stories set status = 'withdrawn' where id = 'ai-draft';
select is(
  (select approved_at from public.stories where id = 'ai-draft'), null,
  'Yayından kaldırınca onay bilgisi temizlenir'
);
select throws_ok(
  $$ update public.stories set status = 'approved', sources = '[]' where id = 'draft-example' $$,
  '23514', null, 'Kaynaksız story onaylanamaz'
);

-- Kalite kontrolü: eksik içerik taslak olarak kalabilir ama onaylanamaz.
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, is_evergreen)
values ('quality-draft', 'curiosity', 'Eksik', '   ', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{science}', 60, true);
select ok(exists (select 1 from public.stories where id = 'quality-draft'), 'Eksik story taslak olarak kaydedilebilir');
select throws_ok(
  $$ update public.stories set status = 'approved' where id = 'quality-draft' $$,
  '23514', null, 'Boş bölümü olan story onaylanamaz'
);
select throws_ok(
  $$ update public.stories set status = 'approved', what_happened = 'Metin', sources = '[{"title":"K","url":"javascript:alert(1)"}]'
     where id = 'quality-draft' $$,
  '23514', null, 'Web dışı kaynakla story onaylanamaz'
);
select throws_ok(
  $$ update public.stories set status = 'approved', what_happened = 'Metin', deep_dive = '{"title":"D","intro":"-","sections":[],"sources":[],"readingSeconds":200}'
     where id = 'quality-draft' $$,
  '23514', null, 'Kaynaksız derin okumayla story onaylanamaz'
);
select throws_ok(
  $$ insert into public.today_i_learned (id, title, body, source, reading_seconds, is_evergreen, status)
     values ('quality-til', 'Kısa bilgi', '', '{"title":"K","url":"https://example.org"}', 20, true, 'approved') $$,
  '23514', null, 'Metni boş kısa bilgi onaylanamaz'
);

-- ---------------------------------------------------------------- Görsel havuzda
reset role;
update public.stories set image = '{"url":"https://upload.wikimedia.org/b.jpg","credit":"Arşiv"}' where id = 'eu-ai-act';
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}';
select ok(
  (public.get_daily_pool(public.istanbul_today()) -> 'stories') @> '[{"story":{"id":"eu-ai-act","image":{"url":"https://upload.wikimedia.org/b.jpg","credit":"Arşiv"}}}]',
  'Havuz story görselini ve hak sahibini döner'
);
select ok(
  (select bool_and(s -> 'story' ? 'image') from jsonb_array_elements(public.get_daily_pool(public.istanbul_today()) -> 'stories') s),
  'Görseli olmayan story''lerde de image alanı (null) bulunur'
);
reset role;

select * from finish();
rollback;
