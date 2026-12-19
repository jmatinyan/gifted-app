-- One row each time someone prints gift ideas, so the gift-picks function can
-- cap how many receipts one person prints per day. Only that function reads or
-- writes it, with the secret key, so the app itself gets no access.
create table if not exists public.gift_requests (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

create index if not exists gift_requests_user_time on public.gift_requests (user_id, created_at desc);

alter table public.gift_requests enable row level security;
