-- Okurların kendi yazdığı ilgi alanları ("Diğer").
--
-- Premium okur ilgi alanlarında listede olmayan bir konuyu yazabilir (en çok 3, ör. "satranç").
-- Uygulama listeyi `set_custom_interests` ile gönderir; okurun önceki listesinin yerini alır.
-- Editörler haftanın en çok istenen konularını `custom_interest_requests` ile görür ve bu konular
-- için yazı hazırlar: yazı normal konu etiketinin yanında `custom:<anahtar>` etiketini taşır, uygulama
-- bu etiketi okurun kendi konusuyla eşleştirir (`CustomInterest`). Premium uygulamada denetlenir
-- (StoreKit); sunucu yalnızca okurun kendi satırlarını yazmasına izin verir.

create table public.custom_interests (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  label text not null check (char_length(label) between 2 and 40 and label = btrim(label)),
  language public.content_language not null,
  updated_at timestamptz not null default now()
);

-- Aynı okur aynı konuyu büyük/küçük harf farkıyla iki kez yazamaz.
create unique index custom_interests_user_label on public.custom_interests (user_id, lower(label));

alter table public.custom_interests enable row level security;
revoke all on public.custom_interests from anon, authenticated;
grant select, insert, delete on public.custom_interests to authenticated;

create policy custom_interests_select on public.custom_interests
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_editor()));
create policy custom_interests_insert_own on public.custom_interests
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy custom_interests_delete_own on public.custom_interests
  for delete to authenticated using (user_id = (select auth.uid()));

comment on table public.custom_interests is
  'Okurun "Diğer" ile yazdığı ilgi alanları (premium, en çok 3). Editörler custom_interest_requests ile toplu görür.';

-- Okurun listesini verilen listeyle değiştirir. Boş liste hepsini kaldırır.
create function public.set_custom_interests(p_labels text[], p_language text)
returns void
language plpgsql
security invoker
set search_path = ''
as $$
declare
  labels text[];
begin
  if (select auth.uid()) is null then
    raise exception 'Oturum gerekli' using errcode = '42501';
  end if;

  select coalesce(array_agg(l order by ord), '{}')
    into labels
    from (
      select distinct on (lower(l)) l, ord
      from unnest(coalesce(p_labels, '{}')) with ordinality as t(raw, ord),
           lateral (select regexp_replace(btrim(raw), '\s+', ' ', 'g') as l) as cleaned
      where l <> ''
      order by lower(l), ord
    ) as unique_labels;

  if cardinality(labels) > 3 then
    raise exception 'En çok 3 ilgi alanı yazılabilir' using errcode = '22023';
  end if;

  delete from public.custom_interests where user_id = (select auth.uid());
  insert into public.custom_interests (user_id, label, language)
  select (select auth.uid()), l, p_language::public.content_language
  from unnest(labels) as l;
end;
$$;

revoke execute on function public.set_custom_interests(text[], text) from public, anon;
grant execute on function public.set_custom_interests(text[], text) to authenticated;

-- Son `p_days` günde yazılmış ya da güncellenmiş konular, kaç okurun istediğine göre. Büyük/küçük harf
-- farkı birleştirilir; `label` en sık yazılış biçimidir. Yalnızca editörler ve servis hesabı görür.
create function public.custom_interest_requests(p_days integer default 7, p_language text default null)
returns table (label text, language text, readers integer)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not (private.is_editor() or current_user in ('service_role', 'postgres', 'supabase_admin')) then
    raise exception 'Okur isteklerini yalnızca editörler görebilir' using errcode = '42501';
  end if;
  if p_days is null or p_days not between 1 and 90 then
    raise exception 'Gün sayısı 1 ile 90 arasında olmalı' using errcode = '22023';
  end if;

  return query
  select
    mode() within group (order by c.label),
    c.language::text,
    count(distinct c.user_id)::integer
  from public.custom_interests c
  where c.updated_at >= now() - make_interval(days => p_days)
    and (p_language is null or c.language = p_language)
  group by lower(c.label), c.language
  order by 3 desc, 1;
end;
$$;

revoke execute on function public.custom_interest_requests(integer, text) from public, anon;
grant execute on function public.custom_interest_requests(integer, text) to authenticated, service_role;
