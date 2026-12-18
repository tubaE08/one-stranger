-- Signal: anonymous stranger chat
-- Run this once in your Supabase project's SQL editor (Database > SQL Editor).

create extension if not exists pgcrypto;

-- People waiting to be matched
create table if not exists waiting_queue (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now()
);

-- A room pairs exactly two people
create table if not exists rooms (
  id uuid primary key default gen_random_uuid(),
  user_a uuid not null,
  user_b uuid not null,
  ended boolean not null default false,
  created_at timestamptz not null default now()
);

-- Messages inside a room
create table if not exists messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references rooms(id) on delete cascade,
  sender uuid not null,
  content text not null,
  created_at timestamptz not null default now()
);

-- Reports (kept even after a room/messages are cleaned up)
create table if not exists reports (
  id uuid primary key default gen_random_uuid(),
  room_id uuid,
  reporter uuid not null,
  reason text not null,
  transcript jsonb,
  created_at timestamptz not null default now()
);

-- Atomically pair the caller with someone already waiting, or put them in the queue.
-- Returns the room row if matched, or null if now waiting.
create or replace function find_or_create_match(me uuid)
returns rooms
language plpgsql
as $$
declare
  other uuid;
  new_room rooms;
begin
  -- grab one other waiting person, skipping rows others are mid-matching with
  select id into other
  from waiting_queue
  where id <> me
  order by created_at asc
  limit 1
  for update skip locked;

  if other is not null then
    delete from waiting_queue where id = other;
    delete from waiting_queue where id = me;
    insert into rooms (user_a, user_b) values (me, other) returning * into new_room;
    return new_room;
  else
    insert into waiting_queue (id) values (me)
    on conflict (id) do nothing;
    return null;
  end if;
end;
$$;

-- Leaving: pull yourself out of the queue and close any room you're in
create or replace function leave_and_cleanup(me uuid)
returns void
language plpgsql
as $$
begin
  delete from waiting_queue where id = me;
  update rooms set ended = true where (user_a = me or user_b = me) and ended = false;
end;
$$;

-- Row Level Security: this app has no login, so every visitor is the
-- anonymous Supabase role. Keep policies narrow on purpose.
alter table waiting_queue enable row level security;
alter table rooms enable row level security;
alter table messages enable row level security;
alter table reports enable row level security;

create policy "anyone can see the queue size" on waiting_queue for select using (true);
create policy "anyone can join the queue" on waiting_queue for insert with check (true);
create policy "anyone can leave the queue" on waiting_queue for delete using (true);

create policy "anyone can see rooms" on rooms for select using (true);
create policy "anyone can update room status" on rooms for update using (true);

create policy "anyone can read messages" on messages for select using (true);
create policy "anyone can send messages" on messages for insert with check (true);

create policy "anyone can file a report" on reports for insert with check (true);

-- Realtime: turn on change streaming for the tables the client listens to
alter publication supabase_realtime add table rooms;
alter publication supabase_realtime add table messages;
