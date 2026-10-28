insert into public.shelf_sort_level_templates (
    level_number,
    rows,
    columns,
    item_types,
    sets_per_type,
    empty_slots,
    max_depth,
    time_limit,
    desired_pool_size,
    difficulty
)
values
    (9, 4, 9, array['apple', 'milk', 'bread', 'cheese', 'fish'], 2, 18, 3, 260, 20, 'hard'),
    (10, 4, 9, array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot'], 2, 18, 3, 285, 20, 'superHard'),
    (11, 4, 9, array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot', 'egg'], 2, 15, 3, 310, 20, 'superHard'),
    (12, 5, 9, array['apple', 'milk', 'bread', 'cheese', 'fish', 'carrot', 'egg'], 2, 24, 3, 360, 20, 'superHard')
on conflict (level_number) do update set
    rows = excluded.rows,
    columns = excluded.columns,
    item_types = excluded.item_types,
    sets_per_type = excluded.sets_per_type,
    empty_slots = excluded.empty_slots,
    max_depth = excluded.max_depth,
    time_limit = excluded.time_limit,
    desired_pool_size = excluded.desired_pool_size,
    difficulty = excluded.difficulty,
    is_active = true,
    updated_at = now();

update public.shelf_sort_boards
set is_active = false
where level_number between 9 and 12;
