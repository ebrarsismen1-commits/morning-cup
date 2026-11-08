-- Yayın öncesi üç ölçüm ve bir uyarı:
--
-- 1. Onboarding cevapları: uygulama onboarding bitince `onboarding_completed` olayını, değerinde
--    cevapların JSON'uyla gönderir (`OnboardingAnswers`). Pilotta hangi konuya ne kadar içerik
--    hazırlanacağı `analytics.onboarding_answers`'taki oranlara göre belirlenir.
-- 2. Yayın gecikmesi: bir yer boş kaldığı için sayı çıkmazsa uygulama `issue_delayed` olayını
--    eksik yerlerle gönderir; `analytics.daily_delays` hangi gün kaç okurun etkilendiğini gösterir.
-- 3. Sabah hatırlatması: `reminder_changed` ("08:00" ya da "off") ve `reminder_opened`.
-- 4. Önümüzdeki günlerin hazırlığı: `public.pool_readiness` her gün için yer türüne göre onaylı
--    aday sayısını ve sayının çıkıp çıkmayacağını verir. Editör paneli ve
--    `scripts/check_readiness.py` bununla editörü önceden uyarır.

alter table public.events drop constraint events_name_check;
alter table public.events add constraint events_name_check check (name in (
  'issue_started', 'page_viewed', 'issue_completed', 'reading_session', 'learned_answered',
  'question_answered', 'story_saved', 'story_unsaved', 'feedback_given', 'deep_dive_opened', 'source_opened',
  'paywall_viewed', 'subscription_purchased', 'purchases_restored',
  'onboarding_completed', 'issue_delayed', 'reminder_changed', 'reminder_opened'
));

-- ---------------------------------------------------------------------------
-- Onboarding cevapları
-- ---------------------------------------------------------------------------

-- Okur başına son onboarding (çıkış yapıp yeniden başlayan okurun eski cevabı sayılmaz).
-- Her satır bir soru ve cevap: `interest` (seçilen her konu ayrı satır), `interest_count`,
-- `motivation` (geçildiyse "skipped"), `news_appetite`, `surprise`.
-- `share_percent`, onboarding'i bitiren okurlar içindeki oran; konular birden çok seçilebildiği için
-- `interest` satırlarının toplamı 100'ü geçer. Bozuk değerli olaylar yok sayılır, görünümü bozmaz.
create view analytics.onboarding_answers as
with latest as materialized (
  select distinct on (user_id) user_id, value
  from public.events
  where name = 'onboarding_completed' and pg_input_is_valid(value, 'jsonb')
  order by user_id, occurred_at desc
),
parsed as materialized (
  select user_id, value::jsonb as answers
  from latest
  where jsonb_typeof(value::jsonb) = 'object'
),
topics as (
  select user_id,
         case when jsonb_typeof(answers -> 'interests') = 'array' then answers -> 'interests' else '[]'::jsonb end as list
  from parsed
),
rows as (
  select user_id, 'interest'::text as question, topic as answer
  from topics, jsonb_array_elements_text(list) as topic
  union all
  select user_id, 'interest_count', jsonb_array_length(list)::text from topics
  union all
  select user_id, 'motivation', coalesce(answers ->> 'motivation', 'skipped') from parsed
  union all
  select user_id, 'news_appetite', answers ->> 'news_appetite' from parsed
  union all
  select user_id, 'surprise', answers ->> 'surprise' from parsed
)
select
  question,
  answer,
  count(distinct user_id) as readers,
  round(100.0 * count(distinct user_id) / nullif((select count(*) from parsed), 0), 1) as share_percent
from rows
where answer is not null
group by question, answer
order by question, readers desc, answer;

-- ---------------------------------------------------------------------------
-- Yayın gecikmesi ve sabah hatırlatması
-- ---------------------------------------------------------------------------

-- Okura sayı çıkmayan günler: eksik yerler ve etkilenen okur sayısı.
create view analytics.daily_delays as
select
  (occurred_at at time zone 'Europe/Istanbul')::date as day,
  value as missing,
  count(distinct user_id) as readers
from public.events
where name = 'issue_delayed'
group by 1, 2
order by 1 desc, 3 desc;

-- Haftalık: hatırlatmayı açan, kapatan ve hatırlatmaya dokunarak gelen tekil okurlar.
create view analytics.weekly_reminders as
select
  date_trunc('week', occurred_at at time zone 'Europe/Istanbul')::date as week,
  count(distinct user_id) filter (where name = 'reminder_changed' and value <> 'off') as enabled,
  count(distinct user_id) filter (where name = 'reminder_changed' and value = 'off') as disabled,
  count(distinct user_id) filter (where name = 'reminder_opened') as opened
from public.events
where name in ('reminder_changed', 'reminder_opened')
group by 1
order by 1;

-- ---------------------------------------------------------------------------
-- Önümüzdeki günlerin hazırlığı
-- ---------------------------------------------------------------------------

-- Her gün için `get_daily_pool` ile aynı adaylar sayılır: onaylı ve (zamansız ya da o güne ait).
-- Bir sayı 2 önemli gelişme, 1 sana göre, 1 merak, 1 kültür molası, 1 Today I Learned ve
-- 1 soru ister (`IssueComposer.slots`); biri eksikse o gün kimseye sayı çıkmaz (`missing`).
-- Kişiselleştirmenin işlemesi için her yerde en az 2 yedek aday olmalı; daha azı `thin`.
--
-- Yalnızca editörler ve servis hesabı çağırabilir: tarihli içeriğin yayımlanmadan önce okura
-- görünmemesi gerekir ve okurlar zaten yalnızca bugüne kadar yayımlananları görür.
create function public.pool_readiness(p_from date default null, p_days integer default 7)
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
begin
  if not (private.is_editor() or current_user in ('service_role', 'postgres', 'supabase_admin')) then
    raise exception 'İçerik hazırlığını yalnızca editörler görebilir' using errcode = '42501';
  end if;
  if p_days is null or p_days not between 1 and 60 then
    raise exception 'Gün sayısı 1 ile 60 arasında olmalı' using errcode = '22023';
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
        where s.status = 'approved' and s.kind = 'development' and (s.is_evergreen or s.publish_on = days.d))::integer as n_development,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.kind = 'interest' and (s.is_evergreen or s.publish_on = days.d))::integer as n_interest,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.kind = 'curiosity' and (s.is_evergreen or s.publish_on = days.d))::integer as n_curiosity,
      (select count(*) from public.stories s
        where s.status = 'approved' and s.kind = 'culture' and (s.is_evergreen or s.publish_on = days.d))::integer as n_culture,
      (select count(*) from public.today_i_learned t
        where t.status = 'approved' and (t.is_evergreen or t.publish_on = days.d))::integer as n_til,
      (select count(*) from public.question_templates q where q.status = 'approved')::integer as n_questions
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

revoke execute on function public.pool_readiness(date, integer) from public, anon;
grant execute on function public.pool_readiness(date, integer) to authenticated, service_role;
