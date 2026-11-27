-- Okurlara açık içerik dilleri.
--
-- Bir dil, en az bir haftalık onaylı içeriği olunca editör tarafından açılır; uygulama yalnızca açık
-- dilleri okura sunar (`get_open_languages`, cihazda önbelleklenir). Böylece bir dili açmak ya da
-- içerik yetişmezse kapatmak yeni bir sürüm ve App Review gerektirmez.
--
-- Türkçe kaynak dildir ve kapatılamaz: sunucuya ulaşılamayan ya da listesi boş kalan uygulama her
-- zaman Türkçeye düşer. Satırlar silinmez; dil kapatılır (`is_open = false`).

create table public.open_content_languages (
  language public.content_language primary key,
  is_open boolean not null default false,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  constraint open_content_languages_turkish_stays_open check (language <> 'tr' or is_open)
);

insert into public.open_content_languages (language, is_open) values
  ('tr', true), ('en', false), ('de', false), ('fr', false), ('es', false),
  ('it', false), ('pt', false), ('nl', false), ('ar', false), ('ja', false);

create index open_content_languages_updated_by_idx on public.open_content_languages (updated_by);

create function public.stamp_open_content_language()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_by := (select auth.uid());
  new.updated_at := now();
  return new;
end;
$$;

create trigger open_content_languages_stamp before update on public.open_content_languages
  for each row execute function public.stamp_open_content_language();

alter table public.open_content_languages enable row level security;

create policy "Herkes açık dilleri görür" on public.open_content_languages
  for select to authenticated using (true);
create policy "Editörler dil açar ya da kapatır" on public.open_content_languages
  for update to authenticated
  using ((select private.is_editor()))
  with check ((select private.is_editor()));

revoke all on public.open_content_languages from anon;

-- Uygulamanın okuduğu liste: açık diller, alfabetik. Liste hiçbir zaman Türkçesiz dönmez.
create function public.get_open_languages()
returns text[]
language sql
stable
security invoker
set search_path = ''
as $$
  select coalesce(array_agg(language::text order by language::text) filter (where is_open), array['tr'])
  from public.open_content_languages;
$$;

revoke execute on function public.get_open_languages() from public, anon;
grant execute on function public.get_open_languages() to authenticated;
