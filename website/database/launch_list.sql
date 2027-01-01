-- Email addresses for the one launch email. The website may add an address and
-- do nothing else: nobody can read the list with the public key.

create table public.launch_list (
  email text primary key
    check (email = lower(email) and length(email) between 6 and 254
      and email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]{2,}$'),
  joined_at timestamptz not null default now()
);

alter table public.launch_list enable row level security;
revoke all on public.launch_list from anon, authenticated;

create index launch_list_joined_at on public.launch_list (joined_at);

-- Gives the same answer for a new and a known address, so it can't be used to
-- find out who is on the list.
create function public.join_launch_list(address text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cleaned text := lower(trim(address));
begin
  if cleaned is null or length(cleaned) not between 6 and 254
    or cleaned !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]{2,}$' then
    raise exception 'invalid email' using errcode = '22023';
  end if;
  -- A simple brake on bots.
  if (select count(*) from public.launch_list
      where joined_at > now() - interval '1 minute') >= 60 then
    raise exception 'too many at once' using errcode = '54000';
  end if;
  insert into public.launch_list (email) values (cleaned) on conflict do nothing;
end;
$$;

revoke all on function public.join_launch_list(text) from public, authenticated;
grant execute on function public.join_launch_list(text) to anon;
