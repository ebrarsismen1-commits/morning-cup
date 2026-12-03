begin;
select plan(5);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a4', 'reader-image@test.local');

select is((select image_url from public.stories where id = 'eu-ai-act'), null, 'Var olan story''lerin görseli yoktur');

update public.stories set image_url = 'https://example.org/voyager.jpg' where id = 'voyager-1';

select throws_ok(
  $$ update public.stories set image_url = 'http://example.org/a.jpg' where id = 'honey' $$,
  '23514', null, 'Görsel bağlantısı https olmalı'
);
select throws_ok(
  $$ update public.stories set image_url = 'https://example.org/a b.jpg' where id = 'honey' $$,
  '23514', null, 'Görsel bağlantısında boşluk olamaz'
);

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}';

select ok(
  (public.get_daily_pool(public.istanbul_today(), 'tr') -> 'stories') @> '[{"story":{"id":"voyager-1","imageURL":"https://example.org/voyager.jpg"}}]',
  'Havuz story görselini döndürür'
);
select ok(
  (public.get_daily_pool(public.istanbul_today()) -> 'stories') @> '[{"story":{"id":"honey","imageURL":null}}]',
  'Görseli olmayan story''de alan boştur; tek argümanlı çağrı aynı biçimi döndürür'
);

select * from finish();
rollback;
