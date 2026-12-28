-- Credit cards, and the total someone enters for each one on Sundays. Only a
-- name, an icon and totals: never a card number, an expiry date or a bank login.
create table public.cards (
  id uuid primary key,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  logo text not null default '' check (char_length(logo) <= 200000),
  ask_sunday boolean not null default true,
  -- The day it was added on the phone. Its first month has only part of a plan.
  added_on date not null default current_date,
  created_at timestamptz not null default now(),
  edited_at timestamptz not null default now(),
  -- Lets other tables insist on a card of the same person.
  unique (user_id, id)
);

-- One row per card and day, so a second total on the same day replaces the first.
create table public.card_checks (
  card_id uuid not null,
  checked_on date not null,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  amount_minor bigint not null check (amount_minor >= 0),
  edited_at timestamptz not null default now(),
  primary key (card_id, checked_on),
  constraint card_checks_card_fkey foreign key (user_id, card_id)
    references public.cards (user_id, id) on delete cascade
);

create index card_checks_user_id_card_id_idx
  on public.card_checks (user_id, card_id);

-- Older versions of the app don't know this column. They never send it, so an
-- edit from one of them leaves it as it is.
alter table public.subscriptions
  add column card_id uuid,
  add constraint subscriptions_card_fkey foreign key (user_id, card_id)
    references public.cards (user_id, id) on delete set null (card_id);

create index subscriptions_user_id_card_id_idx
  on public.subscriptions (user_id, card_id);

create trigger keep_newest_edit
  before insert or update on public.cards
  for each row execute function public.keep_newest_edit();
create trigger keep_newest_edit
  before insert or update on public.card_checks
  for each row execute function public.keep_newest_edit();

alter table public.cards enable row level security;
alter table public.card_checks enable row level security;

revoke all on public.cards, public.card_checks from anon;
grant select, insert, update, delete
  on public.cards, public.card_checks to authenticated;

create policy "Read own" on public.cards
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Add own" on public.cards
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Change own" on public.cards
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Delete own" on public.cards
  for delete to authenticated using ((select auth.uid()) = user_id);

create policy "Read own" on public.card_checks
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Add own" on public.card_checks
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Change own" on public.card_checks
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Delete own" on public.card_checks
  for delete to authenticated using ((select auth.uid()) = user_id);
