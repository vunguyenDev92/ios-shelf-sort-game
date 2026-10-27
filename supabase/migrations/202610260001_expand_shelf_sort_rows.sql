update public.shelf_sort_level_templates
set
    columns = 9,
    empty_slots = case level_number
        when 1 then 15
        when 2 then 23
        when 3 then 23
        when 4 then 18
        when 5 then 15
        when 6 then 21
        when 7 then 18
        when 8 then 15
        else empty_slots + rows * 3
    end,
    updated_at = now()
where level_number between 1 and 8;

update public.shelf_sort_boards
set is_active = false
where level_number between 1 and 8;
