begin;
select plan(11);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e7', 'editor-series@test.local'),
  ('00000000-0000-0000-0000-0000000000a7', 'reader-series@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e7');

-- Japonca havuz örnekte boş; yalnızca bu testin içeriği sayılır.
insert into public.series (id, language, title, summary, tags, status) values
  ('series-ok', 'ja', 'Enflasyon', 'Beş sabahta enflasyon.', '{economy}', 'approved'),
  ('series-draft', 'ja', 'Taslak seri', '', '{}', 'draft');

insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, is_evergreen, language, series_id, series_position)
values
  ('series-ep-1', 'interest', 'Bölüm 1', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{economy}', 90, 'approved', true, 'ja', 'series-ok', 1),
  ('series-ep-2', 'interest', 'Bölüm 2', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{economy}', 90, 'approved', true, 'ja', 'series-ok', 2),
  ('series-plain', 'interest', 'Seri dışı', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{economy}', 90, 'approved', true, 'ja', null, null);

select throws_ok(
  $$ insert into public.series (id, language, title, summary, tags, status) values ('series-empty', 'ja', 'Boş', ' ', '{economy}', 'approved') $$,
  '23514', null, 'Onaylı serinin özeti boş olamaz'
);
select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, language, series_id)
     values ('series-no-pos', 'interest', 'x', '-', '-', '-', '-', 60, true, 'ja', 'series-ok') $$,
  '23514', null, 'Bölümün sırası olmalı'
);
select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, language, series_id, series_position)
     values ('series-zero', 'interest', 'x', '-', '-', '-', '-', 60, true, 'ja', 'series-ok', 0) $$,
  '23514', null, 'Bölüm sırası 1''den başlar'
);
select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, publish_on, language, series_id, series_position)
     values ('series-dated', 'interest', 'x', '-', '-', '-', '-', 60, false, '2020-01-10', 'ja', 'series-ok', 3) $$,
  '23514', null, 'Bölüm zamansız olmalı'
);
select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, language, series_id, series_position)
     values ('series-dup', 'interest', 'x', '-', '-', '-', '-', 60, true, 'ja', 'series-ok', 2) $$,
  '23505', null, 'Aynı seride aynı sıra iki kez olamaz'
);

-- Hazırlık bölümleri saymaz: yalnızca seri dışı yazı "Sana göre" sayılır.
create temp view readiness as select interest from public.pool_readiness('2020-01-10', 1, 'ja');
grant select on readiness to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a7","role":"authenticated"}';

select ok(
  (public.get_daily_pool('2020-01-10', 'ja') -> 'stories')
    @> '[{"story":{"id":"series-ep-2","series":{"id":"series-ok","position":2}}}]',
  'Bölüm havuzda serisi ve sırasıyla gelir'
);
select ok(
  (public.get_daily_pool('2020-01-10', 'ja') -> 'stories') @> '[{"story":{"id":"series-plain","series":null}}]',
  'Seri dışı yazıda alan boştur'
);
select is(
  public.get_daily_pool('2020-01-10', 'ja') -> 'series',
  '[{"id":"series-ok","title":"Enflasyon","summary":"Beş sabahta enflasyon.","tags":["economy"]}]'::jsonb,
  'Havuz yalnızca onaylı serileri listeler'
);
select is((select count(*) from public.series where id = 'series-draft')::integer, 0, 'Okur taslak seriyi göremez');
select throws_ok(
  $$ insert into public.series (id, language, title) values ('series-reader', 'ja', 'Okur') $$,
  '42501', null, 'Okur seri ekleyemez'
);

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e7","role":"authenticated"}';

select is((select interest from readiness), 1, 'Hazırlık seri bölümlerini saymaz');

select * from finish();
rollback;
