// Square-grid generator for VZU Circuit Hack v2.
//
// Each call returns a grid that is:
//   1. NOT pre-solved (findPath returns false at startup)
//   2. solvable in principle (isStillSolvable returns true)
//   3. carries an exact, predictable click cost in [minClicks, maxClicks]
//
// Algorithm:
//   a) Lay a "solved" path from IN at (mid, 0) to OUT at (mid, size-1) along
//      the middle row, with optional row-deviation steps for variety.
//   b) Pick piece types for walk tiles based on the entry/exit edges.
//   c) Fill non-walk tiles with random non-terminal pieces in random rotations.
//      (terminal is reserved for IN/OUT — placing one in the middle of the
//      grid creates an unconnectable dead-end.)
//   d) Run a click-target perturbation loop (R4-1 algorithm, adapted from 6
//      to 4 rotation steps): distribute exactly `target` unit-clicks across
//      non-anchor tiles, convert each per-tile distance into a rotation delta
//      with random sign, verify invariants, retry up to 100 times.

import { cheapestPath, findPath, isStillSolvable } from './pathfinder';
import { PIECES, type EdgeIndex, type PieceType, oppositeEdge } from './pieces';
import type { Coord, Grid, Tile } from './grid-types';

export type { Coord, Grid, Tile } from './grid-types';

export interface DifficultyTarget {
  size: number;
  minClicks: number;
  maxClicks: number;
  /** Time limit in seconds (NOT ms). The Lua side passes its own ms value
   *  via the difficulty payload — this constant is only used by the
   *  TypeScript-side smoke tests and as a fallback. */
  timeLimitSeconds: number;
}

// Target ranges are TRUE minimum-clicks-to-solve via Dijkstra (= optimal-
// player click count), not the older "rotation distance summed across all
// tiles" heuristic that produced 25–40 numbers but solvable-in-3-clicks
// actual gameplay.
//
// On a 4-edge grid the cheapest IN→OUT path through random fillers tends
// to be ≈ size cells long, and per-tile click cost is bounded by 2 (curves)
// or 1 (straights, due to 180° rotation symmetry). The bumper converges
// near `size × ~1.2` because filler topology occasionally admits cheaper
// detours that cap how many path tiles can be saturated. Ranges below
// match the empirical distribution of 100-grid smoke runs and represent a
// 4–7× step up over round-6's 1–3 click hard puzzles.
export const DIFFICULTY_TARGETS: Record<string, DifficultyTarget> = {
  easy:   { size: 4, minClicks: 2, maxClicks: 5,  timeLimitSeconds: 45 },
  medium: { size: 6, minClicks: 4, maxClicks: 8,  timeLimitSeconds: 30 },
  hard:   { size: 8, minClicks: 5, maxClicks: 10, timeLimitSeconds: 25 },
};

export interface GenerationResult {
  grid: Grid;
  /** Per-tile rotation in the solved state, keyed by `${row},${col}`. */
  solvedRotations: Map<string, number>;
  /** Number of tiles on the canonical IN→OUT walk (inclusive). */
  walkLength: number;
  /** Exact total click cost embedded into this puzzle. */
  totalMinClicks: number;
  /** False only if the 100-attempt budget could not satisfy invariants. */
  withinTarget: boolean;
}

// ---------------------------------------------------------------------------
// PRNG helpers
// ---------------------------------------------------------------------------

function randInt(min: number, max: number): number {
  return Math.floor(Math.random() * (max - min + 1)) + min;
}
function pickRandom<T>(arr: T[]): T {
  return arr[randInt(0, arr.length - 1)];
}

// ---------------------------------------------------------------------------
// Edge / piece helpers used during walk fitting
// ---------------------------------------------------------------------------

/** Find the rotation step at which `type` exposes EXACTLY the requested
 *  edge set, falling back to the smallest superset when no exact match
 *  exists. Returns null if `type` cannot expose all required edges in any
 *  rotation. */
function fitRotation(type: PieceType, requiredEdges: Set<EdgeIndex>): number | null {
  const required = Array.from(requiredEdges).sort();
  const exact: number[] = [];
  const superset: Array<{ rot: number; extra: number }> = [];
  for (let r = 0; r < 4; r++) {
    const baseEdges = PIECES[type].baseEdges;
    const set = new Set(baseEdges.map(e => ((e + r) % 4) as EdgeIndex));
    if (!required.every(e => set.has(e))) continue;
    if (set.size === required.length) exact.push(r);
    else superset.push({ rot: r, extra: set.size - required.length });
  }
  if (exact.length > 0) return pickRandom(exact);
  if (superset.length > 0) {
    superset.sort((a, b) => a.extra - b.extra);
    const minExtra = superset[0].extra;
    return pickRandom(superset.filter(s => s.extra === minExtra)).rot;
  }
  return null;
}

/** Pick the simplest piece type + rotation that activates `requiredEdges`.
 *  Tries straight → curve → t-junction → cross in order so the layout
 *  isn't unnecessarily branchy. */
function fitPiece(requiredEdges: Set<EdgeIndex>): { type: PieceType; rotation: number } {
  const order: PieceType[] = ['straight', 'curve', 't-junction', 'cross'];
  // Prefer exact match in the simplest piece class.
  for (const type of order) {
    const r = fitRotation(type, requiredEdges);
    if (r !== null) {
      const baseEdges = PIECES[type].baseEdges;
      const set = new Set(baseEdges.map(e => ((e + r) % 4) as EdgeIndex));
      if (set.size === requiredEdges.size) return { type, rotation: r };
    }
  }
  // Fall back: smallest type that covers requiredEdges.
  for (const type of order) {
    const r = fitRotation(type, requiredEdges);
    if (r !== null) return { type, rotation: r };
  }
  // Should be unreachable — cross at any rotation contains every edge.
  return { type: 'cross', rotation: 0 };
}

/** Edge index on `from` that points at `to`, or -1 when not adjacent. */
function edgeBetween(from: Coord, to: Coord): EdgeIndex | -1 {
  if (from.row - 1 === to.row && from.col === to.col) return 0; // N
  if (from.row === to.row && from.col + 1 === to.col) return 1; // E
  if (from.row + 1 === to.row && from.col === to.col) return 2; // S
  if (from.row === to.row && from.col - 1 === to.col) return 3; // W
  return -1;
}

// ---------------------------------------------------------------------------
// Public entry
// ---------------------------------------------------------------------------

export function generateGrid(
  size: number,
  minClicks: number,
  maxClicks: number,
): GenerationResult {
  const midRow = Math.floor(size / 2);

  // ---- Step 1-3: build the solved layout ----
  const solvedRotations = new Map<string, number>();
  const tiles: Tile[] = [];

  // 1) Build a zigzag walk from IN (midRow, 0) to OUT (midRow, size-1).
  //
  //    A straight horizontal walk gives the puzzle only `size - 2` non-anchor
  //    walk tiles, all type `straight`. straight pieces have a 180° rotation
  //    symmetry (rot 0 == rot 2), so each contributes at most 1 click of
  //    pressure to the optimal-player cost; the cheapest path on an 8×8
  //    therefore tops out at 6 clicks even with maximal perturbation.
  //
  //    Zigzag walks pad the path with extra cells visited via north/south
  //    detours within each column, and the corner cells become curves /
  //    t-junctions (which DO have 4 distinct rotations, contributing up to
  //    2 clicks each). For an 8×8 with 7 transitions averaging one detour
  //    each, walk length is ≈ 22 tiles and max attainable cost ≈ 33 — easily
  //    in the [25, 40] hard range.
  // IN is anchored at (midRow, 0) with rotation 1 — its only active edge is
  // East. So the very next walk step MUST go east into (midRow, 1); we can't
  // zigzag out of IN northwards or southwards, IN simply has no north/south
  // edge to connect through. Same constraint mirrored at OUT.
  const walk: Coord[] = [
    { row: midRow, col: 0 },
    { row: midRow, col: 1 },
  ];
  let cur = walk[walk.length - 1];

  // Bound how far the walk can drift from midRow so it stays roughly central.
  // Larger grids get more vertical headroom so zigzag walks actually pay off.
  const maxOffset = Math.max(1, Math.floor((size - 1) / 2));

  // Iterate col=2..size-1. Each iteration: optional vertical zigzag inside
  // the *previous* column, then a single east step. The last column forces
  // targetRow=midRow so the final east step lands on OUT.
  for (let col = 2; col < size; col++) {
    let targetRow: number;
    if (col === size - 1) {
      targetRow = midRow;
    } else {
      const candidates: number[] = [];
      for (let off = -maxOffset; off <= maxOffset; off++) {
        const r = midRow + off;
        if (r >= 0 && r < size) candidates.push(r);
      }
      if (Math.random() < 0.75) {
        const others = candidates.filter(r => r !== cur.row);
        targetRow = others.length > 0 ? pickRandom(others) : cur.row;
      } else {
        targetRow = cur.row;
      }
    }

    // Walk vertically inside the current column to align rows.
    while (cur.row !== targetRow) {
      cur = { row: cur.row + Math.sign(targetRow - cur.row), col: cur.col };
      walk.push(cur);
    }
    // Step east into the next column.
    cur = { row: cur.row, col: cur.col + 1 };
    walk.push(cur);
  }

  // 2) Walk-tile piece selection. The IN / OUT anchors are special terminals
  //    and are stamped after the walk is laid down.
  for (let i = 0; i < walk.length; i++) {
    const cur = walk[i];
    const isStart = i === 0;
    const isEnd   = i === walk.length - 1;

    if (isStart || isEnd) {
      const role: 'IN' | 'OUT' = isStart ? 'IN' : 'OUT';
      // IN points East (rotation 1 -> edges = [1]); OUT points West (rotation 3 -> [3]).
      const rotation = isStart ? 1 : 3;
      tiles.push({
        row: cur.row, col: cur.col,
        type: 'terminal',
        rotation,
        isAnchor: true,
        anchorRole: role,
      });
      solvedRotations.set(`${cur.row},${cur.col}`, rotation);
      continue;
    }

    const required = new Set<EdgeIndex>();
    const prev = walk[i - 1];
    const next = walk[i + 1];
    const fromEdge = edgeBetween(cur, prev);
    const toEdge   = edgeBetween(cur, next);
    if (fromEdge !== -1) required.add(fromEdge);
    if (toEdge !== -1)   required.add(toEdge);

    const { type, rotation } = fitPiece(required);
    tiles.push({ row: cur.row, col: cur.col, type, rotation, isAnchor: false });
    solvedRotations.set(`${cur.row},${cur.col}`, rotation);
  }

  // 3) Fill non-walk cells with random pieces in random rotations.
  //    `terminal` is intentionally excluded — it's the anchor type only.
  const walkSet = new Set(walk.map(c => `${c.row},${c.col}`));
  const FILLER_TYPES: PieceType[] = ['straight', 'curve', 't-junction', 'cross'];
  for (let row = 0; row < size; row++) {
    for (let col = 0; col < size; col++) {
      const k = `${row},${col}`;
      if (walkSet.has(k)) continue;
      const type = pickRandom(FILLER_TYPES);
      const rotation = randInt(0, 3);
      tiles.push({ row, col, type, rotation, isAnchor: false });
      solvedRotations.set(k, rotation);
    }
  }

  const grid: Grid = {
    size,
    tiles,
    inCoord:  { row: midRow, col: 0 },
    outCoord: { row: midRow, col: size - 1 },
  };

  // ---- Step 4: cost-driven bottleneck-attack perturbation ----
  //
  // Earlier rounds distributed `target` clicks uniformly across non-anchor
  // tiles and called the result the puzzle's difficulty. That number is the
  // cost of putting *every* tile back to solved — but an optimal player only
  // pays the cost of the *cheapest path* through the grid. Hard 8x8 grids
  // were therefore solving in 1–3 clicks even though the distribution claimed
  // 25–40 (the bug this round 7 fixes).
  //
  // The strategy now operates on the cheapest path *itself*:
  //   1) reset all non-anchor tiles to their solved rotation (cost = 0)
  //   2) compute cheapestPath. While cost < minClicks:
  //        pick a non-anchor tile on the path, set its rotation to whichever
  //        of the 4 rotations maximises the new cheapestPath cost. Repeat.
  //   3) if cost > maxClicks, reset a path tile to solved (cost drops).
  //
  // We pick rotations by *measured* cost change instead of arbitrary "click
  // distance" because piece types like `straight` and `cross` have rotation
  // symmetries (rot 0 and rot 2 of a straight expose the same edges) — naive
  // distance counting double-counts those as +2 even though they produce
  // zero change in routing cost.
  const nonAnchorTiles = tiles.filter(t => !t.isAnchor);
  const tileAt = (c: Coord) => grid.tiles.find(t => t.row === c.row && t.col === c.col);
  const resetTile = (t: Tile) => {
    t.rotation = solvedRotations.get(`${t.row},${t.col}`) ?? 0;
  };

  /** Try each of the 3 non-current rotations and commit the one that yields
   *  the highest cheapestPath cost. Returns true if the new global cost is
   *  strictly higher than the input baseline; false means this tile is
   *  rotation-symmetric for the cheapest path's needs and can't be bumped
   *  further. */
  const bumpTileForMaxCost = (t: Tile, baselineCost: number): boolean => {
    const old = t.rotation;
    let bestRot = old;
    let bestCost = baselineCost;
    for (let r = 0; r < 4; r++) {
      if (r === old) continue;
      t.rotation = r;
      const c = cheapestPath(grid).cost;
      if (c > bestCost) {
        bestCost = c;
        bestRot = r;
      }
    }
    t.rotation = bestRot;
    return bestCost > baselineCost;
  };

  /** Return the non-anchor tiles on a cheapestPath result, in path order. */
  const pathTiles = (coords: Coord[]): Tile[] =>
    coords.map(tileAt).filter((t): t is Tile => !!t && !t.isAnchor);

  let cost = 0;
  let withinTarget = false;

  for (let attempt = 0; attempt < 4; attempt++) {
    for (const t of nonAnchorTiles) resetTile(t);

    // Each attempt picks a fresh per-grid target uniformly inside the
    // [minClicks, maxClicks] window. We keep bumping until the cheapest
    // path costs *at least* the target (breaking on overshoot too). This
    // makes the click count distribute across the whole range instead of
    // collapsing to the lower bound.
    const targetCost = randInt(minClicks, maxClicks);
    let safety = 0;
    while (safety < 2000) {
      const result = cheapestPath(grid);
      cost = result.cost;
      if (cost >= targetCost && cost <= maxClicks) break;

      if (cost < targetCost) {
        // Try bumping a path tile that actually affects cost.
        const onPath = pathTiles(result.pathCoords);
        const shuffledPath = [...onPath].sort(() => Math.random() - 0.5);
        let bumped = false;
        for (const t of shuffledPath) {
          if (bumpTileForMaxCost(t, cost)) { bumped = true; break; }
        }
        // If every path tile was symmetric (rare — happens when path goes
        // entirely through cross / oriented-straight tiles), try ANY tile.
        if (!bumped) {
          const shuffledAll = [...nonAnchorTiles].sort(() => Math.random() - 0.5);
          for (const t of shuffledAll) {
            if (bumpTileForMaxCost(t, cost)) { bumped = true; break; }
          }
        }
        if (!bumped) break; // truly maxed out — accept current cost
      } else {
        // cost > maxClicks: reset a path tile to solved so cost drops.
        const onPath = pathTiles(result.pathCoords).filter(t => {
          const k = `${t.row},${t.col}`;
          return t.rotation !== (solvedRotations.get(k) ?? 0);
        });
        if (onPath.length === 0) break;
        resetTile(pickRandom(onPath));
      }
      safety++;
    }

    if (cost >= minClicks && cost <= maxClicks &&
        !findPath(grid).found && isStillSolvable(grid)) {
      withinTarget = true;
      break;
    }
  }

  if (!withinTarget) {
    // eslint-disable-next-line no-console
    console.warn(
      `[VZU/CircuitHack] generator could not converge to [${minClicks},${maxClicks}] ` +
      `(size=${size} cost=${cost})`,
    );
  }

  return {
    grid,
    solvedRotations,
    walkLength: walk.length,
    totalMinClicks: cost,
    withinTarget,
  };
}

// Re-export `oppositeEdge` so callers that need only `grid.ts` can stay on
// one import line.
export { oppositeEdge };
