-- Story görselleri: telifsiz arşivlerden (ör. Wikimedia Commons) seçilen fotoğrafın adresi ve hak sahibi.
-- Görsel isteğe bağlıdır; olmayan story'lerde uygulama bugünkü degrade ve sembolü gösterir.
-- `image` = {url, credit, license, sourceUrl}: url https olmalı, credit (fotoğrafçı/hak sahibi) boş olamaz,
-- çünkü lisansların çoğu atıf ister. Uygulamanın beklediği havuz biçimine yalnızca yeni bir alan eklenir.

alter table public.stories add column image jsonb;

alter table public.stories add constraint stories_image_valid check (
  image is null or (
    jsonb_typeof(image) = 'object'
    and coalesce(image ->> 'url', '') ~* '^https://[^/[:space:]]+'
    and btrim(coalesce(image ->> 'credit', '')) <> ''
    and (image ->> 'sourceUrl' is null or image ->> 'sourceUrl' ~* '^https://[^/[:space:]]+')
  )
);

-- Havuz yanıtı: story nesnesine `image` eklenir (yoksa null). Gövdenin geri kalanı 20261013120000 ile aynı.
create or replace function public.get_daily_pool(p_day date)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'stories', coalesce((
      select jsonb_agg(jsonb_build_object(
        'status', s.status,
        'isEvergreen', s.is_evergreen,
        'story', jsonb_build_object(
          'id', s.id,
          'kind', s.kind,
          'title', s.title,
          'whatHappened', s.what_happened,
          'context', s.context,
          'whyItMatters', s.why_it_matters,
          'keyIdea', s.key_idea,
          'sources', s.sources,
          'tags', to_jsonb(s.tags),
          'readingSeconds', s.reading_seconds,
          'imageName', s.image_name,
          'deepDive', s.deep_dive,
          'image', s.image
        )
      ) order by s.id)
      from public.stories s
      where s.status = 'approved' and (s.is_evergreen or s.publish_on = p_day)
    ), '[]'::jsonb),
    'todayILearned', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', t.id,
        'status', t.status,
        'isEvergreen', t.is_evergreen,
        'item', jsonb_build_object(
          'title', t.title,
          'text', t.body,
          'source', t.source,
          'readingSeconds', t.reading_seconds
        )
      ) order by t.id)
      from public.today_i_learned t
      where t.status = 'approved' and (t.is_evergreen or t.publish_on = p_day)
    ), '[]'::jsonb),
    'questions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', q.id,
        'status', q.status,
        'prompt', q.prompt,
        'detail', q.detail,
        'readingSeconds', q.reading_seconds
      ) order by q.id)
      from public.question_templates q
      where q.status = 'approved'
    ), '[]'::jsonb)
  );
$$;
