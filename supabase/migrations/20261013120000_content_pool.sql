-- Morning Cup: ortak içerik havuzu, editör onayı ve pilot ölçüm olayları.
--
-- Akış: yapay zekâ taslakları servis hesabıyla `draft` olarak eklenir; yalnızca `editors`
-- tablosundaki kişiler içeriği `approved` yapabilir. Uygulama günün havuzunu
-- `get_daily_pool` ile okur ve yalnızca onaylı, yayın günü gelmiş içeriği görür.

create type public.publication_status as enum ('draft', 'approved', 'withdrawn');
create type public.story_kind as enum ('development', 'interest', 'curiosity', 'culture');

-- ---------------------------------------------------------------------------
-- Editörler
-- ---------------------------------------------------------------------------

create table public.editors (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.editors enable row level security;
-- Politika yok: editör listesi yalnızca panelden (postgres) yönetilir, uygulamadan okunamaz.

create function public.is_editor()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.editors where user_id = (select auth.uid()));
$$;

revoke execute on function public.is_editor() from public, anon;
grant execute on function public.is_editor() to authenticated;

-- Yayın günü İstanbul saatine göre belirlenir.
create function public.istanbul_today()
returns date
language sql
stable
set search_path = ''
as $$
  select (now() at time zone 'Europe/Istanbul')::date;
$$;

-- ---------------------------------------------------------------------------
-- Onay kuralı (üç içerik tablosu için ortak)
-- ---------------------------------------------------------------------------

-- Bilerek security invoker: `current_user` çağıran rolü göstermeli.
create function public.guard_publication()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  is_human_editor boolean := public.is_editor() or current_user in ('postgres', 'supabase_admin');
begin
  -- Onaylı içeriği yalnızca editör düzeltebilir; otomatik süreçler değiştiremez.
  if tg_op = 'UPDATE' and old.status = 'approved' and not is_human_editor then
    raise exception 'Onaylı içeriği yalnızca editörler değiştirebilir' using errcode = '42501';
  end if;

  if new.status = 'approved' and (tg_op = 'INSERT' or old.status is distinct from 'approved') then
    if not is_human_editor then
      raise exception 'Yalnızca editörler içerik onaylayabilir' using errcode = '42501';
    end if;
    new.approved_by := (select auth.uid());
    new.approved_at := now();
  elsif new.status <> 'approved' then
    new.approved_by := null;
    new.approved_at := null;
  end if;

  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- İçerik tabloları
-- ---------------------------------------------------------------------------

create table public.stories (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  kind public.story_kind not null,
  title text not null check (char_length(title) between 1 and 200),
  what_happened text not null,
  context text not null,
  why_it_matters text not null,
  key_idea text not null,
  sources jsonb not null default '[]' check (jsonb_typeof(sources) = 'array'),
  tags text[] not null default '{}',
  reading_seconds integer not null check (reading_seconds between 15 and 600),
  image_name text,
  deep_dive jsonb check (deep_dive is null or jsonb_typeof(deep_dive) = 'object'),
  status public.publication_status not null default 'draft',
  is_evergreen boolean not null default false,
  publish_on date,
  ai_drafted boolean not null default false,
  approved_by uuid references auth.users (id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint stories_dated_or_evergreen check (is_evergreen or publish_on is not null),
  constraint stories_approved_is_sourced check (status <> 'approved' or jsonb_array_length(sources) > 0),
  constraint stories_approved_has_time check (status <> 'approved' or approved_at is not null)
);

create table public.today_i_learned (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  title text not null,
  body text not null,
  source jsonb not null check (jsonb_typeof(source) = 'object' and source ? 'url'),
  reading_seconds integer not null check (reading_seconds between 5 and 120),
  status public.publication_status not null default 'draft',
  is_evergreen boolean not null default false,
  publish_on date,
  ai_drafted boolean not null default false,
  approved_by uuid references auth.users (id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint til_dated_or_evergreen check (is_evergreen or publish_on is not null),
  constraint til_approved_has_time check (status <> 'approved' or approved_at is not null)
);

create table public.question_templates (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  prompt text not null,
  detail text,
  reading_seconds integer not null check (reading_seconds between 5 and 120),
  status public.publication_status not null default 'draft',
  approved_by uuid references auth.users (id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint questions_approved_has_time check (status <> 'approved' or approved_at is not null)
);

create trigger stories_guard before insert or update on public.stories
  for each row execute function public.guard_publication();
create trigger til_guard before insert or update on public.today_i_learned
  for each row execute function public.guard_publication();
create trigger questions_guard before insert or update on public.question_templates
  for each row execute function public.guard_publication();

create index stories_published_idx on public.stories (status, publish_on) where status = 'approved';
create index til_published_idx on public.today_i_learned (status, publish_on) where status = 'approved';
create index stories_approved_by_idx on public.stories (approved_by);
create index til_approved_by_idx on public.today_i_learned (approved_by);
create index questions_approved_by_idx on public.question_templates (approved_by);

-- Okuyucular: onaylı ve yayın günü gelmiş içerik. Editörler: her şeyi görür, ekler, düzeltir.
-- Silme yok; içerik yayından kaldırılır (`withdrawn`).
alter table public.stories enable row level security;
alter table public.today_i_learned enable row level security;
alter table public.question_templates enable row level security;

create policy "Okuyucular yayımlanan story'leri görür" on public.stories
  for select to authenticated
  using (
    (status = 'approved' and (is_evergreen or publish_on <= (select public.istanbul_today())))
    or (select public.is_editor())
  );
create policy "Editörler story ekler" on public.stories
  for insert to authenticated with check ((select public.is_editor()));
create policy "Editörler story düzeltir" on public.stories
  for update to authenticated using ((select public.is_editor())) with check ((select public.is_editor()));

create policy "Okuyucular yayımlanan kısa bilgileri görür" on public.today_i_learned
  for select to authenticated
  using (
    (status = 'approved' and (is_evergreen or publish_on <= (select public.istanbul_today())))
    or (select public.is_editor())
  );
create policy "Editörler kısa bilgi ekler" on public.today_i_learned
  for insert to authenticated with check ((select public.is_editor()));
create policy "Editörler kısa bilgi düzeltir" on public.today_i_learned
  for update to authenticated using ((select public.is_editor())) with check ((select public.is_editor()));

create policy "Okuyucular onaylı soruları görür" on public.question_templates
  for select to authenticated
  using (status = 'approved' or (select public.is_editor()));
create policy "Editörler soru ekler" on public.question_templates
  for insert to authenticated with check ((select public.is_editor()));
create policy "Editörler soru düzeltir" on public.question_templates
  for update to authenticated using ((select public.is_editor())) with check ((select public.is_editor()));

revoke all on public.stories, public.today_i_learned, public.question_templates from anon;

-- ---------------------------------------------------------------------------
-- Günün havuzu (uygulamanın `ContentPool` biçiminde)
-- ---------------------------------------------------------------------------

create function public.get_daily_pool(p_day date)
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
      where s.status = 'approved' and (s.is_evergreen or s.publish_on = p_day)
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
      where t.status = 'approved' and (t.is_evergreen or t.publish_on = p_day)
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
    ), '[]'::jsonb)
  );
$$;

revoke execute on function public.get_daily_pool(date) from public, anon;
grant execute on function public.get_daily_pool(date) to authenticated;

-- ---------------------------------------------------------------------------
-- Ölçüm olayları
-- ---------------------------------------------------------------------------

create table public.events (
  id bigint generated always as identity primary key,
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  -- Uygulamanın verdiği kimlik: aynı olay tekrar gönderilirse çift kayıt oluşmaz.
  client_event_id uuid not null,
  name text not null check (name in (
    'issue_started', 'page_viewed', 'issue_completed', 'reading_session', 'learned_answered',
    'question_answered', 'story_saved', 'story_unsaved', 'feedback_given', 'deep_dive_opened', 'source_opened'
  )),
  issue_id text check (char_length(issue_id) <= 64),
  story_id text check (char_length(story_id) <= 64),
  value text check (char_length(value) <= 512),
  occurred_at timestamptz not null,
  received_at timestamptz not null default now(),
  unique (user_id, client_event_id)
);

create index events_name_time_idx on public.events (name, occurred_at);

alter table public.events enable row level security;
-- Politika yok ve tablo yetkisi verilmiyor: olaylar yalnızca `record_events` ile yazılır,
-- kullanıcılar (kendileri dahil) olayları okuyamaz.
revoke all on public.events from anon, authenticated;

-- Uygulamanın biriktirdiği olayları toplu kaydeder. Kullanıcı kimliği oturumdan alınır;
-- aynı `client_event_id` tekrar gelirse yok sayılır (bağlantı kopup yeniden gönderilen toplu kayıtlar için).
create function public.record_events(p_events jsonb)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := (select auth.uid());
  inserted integer;
begin
  if uid is null then
    raise exception 'Oturum gerekli' using errcode = '42501';
  end if;
  if jsonb_typeof(p_events) <> 'array' or jsonb_array_length(p_events) > 200 then
    raise exception 'Olaylar en çok 200 öğelik bir dizi olmalı' using errcode = '22023';
  end if;

  insert into public.events (user_id, client_event_id, name, issue_id, story_id, value, occurred_at)
  select uid, e.client_event_id, e.name, e.issue_id, e.story_id, e.value, e.occurred_at
  from jsonb_to_recordset(p_events) as e(
    client_event_id uuid, name text, issue_id text, story_id text, value text, occurred_at timestamptz
  )
  on conflict (user_id, client_event_id) do nothing;

  get diagnostics inserted = row_count;
  return inserted;
end;
$$;

revoke execute on function public.record_events(jsonb) from public, anon;
grant execute on function public.record_events(jsonb) to authenticated;

-- ---------------------------------------------------------------------------
-- Analiz (API'ye açık değildir; panelden ya da servis hesabıyla okunur)
-- ---------------------------------------------------------------------------

create schema analytics;
revoke all on schema analytics from public, anon, authenticated;

-- Ana ölçüt: haftada en az bir sayı tamamlayıp yeni bir şey öğrendiğini belirten tekil kullanıcı.
create view analytics.weekly_learners as
with completed as (
  select user_id, issue_id, date_trunc('week', occurred_at at time zone 'Europe/Istanbul')::date as week
  from public.events
  where name = 'issue_completed'
),
learned as (
  select distinct user_id, issue_id
  from public.events
  where name = 'learned_answered' and value = 'true'
)
select c.week, count(distinct c.user_id) as learners
from completed c
join learned l using (user_id, issue_id)
group by c.week
order by c.week;

-- Başlanan ve tamamlanan sayılar; "Yeni bir şey öğrendin mi?" yanıt oranı.
create view analytics.weekly_issue_funnel as
select
  date_trunc('week', occurred_at at time zone 'Europe/Istanbul')::date as week,
  count(distinct (user_id, issue_id)) filter (where name = 'issue_started') as started,
  count(distinct (user_id, issue_id)) filter (where name = 'issue_completed') as completed,
  count(distinct (user_id, issue_id)) filter (where name = 'learned_answered') as learned_answered,
  count(distinct user_id) as active_users
from public.events
group by 1
order by 1;
