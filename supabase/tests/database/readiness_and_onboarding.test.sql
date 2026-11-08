begin;
select plan(14);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e2', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000a2', 'reader@test.local'),
  ('00000000-0000-0000-0000-0000000000b2', 'other@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e2');

-- ---------------------------------------------------------------- Hazırlık
-- Örnek havuz (seed): 4 önemli gelişme, 5 sana göre, 2 merak, 2 kültür, 2 TIL, 2 soru; hepsi zamansız.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}';

select is((select count(*)::int from public.pool_readiness()), 7, 'Varsayılan olarak bugünden itibaren 7 gün');
select is((select day from public.pool_readiness() limit 1), public.istanbul_today(), 'İlk gün bugün');
select is(
  (select count(*)::int from public.pool_readiness() where cardinality(missing) > 0), 0,
  'Örnek havuzla hiçbir gün eksik yer yok'
);
select ok(
  (select thin @> array['Merak', 'Kültür molası'] from public.pool_readiness() limit 1),
  'İki adaylı merak ve kültür yerleri ince sayılır'
);

-- Kültür story'leri geri çekilince her gün kültür yeri eksik görünür; yarına tarihli bir kültür
-- story'si yalnızca yarını kurtarır.
reset role;
update public.stories set status = 'withdrawn' where kind = 'culture';
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, publish_on)
values ('test-culture-tomorrow', 'culture', 'Yarın', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{culture}', 90, 'approved', public.istanbul_today() + 1);
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e2","role":"authenticated"}';

select is(
  (select missing from public.pool_readiness() where day = public.istanbul_today()), array['Kültür molası'],
  'Kültür story''si kalmayan gün eksik görünür'
);
select is(
  (select missing from public.pool_readiness() where day = public.istanbul_today() + 1), '{}'::text[],
  'O güne tarihli story o günü tamamlar'
);
select is(
  (select culture from public.pool_readiness() where day = public.istanbul_today() + 1), 1,
  'Aday sayısı tarihli story''yi sayar'
);
select throws_ok($$ select * from public.pool_readiness(null, 0) $$, '22023', null, 'Gün sayısı sınırlıdır');

-- Okur yayımlanmamış içeriğin varlığını öğrenemez.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}';
select throws_ok($$ select * from public.pool_readiness() $$, '42501', null, 'Okur hazırlığı göremez');
set local role anon;
select throws_ok($$ select * from public.pool_readiness() $$, '42501', null, 'Girişsiz istek hazırlığı göremez');

-- ---------------------------------------------------------------- Onboarding cevapları
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}';
select is(public.record_events(jsonb_build_array(
  jsonb_build_object('client_event_id', gen_random_uuid(), 'name', 'onboarding_completed',
    'value', '{"interests":["ai","space"],"motivation":null,"news_appetite":"light","surprise":"balanced"}',
    'occurred_at', now())
)), 1, 'Onboarding cevapları kaydedilir');
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b2","role":"authenticated"}';
select is(public.record_events(jsonb_build_array(
  jsonb_build_object('client_event_id', gen_random_uuid(), 'name', 'onboarding_completed',
    'value', '{"interests":["ai"],"motivation":"wonder","news_appetite":"everything","surprise":"balanced"}',
    'occurred_at', now() - interval '1 hour'),
  -- Bozuk değer görünümü bozmaz.
  jsonb_build_object('client_event_id', gen_random_uuid(), 'name', 'onboarding_completed',
    'value', 'bozuk', 'occurred_at', now()),
  jsonb_build_object('client_event_id', gen_random_uuid(), 'name', 'issue_delayed',
    'issue_id', 'issue-2026-11-08', 'value', 'Kültür molası', 'occurred_at', now())
)), 3, 'Gecikme olayı da kaydedilir');

reset role;
select is(
  (select readers from analytics.onboarding_answers where question = 'interest' and answer = 'ai'), 2::bigint,
  'Konu seçimleri okur başına sayılır; bozuk olay yok sayılır'
);
select is(
  (select array_agg(answer || ':' || share_percent order by answer) from analytics.onboarding_answers where question = 'motivation'),
  array['skipped:50.0', 'wonder:50.0'],
  'Okuma amacını geçen okur ayrı sayılır'
);

select * from finish();
rollback;
