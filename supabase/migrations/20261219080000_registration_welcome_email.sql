-- Thank-you email when a teacher or parent registers.
-- A trigger on profiles calls the registration-welcome edge function (async, after the signup commits).
-- The function emails once per person and BCCs support@tutobridge.com. Signup never fails if the call fails.
create extension if not exists pg_net with schema extensions;

create table if not exists public.welcome_emails (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  sent_at timestamptz not null default now()
);
alter table public.welcome_emails enable row level security; -- no policies: only the service role touches it

create or replace function public.notify_registration_welcome() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.role in ('teacher', 'parent') then
    begin
      perform net.http_post(
        url := 'https://kdgyxgytcphnmsnvxdiz.supabase.co/functions/v1/registration-welcome',
        headers := '{"Content-Type":"application/json"}'::jsonb,
        body := jsonb_build_object('user_id', new.id)
      );
    exception when others then
      null; -- never block a signup because of an email problem
    end;
  end if;
  return new;
end $$;
revoke all on function public.notify_registration_welcome() from public, anon, authenticated;

drop trigger if exists on_profile_created_welcome_email on public.profiles;
create trigger on_profile_created_welcome_email
  after insert on public.profiles
  for each row execute function public.notify_registration_welcome();
