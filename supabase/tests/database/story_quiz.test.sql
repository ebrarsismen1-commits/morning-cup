begin;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a6', 'reader-quiz@test.local');

select is((select quiz from public.stories where id = 'eu-ai-act'), null, 'Var olan story''lerin sınav sorusu yoktur');

update public.stories
  set quiz = '{"question":"Voyager 1 hangi yıl fırlatıldı?","options":["1977","1969","1989"],"answerIndex":0}'
  where id = 'voyager-1';

select throws_ok(
  $$ update public.stories set quiz = '{"question":"Soru?","options":["tek"],"answerIndex":0}' where id = 'honey' $$,
  '23514', null, 'En az iki seçenek gerekir'
);
select throws_ok(
  $$ update public.stories set quiz = '{"question":"Soru?","options":["a","b"],"answerIndex":2}' where id = 'honey' $$,
  '23514', null, 'Doğru cevap seçeneklerden biri olmalı'
);
select throws_ok(
  $$ update public.stories set quiz = '{"question":" ","options":["a","b"],"answerIndex":0}' where id = 'honey' $$,
  '23514', null, 'Soru boş olamaz'
);
select throws_ok(
  $$ update public.stories set quiz = '{"question":"Soru?","options":["a",""],"answerIndex":0}' where id = 'honey' $$,
  '23514', null, 'Seçenek boş olamaz'
);

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a6","role":"authenticated"}';

select ok(
  (public.get_daily_pool(public.istanbul_today(), 'tr') -> 'stories')
    @> '[{"story":{"id":"voyager-1","quiz":{"question":"Voyager 1 hangi yıl fırlatıldı?","answerIndex":0}}}]',
  'Havuz sınav sorusunu döndürür'
);
select ok(
  (public.get_daily_pool(public.istanbul_today()) -> 'stories') @> '[{"story":{"id":"honey","quiz":null}}]',
  'Sorusu olmayan story''de alan boştur; tek argümanlı çağrı aynı biçimi döndürür'
);

select * from finish();
rollback;
