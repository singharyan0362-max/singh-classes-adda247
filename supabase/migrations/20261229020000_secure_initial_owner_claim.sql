-- One-time first-owner claim. Only the pre-designated, email-verified account can claim Owner.
-- Transaction advisory lock serializes concurrent first-claim attempts.
create or replace function public.claim_initial_owner()
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
  v_confirmed_at timestamptz;
begin
  if v_uid is null then
    return false;
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtext('singh-classes-initial-owner-claim')
  );

  select u.email, u.email_confirmed_at
    into v_email, v_confirmed_at
  from auth.users as u
  where u.id = v_uid;

  if v_email is null
     or pg_catalog.lower(v_email) <> 'singharyan0362@gmail.com'
     or v_confirmed_at is null then
    return false;
  end if;

  if exists (
    select 1 from public.profiles as p where p.role = 'owner'
  ) then
    return false;
  end if;

  update public.profiles
  set role = 'owner'
  where id = v_uid and role = 'pending';

  return found;
end;
$$;

revoke all on function public.claim_initial_owner() from public, anon;
grant execute on function public.claim_initial_owner() to authenticated;
