-- Üyelik olayları: ödeme ekranının görülmesi, abonelik satın alma ve geri yükleme.
-- Uygulama `issue_started` olayının değerine sayının ücretsiz hakla mı ("free") yoksa
-- Premium ile mi ("premium") açıldığını yazar.

alter table public.events drop constraint events_name_check;
alter table public.events add constraint events_name_check check (name in (
  'issue_started', 'page_viewed', 'issue_completed', 'reading_session', 'learned_answered',
  'question_answered', 'story_saved', 'story_unsaved', 'feedback_given', 'deep_dive_opened', 'source_opened',
  'paywall_viewed', 'subscription_purchased', 'purchases_restored'
));

-- Ücretsizden ücretliye dönüşüm: ödeme ekranını gören, satın alan ve geri yükleyen tekil kullanıcılar;
-- ücretsiz hakla ve Premium ile başlanan sayılar.
create view analytics.weekly_membership as
select
  date_trunc('week', occurred_at at time zone 'Europe/Istanbul')::date as week,
  count(distinct user_id) filter (where name = 'paywall_viewed') as paywall_viewers,
  count(distinct user_id) filter (where name = 'subscription_purchased') as purchasers,
  count(distinct user_id) filter (where name = 'purchases_restored') as restorers,
  count(distinct (user_id, issue_id)) filter (where name = 'issue_started' and value = 'free') as free_issues_started,
  count(distinct (user_id, issue_id)) filter (where name = 'issue_started' and value = 'premium') as premium_issues_started
from public.events
group by 1
order by 1;
