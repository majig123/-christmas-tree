-- 马老师生活助手：两人实时聊天升级
-- 在 Supabase SQL Editor 中整段运行一次

alter table public.care_items
  drop constraint if exists care_items_item_type_check;

alter table public.care_items
  add constraint care_items_item_type_check check (item_type in (
    'anniversary', 'equipment', 'mention', 'food', 'place',
    'surprise', 'reminder', 'mood', 'water', 'preference', 'grudge'
  ));

create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.care_rooms(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade default auth.uid(),
  message text not null check (char_length(btrim(message)) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index if not exists chat_messages_room_created_idx
  on public.chat_messages(room_id, created_at);

alter table public.chat_messages enable row level security;

drop policy if exists "room members can read chat" on public.chat_messages;
create policy "room members can read chat"
on public.chat_messages for select to authenticated
using (public.is_care_room_member(room_id));

drop policy if exists "room members can send chat" on public.chat_messages;
create policy "room members can send chat"
on public.chat_messages for insert to authenticated
with check (
  public.is_care_room_member(room_id)
  and sender_id = auth.uid()
);

drop policy if exists "senders can delete own chat" on public.chat_messages;
create policy "senders can delete own chat"
on public.chat_messages for delete to authenticated
using (
  public.is_care_room_member(room_id)
  and sender_id = auth.uid()
);

revoke all on public.chat_messages from anon;
grant select, insert, delete on public.chat_messages to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'chat_messages'
  ) then
    alter publication supabase_realtime add table public.chat_messages;
  end if;
end $$;
