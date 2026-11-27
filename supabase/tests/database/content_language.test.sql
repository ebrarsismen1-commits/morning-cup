begin;
select plan(10);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e3', 'editor@test.local'),
  ('00000000-0000-0000-0000-0000000000a3', 'reader@test.local');
insert into public.editors (user_id) values ('00000000-0000-0000-0000-0000000000e3');

-- Örnek havuz (seed) Türkçe. Bir İngilizce story ve bir İngilizce soru eklenir.
insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, sources, tags, reading_seconds, status, is_evergreen, approved_at, language)
values ('lang-test-en', 'curiosity', 'English story', '-', '-', '-', '-', '[{"title":"S","url":"https://example.org"}]', '{science}', 60, 'approved', true, now(), 'en');
insert into public.question_templates (id, prompt, reading_seconds, status, approved_at, language)
values ('lang-test-question-en', 'Which one changed your mind?', 40, 'approved', now(), 'en');

select is((select language::text from public.stories where id = 'eu-ai-act'), 'tr', 'Var olan içerik Türkçe sayılır');
select throws_ok(
  $$ insert into public.stories (id, kind, title, what_happened, context, why_it_matters, key_idea, reading_seconds, is_evergreen, language)
     values ('lang-test-xx', 'curiosity', 'x', '-', '-', '-', '-', 60, true, 'xx') $$,
  '23514', null, 'Desteklenmeyen dil reddedilir'
);

set local role authenticated;
set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}';

select ok(
  not (public.get_daily_pool(public.istanbul_today()) -> 'stories') @> '[{"story":{"id":"lang-test-en"}}]',
  'Dil verilmezse havuz Türkçedir; İngilizce story gelmez'
);
select ok(
  (public.get_daily_pool(public.istanbul_today(), 'tr') -> 'stories') @> '[{"story":{"id":"eu-ai-act"}}]',
  'Türkçe havuz Türkçe story''yi içerir'
);
select is(
  jsonb_array_length(public.get_daily_pool(public.istanbul_today(), 'en') -> 'stories'), 1,
  'İngilizce havuzda yalnızca İngilizce story var'
);
select is(
  jsonb_array_length(public.get_daily_pool(public.istanbul_today(), 'en') -> 'questions'), 1,
  'Soru kalıpları da dile göre ayrılır'
);
select is(
  jsonb_array_length(public.get_daily_pool(public.istanbul_today(), 'de') -> 'todayILearned'), 0,
  'İçeriği olmayan dilde havuz boştur; başka dilden doldurulmaz'
);

set local request.jwt.claims = '{"sub":"00000000-0000-0000-0000-0000000000e3","role":"authenticated"}';

select is(
  (select count(*)::int from public.pool_readiness(p_language => 'tr') where cardinality(missing) > 0), 0,
  'Türkçe örnek havuzla hiçbir gün eksik yer yok'
);
select ok(
  (select missing @> array['Önemli gelişme', 'Bugün öğrendim'] from public.pool_readiness(p_language => 'en') limit 1),
  'İngilizce havuzun eksikleri kendi dilinde ölçülür'
);
select throws_ok(
  $$ select * from public.pool_readiness(p_language => 'xx') $$,
  '22023', null, 'Hazırlık desteklenmeyen dil için çalışmaz'
);

select * from finish();
rollback;
