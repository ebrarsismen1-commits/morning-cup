begin;
select plan(3);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000f1', 'reader@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e1');

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}';
select is(public.am_i_editor(), true, 'Editör kendini editör görür');

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}';
select is(public.am_i_editor(), false, 'Okur editör değildir');

set local role anon;
select throws_ok($$ select public.am_i_editor() $$, '42501', null, 'Girişsiz istek soramaz');

select * from finish();
rollback;
