// BFS pathfinding over a square 4-neighbour grid.
//
// Two tiles are connected through edge `e` of the source tile when:
//   (a) they are direct neighbours via that edge
//   (b) the source tile has edge `e` active in its current rotation
//   (c) the neighbour has the opposite edge active (e + 2) % 4
//
// The IN tile (anchor at column 0) and OUT tile (anchor at last column) are
// regular grid cells of type `terminal` whose rotation pre-points East / West
// respectively, so the BFS treats them uniformly with regular tiles — only
// the user-facing input layer prevents anchor rotation.

import {
  DIRECTIONS,
  canConnectEdges,
  getEdgeSet,
  getEdges,
  oppositeEdge,
  type EdgeIndex,
} from './pieces';
import type { Coord, Grid, Tile } from './grid-types';

/** Minimum number of clicks (rotation steps) to make `tile` route a path
 *  between `entry` and `exit` edges. Returns Infinity when the tile's piece
 *  type can never carry both edges simultaneously (e.g. straight asked to
 *  carry adjacent edges). Anchors are fixed: cost is 0 only when their
 *  current rotation already exposes both. */
export function tileTraversalCost(tile: Tile, entry: EdgeIndex, exit: EdgeIndex): number {
  if (entry === exit) return Infinity;
  if (tile.isAnchor) {
    const set = getEdgeSet(tile.type, tile.rotation);
    return (set.has(entry) && set.has(exit)) ? 0 : Infinity;
  }
  let best = Infinity;
  for (let r = 0; r < 4; r++) {
    const set = getEdgeSet(tile.type, r);
    if (!set.has(entry) || !set.has(exit)) continue;
    const diff = (((r - tile.rotation) % 4) + 4) % 4;
    const cost = Math.min(diff, 4 - diff);
    if (cost < best) best = cost;
  }
  return best;
}

export type CheapestPathResult = {
  /** Total rotation-clicks an optimal player would spend to land this path. */
  cost: number;
  /** Tile coords from IN to OUT inclusive. Empty when no path exists. */
  pathCoords: Coord[];
};

const coordKey = (c: Coord) => `${c.row},${c.col}`;

function inBounds(c: Coord, size: number): boolean {
  return c.row >= 0 && c.row < size && c.col >= 0 && c.col < size;
}

function getTile(grid: Grid, c: Coord): Tile | undefined {
  return grid.tiles.find(t => t.row === c.row && t.col === c.col);
}

export type PathResult = {
  found: boolean;
  /** Sequence of coords from IN to OUT inclusive when `found` is true. */
  path: Coord[];
};

/** Find the live IN→OUT path under the current rotations, if any. */
export function findPath(grid: Grid): PathResult {
  const start = grid.inCoord;
  const end   = grid.outCoord;
  const startTile = getTile(grid, start);
  const endTile   = getTile(grid, end);
  if (!startTile || !endTile) return { found: false, path: [] };

  // Visit map: coord-key -> parent coord (or null at the source).
  const parent = new Map<string, Coord | null>();
  parent.set(coordKey(start), null);
  const queue: Coord[] = [start];

  while (queue.length > 0) {
    const cur = queue.shift()!;
    if (cur.row === end.row && cur.col === end.col) {
      // Reconstruct.
      const path: Coord[] = [];
      let c: Coord | null | undefined = cur;
      while (c) {
        path.unshift(c);
        const p = parent.get(coordKey(c));
        c = p ?? null;
      }
      return { found: true, path };
    }
    const tile = getTile(grid, cur);
    if (!tile) continue;
    const edges = getEdges(tile.type, tile.rotation);

    for (const exit of edges) {
      const d = DIRECTIONS[exit];
      const next: Coord = { row: cur.row + d.dr, col: cur.col + d.dc };
      if (!inBounds(next, grid.size)) continue;
      const nk = coordKey(next);
      if (parent.has(nk)) continue;
      const nb = getTile(grid, next);
      if (!nb) continue;
      const nbEdges = getEdgeSet(nb.type, nb.rotation);
      if (!nbEdges.has(oppositeEdge(exit))) continue;
      parent.set(nk, cur);
      queue.push(next);
    }
  }
  return { found: false, path: [] };
}

/** Set of coord keys that are reachable from IN under the *current* rotation
 *  state — even when the path doesn't yet reach OUT. Drives the partial-glow
 *  visual hierarchy and the "X / Y connected" indicator. */
export function getConnectedFromStart(grid: Grid): Set<string> {
  const visited = new Set<string>();
  const start = grid.inCoord;
  const startTile = getTile(grid, start);
  if (!startTile) return visited;

  visited.add(coordKey(start));
  const queue: Coord[] = [start];
  while (queue.length > 0) {
    const cur = queue.shift()!;
    const tile = getTile(grid, cur);
    if (!tile) continue;
    const edges = getEdges(tile.type, tile.rotation);
    for (const exit of edges) {
      const d = DIRECTIONS[exit];
      const next: Coord = { row: cur.row + d.dr, col: cur.col + d.dc };
      if (!inBounds(next, grid.size)) continue;
      const nk = coordKey(next);
      if (visited.has(nk)) continue;
      const nb = getTile(grid, next);
      if (!nb) continue;
      const nbEdges = getEdgeSet(nb.type, nb.rotation);
      if (!nbEdges.has(oppositeEdge(exit))) continue;
      visited.add(nk);
      queue.push(next);
    }
  }
  return visited;
}

/** Dijkstra over (coord, entryEdge) state space. Cost of traversing a tile
 *  with a given (entry, exit) pair = the rotation distance needed to support
 *  it. Anchors have rotation locked, so they only support their fixed edges
 *  at zero cost; unsupported edges are infinite.
 *
 *  Returns the cheapest path's cost (= optimal-player click count) and the
 *  coordinates traversed, IN→OUT inclusive. Used by the generator to validate
 *  that a generated puzzle actually requires at least `minClicks` to solve. */
export function cheapestPath(grid: Grid): CheapestPathResult {
  const inTile  = grid.tiles.find(t => t.row === grid.inCoord.row  && t.col === grid.inCoord.col);
  const outTile = grid.tiles.find(t => t.row === grid.outCoord.row && t.col === grid.outCoord.col);
  if (!inTile || !outTile) return { cost: Infinity, pathCoords: [] };

  // IN's exit edges (= the only edges through which a path can leave IN).
  const inExits   = getEdges(inTile.type,  inTile.rotation);
  // OUT's allowed entry edges.
  const outEntries = getEdges(outTile.type, outTile.rotation);

  // State key: `${row},${col}:${entryEdge}`.
  const dist = new Map<string, number>();
  // Parent map: state -> previous (parentRow, parentCol, parentEntry).
  type ParentRef = { row: number; col: number; entryEdge: EdgeIndex } | null;
  const parent = new Map<string, ParentRef>();

  // Naive priority queue (small grids — sort each pop is fine).
  type Node = { row: number; col: number; entryEdge: EdgeIndex; cost: number };
  const heap: Node[] = [];

  const tileAt = (r: number, c: number) =>
    grid.tiles.find(t => t.row === r && t.col === c);
  const stateKey = (r: number, c: number, e: EdgeIndex) => `${r},${c}:${e}`;

  // Seed: every neighbour reachable from IN through an IN-exit, paying 0.
  for (const exit of inExits) {
    const d = DIRECTIONS[exit];
    const nr = grid.inCoord.row + d.dr;
    const nc = grid.inCoord.col + d.dc;
    if (nr < 0 || nr >= grid.size || nc < 0 || nc >= grid.size) continue;
    const entry = oppositeEdge(exit);
    const k = stateKey(nr, nc, entry);
    dist.set(k, 0);
    parent.set(k, { row: grid.inCoord.row, col: grid.inCoord.col, entryEdge: 0 as EdgeIndex });
    heap.push({ row: nr, col: nc, entryEdge: entry, cost: 0 });
  }

  let goalKey: string | null = null;

  while (heap.length > 0) {
    heap.sort((a, b) => a.cost - b.cost);
    const cur = heap.shift()!;
    const ck = stateKey(cur.row, cur.col, cur.entryEdge);
    if (cur.cost > (dist.get(ck) ?? Infinity)) continue;

    if (cur.row === grid.outCoord.row && cur.col === grid.outCoord.col) {
      if (outEntries.includes(cur.entryEdge)) {
        goalKey = ck;
        break;
      }
      continue;
    }

    const tile = tileAt(cur.row, cur.col);
    if (!tile) continue;

    for (let exit = 0 as EdgeIndex; exit < 4; exit = ((exit + 1) | 0) as EdgeIndex) {
      if (exit === cur.entryEdge) continue;
      const step = tileTraversalCost(tile, cur.entryEdge, exit);
      if (!isFinite(step)) continue;
      const d = DIRECTIONS[exit];
      const nr = cur.row + d.dr;
      const nc = cur.col + d.dc;
      if (nr < 0 || nr >= grid.size || nc < 0 || nc >= grid.size) continue;
      const ne = oppositeEdge(exit);
      const nk = stateKey(nr, nc, ne);
      const nCost = cur.cost + step;
      if (nCost < (dist.get(nk) ?? Infinity)) {
        dist.set(nk, nCost);
        parent.set(nk, { row: cur.row, col: cur.col, entryEdge: cur.entryEdge });
        heap.push({ row: nr, col: nc, entryEdge: ne, cost: nCost });
      }
    }
  }

  if (!goalKey) return { cost: Infinity, pathCoords: [] };

  // Reconstruct path coords IN→OUT (inclusive). We start at the goal state
  // (OUT row+col plus the entryEdge stored in goalKey) and walk parent
  // pointers until we land on the IN coord, which is the seed sentinel.
  const coords: Coord[] = [{ row: grid.outCoord.row, col: grid.outCoord.col }];
  const [goalCoordsStr, goalEdgeStr] = goalKey.split(':');
  const [gr, gc] = goalCoordsStr.split(',').map(Number);
  let curRow = gr;
  let curCol = gc;
  let curEdge = parseInt(goalEdgeStr, 10) as EdgeIndex;

  // Safety bound — grid has at most size² reachable cells along a simple path.
  for (let step = 0; step < grid.size * grid.size + 2; step++) {
    const prev = parent.get(stateKey(curRow, curCol, curEdge));
    if (!prev) break;
    if (prev.row === grid.inCoord.row && prev.col === grid.inCoord.col) {
      coords.unshift({ row: prev.row, col: prev.col });
      break;
    }
    coords.unshift({ row: prev.row, col: prev.col });
    curRow = prev.row;
    curCol = prev.col;
    curEdge = prev.entryEdge;
  }

  return { cost: dist.get(goalKey) ?? Infinity, pathCoords: coords };
}

/** Convenience wrapper around cheapestPath that returns just the cost. */
export function minClicksToSolve(grid: Grid): number {
  return cheapestPath(grid).cost;
}

/** Is the puzzle solvable in principle — i.e. does some assignment of
 *  rotations to the non-anchor tiles connect IN to OUT? Anchors keep their
 *  fixed rotation (they aren't player-rotatable). */
export function isStillSolvable(grid: Grid): boolean {
  const start = grid.inCoord;
  const end   = grid.outCoord;
  const startTile = getTile(grid, start);
  const endTile   = getTile(grid, end);
  if (!startTile || !endTile) return false;

  // Anchor "exit" edges are fixed by the anchor's rotation.
  const startExits = getEdges(startTile.type, startTile.rotation);
  const endEntries = getEdges(endTile.type, endTile.rotation);

  // BFS state = (coord, entryEdge). entryEdge is the edge through which we
  // arrived at this tile from a neighbour.
  const visited = new Set<string>();
  type Node = { coord: Coord; entryEdge: EdgeIndex };
  const queue: Node[] = [];

  for (const exit of startExits) {
    const d = DIRECTIONS[exit];
    const next: Coord = { row: start.row + d.dr, col: start.col + d.dc };
    if (!inBounds(next, grid.size)) continue;
    const entryEdge = oppositeEdge(exit);
    const k = `${next.row},${next.col}:${entryEdge}`;
    if (visited.has(k)) continue;
    visited.add(k);
    queue.push({ coord: next, entryEdge });
  }

  while (queue.length > 0) {
    const { coord, entryEdge } = queue.shift()!;
    const tile = getTile(grid, coord);
    if (!tile) continue;

    if (coord.row === end.row && coord.col === end.col) {
      // Reached the OUT anchor. Its allowed entry edges are fixed by its
      // rotation; success if our entryEdge is one of them.
      if (endEntries.includes(entryEdge)) return true;
      continue;
    }

    for (let exitEdge = 0 as EdgeIndex; exitEdge < 4; exitEdge = ((exitEdge + 1) | 0) as EdgeIndex) {
      if (exitEdge === entryEdge) continue;

      const ok = tile.isAnchor
        ? (() => {
            const set = getEdgeSet(tile.type, tile.rotation);
            return set.has(entryEdge) && set.has(exitEdge);
          })()
        : canConnectEdges(tile.type, entryEdge, exitEdge);
      if (!ok) continue;

      const d = DIRECTIONS[exitEdge];
      const next: Coord = { row: coord.row + d.dr, col: coord.col + d.dc };
      if (!inBounds(next, grid.size)) continue;
      const nextEntry = oppositeEdge(exitEdge);
      const k = `${next.row},${next.col}:${nextEntry}`;
      if (visited.has(k)) continue;
      visited.add(k);
      queue.push({ coord: next, entryEdge: nextEntry });
    }
  }
  return false;
}
