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

-- Keep the existing RPC signature backward-compatible. The iOS response model
-- decodes difficulty and shelf_layouts as optional, while campaign presentation
-- comes from the bundled schema-v2 catalog. A future versioned RPC can add
-- presentation fields without dropping the production function.
