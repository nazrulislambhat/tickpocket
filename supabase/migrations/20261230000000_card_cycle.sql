-- Optional statement close day and bill due day per card (1..31).
-- Older app versions never send these columns, so updates leave them as-is.
alter table public.cards
  add column statement_day integer
    check (statement_day is null or statement_day between 1 and 31),
  add column due_day integer
    check (due_day is null or due_day between 1 and 31);
