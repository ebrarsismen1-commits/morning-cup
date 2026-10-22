-- Onaylı içerik okura gösterilecek kadar eksiksiz olmalı. Uygulamadaki `ContentQuality` ve
-- `scripts/quality.py` içindeki engelleyici kuralların veritabanı karşılığı: boş bölüm, etiketsiz
-- story, web dışı kaynak ya da kaynaksız/bölümsüz derin okuma onaylanamaz. Taslaklar serbesttir.
--
-- Kısıtlar `not valid` eklenir: mevcut satırlar yeniden denetlenmez, yeni onaylar ve düzeltmeler denetlenir.

-- Kaynak listesindeki her bağlantı http(s) olmalı. Boş liste burada geçerlidir; "en az bir kaynak"
-- kuralı ayrıca `stories_approved_is_sourced` ile denetlenir.
create function private.sources_are_web(p_sources jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when p_sources is null or jsonb_typeof(p_sources) <> 'array' then false
    else coalesce(
      (select bool_and(jsonb_typeof(s) = 'object' and coalesce(s ->> 'url', '') ~* '^https?://[^/[:space:]]+')
       from jsonb_array_elements(p_sources) as s),
      true
    )
  end;
$$;

revoke execute on function private.sources_are_web(jsonb) from public, anon;
grant execute on function private.sources_are_web(jsonb) to authenticated, service_role;

alter table public.stories add constraint stories_approved_complete check (
  status <> 'approved' or (
    btrim(title) <> ''
    and btrim(what_happened) <> ''
    and btrim(context) <> ''
    and btrim(why_it_matters) <> ''
    and btrim(key_idea) <> ''
    and cardinality(tags) > 0
    and private.sources_are_web(sources)
    and (
      deep_dive is null or (
        jsonb_typeof(deep_dive -> 'sources') = 'array' and jsonb_array_length(deep_dive -> 'sources') > 0
        and jsonb_typeof(deep_dive -> 'sections') = 'array' and jsonb_array_length(deep_dive -> 'sections') > 0
        and private.sources_are_web(deep_dive -> 'sources')
      )
    )
  )
) not valid;

alter table public.today_i_learned add constraint til_approved_complete check (
  status <> 'approved' or (
    btrim(title) <> ''
    and btrim(body) <> ''
    and private.sources_are_web(jsonb_build_array(source))
  )
) not valid;
