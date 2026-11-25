-- İçerik dili.
--
-- Her story, Today I Learned ve soru kalıbı tek bir dilde yazılır (`language`). Uygulama günün
-- havuzunu kendi arayüz dilinde ister (`get_daily_pool(p_day, p_language)`); her dilin havuzu
-- ayrıdır ve bir dilde boş kalan yer başka dilden doldurulmaz. Bu yüzden yayın hazırlığı da dil
-- başına ölçülür (`pool_readiness(..., p_language)`).
--
-- Var olan bütün içerik Türkçedir (`tr`, varsayılan). Kimlikler (`id`) diller arasında da tekildir:
-- bir yazının çevirisi kendi kimliğini alır (ör. `eu-ai-act-en`).
--
-- Desteklenen diller uygulamanın çevrildiği dillerle aynıdır (`AppLocale.contentLanguages`):
-- Türkçe, İngilizce, Almanca, Fransızca, İspanyolca, İtalyanca, Portekizce, Felemenkçe, Arapça, Japonca.

create domain public.content_language as text
  check (value in ('tr', 'en', 'de', 'fr', 'es', 'it', 'pt', 'nl', 'ar', 'ja'));

alter table public.stories add column language public.content_language not null default 'tr';
alter table public.today_i_learned add column language public.content_language not null default 'tr';
alter table public.question_templates add column language public.content_language not null default 'tr';

drop index public.stories_published_idx;
drop index public.til_published_idx;
create index stories_published_idx on public.stories (language, status, publish_on) where status = 'approved';
create index til_published_idx on public.today_i_learned (language, status, publish_on) where status = 'approved';
create index questions_published_idx on public.question_templates (language) where status = 'approved';

-- ---------------------------------------------------------------------------
-- Günün havuzu, dile göre
-- ---------------------------------------------------------------------------

-- Eski imza kaldırılır; yeni imzada dil isteğe bağlıdır (varsayılan Türkçe), böylece dil
-- göndermeyen eski uygulama sürümleri aynı havuzu almaya devam eder.
drop function public.get_daily_pool(date);

create function public.get_daily_pool(p_day date, p_language text default 'tr')
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'stories', coalesce((
      select jsonb_agg(jsonb_build_object(
        'status', s.status,
        'isEvergreen', s.is_evergreen,
        'story', jsonb_build_object(
          'id', s.id,
          'kind', s.kind,
          'title', s.title,
          'whatHappened', s.what_happened,
          'context', s.context,
          'whyItMatters', s.why_it_matters,
          'keyIdea', s.key_idea,
          'sources', s.sources,
          'tags', to_jsonb(s.tags),
          'readingSeconds', s.reading_seconds,
          'imageName', s.image_name,
          'deepDive', s.deep_dive
        )
      ) order by s.id)
      from public.stories s
      where s.status = 'approved'
        and s.language = coalesce(p_language, 'tr')
        and (s.is_evergreen or s.publish_on = p_day)
    ), '[]'::jsonb),
    'todayILearned', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', t.id,
        'status', t.status,
        'isEvergreen', t.is_evergreen,
        'item', jsonb_build_object(
          'title', t.title,
          'text', t.body,
          'source', t.source,
          'readingSeconds', t.reading_seconds
        )
      ) order by t.id)
      from public.today_i_learned t
      where t.status = 'approved'
        and t.language = coalesce(p_language, 'tr')
        and (t.is_evergreen or t.publish_on = p_day)
    ), '[]'::jsonb),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', q.id,
        'status', q.status,
        'prompt', q.prompt,
        'detail', q.detail,
        'readingSeconds', q.reading_seconds
      ) order by q.id)
      from public.question_templates q
      where q.status = 'approved'
        and q.language = coalesce(p_language, 'tr')
    ), '[]'::jsonb)
  );
$$;

revoke execute on function public.get_daily_pool(date, text) from public, anon;
grant execute on function public.get_daily_pool(date, text) to authenticated;

-- ---------------------------------------------------------------------------
-- Yayın hazırlığı, dile göre
-- ---------------------------------------------------------------------------

drop function public.pool_readiness(date, integer);

create function public.pool_readiness(p_from date default null, p_days integer default 7, p_language text default 'tr')
returns table (
  day date,
  development integer,
  interest integer,
  curiosity integer,
  culture integer,
  today_i_learned integer,
  questions integer,
  missing text[],
  thin text[]
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  start_day date := coalesce(p_from, public.istanbul_today());
  lang text := coalesce(p_language, 'tr');
begin
  if not (private.is_editor() or current_user in ('service_role', 'postgres', 'supabase_admin')) then
    raise exception 'İçerik hazırlığını yalnızca editörler görebilir' using errcode = '42501';
  end if;
  if p_days is null or p_days not between 1 and 60 then
    raise exception 'Gün sayısı 1 ile 60 arasında olmalı' using errcode = '22023';
  end if;
  if lang not in ('tr', 'en', 'de', 'fr', 'es', 'it', 'pt', 'nl', 'ar', 'ja') then
    raise exception 'Desteklenmeyen içerik dili: %', lang using errcode = '22023';
  end if;

  return query
  with days as (
    select (start_day + g)::date as d
    from generate_series(0, p_days - 1) as g
  ),
  counts as (
    select
      days.d,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'development' and (s.is_evergreen or s.publish_on = days.d))::integer as n_development,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'interest' and (s.is_evergreen or s.publish_on = days.d))::integer as n_interest,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'curiosity' and (s.is_evergreen or s.publish_on = days.d))::integer as n_curiosity,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'culture' and (s.is_evergreen or s.publish_on = days.d))::integer as n_culture,
      (select count(*) from public.today_i_learned t
        where t.status = 'approved' and t.language = lang and (t.is_evergreen or t.publish_on = days.d))::integer as n_til,
      (select count(*) from public.question_templates q where q.status = 'approved' and q.language = lang)::integer as n_questions
    from days
  )
  select
    c.d,
    c.n_development,
    c.n_interest,
    c.n_curiosity,
    c.n_culture,
    c.n_til,
    c.n_questions,
    array_remove(array[
      case when c.n_development < 2 then 'Önemli gelişme' end,
      case when c.n_interest < 1 then 'Sana göre' end,
      case when c.n_curiosity < 1 then 'Merak' end,
      case when c.n_culture < 1 then 'Kültür molası' end,
      case when c.n_til < 1 then 'Bugün öğrendim' end,
      case when c.n_questions < 1 then 'Günün sorusu' end
    ], null),
    array_remove(array[
      case when c.n_development between 2 and 3 then 'Önemli gelişme' end,
      case when c.n_interest between 1 and 2 then 'Sana göre' end,
      case when c.n_curiosity between 1 and 2 then 'Merak' end,
      case when c.n_culture between 1 and 2 then 'Kültür molası' end,
      case when c.n_til between 1 and 2 then 'Bugün öğrendim' end,
      case when c.n_questions between 1 and 2 then 'Günün sorusu' end
    ], null)
  from counts c
  order by c.d;
end;
$$;

revoke execute on function public.pool_readiness(date, integer, text) from public, anon;
grant execute on function public.pool_readiness(date, integer, text) to authenticated, service_role;
