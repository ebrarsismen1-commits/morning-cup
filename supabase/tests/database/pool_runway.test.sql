begin;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e5', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000a5', 'reader@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e5');

-- Japonca havuz örnekte boş; yalnızca bu testin yazıları sayılır.
-- Gelişme: 5 zamansız + 1 tarihli (yalnızca 2020-01-02) = günde 2 okunursa 3 gün yeter.
-- Merak: 1 zamansız, ama son gösterim günü 2020-01-01 → yalnızca ilk gün.
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, is_evergreen, publish_on, show_until, approved_at, language)
values
  ('run-e1', 'development', 'E1', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, null, now(), 'ja'),
  ('run-e2', 'development', 'E2', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, null, now(), 'ja'),
  ('run-e3', 'development', 'E3', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, null, now(), 'ja'),
  ('run-e4', 'development', 'E4', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, null, now(), 'ja'),
  ('run-e5', 'development', 'E5', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, null, now(), 'ja'),
  ('run-d1', 'development', 'D1', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', false, '2020-01-02', null, now(), 'ja'),
  ('run-c1', 'curiosity',   'C1', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null, '2020-01-01', now(), 'ja'),
  ('run-draft', 'culture',  'X',  '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{history}', 60, 'draft',   true,  null, null, null,  'ja');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a5","role":"authenticated"}';

select throws_ok(
  $$ select * from public.pool_runway('2020-01-01', 30, 'ja') $$,
  '42501', null, 'Okur içerik pistini göremez'
);

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e5","role":"authenticated"}';

select is(
  (select runway_days from public.pool_runway('2020-01-01', 30, 'ja') where slot = 'development'), 3,
  'Günde 2 gelişmeyle 6 yazı 3 gün yeter (tarihli yazı kendi gününde okunur)'
);
select is(
  (select available from public.pool_runway('2020-01-01', 30, 'ja') where slot = 'development'), 6,
  'Pist boyunca havuza girecek gelişmeler sayılır'
);
select is(
  (select runway_days from public.pool_runway('2020-01-01', 30, 'ja') where slot = 'curiosity'), 1,
  'Son gösterim günü geçen yazı pisti uzatmaz'
);
select is(
  (select runway_days from public.pool_runway('2020-01-01', 30, 'ja') where slot = 'culture'), 0,
  'Taslak sayılmaz; onaylı yazı yoksa pist 0'
);
select is(
  (select runway_days from public.pool_runway('2020-01-01', 2, 'ja') where slot = 'development'), 2,
  'Pist istenen gün sayısıyla sınırlı'
);
select throws_ok(
  $$ select * from public.pool_runway('2020-01-01', 30, 'xx') $$,
  '22023', null, 'Bilinmeyen dil reddedilir'
);

select * from finish();
rollback;
