import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.8";
import { generateBoard, type LevelTemplate } from "./_shared/generator.ts";

interface GenerateRequest {
  level_number?: number;
  count?: number;
}

const jsonHeaders = { "Content-Type": "application/json" };

function positiveSeed(): bigint {
  const values = new BigUint64Array(1);
  crypto.getRandomValues(values);
  return values[0] & ((1n << 63n) - 1n);
}

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { ...jsonHeaders, Allow: "POST" },
    });
  }

  const expectedSecret = Deno.env.get("SHELF_SORT_GENERATOR_SECRET");
  if (!expectedSecret || request.headers.get("x-generator-secret") !== expectedSecret) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: jsonHeaders,
    });
  }

  const supabaseURL = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseURL || !serviceRoleKey) {
    return new Response(JSON.stringify({ error: "Supabase environment is incomplete" }), {
      status: 500,
      headers: jsonHeaders,
    });
  }

  let input: GenerateRequest = {};
  try {
    input = await request.json();
  } catch {
    // An empty body refills every active level to its configured pool size.
  }

  const requestedCount = input.count === undefined
    ? undefined
    : Math.min(Math.max(Math.trunc(input.count), 1), 100);
  const client = createClient(supabaseURL, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let templateQuery = client
    .from("shelf_sort_level_templates")
    .select("level_number,rows,columns,item_types,sets_per_type,empty_slots,max_depth,time_limit,desired_pool_size")
    .eq("is_active", true)
    .order("level_number");
  if (input.level_number !== undefined) {
    templateQuery = templateQuery.eq("level_number", input.level_number);
  }

  const { data: templates, error: templateError } = await templateQuery;
  if (templateError) {
    return new Response(JSON.stringify({ error: templateError.message }), {
      status: 500,
      headers: jsonHeaders,
    });
  }
  if (!templates?.length) {
    return new Response(JSON.stringify({ error: "No matching active level template" }), {
      status: 404,
      headers: jsonHeaders,
    });
  }

  const summary: Array<{ level_number: number; generated: number; total: number }> = [];
  for (const template of templates as Array<LevelTemplate & { desired_pool_size: number }>) {
    const { count: currentCount, error: countError } = await client
      .from("shelf_sort_boards")
      .select("id", { count: "exact", head: true })
      .eq("level_number", template.level_number)
      .eq("is_active", true);
    if (countError) throw countError;

    const targetCount = requestedCount === undefined
      ? template.desired_pool_size
      : (currentCount ?? 0) + requestedCount;
    const boards = [];
    for (let index = currentCount ?? 0; index < targetCount; index += 1) {
      const generated = generateBoard(template, positiveSeed());
      boards.push({
        level_number: template.level_number,
        seed: generated.seed.toString(),
        board: generated.board,
        solution_length: generated.solutionLength,
        generator_version: 1,
      });
    }

    if (boards.length > 0) {
      const { error: insertError } = await client.from("shelf_sort_boards").insert(boards);
      if (insertError) throw insertError;
    }
    summary.push({
      level_number: template.level_number,
      generated: boards.length,
      total: (currentCount ?? 0) + boards.length,
    });
  }

  return new Response(JSON.stringify({ levels: summary }), {
    status: 200,
    headers: jsonHeaders,
  });
});
