begin;
select plan(8);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'editor-one@test.local'),
  ('00000000-0000-0000-0000-0000000000c2', 'editor-two@test.local');
insert into public.editors (user_id) values
  ('00000000-0000-0000-0000-0000000000c1'),
  ('00000000-0000-0000-0000-0000000000c2');

select is((select created_by from public.stories where id = 'eu-ai-act'), null, 'Eski satırlarda ekleyen kaydı boştur');

-- Birinci editör ekler; istemcinin gönderdiği değer yok sayılır.
set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}';

insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, is_evergreen, created_by)
values ('created-by-test', 'curiosity', 'Deneme', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{science}', 60, true,
        '00000000-0000-0000-0000-0000000000c2');
insert into public.today_i_learned (id, title, body, source, reading_seconds, is_evergreen)
values ('created-by-til', 'Kısa bilgi', 'Metin', '{"title":"K","url":"https://example.org"}', 20, true);
insert into public.question_templates (id, prompt, reading_seconds)
values ('created-by-question', 'Soru?', 20);

select is((select created_by from public.stories where id = 'created-by-test'),
  '00000000-0000-0000-0000-0000000000c1'::uuid, 'Story''yi ekleyen editör kaydedilir, istemcinin değeri yok sayılır');
select is((select created_by from public.today_i_learned where id = 'created-by-til'),
  '00000000-0000-0000-0000-0000000000c1'::uuid, 'Kısa bilgiyi ekleyen editör kaydedilir');
select is((select created_by from public.question_templates where id = 'created-by-question'),
  '00000000-0000-0000-0000-0000000000c1'::uuid, 'Soruyu ekleyen editör kaydedilir');

-- İkinci editör düzeltir ve onaylar: ekleyen değişmez, onaylayan ikinci editördür.
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000c2","role":"authenticated"}';
update public.stories set title = 'Düzeltildi', status = 'approved' where id = 'created-by-test';
update public.stories set created_by = '00000000-0000-0000-0000-0000000000c2' where id = 'created-by-test';

select is((select created_by from public.stories where id = 'created-by-test'),
  '00000000-0000-0000-0000-0000000000c1'::uuid, 'Ekleyen kaydı sonradan değiştirilemez');
select is((select approved_by from public.stories where id = 'created-by-test'),
  '00000000-0000-0000-0000-0000000000c2'::uuid, 'Onaylayan ayrı tutulur');

-- Servis hesabının eklediği taslakta ekleyen boştur.
reset role;
set local role service_role;
set local request.jwt.claims = '{"role":"service_role"}';
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, is_evergreen, ai_drafted, created_by)
values ('created-by-service', 'curiosity', 'Taslak', '-', '-', '-', '-', '[{"title":"K","url":"https://example.org"}]', '{science}', 60, true, true,
        '00000000-0000-0000-0000-0000000000c1');
select is((select created_by from public.stories where id = 'created-by-service'), null, 'Servis hesabının eklediği satırda ekleyen boştur');

reset role;
select is(
  has_function_privilege('authenticated', 'public.stamp_created_by()', 'execute'), false,
  'Tetikleyici fonksiyonu doğrudan çağrılamaz'
);

select * from finish();
rollback;
