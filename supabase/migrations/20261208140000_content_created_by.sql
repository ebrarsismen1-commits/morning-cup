-- İçeriği kimin eklediğinin kaydı.
--
-- `approved_by` yalnızca onaylayanı tutar ve içerik onaydan çıkınca silinir; kimin eklediği bilinmez.
-- `created_by`, satırı ekleyen oturumun kullanıcısıdır (editör paneli: içe aktaran ya da "Yeni" ile
-- ekleyen editör). Servis hesabıyla eklenen satırlarda boştur. Değeri istemci belirleyemez ve sonradan
-- değiştirilemez: tetikleyici eklemede oturumdan yazar, güncellemede eski değeri korur.
-- Bu göçten önce eklenmiş satırlarda boştur (kayıt yok).

alter table public.stories
  add column created_by uuid references auth.users (id) on delete set null;
alter table public.today_i_learned
  add column created_by uuid references auth.users (id) on delete set null;
alter table public.question_templates
  add column created_by uuid references auth.users (id) on delete set null;

create index stories_created_by_idx on public.stories (created_by);
create index today_i_learned_created_by_idx on public.today_i_learned (created_by);
create index question_templates_created_by_idx on public.question_templates (created_by);

comment on column public.stories.created_by is 'Satırı ekleyen kullanıcı (tetikleyici yazar; servis hesabında ve eski satırlarda boş).';
comment on column public.today_i_learned.created_by is 'Satırı ekleyen kullanıcı (tetikleyici yazar; servis hesabında ve eski satırlarda boş).';
comment on column public.question_templates.created_by is 'Satırı ekleyen kullanıcı (tetikleyici yazar; servis hesabında ve eski satırlarda boş).';

create function public.stamp_created_by()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.created_by := (select auth.uid());
  else
    new.created_by := old.created_by;
  end if;
  return new;
end;
$$;

revoke execute on function public.stamp_created_by() from public, anon, authenticated;

create trigger stories_created_by before insert or update on public.stories
  for each row execute function public.stamp_created_by();
create trigger til_created_by before insert or update on public.today_i_learned
  for each row execute function public.stamp_created_by();
create trigger questions_created_by before insert or update on public.question_templates
  for each row execute function public.stamp_created_by();
