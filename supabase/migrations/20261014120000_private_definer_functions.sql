-- Security definer fonksiyonlar API'ye açık `public` şemasından `private` şemasına taşınır
-- (Supabase advisors 0029). Davranış değişmez: uygulama `record_events` RPC'sini aynı adla
-- ve aynı yanıtla çağırır, politikalar ve onay kuralı aynı editör kontrolünü kullanır.

create schema private;
revoke all on schema private from public, anon;
-- `authenticated` RLS politikaları ve `record_events` için, `service_role` onay kuralı için kullanır.
grant usage on schema private to authenticated, service_role;

-- RLS politikaları fonksiyona adıyla değil kimliğiyle bağlıdır; taşınınca aynen çalışmaya devam eder.
-- Yetkiler fonksiyonla birlikte taşınır (anon çalıştıramaz, authenticated çalıştırabilir).
alter function public.is_editor() set schema private;

-- Onay kuralı editör kontrolünü adıyla çağırdığı için yeni adla yeniden tanımlanır.
-- Bilerek security invoker: `current_user` çağıran rolü göstermeli.
create or replace function public.guard_publication()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  is_human_editor boolean := private.is_editor() or current_user in ('postgres', 'supabase_admin');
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

-- Olay kaydı `private` şemasına taşınır; uygulamanın çağırdığı `public.record_events` ince bir
-- security invoker sarmalayıcı olarak kalır. `events` tablosuna yine yalnızca bu yoldan yazılır.
alter function public.record_events(jsonb) set schema private;

create function public.record_events(p_events jsonb)
returns integer
language sql
security invoker
set search_path = ''
as $$
  select private.record_events(p_events);
$$;

revoke execute on function public.record_events(jsonb) from public, anon;
grant execute on function public.record_events(jsonb) to authenticated;
