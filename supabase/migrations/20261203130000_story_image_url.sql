-- Story görseli.
--
-- Her story kartı ve okuma sayfası varsayılan olarak konunun renginde bir geçiş ve konunun
-- simgesiyle açılır. Editör bir story'ye görsel eklerse (`image_url`) onun yerine bu görsel
-- gösterilir; görsel yüklenemezse uygulama yine renk geçişine döner. Alan isteğe bağlıdır.
--
-- Yalnızca https adresleri kabul edilir (App Transport Security de http'yi engeller).

alter table public.stories add column image_url text
  constraint stories_image_url_https check (image_url is null or image_url ~ '^https://[^[:space:]]+$');

comment on column public.stories.image_url is
  'İsteğe bağlı kapak görseli (https). Boşsa uygulama konunun renk geçişini ve simgesini gösterir.';

-- `get_daily_pool(p_day, p_language)` story nesnesine `imageURL` alanını ekler. İmza ve yanıtın geri
-- kalanı aynen kalır: tek argümanla çağıran eski sürümler de aynı yanıtı alır, eski uygulamalar yeni
-- alanı yok sayar.
--
-- Fonksiyon gövdesi yeniden yazılmaz, o anki tanımına yalnızca bu alan eklenir. Böylece aynı
-- fonksiyonu değiştiren başka bir migration'la (ör. yazıların gösterim aralığı) hangi sırayla
-- uygulanırsa uygulansın ikisinin değişikliği de korunur.
do $$
declare
  current_definition text;
  patched text;
begin
  select pg_get_functiondef('public.get_daily_pool(date, text)'::regprocedure) into current_definition;
  if position('''imageURL''' in current_definition) > 0 then
    return;
  end if;
  patched := replace(current_definition, '''deepDive'', s.deep_dive', '''deepDive'', s.deep_dive, ''imageURL'', s.image_url');
  if patched = current_definition then
    raise exception 'get_daily_pool tanımında story alanları bulunamadı; imageURL eklenemedi';
  end if;
  execute patched;
end;
$$;
