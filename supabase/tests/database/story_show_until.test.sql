begin;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e4', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000a4', 'reader@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e4');

-- Japonca havuz örnekte boş; yalnızca bu testin yazıları sayılır.
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, is_evergreen, publish_on, show_until, approved_at, language)
values
  ('until-dated-range', 'development', 'Aralıklı', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', false, '2020-01-10', '2020-01-12', now(), 'ja'),
  ('until-dated-day',   'development', 'Tek gün',  '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', false, '2020-01-10', null,         now(), 'ja'),
  ('until-evergreen',   'development', 'Zamansız', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true,  null,         '2020-01-11', now(), 'ja');

select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, publish_on, show_until, language)
     values ('until-bad', 'development', 'x', '-', '-', '-', '-', 60, false, '2020-01-10', '2020-01-09', 'ja') $$,
  '23514', null, 'Son gün yayın tarihinden önce olamaz'
);

-- Görünüm burada tanımlanır; içindeki get_daily_pool okurun yetkisiyle çalışır.
create temp view ids as
  select d, array(select x -> 'story' ->> 'id' from jsonb_array_elements(public.get_daily_pool(d, 'ja') -> 'stories') x order by 1) as ids
  from (values ('2020-01-09'::date), ('2020-01-10'), ('2020-01-11'), ('2020-01-12'), ('2020-01-13')) v(d);
grant select on ids to authenticated;

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}';

select is((select ids from ids where d = '2020-01-09'), array['until-evergreen'], 'Yayın gününden önce tarihli yazılar yok');
select is((select ids from ids where d = '2020-01-10'), array['until-dated-day', 'until-dated-range', 'until-evergreen'], 'Yayın günü hepsi var');
select is((select ids from ids where d = '2020-01-11'), array['until-dated-range', 'until-evergreen'], 'Son günü boş tarihli yazı ertesi gün çıkmaz; aralıklı yazı sürer');
select is((select ids from ids where d = '2020-01-12'), array['until-dated-range'], 'Zamansız yazı son gününden sonra çıkmaz');
select is((select ids from ids where d = '2020-01-13'), array[]::text[], 'Aralığın sonundan sonra yazı yok');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e4","role":"authenticated"}';

select is(
  (select development from public.pool_readiness('2020-01-11', 1, 'ja')), 2,
  'Hazırlık aynı aralık kuralıyla sayar'
);
select is(
  (select development from public.pool_readiness('2020-01-13', 1, 'ja')), 0,
  'Aralığı biten yazı hazırlıkta sayılmaz'
);

select * from finish();
rollback;
