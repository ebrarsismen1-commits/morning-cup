-- Editör paneli, giriş yapan kişinin editör olup olmadığını sorabilsin diye.
--
-- `private.is_editor()` API'ye açık değil (20261014120000). Bu sarmalayıcı yalnızca çağıranın kendi
-- durumunu döner; editör listesini ya da başkasının durumunu göstermez. Yetkiyi yine RLS belirler.

create function public.am_i_editor()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $$
  select private.is_editor();
$$;

revoke execute on function public.am_i_editor() from public, anon;
grant execute on function public.am_i_editor() to authenticated;
