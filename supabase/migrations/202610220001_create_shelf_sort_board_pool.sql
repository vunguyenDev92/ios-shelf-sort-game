create table public.shelf_sort_level_templates (
    level_number integer primary key check (level_number > 0),
    rows integer not null check (rows > 0),
    columns integer not null check (columns >= 3),
    item_types text[] not null check (cardinality(item_types) > 0),
    sets_per_type integer not null default 1 check (sets_per_type > 0),
    empty_slots integer not null check (empty_slots >= 3),
    max_depth integer not null default 3 check (max_depth between 1 and 3),
    time_limit double precision not null check (time_limit > 0),
    desired_pool_size integer not null default 20 check (desired_pool_size > 0),
    is_active boolean not null default true,
    created_at timestamp with time zone not null default now(),
    updated_at timestamp with time zone not null default now(),
    constraint shelf_sort_level_templates_item_types_valid
        check (item_types <@ array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot', 'egg']::text[]),
    constraint shelf_sort_level_templates_capacity_valid
        check (
            rows * columns > empty_slots
            and cardinality(item_types) * sets_per_type * 3
                between rows * columns - empty_slots
                and (rows * columns - empty_slots) * max_depth
        )
);

create table public.shelf_sort_boards (
    id uuid primary key default gen_random_uuid(),
    level_number integer not null references public.shelf_sort_level_templates(level_number) on delete cascade,
    seed bigint not null,
    board jsonb not null,
    solution_length integer not null check (solution_length >= 0),
    generator_version integer not null default 1 check (generator_version > 0),
    is_active boolean not null default true,
    created_at timestamp with time zone not null default now(),
    unique (level_number, seed, generator_version)
);

create index shelf_sort_boards_level_active_index
    on public.shelf_sort_boards (level_number, is_active);

alter table public.shelf_sort_level_templates enable row level security;
alter table public.shelf_sort_boards enable row level security;

create policy "Players can read active Shelf Sort templates"
on public.shelf_sort_level_templates
for select
to anon, authenticated
using (is_active);

create policy "Players can read active Shelf Sort boards"
on public.shelf_sort_boards
for select
to anon, authenticated
using (is_active);

create or replace function public.get_shelf_sort_board(requested_level integer)
returns table (
    id uuid,
    level_number integer,
    seed bigint,
    board jsonb,
    solution_length integer,
    generator_version integer,
    time_limit double precision
)
language sql
volatile
security definer
set search_path = ''
as $$
    select
        boards.id,
        boards.level_number,
        boards.seed,
        boards.board,
        boards.solution_length,
        boards.generator_version,
        templates.time_limit
    from public.shelf_sort_boards as boards
    join public.shelf_sort_level_templates as templates
      on templates.level_number = boards.level_number
    where boards.level_number = requested_level
      and boards.is_active
      and templates.is_active
    order by random()
    limit 1;
$$;

revoke all on public.shelf_sort_level_templates from anon, authenticated;
revoke all on public.shelf_sort_boards from anon, authenticated;
revoke all on function public.get_shelf_sort_board(integer) from public;
grant execute on function public.get_shelf_sort_board(integer) to anon, authenticated;
alter function public.get_shelf_sort_board(integer) owner to postgres;

insert into public.shelf_sort_level_templates (
    level_number,
    rows,
    columns,
    item_types,
    sets_per_type,
    empty_slots,
    max_depth,
    time_limit
)
values
    (1, 2, 6, array['apple', 'milk', 'bread'], 1, 6, 3, 120),
    (2, 3, 6, array['apple', 'milk'], 1, 14, 3, 150),
    (3, 3, 6, array['apple', 'milk'], 1, 14, 3, 180),
    (4, 3, 6, array['apple', 'milk', 'bread'], 1, 9, 3, 180),
    (5, 3, 6, array['apple', 'milk', 'bread', 'cheese'], 1, 6, 3, 210),
    (6, 4, 6, array['apple', 'milk', 'bread', 'cheese', 'fish'], 1, 9, 3, 240),
    (7, 4, 6, array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot'], 1, 6, 3, 270),
    (8, 4, 6, array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot', 'egg'], 1, 3, 3, 300)
on conflict (level_number) do update set
    rows = excluded.rows,
    columns = excluded.columns,
    item_types = excluded.item_types,
    sets_per_type = excluded.sets_per_type,
    empty_slots = excluded.empty_slots,
    max_depth = excluded.max_depth,
    time_limit = excluded.time_limit,
    updated_at = now();
