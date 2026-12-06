-- Story sınav sorusu.
--
-- Sayının sonundaki mini sınav bugünkü yazılardan en fazla üç soru sorar. Editör bir story'ye soru
-- yazarsa (`quiz`) o sorulur; yazmazsa uygulama soruyu sayıdaki "Akılda kalsın" cümlelerinden üretir.
-- Alan isteğe bağlıdır.
--
-- Biçim: {"question": "…", "options": ["…", "…", "…"], "answerIndex": 0}
-- 2–4 seçenek; `answerIndex` doğru seçeneğin sırasıdır (0'dan başlar). Uygulama seçenekleri karıştırır.

alter table public.stories add column quiz jsonb
  constraint stories_quiz_shape check (
    quiz is null or case
      when jsonb_typeof(quiz) = 'object'
        and jsonb_typeof(quiz -> 'question') = 'string'
        and jsonb_typeof(quiz -> 'options') = 'array'
        and jsonb_typeof(quiz -> 'answerIndex') = 'number'
      then btrim(quiz ->> 'question') <> ''
        and jsonb_array_length(quiz -> 'options') between 2 and 4
        and not jsonb_path_exists(quiz, '$.options[*] ? (@.type() != "string" || @ == "")')
        and (quiz -> 'answerIndex')::numeric = floor((quiz -> 'answerIndex')::numeric)
        and (quiz -> 'answerIndex')::numeric >= 0
        and (quiz -> 'answerIndex')::numeric < jsonb_array_length(quiz -> 'options')
      else false
    end
  );

comment on column public.stories.quiz is
  'İsteğe bağlı sınav sorusu: {"question", "options" (2–4), "answerIndex"}. Boşsa uygulama soruyu ana fikirlerden üretir.';

-- `get_daily_pool(p_day, p_language)` story nesnesine `quiz` alanını ekler. İmza ve yanıtın geri kalanı
-- aynen kalır; eski uygulamalar yeni alanı yok sayar. Fonksiyon gövdesi yeniden yazılmaz, o anki
-- tanımına yalnızca bu alan eklenir (bkz. story_image_url).
do $$
declare
  current_definition text;
  patched text;
begin
  select pg_get_functiondef('public.get_daily_pool(date, text)'::regprocedure) into current_definition;
  if position('''quiz''' in current_definition) > 0 then
    return;
  end if;
  patched := replace(current_definition, '''deepDive'', s.deep_dive', '''deepDive'', s.deep_dive, ''quiz'', s.quiz');
  if patched = current_definition then
    raise exception 'get_daily_pool tanımında story alanları bulunamadı; quiz eklenemedi';
  end if;
  execute patched;
end;
$$;
