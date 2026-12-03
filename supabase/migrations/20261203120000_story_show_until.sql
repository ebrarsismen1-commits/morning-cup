-- Yazıların gösterim aralığı: `show_until` verilen yazı o günden sonra hiçbir sayıya girmez.
--
-- Tarihli yazı: `publish_on`'dan `show_until`'e kadar (dahil) her gün seçilebilir; `show_until` boşsa
-- eskisi gibi yalnızca `publish_on` günü. Zamansız yazı: `show_until` boşsa her gün, doluysa o güne
-- kadar. Böylece "Önemli gelişme" gibi güncelliği geçen yazılar bir aralıkta gösterilip kendiliğinden
-- kalkar; editörün geri çekmesi gerekmez.

alter table public.stories
  add column show_until date,
  add constraint stories_show_until_after_publish
    check (show_until is null or publish_on is null or show_until >= publish_on);

comment on column public.stories.show_until is
  'Bu tarihten sonra yazı sayılara girmez (bu gün dahil gösterilir). Boşsa: tarihli yazı yalnızca publish_on günü, zamansız yazı her gün.';

-- Bir içeriğin verilen günün havuzunda olup olmadığı; havuz ve hazırlık aynı kuralı kullanır.
create function private.shown_on(p_evergreen boolean, p_publish_on date, p_show_until date, p_day date)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_evergreen then p_show_until is null or p_day <= p_show_until
    else p_publish_on <= p_day and p_day <= coalesce(p_show_until, p_publish_on)
  end;
$$;

revoke execute on function private.shown_on(boolean, date, date, date) from public, anon;
grant execute on function private.shown_on(boolean, date, date, date) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Günün havuzu (imza ve çıktı aynı; yalnızca gün kuralı değişti)
-- ---------------------------------------------------------------------------

create or replace function public.get_daily_pool(p_day date, p_language text default 'tr')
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
        and private.shown_on(s.is_evergreen, s.publish_on, s.show_until, p_day)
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
        and private.shown_on(t.is_evergreen, t.publish_on, null, p_day)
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

-- ---------------------------------------------------------------------------
-- Yayın hazırlığı (aynı gün kuralı)
-- ---------------------------------------------------------------------------

create or replace function public.pool_readiness(p_from date default null, p_days integer default 7, p_language text default 'tr')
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
        where s.status = 'approved' and s.language = lang and s.kind = 'development'
          and private.shown_on(s.is_evergreen, s.publish_on, s.show_until, days.d))::integer as n_development,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'interest'
          and private.shown_on(s.is_evergreen, s.publish_on, s.show_until, days.d))::integer as n_interest,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'curiosity'
          and private.shown_on(s.is_evergreen, s.publish_on, s.show_until, days.d))::integer as n_curiosity,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.language = lang and s.kind = 'culture'
          and private.shown_on(s.is_evergreen, s.publish_on, s.show_until, days.d))::integer as n_culture,
      (select count(*) from public.today_i_learned t
        where t.status = 'approved' and t.language = lang
          and private.shown_on(t.is_evergreen, t.publish_on, null, days.d))::integer as n_til,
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
