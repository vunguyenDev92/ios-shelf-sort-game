update public.shelf_sort_level_templates
set
    sets_per_type = 3,
    empty_slots = 18,
    updated_at = now()
where level_number = 12;

update public.shelf_sort_boards
set is_active = false
where level_number in (11, 12);
