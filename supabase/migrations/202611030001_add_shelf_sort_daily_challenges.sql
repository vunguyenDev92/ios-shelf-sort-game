create table public.shelf_sort_daily_challenges (
    id uuid primary key default gen_random_uuid(),
    challenge_date date not null unique,
    board_id uuid not null references public.shelf_sort_boards(id) on delete restrict,
    title text,
    time_limit_override double precision check (time_limit_override > 0),
    difficulty_override text check (difficulty_override in ('easy', 'hard', 'superHard')),
    three_stars_time_ratio double precision not null default 0.5
        check (three_stars_time_ratio between 0 and 1),
    two_stars_time_ratio double precision not null default 0.25
        check (two_stars_time_ratio between 0 and 1),
    three_stars_maximum_moves integer check (three_stars_maximum_moves > 0),
    two_stars_maximum_moves integer check (two_stars_maximum_moves > 0),
    is_published boolean not null default false,
    published_at timestamp with time zone,
    created_at timestamp with time zone not null default now(),
    updated_at timestamp with time zone not null default now(),
    constraint shelf_sort_daily_challenges_thresholds_valid
        check (
            three_stars_time_ratio >= two_stars_time_ratio
            and (
                three_stars_maximum_moves is null
                or two_stars_maximum_moves is null
                or three_stars_maximum_moves <= two_stars_maximum_moves
            )
        ),
    constraint shelf_sort_daily_challenges_publication_valid
        check (is_published = (published_at is not null))
);

create index shelf_sort_daily_challenges_published_date_index
    on public.shelf_sort_daily_challenges (challenge_date)
    where is_published;

create index shelf_sort_daily_challenges_board_index
    on public.shelf_sort_daily_challenges (board_id);

alter table public.shelf_sort_daily_challenges enable row level security;

create policy "Service role manages Shelf Sort daily challenges"
on public.shelf_sort_daily_challenges
for all
to service_role
using (true)
with check (true);

create or replace function public.get_current_shelf_sort_daily_challenge()
returns table (
    id uuid,
    challenge_date date,
    title text,
    board_id uuid,
    level_number integer,
    seed bigint,
    board jsonb,
    solution_length integer,
    generator_version integer,
    time_limit double precision,
    difficulty text,
    shelf_layouts jsonb,
    three_stars_time_ratio double precision,
    two_stars_time_ratio double precision,
    three_stars_maximum_moves integer,
    two_stars_maximum_moves integer
)
language sql
stable
security definer
set search_path = ''
as $$
    select
        challenges.id,
        challenges.challenge_date,
        challenges.title,
        boards.id as board_id,
        boards.level_number,
        boards.seed,
        boards.board,
        boards.solution_length,
        boards.generator_version,
        coalesce(challenges.time_limit_override, templates.time_limit),
        coalesce(challenges.difficulty_override, templates.difficulty),
        null::jsonb as shelf_layouts,
        challenges.three_stars_time_ratio,
        challenges.two_stars_time_ratio,
        challenges.three_stars_maximum_moves,
        challenges.two_stars_maximum_moves
    from public.shelf_sort_daily_challenges as challenges
    join public.shelf_sort_boards as boards
      on boards.id = challenges.board_id
    join public.shelf_sort_level_templates as templates
      on templates.level_number = boards.level_number
    where challenges.challenge_date = (statement_timestamp() at time zone 'UTC')::date
      and challenges.is_published
      and challenges.published_at <= statement_timestamp()
      and boards.is_active
      and templates.is_active
    limit 1;
$$;

revoke all on public.shelf_sort_daily_challenges from public, anon, authenticated;
grant select, insert, update, delete on public.shelf_sort_daily_challenges to service_role;

revoke all on function public.get_current_shelf_sort_daily_challenge() from public;
grant execute on function public.get_current_shelf_sort_daily_challenge() to anon, authenticated;
alter function public.get_current_shelf_sort_daily_challenge() owner to postgres;
