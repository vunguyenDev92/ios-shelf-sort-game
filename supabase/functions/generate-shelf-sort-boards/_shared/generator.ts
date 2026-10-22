export type ItemType =
  | "apple"
  | "milk"
  | "bread"
  | "cheese"
  | "fish"
  | "carrot"
  | "egg";

export interface LevelTemplate {
  level_number: number;
  rows: number;
  columns: number;
  item_types: ItemType[];
  sets_per_type: number;
  empty_slots: number;
  max_depth: number;
  time_limit: number;
}

interface Slot {
  id: string;
  layers: ItemType[];
  state: { normal: Record<string, never> };
}

export interface GeneratedBoard {
  seed: bigint;
  board: { rows: Slot[][] };
  solutionLength: number;
}

class SplitMix64 {
  private state: bigint;
  private static readonly mask = (1n << 64n) - 1n;

  constructor(seed: bigint) {
    this.state = seed & SplitMix64.mask;
  }

  next(): bigint {
    this.state = (this.state + 0x9e3779b97f4a7c15n) & SplitMix64.mask;
    let value = this.state;
    value = ((value ^ (value >> 30n)) * 0xbf58476d1ce4e5b9n) & SplitMix64.mask;
    value = ((value ^ (value >> 27n)) * 0x94d049bb133111ebn) & SplitMix64.mask;
    return (value ^ (value >> 31n)) & SplitMix64.mask;
  }

  integer(upperBound: number): number {
    if (upperBound <= 0) return 0;
    return Number(this.next() % BigInt(upperBound));
  }

  shuffle<T>(values: T[]): T[] {
    const result = [...values];
    for (let index = result.length - 1; index > 0; index -= 1) {
      const destination = this.integer(index + 1);
      [result[index], result[destination]] = [result[destination], result[index]];
    }
    return result;
  }
}

function deterministicUUID(random: SplitMix64): string {
  const value = random.next().toString(16).padStart(16, "0") +
    random.next().toString(16).padStart(16, "0");
  return `${value.slice(0, 8)}-${value.slice(8, 12)}-${value.slice(12, 16)}-${value.slice(16, 20)}-${value.slice(20, 32)}`;
}

function partitionItems(total: number, slots: number, maximumDepth: number): number[] {
  if (slots <= 0 || total < slots || total > slots * maximumDepth) {
    throw new Error("Template cannot be packed into monochrome slots");
  }

  const depths = Array<number>(slots).fill(1);
  let remaining = total - slots;
  let index = 0;
  while (remaining > 0) {
    const capacity = maximumDepth - depths[index];
    const added = Math.min(capacity, remaining);
    depths[index] += added;
    remaining -= added;
    index = (index + 1) % slots;
  }
  return depths;
}

function chooseStackCounts(template: LevelTemplate, random: SplitMix64): Map<ItemType, number> {
  const itemCountPerType = template.sets_per_type * 3;
  const minimumPerType = Math.ceil(itemCountPerType / template.max_depth);
  const maximumPerType = itemCountPerType;
  const filledSlots = template.rows * template.columns - template.empty_slots;
  const minimumTotal = minimumPerType * template.item_types.length;
  const maximumTotal = maximumPerType * template.item_types.length;

  if (filledSlots < minimumTotal || filledSlots > maximumTotal) {
    throw new Error("Template cannot be packed into the configured number of slots");
  }

  const order = random.shuffle(template.item_types);
  const counts = new Map<ItemType, number>();
  for (const item of order) counts.set(item, minimumPerType);

  let remaining = filledSlots - minimumTotal;
  let cursor = 0;
  while (remaining > 0) {
    const item = order[cursor % order.length];
    const count = counts.get(item) ?? minimumPerType;
    if (count < maximumPerType) {
      counts.set(item, count + 1);
      remaining -= 1;
    }
    cursor += 1;
  }
  return counts;
}

function hasHorizontalMatch(labels: Array<ItemType | null>, rows: number, columns: number): boolean {
  for (let row = 0; row < rows; row += 1) {
    let runItem: ItemType | null = null;
    let runLength = 0;
    for (let column = 0; column < columns; column += 1) {
      const item = labels[row * columns + column];
      if (item !== null && item === runItem) {
        runLength += 1;
      } else {
        runItem = item;
        runLength = item === null ? 0 : 1;
      }
      if (runLength >= 3) return true;
    }
  }
  return false;
}

function assignLabels(
  slotCount: number,
  emptyPositions: Set<number>,
  counts: Map<ItemType, number>,
  random: SplitMix64,
  rows: number,
  columns: number,
): Array<ItemType | null> {
  const filledPositions = Array.from({ length: slotCount }, (_, index) => index)
    .filter((index) => !emptyPositions.has(index));
  const items = [...counts.entries()].flatMap(([item, count]) => Array<ItemType>(count).fill(item));

  for (let attempt = 0; attempt < 128; attempt += 1) {
    const shuffled = random.shuffle(items);
    const labels = Array<ItemType | null>(slotCount).fill(null);
    filledPositions.forEach((position, index) => labels[position] = shuffled[index]);
    if (!hasHorizontalMatch(labels, rows, columns)) return labels;
  }
  throw new Error("Unable to arrange source slots without an initial match");
}

function resolveMatches(slots: Slot[], rows: number, columns: number): void {
  while (true) {
    const matches = new Set<number>();
    for (let row = 0; row < rows; row += 1) {
      let column = 0;
      while (column < columns) {
        const start = column;
        const item = slots[row * columns + column].layers[0];
        if (item === undefined) {
          column += 1;
          continue;
        }
        while (
          column < columns &&
          slots[row * columns + column].layers[0] === item
        ) {
          column += 1;
        }
        if (column - start >= 3) {
          for (let matchColumn = start; matchColumn < column; matchColumn += 1) {
            matches.add(row * columns + matchColumn);
          }
        }
      }
    }
    if (matches.size === 0) return;
    for (const position of matches) slots[position].layers.shift();
  }
}

function certifySolution(
  sourceSlots: Slot[],
  template: LevelTemplate,
  workspacePositions: number[],
  workspaceOnLeft: boolean,
): number {
  const slots = structuredClone(sourceSlots) as Slot[];
  const workspace = workspaceOnLeft ? workspacePositions : [...workspacePositions].reverse();
  const guardPosition = workspaceOnLeft
    ? workspacePositions[workspacePositions.length - 1] + 1
    : workspacePositions[0] - 1;
  let moveCount = 0;

  for (const item of template.item_types) {
    while (slots.some((slot) => slot.layers.includes(item))) {
      for (const target of workspace) {
        if (slots[target].layers.length !== 0) {
          throw new Error("Workspace was not cleared after the previous batch");
        }
        const guardHasItem = guardPosition >= 0 &&
          guardPosition < slots.length &&
          slots[guardPosition].layers[0] === item;
        const source = guardHasItem
          ? guardPosition
          : slots.findIndex((slot, index) =>
            !workspacePositions.includes(index) && slot.layers[0] === item
          );
        if (source < 0) throw new Error("No source item is available for the solution certificate");

        const movedItem = slots[source].layers.shift();
        if (movedItem === undefined) throw new Error("Certificate attempted to move an empty slot");
        slots[target].layers.unshift(movedItem);
        moveCount += 1;
        resolveMatches(slots, template.rows, template.columns);
      }
    }
  }

  if (slots.some((slot) => slot.layers.length > 0)) {
    throw new Error("Generated board did not pass its solution certificate");
  }
  return moveCount;
}

export function generateBoard(template: LevelTemplate, seed: bigint): GeneratedBoard {
  const slotCount = template.rows * template.columns;
  const itemCount = template.item_types.length * template.sets_per_type * 3;
  if (template.columns < 3 || template.empty_slots < 3 || template.empty_slots >= slotCount) {
    throw new Error("Template requires at least three columns and three empty slots");
  }

  const random = new SplitMix64(seed);
  const workspaceRow = random.integer(template.rows);
  const workspaceOnLeft = random.integer(2) === 0;
  const workspaceColumns = workspaceOnLeft
    ? [0, 1, 2]
    : [template.columns - 3, template.columns - 2, template.columns - 1];
  const workspacePositions = workspaceColumns.map((column) => workspaceRow * template.columns + column);
  const emptyPositions = new Set(workspacePositions);
  const candidates = random.shuffle(
    Array.from({ length: slotCount }, (_, index) => index)
      .filter((index) => !emptyPositions.has(index)),
  );
  for (const position of candidates.slice(0, template.empty_slots - 3)) {
    emptyPositions.add(position);
  }

  const counts = chooseStackCounts(template, random);
  const labels = assignLabels(slotCount, emptyPositions, counts, random, template.rows, template.columns);
  const itemCountPerType = template.sets_per_type * 3;
  const depthQueues = new Map<ItemType, number[]>();
  for (const item of template.item_types) {
    const stackCount = counts.get(item) ?? 0;
    depthQueues.set(item, random.shuffle(partitionItems(itemCountPerType, stackCount, template.max_depth)));
  }

  const slots = labels.map((item): Slot => {
    const depth = item === null ? 0 : (depthQueues.get(item)?.shift() ?? 0);
    return {
      id: deterministicUUID(random),
      layers: item === null ? [] : Array<ItemType>(depth).fill(item),
      state: { normal: {} },
    };
  });

  const rows = Array.from({ length: template.rows }, (_, row) =>
    slots.slice(row * template.columns, (row + 1) * template.columns)
  );
  const actualItemCount = slots.reduce((sum, slot) => sum + slot.layers.length, 0);
  if (actualItemCount !== itemCount || hasHorizontalMatch(labels, template.rows, template.columns)) {
    throw new Error("Generated board failed validation");
  }
  const solutionLength = certifySolution(slots, template, workspacePositions, workspaceOnLeft);

  return { seed, board: { rows }, solutionLength };
}
