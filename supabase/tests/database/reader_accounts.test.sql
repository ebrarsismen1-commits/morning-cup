begin;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'reader-a@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'reader-b@test.local');
insert into public.events (user_id, client_event_id, name, occurred_at)
values ('00000000-0000-0000-0000-0000000000a1', '55555555-5555-5555-5555-555555555555', 'issue_started', now());

-- ---------------------------------------------------------------- Okur A
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}';

select lives_ok(
  $$ insert into public.reader_state (state) values ('{"preferences":{"interests":["space"]}}') $$,
  'Okur kendi durumunu yazar'
);
select lives_ok(
  $$ update public.reader_state set state = '{"preferences":{"interests":["science"]}}' $$,
  'Okur kendi durumunu günceller'
);
select is((select state #>> '{preferences,interests,0}' from public.reader_state), 'science', 'Okur kendi durumunu okur');
select throws_ok(
  $$ insert into public.reader_state (user_id, state) values ('00000000-0000-0000-0000-0000000000b1', '{}') $$,
  '42501', null, 'Başkası adına durum yazılamaz'
);
select throws_ok($$ delete from public.reader_state $$, '42501', null, 'Durum tek başına silinemez; hesapla birlikte gider');

-- ---------------------------------------------------------------- Okur B
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}';
select is((select count(*)::int from public.reader_state), 0, 'Okur başkasının durumunu göremez');

-- ---------------------------------------------------------------- Hesap silme
-- Hesap `delete-account` Edge Function'ında Apple iptalinden sonra yönetici yetkisiyle silinir;
-- burada o silmenin zincirleme etkisi denenir. SQL'den iptalsiz silme yolu yoktur.
reset role;
select ok(
  not exists (select 1 from pg_proc where proname = 'delete_account'),
  'Apple iptalini atlayan SQL silme fonksiyonu yok'
);
delete from auth.users where id = '00000000-0000-0000-0000-0000000000a1';
select is(
  (select count(*)::int from public.reader_state where user_id = '00000000-0000-0000-0000-0000000000a1')
    + (select count(*)::int from public.events where user_id = '00000000-0000-0000-0000-0000000000a1'),
  0, 'Hesabın durumu ve ölçüm olayları da silinir'
);

select * from finish();
rollback;
