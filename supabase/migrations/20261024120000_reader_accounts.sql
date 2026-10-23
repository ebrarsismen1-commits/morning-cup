-- Okur hesabı (Apple ile giriş): cihazlar arası okur durumu ve hesap silme.
--
-- Okurun tercihleri, kayıtları, okuma ilerlemesi, ücretsiz hak kullanımı ve öğrenilmiş ilgisi tek bir
-- belge olarak saklanır; birleştirme kuralları uygulamadadır (ReaderStateDocument). Her okur yalnızca
-- kendi satırını görür ve yazar. Satır tek başına silinmez; hesap silindiğinde onunla birlikte gider.

create table public.reader_state (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  state jsonb not null check (jsonb_typeof(state) = 'object' and pg_column_size(state) < 512000),
  updated_at timestamptz not null default now()
);

alter table public.reader_state enable row level security;
revoke all on public.reader_state from anon, authenticated;
grant select, insert, update on public.reader_state to authenticated;

create policy reader_state_select_own on public.reader_state
  for select to authenticated using (user_id = (select auth.uid()));
create policy reader_state_insert_own on public.reader_state
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy reader_state_update_own on public.reader_state
  for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- Hesabı ve ona bağlı her şeyi (okur durumu, ölçüm olayları) kaldırır. auth.users'a yalnızca bu yoldan
-- dokunulur; security definer olduğu için API'ye açık olmayan private şemadadır.
create function private.delete_account()
returns void
language sql
security definer
set search_path = ''
as $$
  delete from auth.users where id = (select auth.uid());
$$;

revoke execute on function private.delete_account() from public, anon;
grant execute on function private.delete_account() to authenticated;

create function public.delete_account()
returns void
language sql
security invoker
set search_path = ''
as $$
  select private.delete_account();
$$;

revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
