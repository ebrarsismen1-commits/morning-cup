-- İçerik pisti: önümüzdeki günlerde okura YENİ içerik kalıyor mu?
--
-- pool_readiness yalnızca "bu gün bu yerde en az bir aday var mı" diye bakar. Zamansız yazılar
-- her gün havuzda olduğu için havuz tükenmek üzereyken bile eksik gün göstermez; oysa okunan yazı
-- tekrar seçilmez (yalnızca geriye itilir), yani her şeyi okuyan okur birkaç günde tekrar görmeye başlar.
--
-- pool_runway, bugün başlayan ve her gün o yerin bütün payını (gelişme 2, diğerleri 1) okuyan bir
-- okuru canlandırır: her gün o gün havuzda olan, daha önce okumadığı yazılardan son gösterim günü en
-- yakın olanları okur (en erken biteni önce okumak, bu kuralla en uzun pisti verir). Yeni yazı
-- bulamadığı ilk güne kadar geçen gün sayısı "pist"tir. Sana göre yeri okurun konularına göre
-- süzülür; burada süzme yok, yani bu sayı üst sınırdır (tek konulu okur daha kısa pist görür).
-- Soru kalıpları dönerek kullanıldığı için sayılmaz.

create function public.pool_runway(p_from date default null, p_days integer default 60, p_language text default 'tr')
returns table (
  slot text,
  per_day integer,
  available integer,
  runway_days integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
declare
  start_day date := coalesce(p_from, public.istanbul_today());
  lang text := coalesce(p_language, 'tr');
  last_day date;
  s record;
  d date;
  used text[];
  picked text[];
begin
  if not (private.is_editor() or current_user in ('service_role', 'postgres', 'supabase_admin')) then
    raise exception 'İçerik pistini yalnızca editörler görebilir' using errcode = '42501';
  end if;
  if p_days is null or p_days not between 1 and 120 then
    raise exception 'Gün sayısı 1 ile 120 arasında olmalı' using errcode = '22023';
  end if;
  if lang not in ('tr', 'en', 'de', 'fr', 'es', 'it', 'pt', 'nl', 'ar', 'ja') then
    raise exception 'Desteklenmeyen içerik dili: %', lang using errcode = '22023';
  end if;
  last_day := start_day + p_days - 1;

  for s in
    select * from (values
      ('development', 2, 1),
      ('interest', 1, 2),
      ('curiosity', 1, 3),
      ('culture', 1, 4),
      ('today_i_learned', 1, 5)
    ) v(name, n, ord)
    order by ord
  loop
    slot := s.name;
    per_day := s.n;
    used := '{}';
    runway_days := p_days;

    -- Pist boyunca en az bir gün havuzda olacak yazılar.
    if s.name = 'today_i_learned' then
      select count(*)::integer into available
      from public.today_i_learned t
      where t.status = 'approved' and t.language = lang
        and (t.is_evergreen or t.publish_on between start_day and last_day);
    else
      select count(*)::integer into available
      from public.stories st
      where st.status = 'approved' and st.language = lang and st.kind::text = s.name
        and (case when st.is_evergreen then st.show_until is null or st.show_until >= start_day
                  else st.publish_on <= last_day and coalesce(st.show_until, st.publish_on) >= start_day end);
    end if;

    d := start_day;
    while d <= last_day loop
      if s.name = 'today_i_learned' then
        select coalesce(array_agg(x.id), '{}') into picked from (
          select t.id
          from public.today_i_learned t
          where t.status = 'approved' and t.language = lang
            and private.shown_on(t.is_evergreen, t.publish_on, null, d)
            and not (t.id = any(used))
          order by case when t.is_evergreen then null else t.publish_on end nulls last, t.id
          limit s.n
        ) x;
      else
        select coalesce(array_agg(x.id), '{}') into picked from (
          select st.id
          from public.stories st
          where st.status = 'approved' and st.language = lang and st.kind::text = s.name
            and private.shown_on(st.is_evergreen, st.publish_on, st.show_until, d)
            and not (st.id = any(used))
          order by case when st.is_evergreen then st.show_until else coalesce(st.show_until, st.publish_on) end nulls last, st.id
          limit s.n
        ) x;
      end if;

      if coalesce(array_length(picked, 1), 0) < s.n then
        runway_days := d - start_day;
        exit;
      end if;
      used := used || picked;
      d := d + 1;
    end loop;

    return next;
  end loop;
end;
$$;

revoke execute on function public.pool_runway(date, integer, text) from public, anon;
grant execute on function public.pool_runway(date, integer, text) to authenticated, service_role;
