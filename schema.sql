-- GymDashboard - schema iniziale v1.0
-- Eseguire una sola volta nel Supabase SQL Editor del progetto corretto.
-- Non inserire mai service_role o password nel frontend.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Utente',
  birth_date date,
  biological_sex text check (biological_sex in ('male','female','other','prefer_not_to_say')),
  height_cm numeric(5,2) check (height_cm is null or height_cm between 50 and 250),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.user_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null default 'user' check (role in ('user','admin')),
  created_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$ select exists(select 1 from public.user_roles where user_id = auth.uid() and role = 'admin'); $$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id, display_name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'display_name',''), split_part(coalesce(new.email,'utente'), '@', 1)))
  on conflict (id) do nothing;
  insert into public.user_roles(user_id, role) values (new.id, 'user') on conflict (user_id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();

create table if not exists public.muscle_groups (
  id uuid primary key default gen_random_uuid(), name text not null unique, body_region text not null check (body_region in ('upper','core','lower')), sort_order int not null default 0
);
create table if not exists public.equipment (
  id uuid primary key default gen_random_uuid(), name text not null unique, description text
);
create table if not exists public.exercises (
  id uuid primary key default gen_random_uuid(), name text not null unique, description text,
  difficulty text check (difficulty in ('beginner','intermediate','advanced')),
  movement_type text, equipment_id uuid references public.equipment(id) on delete set null,
  image_url text, video_url text, created_at timestamptz not null default now()
);
create table if not exists public.exercise_muscles (
  exercise_id uuid references public.exercises(id) on delete cascade,
  muscle_group_id uuid references public.muscle_groups(id) on delete cascade,
  is_primary boolean not null default false,
  primary key(exercise_id,muscle_group_id)
);

create table if not exists public.workout_programs (
  id uuid primary key default gen_random_uuid(), owner_id uuid not null references auth.users(id) on delete cascade,
  name text not null, description text, status text not null default 'active' check(status in ('active','paused','archived')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.program_days (
  id uuid primary key default gen_random_uuid(), program_id uuid not null references public.workout_programs(id) on delete cascade,
  weekday smallint not null check(weekday between 1 and 7), title text, sort_order int not null default 0
);
create table if not exists public.program_exercises (
  id uuid primary key default gen_random_uuid(), program_day_id uuid not null references public.program_days(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id), sort_order int not null default 0,
  planned_sets int check(planned_sets between 1 and 30), planned_reps int check(planned_reps between 1 and 100),
  planned_load_kg numeric(7,2) check(planned_load_kg is null or planned_load_kg >= 0), rest_seconds int check(rest_seconds is null or rest_seconds between 0 and 3600)
);
create table if not exists public.workout_sessions (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  program_id uuid references public.workout_programs(id) on delete set null,
  status text not null default 'active' check(status in ('active','completed','cancelled')),
  started_at timestamptz not null default now(), ended_at timestamptz, notes text,
  created_at timestamptz not null default now()
);
create table if not exists public.workout_exercises (
  id uuid primary key default gen_random_uuid(), session_id uuid not null references public.workout_sessions(id) on delete cascade,
  exercise_id uuid not null references public.exercises(id), sort_order int not null default 0
);
create table if not exists public.workout_sets (
  id uuid primary key default gen_random_uuid(), workout_exercise_id uuid not null references public.workout_exercises(id) on delete cascade,
  set_number int not null check(set_number > 0), reps int not null check(reps between 0 and 500),
  load_kg numeric(7,2) not null default 0 check(load_kg >= 0), completed boolean not null default true,
  created_at timestamptz not null default now(), unique(workout_exercise_id,set_number)
);
create table if not exists public.workout_evaluations (
  session_id uuid primary key references public.workout_sessions(id) on delete cascade,
  difficulty smallint check(difficulty between 1 and 10), fatigue smallint check(fatigue between 1 and 10),
  satisfaction smallint check(satisfaction between 1 and 10), energy smallint check(energy between 1 and 10),
  completed_all boolean, comment text, created_at timestamptz not null default now()
);
create table if not exists public.body_measurements (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  measured_on date not null default current_date, weight_kg numeric(6,2) check(weight_kg is null or weight_kg between 20 and 500),
  height_cm numeric(5,2) check(height_cm is null or height_cm between 50 and 250), created_at timestamptz not null default now()
);
create table if not exists public.goals (
  id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users(id) on delete cascade,
  title text not null, target_value numeric, current_value numeric, unit text, due_date date,
  completed_at timestamptz, created_at timestamptz not null default now()
);
create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(), title text not null, body text not null,
  active boolean not null default true, starts_at timestamptz not null default now(), ends_at timestamptz,
  created_by uuid references auth.users(id) on delete set null, created_at timestamptz not null default now()
);

-- RLS: ogni utente vede/modifica i propri dati; il ruolo admin ha accesso gestionale.
alter table public.profiles enable row level security;
alter table public.user_roles enable row level security;
alter table public.muscle_groups enable row level security;
alter table public.equipment enable row level security;
alter table public.exercises enable row level security;
alter table public.exercise_muscles enable row level security;
alter table public.workout_programs enable row level security;
alter table public.program_days enable row level security;
alter table public.program_exercises enable row level security;
alter table public.workout_sessions enable row level security;
alter table public.workout_exercises enable row level security;
alter table public.workout_sets enable row level security;
alter table public.workout_evaluations enable row level security;
alter table public.body_measurements enable row level security;
alter table public.goals enable row level security;
alter table public.announcements enable row level security;

-- Profili e ruoli
create policy "profiles_select_self_admin" on public.profiles for select to authenticated using (id=auth.uid() or public.is_admin());
create policy "profiles_update_self_admin" on public.profiles for update to authenticated using (id=auth.uid() or public.is_admin()) with check (id=auth.uid() or public.is_admin());
create policy "roles_select_self_admin" on public.user_roles for select to authenticated using (user_id=auth.uid() or public.is_admin());

-- Catalogo condiviso
create policy "catalog_read_auth" on public.muscle_groups for select to authenticated using (true);
create policy "equipment_read_auth" on public.equipment for select to authenticated using (true);
create policy "exercises_read_auth" on public.exercises for select to authenticated using (true);
create policy "exercise_muscles_read_auth" on public.exercise_muscles for select to authenticated using (true);
create policy "catalog_admin_all" on public.muscle_groups for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "equipment_admin_all" on public.equipment for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "exercises_admin_all" on public.exercises for all to authenticated using (public.is_admin()) with check (public.is_admin());
create policy "exercise_muscles_admin_all" on public.exercise_muscles for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Programmi: proprietario o amministratore
create policy "programs_owner_admin" on public.workout_programs for all to authenticated using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
create policy "program_days_owner_admin" on public.program_days for all to authenticated using (exists(select 1 from public.workout_programs p where p.id=program_id and (p.owner_id=auth.uid() or public.is_admin()))) with check (exists(select 1 from public.workout_programs p where p.id=program_id and (p.owner_id=auth.uid() or public.is_admin())));
create policy "program_exercises_owner_admin" on public.program_exercises for all to authenticated using (exists(select 1 from public.program_days d join public.workout_programs p on p.id=d.program_id where d.id=program_day_id and (p.owner_id=auth.uid() or public.is_admin()))) with check (exists(select 1 from public.program_days d join public.workout_programs p on p.id=d.program_id where d.id=program_day_id and (p.owner_id=auth.uid() or public.is_admin())));

-- Allenamenti e tabelle figlie: controllo proprietario tramite sessione
create policy "sessions_owner_admin" on public.workout_sessions for all to authenticated using (user_id=auth.uid() or public.is_admin()) with check (user_id=auth.uid() or public.is_admin());
create policy "workout_exercises_owner_admin" on public.workout_exercises for all to authenticated using (exists(select 1 from public.workout_sessions s where s.id=session_id and (s.user_id=auth.uid() or public.is_admin()))) with check (exists(select 1 from public.workout_sessions s where s.id=session_id and (s.user_id=auth.uid() or public.is_admin())));
create policy "workout_sets_owner_admin" on public.workout_sets for all to authenticated using (exists(select 1 from public.workout_exercises e join public.workout_sessions s on s.id=e.session_id where e.id=workout_exercise_id and (s.user_id=auth.uid() or public.is_admin()))) with check (exists(select 1 from public.workout_exercises e join public.workout_sessions s on s.id=e.session_id where e.id=workout_exercise_id and (s.user_id=auth.uid() or public.is_admin())));
create policy "evaluations_owner_admin" on public.workout_evaluations for all to authenticated using (exists(select 1 from public.workout_sessions s where s.id=session_id and (s.user_id=auth.uid() or public.is_admin()))) with check (exists(select 1 from public.workout_sessions s where s.id=session_id and (s.user_id=auth.uid() or public.is_admin())));
create policy "measurements_owner_admin" on public.body_measurements for all to authenticated using (user_id=auth.uid() or public.is_admin()) with check (user_id=auth.uid() or public.is_admin());
create policy "goals_owner_admin" on public.goals for all to authenticated using (user_id=auth.uid() or public.is_admin()) with check (user_id=auth.uid() or public.is_admin());
create policy "announcements_read_auth" on public.announcements for select to authenticated using (active=true and starts_at<=now() and (ends_at is null or ends_at>now()));
create policy "announcements_admin_all" on public.announcements for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- Permessi minimi per il client autenticato
grant usage on schema public to authenticated;
grant select, update on public.profiles to authenticated;
grant select on public.user_roles to authenticated;
grant select on public.muscle_groups, public.equipment, public.exercises, public.exercise_muscles to authenticated;
grant insert, select, update, delete on public.workout_programs, public.program_days, public.program_exercises,
  public.workout_sessions, public.workout_exercises, public.workout_sets, public.workout_evaluations,
  public.body_measurements, public.goals to authenticated;
grant select on public.announcements to authenticated;
grant insert, update, delete on public.muscle_groups, public.equipment, public.exercises, public.exercise_muscles, public.announcements to authenticated;

-- Dopo aver creato il tuo utente in Authentication > Users, promuovilo admin con:
-- update public.user_roles set role='admin' where user_id='UUID_DELL_UTENTE';
