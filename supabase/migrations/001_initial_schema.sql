-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- Exercises table
create table public.exercises (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  name text not null,
  split_category text not null check (split_category in ('Push', 'Pull', 'Legs', 'Upper', 'Lower', 'Full Body', 'Arms', 'Core', 'Cardio', 'Other')),
  image_url text,
  current_pr_weight numeric,
  current_pr_reps integer,
  created_at timestamptz default now(),
  updated_at timestamptz default now(),
  unique(user_id, name)
);

-- Workout logs (one per exercise per session)
create table public.logs (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  exercise_id uuid references public.exercises(id) on delete cascade not null,
  workout_date date default current_date not null,
  notes text,
  created_at timestamptz default now()
);

-- Individual sets within a log
create table public.sets (
  id uuid default uuid_generate_v4() primary key,
  log_id uuid references public.logs(id) on delete cascade not null,
  weight numeric not null,
  reps integer not null,
  order_index integer not null,
  is_pr boolean default false,
  created_at timestamptz default now()
);

-- Row Level Security
alter table public.exercises enable row level security;
alter table public.logs enable row level security;
alter table public.sets enable row level security;

-- RLS Policies: Users can only access their own data
create policy "Users can CRUD own exercises" on public.exercises
  for all using (auth.uid() = user_id);

create policy "Users can CRUD own logs" on public.logs
  for all using (auth.uid() = user_id);

create policy "Users can CRUD own sets" on public.sets
  for all using (
    log_id in (select id from public.logs where user_id = auth.uid())
  );

-- Indexes for performance
create index idx_exercises_user_split on public.exercises(user_id, split_category);
create index idx_exercises_name_search on public.exercises using gin(to_tsvector('english', name));
create index idx_logs_exercise_date on public.logs(exercise_id, workout_date desc);
create index idx_sets_log on public.sets(log_id, order_index);

-- Storage bucket for exercise images
insert into storage.buckets (id, name, public) values ('exercise-images', 'exercise-images', true);

create policy "Users can upload own images" on storage.objects
  for insert with check (bucket_id = 'exercise-images' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "Public read access" on storage.objects
  for select using (bucket_id = 'exercise-images');

create policy "Users can delete own images" on storage.objects
  for delete using (bucket_id = 'exercise-images' and auth.uid()::text = (storage.foldername(name))[1]);
