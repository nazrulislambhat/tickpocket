-- Feature ideas and votes. Visitors can suggest an idea, see the ones we have
-- opened for voting, and vote. They can't read new suggestions or who voted.
--
-- To publish a suggestion, change its status from 'new' to 'open' in the
-- Table Editor. 'planned' shows it with a label, 'no' hides it.

create table public.ideas (
  id bigint generated always as identity primary key,
  title text not null check (length(title) between 3 and 90),
  details text not null default '' check (length(details) <= 600),
  status text not null default 'new' check (status in ('new', 'open', 'planned', 'no')),
  created_at timestamptz not null default now()
);

-- "voter" is a random number made in the visitor's browser, not a person.
create table public.idea_votes (
  idea_id bigint not null references public.ideas (id) on delete cascade,
  voter uuid not null,
  voted_at timestamptz not null default now(),
  primary key (idea_id, voter)
);

create index ideas_created_at on public.ideas (created_at);
create index idea_votes_voted_at on public.idea_votes (voted_at);

alter table public.ideas enable row level security;
alter table public.idea_votes enable row level security;
revoke all on public.ideas, public.idea_votes from anon, authenticated;

create function public.list_ideas(voter_id uuid default null)
returns table (id bigint, title text, details text, planned boolean, votes bigint, mine boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select i.id, i.title, i.details, i.status = 'planned',
    count(v.voter), coalesce(bool_or(v.voter = voter_id), false)
  from public.ideas i
  left join public.idea_votes v on v.idea_id = i.id
  where i.status in ('open', 'planned')
  group by i.id
  order by count(v.voter) desc, i.id
  limit 200;
$$;

create function public.suggest_idea(idea_title text, idea_details text default '')
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  cleaned_title text := trim(regexp_replace(coalesce(idea_title, ''), '[[:space:]]+', ' ', 'g'));
  cleaned_details text := trim(coalesce(idea_details, ''));
begin
  if length(cleaned_title) not between 3 and 90 or length(cleaned_details) > 600 then
    raise exception 'invalid idea' using errcode = '22023';
  end if;
  -- A simple brake on bots.
  if (select count(*) from public.ideas where created_at > now() - interval '1 minute') >= 20
    or (select count(*) from public.ideas where created_at > now() - interval '1 day') >= 500 then
    raise exception 'too many at once' using errcode = '54000';
  end if;
  insert into public.ideas (title, details) values (cleaned_title, cleaned_details);
end;
$$;

create function public.vote_idea(idea bigint, voter_id uuid, wanted boolean)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
begin
  if voter_id is null or wanted is null or not exists (
    select 1 from public.ideas where id = idea and status in ('open', 'planned')
  ) then
    raise exception 'invalid vote' using errcode = '22023';
  end if;
  if not wanted then
    delete from public.idea_votes where idea_id = idea and voter = voter_id;
  else
    if (select count(*) from public.idea_votes where voted_at > now() - interval '1 minute') >= 200 then
      raise exception 'too many at once' using errcode = '54000';
    end if;
    insert into public.idea_votes (idea_id, voter) values (idea, voter_id) on conflict do nothing;
  end if;
  return (select count(*) from public.idea_votes where idea_id = idea);
end;
$$;

revoke all on function public.list_ideas(uuid), public.suggest_idea(text, text),
  public.vote_idea(bigint, uuid, boolean) from public, authenticated;
grant execute on function public.list_ideas(uuid), public.suggest_idea(text, text),
  public.vote_idea(bigint, uuid, boolean) to anon;

-- What we left out of the first version, so people can tell us we're wrong.
insert into public.ideas (title, details, status) values
  ('Habits', 'Small things to do every day, with a simple record of how it’s going.', 'open'),
  ('Focus timer', 'Start a timer on a to-do or an event, and get a nudge when it ends.', 'open'),
  ('Share with family or a team', 'One schedule or list that several people can see and change.', 'open'),
  ('Files and photos', 'Add a ticket, a picture or a document to an event or a to-do.', 'open'),
  ('AI assistant', 'Ask questions about your week, or ask it to plan your day.', 'open');
