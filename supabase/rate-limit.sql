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
