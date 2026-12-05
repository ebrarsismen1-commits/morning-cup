begin;
select plan(9);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'reader-custom-1@test.local'),
  ('00000000-0000-0000-0000-0000000000c2', 'reader-custom-2@test.local'),
  ('00000000-0000-0000-0000-0000000000c3', 'editor-custom@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000c3');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}';

select lives_ok(
  $$ select public.set_custom_interests(array['  Satranç ', 'satranç', 'Formula   1', ''], 'tr') $$,
  'Okur kendi ilgi alanlarını yazar; boşluklar ve aynı konu temizlenir'
);
select results_eq(
  $$ select label from public.custom_interests order by label $$,
  $$ values ('Formula 1'), ('Satranç') $$,
  'Temizlenmiş iki konu kaydedilir'
);
select lives_ok(
  $$ select public.set_custom_interests(array['Satranç'], 'tr') $$,
  'Yeni liste eskisinin yerini alır'
);
select is((select count(*)::integer from public.custom_interests), 1, 'Eski konu kaldırıldı');
select throws_ok(
  $$ select public.set_custom_interests(array['a1', 'b2', 'c3', 'd4'], 'tr') $$,
  '22023', null, 'En çok 3 konu yazılabilir'
);
select throws_ok(
  $$ select * from public.custom_interest_requests() $$,
  '42501', null, 'Okur başkalarının isteklerini göremez'
);

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}';
select public.set_custom_interests(array['satranç', 'Bonsai'], 'tr');
select is(
  (select count(*)::integer from public.custom_interests),
  2,
  'Okur yalnızca kendi satırlarını görür'
);

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c3","role":"authenticated"}';
select results_eq(
  $$ select lower(label), language, readers from public.custom_interest_requests(7, 'tr') $$,
  $$ values ('satranç', 'tr', 2), ('bonsai', 'tr', 1) $$,
  'Editör en çok istenen konuları görür; büyük/küçük harf farkı birleşir'
);

reset role;
set local role anon;
select throws_ok(
  $$ select public.set_custom_interests(array['Satranç'], 'tr') $$,
  '42501', null, 'Oturumsuz yazılamaz'
);

select * from finish();
rollback;
