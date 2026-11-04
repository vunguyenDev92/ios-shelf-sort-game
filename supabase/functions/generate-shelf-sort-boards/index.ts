import { createClient } from "https://esm.sh/@supabase/supabase-js@2.49.8";
import { generateBoard, type LevelTemplate } from "./_shared/generator.ts";

interface GenerateRequest {
  mode?: "boards" | "daily_challenges";
  level_number?: number;
  count?: number;
  start_date?: string;
  days?: number;
  publish?: boolean;
}

interface StoredBoard {
  id: string;
  level_number: number;
  seed: number | string;
  solution_length: number;
}

interface DailyChallengeRow {
  challenge_date: string;
  board_id: string;
  three_stars_time_ratio: number;
  two_stars_time_ratio: number;
  three_stars_maximum_moves: number;
  two_stars_maximum_moves: number;
  is_published: boolean;
  published_at: string;
  updated_at: string;
}

const jsonHeaders = { "Content-Type": "application/json" };
const utcDatePattern = /^\d{4}-\d{2}-\d{2}$/;

function positiveSeed(): bigint {
  const values = new BigUint64Array(1);
  crypto.getRandomValues(values);
  return values[0] & ((1n << 63n) - 1n);
}

function utcDateString(date: Date): string {
  return date.toISOString().slice(0, 10);
}

function parseUTCDate(value: string): Date | null {
  if (!utcDatePattern.test(value)) return null;
  const parsed = new Date(`${value}T00:00:00.000Z`);
  return Number.isNaN(parsed.valueOf()) || utcDateString(parsed) !== value ? null : parsed;
}

function addUTCDays(date: Date, days: number): Date {
  const result = new Date(date);
  result.setUTCDate(result.getUTCDate() + days);
  return result;
}

function hashDate(value: string): number {
  let hash = 2166136261;
  for (const character of value) {
    hash ^= character.charCodeAt(0);
    hash = Math.imul(hash, 16777619);
  }
  return hash >>> 0;
}

function compareBoards(left: StoredBoard, right: StoredBoard): number {
  const levelComparison = left.level_number - right.level_number;
  if (levelComparison !== 0) return levelComparison;

  const seedComparison = String(left.seed).localeCompare(String(right.seed));
  return seedComparison !== 0 ? seedComparison : left.id.localeCompare(right.id);
}

function challengeThresholds(solutionLength: number): Pick<
  DailyChallengeRow,
  | "three_stars_time_ratio"
  | "two_stars_time_ratio"
  | "three_stars_maximum_moves"
  | "two_stars_maximum_moves"
> {
  const threeStarsMaximumMoves = Math.max(1, solutionLength);
  return {
    three_stars_time_ratio: 0.5,
    two_stars_time_ratio: 0.25,
    three_stars_maximum_moves: threeStarsMaximumMoves,
    two_stars_maximum_moves: Math.max(
      threeStarsMaximumMoves + 1,
      Math.ceil(threeStarsMaximumMoves * 1.25),
    ),
  };
}

async function publishDailyChallenges(
  client: ReturnType<typeof createClient>,
  input: GenerateRequest,
): Promise<Response> {
  if (input.publish !== true) {
    return new Response(JSON.stringify({ error: "daily_challenges mode requires publish: true" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }

  const days = Math.min(Math.max(Math.trunc(input.days ?? 14), 1), 90);
  const today = utcDateString(new Date());
  const startDate = parseUTCDate(input.start_date ?? today);
  if (!startDate) {
    return new Response(JSON.stringify({ error: "start_date must be a valid YYYY-MM-DD UTC date" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }

  const endDate = utcDateString(addUTCDays(startDate, days - 1));
  let boardQuery = client
    .from("shelf_sort_boards")
    .select("id,level_number,seed,solution_length")
    .eq("is_active", true);
  if (input.level_number !== undefined) {
    boardQuery = boardQuery.eq("level_number", input.level_number);
  }

  const { data: boardsData, error: boardError } = await boardQuery;
  if (boardError) throw boardError;
  const boards = (boardsData ?? []) as StoredBoard[];
  boards.sort(compareBoards);
  if (boards.length === 0) {
    return new Response(JSON.stringify({ error: "No matching active prebuilt boards" }), {
      status: 404,
      headers: jsonHeaders,
    });
  }

  const { data: existingData, error: existingError } = await client
    .from("shelf_sort_daily_challenges")
    .select("challenge_date,board_id,three_stars_time_ratio,two_stars_time_ratio,three_stars_maximum_moves,two_stars_maximum_moves,is_published,published_at,updated_at")
    .gte("challenge_date", utcDateString(startDate))
    .lte("challenge_date", endDate);
  if (existingError) throw existingError;
  const existing = new Map(
    ((existingData ?? []) as DailyChallengeRow[]).map((challenge) => [challenge.challenge_date, challenge]),
  );

  const publishedAt = new Date().toISOString();
  const challenges: DailyChallengeRow[] = [];
  let unchanged = 0;
  for (let offset = 0; offset < days; offset += 1) {
    const challengeDate = utcDateString(addUTCDays(startDate, offset));
    if (existing.has(challengeDate)) {
      unchanged += 1;
      continue;
    }

    const board = boards[hashDate(challengeDate) % boards.length];
    challenges.push({
      challenge_date: challengeDate,
      board_id: board.id,
      ...challengeThresholds(board.solution_length),
      is_published: true,
      published_at: publishedAt,
      updated_at: publishedAt,
    });
  }

  if (challenges.length > 0) {
    const { error: insertError } = await client.from("shelf_sort_daily_challenges").insert(challenges);
    if (insertError) throw insertError;
  }

  return new Response(JSON.stringify({
    mode: "daily_challenges",
    start_date: utcDateString(startDate),
    end_date: endDate,
    published: challenges.length,
    unchanged,
  }), {
    status: 200,
    headers: jsonHeaders,
  });
}

async function generateBoards(
  client: ReturnType<typeof createClient>,
  input: GenerateRequest,
): Promise<Response> {
  const requestedCount = input.count === undefined
    ? undefined
    : Math.min(Math.max(Math.trunc(input.count), 1), 100);
  let templateQuery = client
    .from("shelf_sort_level_templates")
    .select("level_number,rows,columns,item_types,sets_per_type,empty_slots,max_depth,time_limit,desired_pool_size")
    .eq("is_active", true)
    .order("level_number");
  if (input.level_number !== undefined) {
    templateQuery = templateQuery.eq("level_number", input.level_number);
  }

  const { data: templates, error: templateError } = await templateQuery;
  if (templateError) throw templateError;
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

  return new Response(JSON.stringify({ mode: "boards", levels: summary }), {
    status: 200,
    headers: jsonHeaders,
  });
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
  const rawBody = await request.text();
  if (rawBody.trim().length > 0) {
    try {
      input = JSON.parse(rawBody) as GenerateRequest;
    } catch {
      return new Response(JSON.stringify({ error: "Request body must be valid JSON" }), {
        status: 400,
        headers: jsonHeaders,
      });
    }
  }

  if (input.mode !== undefined && input.mode !== "boards" && input.mode !== "daily_challenges") {
    return new Response(JSON.stringify({ error: "Unsupported mode" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }
  if (input.level_number !== undefined &&
    (!Number.isInteger(input.level_number) || input.level_number <= 0)) {
    return new Response(JSON.stringify({ error: "level_number must be a positive integer" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }
  if (input.count !== undefined && (!Number.isFinite(input.count) || input.count <= 0)) {
    return new Response(JSON.stringify({ error: "count must be a positive number" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }
  if (input.days !== undefined && (!Number.isFinite(input.days) || input.days <= 0)) {
    return new Response(JSON.stringify({ error: "days must be a positive number" }), {
      status: 400,
      headers: jsonHeaders,
    });
  }

  const client = createClient(supabaseURL, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    return input.mode === "daily_challenges"
      ? await publishDailyChallenges(client, input)
      : await generateBoards(client, input);
  } catch (error) {
    const message = error instanceof Error ? error.message : "Unexpected generator failure";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: jsonHeaders,
    });
  }
});
