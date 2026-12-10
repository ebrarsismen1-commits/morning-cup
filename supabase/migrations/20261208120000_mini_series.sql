-- Mini seriler.
--
-- Bir konuyu birkaç sabaha yayan sıralı yazılar (ör. "5 günde enflasyon"). Okur bir seriye kendisi
-- başlar; serisi süren okurun o günkü "Sana göre" yazısının yerine serinin sıradaki bölümü gelir.
-- Serinin ilk bölümü herkese açıktır, devamı Premium'dur (uygulamada uygulanır).
--
-- Bölümler sıradan story'lerdir: türü `interest`, zamansız (`is_evergreen`), `series_id` ve
-- `series_position` dolu. Bu yüzden her günün havuzunda yer alırlar; uygulama onları normal yerlere
-- hiç koymaz, yalnızca seriyi okuyan okurun sayısına koyar. Yayın hazırlığı da bölümleri saymaz.

create table public.series (
  id text primary key check (id ~ '^[a-z0-9-]+$'),
  language public.content_language not null default 'tr',
  title text not null check (char_length(title) between 1 and 120),
  summary text not null default '',
  tags text[] not null default '{}',
  status public.publication_status not null default 'draft',
  ai_drafted boolean not null default false,
  approved_by uuid references auth.users (id) on delete set null,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint series_approved_has_time check (status <> 'approved' or approved_at is not null),
  constraint series_approved_complete check (
    status <> 'approved' or (btrim(title) <> '' and btrim(summary) <> '' and cardinality(tags) > 0)
  )
);

comment on table public.series is
  'Mini seriler. Bölümleri stories.series_id ve series_position ile bağlanır; bölüm 1 herkese açık, devamı Premium.';

create index series_published_idx on public.series (language) where status = 'approved';
create index series_approved_by_idx on public.series (approved_by);

create trigger series_guard before insert or update on public.series
  for each row execute function public.guard_publication();

alter table public.series enable row level security;

create policy "Okuyucular onaylı serileri görür" on public.series
  for select to authenticated
  using (status = 'approved' or (select private.is_editor()));
create policy "Editörler seri ekler" on public.series
  for insert to authenticated with check ((select private.is_editor()));
create policy "Editörler seri düzeltir" on public.series
  for update to authenticated using ((select private.is_editor())) with check ((select private.is_editor()));

revoke all on public.series from anon;

-- ---------------------------------------------------------------------------
-- Bölümler
-- ---------------------------------------------------------------------------

alter table public.stories
  add column series_id text references public.series (id),
  add column series_position integer,
  add constraint stories_series_complete check ((series_id is null) = (series_position is null)),
  add constraint stories_series_position_positive check (series_position is null or series_position >= 1),
  add constraint stories_series_evergreen check (series_id is null or is_evergreen),
  add constraint stories_series_position_unique unique (series_id, series_position);

comment on column public.stories.series_id is 'Bu yazı bir mini serinin bölümüyse serinin kimliği.';
comment on column public.stories.series_position is 'Bölüm sırası (1''den başlar). series_id ile birlikte doludur.';

create index stories_series_idx on public.stories (series_id) where series_id is not null;

-- ---------------------------------------------------------------------------
-- Günün havuzu: her story'ye `series` ({id, position} ya da null), yanıta onaylı seriler.
-- Gövde yeniden yazılmaz; o anki tanıma yalnızca bu alanlar eklenir (bkz. story_quiz).
-- ---------------------------------------------------------------------------

do $$
declare
  current_definition text;
  patched text;
begin
  select pg_get_functiondef('public.get_daily_pool(date, text)'::regprocedure) into current_definition;
  if position('''series''' in current_definition) > 0 then
    return;
  end if;

  patched := replace(
    current_definition,
    '''quiz'', s.quiz',
    '''quiz'', s.quiz, ''series'', case when s.series_id is null then null '
      || 'else jsonb_build_object(''id'', s.series_id, ''position'', s.series_position) end'
  );
  if patched = current_definition then
    raise exception 'get_daily_pool tanımında quiz alanı bulunamadı; series eklenemedi';
  end if;

  current_definition := patched;
  patched := replace(
    current_definition,
    '''questions'', coalesce((',
    '''series'', coalesce(('
      || 'select jsonb_agg(jsonb_build_object(''id'', r.id, ''title'', r.title, ''summary'', r.summary, '
      || '''tags'', to_jsonb(r.tags)) order by r.id) '
      || 'from public.series r where r.status = ''approved'' and r.language = coalesce(p_language, ''tr'')'
      || '), ''[]''::jsonb), '
      || '''questions'', coalesce(('
  );
  if patched = current_definition then
    raise exception 'get_daily_pool tanımında questions bulunamadı; series listesi eklenemedi';
  end if;

  execute patched;
end;
$$;

-- ---------------------------------------------------------------------------
-- Yayın hazırlığı bölümleri saymaz: her gün havuzda oldukları için boş günleri gizlerlerdi.
-- ---------------------------------------------------------------------------

do $$
declare
  current_definition text;
  patched text;
begin
  select pg_get_functiondef('public.pool_readiness(date, integer, text)'::regprocedure) into current_definition;
  if position('series_id is null' in current_definition) > 0 then
    return;
  end if;
  patched := replace(
    current_definition,
    's.status = ''approved'' and s.language = lang and s.kind',
    's.status = ''approved'' and s.language = lang and s.series_id is null and s.kind'
  );
  if patched = current_definition then
    raise exception 'pool_readiness tanımında story sayımı bulunamadı';
  end if;
  execute patched;
end;
$$;
