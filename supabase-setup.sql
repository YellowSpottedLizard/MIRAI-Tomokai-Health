-- =====================================================================
-- Live mode database for the demo (Supabase / Postgres)
-- Paste this whole file into Supabase: SQL Editor -> New query -> Run.
-- Before running, change the PIN on the last line.
--
-- Design: the browser never reads or writes the tables directly.
-- Row level security is on with no policies, so the public key can only
-- call the functions below. Presenter functions require the PIN.
-- Stored per person: first name, language, and the 10 demo answers.
-- =====================================================================

create table if not exists public.demo_settings (
  id int primary key default 1 check (id = 1),
  pin_hash text not null
);

create table if not exists public.demo_sessions (
  code text primary key,
  status text not null default 'open' check (status in ('open', 'grouped')),
  groups jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.demo_participants (
  id uuid primary key default gen_random_uuid(),
  session text not null references public.demo_sessions(code) on delete cascade,
  name text not null,
  lang text not null default 'en',
  profile jsonb not null,
  created_at timestamptz not null default now()
);
create index if not exists demo_participants_session_idx on public.demo_participants(session, created_at);

alter table public.demo_settings enable row level security;
alter table public.demo_sessions enable row level security;
alter table public.demo_participants enable row level security;
revoke all on public.demo_settings, public.demo_sessions, public.demo_participants from anon, authenticated;

-- PIN check (not callable from the browser)
create or replace function public.demo_check_pin(p_pin text)
returns boolean language sql stable security definer set search_path = public, extensions as $$
  select exists (select 1 from public.demo_settings where pin_hash = extensions.crypt(p_pin, pin_hash));
$$;
revoke execute on function public.demo_check_pin(text) from public, anon, authenticated;

-- Participant: which session is open now?
create or replace function public.demo_latest()
returns text language sql stable security definer set search_path = public as $$
  select code from public.demo_sessions where status = 'open' order by created_at desc limit 1;
$$;

-- Participant: join a session, returns your id
create or replace function public.demo_join(p_session text, p_name text, p_lang text, p_profile jsonb)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_count int;
begin
  if not exists (select 1 from public.demo_sessions where code = upper(p_session) and status = 'open') then
    raise exception 'session_closed';
  end if;
  select count(*) into v_count from public.demo_participants where session = upper(p_session);
  if v_count >= 500 then raise exception 'session_full'; end if;
  if jsonb_typeof(p_profile) <> 'object' or length(p_profile::text) > 4000 then raise exception 'bad_profile'; end if;
  insert into public.demo_participants(session, name, lang, profile)
  values (upper(p_session), coalesce(nullif(left(btrim(p_name), 20), ''), 'Guest'), left(coalesce(p_lang, 'en'), 2), p_profile)
  returning id into v_id;
  return v_id;
end $$;

-- Participant: status, number joined, and the groups once they are formed
create or replace function public.demo_status(p_session text)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'status', s.status,
    'count', (select count(*) from public.demo_participants p where p.session = s.code),
    'groups', case when s.status = 'grouped' then s.groups else null end)
  from public.demo_sessions s where s.code = upper(p_session);
$$;

-- Presenter: open (or reopen) a session
create or replace function public.demo_presenter_open(p_session text, p_pin text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.demo_check_pin(p_pin) then raise exception 'bad_pin'; end if;
  insert into public.demo_sessions(code) values (upper(p_session))
  on conflict (code) do nothing;
end $$;

-- Presenter: everyone who has joined, with their answers
create or replace function public.demo_presenter_list(p_session text, p_pin text)
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.demo_check_pin(p_pin) then raise exception 'bad_pin'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', id, 'name', name, 'lang', lang, 'profile', profile) order by created_at)
                   from public.demo_participants where session = upper(p_session)), '[]'::jsonb);
end $$;

-- Presenter: publish the groups (or pass null to go back to joining)
create or replace function public.demo_presenter_set_groups(p_session text, p_pin text, p_groups jsonb)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.demo_check_pin(p_pin) then raise exception 'bad_pin'; end if;
  update public.demo_sessions
     set groups = p_groups, status = case when p_groups is null then 'open' else 'grouped' end
   where code = upper(p_session);
end $$;

-- Presenter: delete every name and answer (run after the event)
create or replace function public.demo_presenter_wipe(p_pin text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.demo_check_pin(p_pin) then raise exception 'bad_pin'; end if;
  delete from public.demo_participants where true;
  delete from public.demo_sessions where true;
end $$;

revoke execute on function public.demo_latest(), public.demo_join(text, text, text, jsonb), public.demo_status(text),
  public.demo_presenter_open(text, text), public.demo_presenter_list(text, text),
  public.demo_presenter_set_groups(text, text, jsonb), public.demo_presenter_wipe(text) from public;
grant execute on function public.demo_latest(), public.demo_join(text, text, text, jsonb), public.demo_status(text),
  public.demo_presenter_open(text, text), public.demo_presenter_list(text, text),
  public.demo_presenter_set_groups(text, text, jsonb), public.demo_presenter_wipe(text) to anon, authenticated;

-- >>> Choose your presenter PIN here (at least 6 characters), then run. <<<
insert into public.demo_settings(id, pin_hash) values (1, extensions.crypt('CHANGE-THIS-PIN', extensions.gen_salt('bf')))
on conflict (id) do update set pin_hash = excluded.pin_hash;
