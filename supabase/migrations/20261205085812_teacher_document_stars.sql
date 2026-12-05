-- Document stars: one each for a CV, a degree certificate and any other document. Computed by the database only,
-- and counted only for files that really exist in the teacher's own private folder.
alter table public.teacher_profiles add column doc_stars smallint not null default 0 check (doc_stars between 0 and 3);

create or replace function public.set_teacher_doc_stars() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  has_degree boolean; has_cv boolean; has_other boolean;
begin
  has_degree := exists (select 1 from storage.objects o where o.bucket_id = 'teacher_documents'
    and o.name = new.degree_doc_url and o.name like new.id::text || '/%');
  has_cv := exists (select 1 from public.teacher_verification v join storage.objects o on o.name = v.cv_doc_url
    where v.id = new.id and o.bucket_id = 'teacher_documents' and o.name like new.id::text || '/%');
  has_other := exists (select 1 from public.teacher_verification v join storage.objects o on o.name = any (v.other_doc_urls)
    where v.id = new.id and o.bucket_id = 'teacher_documents' and o.name like new.id::text || '/%');
  new.doc_stars := has_degree::int + has_cv::int + has_other::int;
  return new;
end $$;
revoke all on function public.set_teacher_doc_stars() from public, anon, authenticated;
create trigger teacher_profiles_doc_stars before insert or update on public.teacher_profiles
  for each row execute function public.set_teacher_doc_stars();

create or replace function public.refresh_teacher_doc_stars() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.teacher_profiles set doc_stars = 0 where id = new.id; -- the trigger above recalculates it
  return null;
end $$;
revoke all on function public.refresh_teacher_doc_stars() from public, anon, authenticated;
create trigger teacher_verification_doc_stars after insert or update on public.teacher_verification
  for each row execute function public.refresh_teacher_doc_stars();

update public.teacher_profiles set doc_stars = 0; -- fill in stars for documents already uploaded

create or replace function public.public_teacher_cards_v3()
returns table(id uuid, display_name text, subjects text[], curricula text[], neighborhoods text[], rating_avg numeric,
  reviews_count integer, is_star_teacher boolean, years_experience integer, teaches_online boolean, teaches_home boolean, doc_stars smallint)
language sql stable security definer set search_path = public as $$
  select c.id, c.display_name, c.subjects, c.curricula, c.neighborhoods, c.rating_avg, c.reviews_count,
    c.is_star_teacher, c.years_experience, c.teaches_online, c.teaches_home, tp.doc_stars
  from public.public_teacher_cards_v2() with ordinality as c(id, display_name, subjects, curricula, neighborhoods, rating_avg,
    reviews_count, is_star_teacher, years_experience, teaches_online, teaches_home, n)
  join public.teacher_profiles tp on tp.id = c.id
  order by c.n;
$$;
revoke all on function public.public_teacher_cards_v3() from public;
grant execute on function public.public_teacher_cards_v3() to anon, authenticated;
