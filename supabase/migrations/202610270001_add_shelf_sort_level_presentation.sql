alter table public.shelf_sort_level_templates
add column if not exists difficulty text not null default 'easy'
    check (difficulty in ('easy', 'hard', 'superHard'));

update public.shelf_sort_level_templates
set difficulty = case
    when level_number between 1 and 3 then 'easy'
    when level_number between 4 and 6 then 'hard'
    else 'superHard'
end,
updated_at = now()
where level_number between 1 and 8;

create or replace function public.get_shelf_sort_board(requested_level integer)
returns table (
    id uuid,
    level_number integer,
    seed bigint,
    board jsonb,
    solution_length integer,
    generator_version integer,
    time_limit double precision,
    difficulty text,
    shelf_layouts jsonb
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
        templates.time_limit,
        templates.difficulty,
        null::jsonb as shelf_layouts
    from public.shelf_sort_boards as boards
    join public.shelf_sort_level_templates as templates
      on templates.level_number = boards.level_number
    where boards.level_number = requested_level
      and boards.is_active
      and templates.is_active
    order by random()
    limit 1;
$$;

revoke all on function public.get_shelf_sort_board(integer) from public;
grant execute on function public.get_shelf_sort_board(integer) to anon, authenticated;
alter function public.get_shelf_sort_board(integer) owner to postgres;
