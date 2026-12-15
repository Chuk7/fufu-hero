-- Gbas Gbos Boxing: fight log for the bot dashboard. Run once in Supabase > SQL Editor > New query > Run. Safe to run more than once.
create table if not exists public.fights (
  id bigint generated always as identity primary key,
  at bigint not null,
  mode text check (mode in ('cpu','online')),
  room text check (char_length(room) <= 8),
  p1 text check (char_length(p1) <= 16), p2 text check (char_length(p2) <= 16),
  b1 text check (char_length(b1) <= 12), b2 text check (char_length(b2) <= 12),
  winner smallint check (winner between -1 and 1),
  how text check (char_length(how) <= 10),
  rounds smallint, ping integer,
  flags1 text check (char_length(flags1) <= 120), flags2 text check (char_length(flags2) <= 120),
  device text check (char_length(device) <= 12),
  player text check (char_length(player) <= 20),
  net text,
  created_at timestamptz not null default now()
);
-- player ids for the ranked leaderboard (added in v2)
alter table public.fights add column if not exists pid1 text check (char_length(pid1) <= 20);
alter table public.fights add column if not exists pid2 text check (char_length(pid2) <= 20);
create index if not exists fights_at_idx on public.fights (at desc);
create index if not exists fights_net_idx on public.fights (net, created_at desc);
alter table public.fights enable row level security;
drop policy if exists "read fights" on public.fights;
drop policy if exists "add fights" on public.fights;
create policy "read fights" on public.fights for select to anon using (true);
create policy "add fights" on public.fights for insert to anon with check (true);
grant select, insert on public.fights to anon;
grant usage, select on all sequences in schema public to anon;

-- Rate limit: at most 30 fights per network and 20 per device in 10 minutes (stops log flooding).
create or replace function public.gbas_rate_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare h json; ip text; n int;
begin
  begin h := nullif(current_setting('request.headers', true), '')::json; exception when others then h := null; end;
  ip := coalesce(h->>'cf-connecting-ip', nullif(trim(split_part(coalesce(h->>'x-forwarded-for',''), ',', 1)), ''));
  if ip is null then return new; end if;
  new.net := md5('gbas:' || ip);
  select count(*) into n from public.fights where net = new.net and created_at > now() - interval '10 minutes';
  if n >= 30 then raise exception 'rate limit' using errcode = 'P0001'; end if;
  if new.player is not null then
    select count(*) into n from public.fights where player = new.player and created_at > now() - interval '10 minutes';
    if n >= 20 then raise exception 'rate limit' using errcode = 'P0001'; end if;
  end if;
  return new;
end $$;
drop trigger if exists gbas_rate on public.fights;
create trigger gbas_rate before insert on public.fights for each row execute function public.gbas_rate_guard();
