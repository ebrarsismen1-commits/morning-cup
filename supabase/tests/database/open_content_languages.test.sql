begin;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e4', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000a4', 'reader@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e4');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}';

select is(public.get_open_languages(), array['tr'], 'Başlangıçta yalnızca Türkçe açık');

update public.open_content_languages set is_open = true where language = 'en';
select is(public.get_open_languages(), array['tr'], 'Okur dil açamaz');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e4","role":"authenticated"}';

update public.open_content_languages set is_open = true where language = 'en';
select is(public.get_open_languages(), array['en', 'tr'], 'Editör dili açar; liste alfabetik');
select is(
  (select updated_by from public.open_content_languages where language = 'en'),
  '00000000-0000-0000-0000-0000000000e4'::uuid,
  'Açan editör kaydedilir'
);

update public.open_content_languages set is_open = false where language = 'en';
select is(public.get_open_languages(), array['tr'], 'Editör dili kapatır');

select throws_ok(
  $$ update public.open_content_languages set is_open = false where language = 'tr' $$,
  '23514', null, 'Türkçe kapatılamaz'
);

delete from public.open_content_languages where language = 'en';
select ok(exists (select 1 from public.open_content_languages where language = 'en'), 'Satır silinemez; dil kapatılır');

select * from finish();
rollback;
