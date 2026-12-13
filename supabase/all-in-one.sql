-- Fufu Hero: everything in one go. Safe to run more than once.
create table if not exists public.scores (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 1 and 16),
  score integer not null check (score between 1 and 200000),
  eaten integer not null default 0 check (eaten between 0 and 5000),
  avatar text check (char_length(avatar) <= 20),
  avatar_name text check (char_length(avatar_name) <= 20),
  at bigint not null,
  created_at timestamptz not null default now()
);
create table if not exists public.plays (
  id bigint generated always as identity primary key,
  player text, name text, avatar text, avatar_name text,
  score integer, eaten integer, best_combo integer, round smallint, secs integer,
  ended_by text, hat text, device text, browser text, os text, model text, tz text,
  country text, lang text, screen text, ref text, perk text, killer text, hits smallint,
  at bigint not null,
  created_at timestamptz not null default now()
);
create table if not exists public.events (
  id bigint generated always as identity primary key,
  player text, kind text not null, ref text, device text, country text,
  at bigint not null,
  created_at timestamptz not null default now()
);
create index if not exists scores_score_idx on public.scores (score desc);
create index if not exists scores_at_idx on public.scores (at desc);
create index if not exists plays_at_idx on public.plays (at desc);
create index if not exists events_at_idx on public.events (at desc);
alter table public.scores enable row level security;
alter table public.plays enable row level security;
alter table public.events enable row level security;
drop policy if exists "read scores" on public.scores;
drop policy if exists "add scores" on public.scores;
drop policy if exists "read plays" on public.plays;
drop policy if exists "add plays" on public.plays;
drop policy if exists "read events" on public.events;
drop policy if exists "add events" on public.events;
create policy "read scores" on public.scores for select to anon using (true);
create policy "add scores" on public.scores for insert to anon with check (true);
create policy "read plays" on public.plays for select to anon using (true);
create policy "add plays" on public.plays for insert to anon with check (char_length(coalesce(name,'')) <= 16);
create policy "read events" on public.events for select to anon using (true);
create policy "add events" on public.events for insert to anon with check (kind in ('open','start','share'));
grant usage on schema public to anon;
grant select, insert on public.scores, public.plays, public.events to anon;
grant usage, select on all sequences in schema public to anon;
alter table public.plays add column if not exists hits smallint;
-- Fufu Hero: rate limit to keep bots from flooding the leaderboard. Safe to run more than once.
-- Per network (hashed IP, never stored raw): at most 40 rounds / 40 scores in 10 minutes (room for a party on one Wi-Fi).
-- Per device: at most 15 rounds in 10 minutes.
alter table public.scores add column if not exists net text;
alter table public.plays add column if not exists net text;
create index if not exists scores_net_idx on public.scores (net, created_at desc);
create index if not exists plays_net_idx on public.plays (net, created_at desc);
create index if not exists plays_player_idx on public.plays (player, created_at desc);

create or replace function public.fufu_rate_guard() returns trigger
language plpgsql security definer set search_path = public as $$
declare h json; ip text; n int;
begin
  begin h := nullif(current_setting('request.headers', true), '')::json; exception when others then h := null; end;
  ip := coalesce(h->>'cf-connecting-ip', nullif(trim(split_part(coalesce(h->>'x-forwarded-for',''), ',', 1)), ''));
  if ip is null then return new; end if;  -- not from the website (e.g. SQL editor)
  new.net := md5('fufu-hero:' || ip);
  if tg_table_name = 'plays' then
    select count(*) into n from public.plays where net = new.net and created_at > now() - interval '10 minutes';
    if n >= 40 then raise exception 'rate limit' using errcode = 'P0001'; end if;
    if new.player is not null then
      select count(*) into n from public.plays where player = new.player and created_at > now() - interval '10 minutes';
      if n >= 15 then raise exception 'rate limit' using errcode = 'P0001'; end if;
    end if;
  else
    select count(*) into n from public.scores where net = new.net and created_at > now() - interval '10 minutes';
    if n >= 40 then raise exception 'rate limit' using errcode = 'P0001'; end if;
  end if;
  return new;
end $$;

drop trigger if exists fufu_rate_scores on public.scores;
create trigger fufu_rate_scores before insert on public.scores for each row execute function public.fufu_rate_guard();
drop trigger if exists fufu_rate_plays on public.plays;
create trigger fufu_rate_plays before insert on public.plays for each row execute function public.fufu_rate_guard();
