// Square 4-edge piece definitions.
//
//   Edge index: N = 0, E = 1, S = 2, W = 3
//   Rotation:   0..3 (each step = 90° clockwise)
//
// `getEdges(type, rotation)` returns the live edges after applying rotation
// to the piece's base orientation. Pathfinding works exclusively against
// these — geometry rendering happens via SVG `transform: rotate()` on the
// CircuitTile.
//
// `terminal` is the special anchor piece used for IN / OUT. It only exposes
// one edge so it can never bridge two neighbours; the BFS treats it as a
// fixed dead-end with one mandatory connection.

export type EdgeIndex = 0 | 1 | 2 | 3;

export type PieceType = 'straight' | 'curve' | 't-junction' | 'cross' | 'terminal';

export interface PieceDefinition {
  type: PieceType;
  /** Edges active at rotation 0 (the "base" orientation). */
  baseEdges: EdgeIndex[];
}

export const PIECES: Record<PieceType, PieceDefinition> = {
  straight:    { type: 'straight',    baseEdges: [0, 2] },        // N–S
  curve:       { type: 'curve',       baseEdges: [0, 1] },        // N–E (90° arc)
  't-junction':{ type: 't-junction',  baseEdges: [0, 1, 3] },     // N–E–W
  cross:       { type: 'cross',       baseEdges: [0, 1, 2, 3] },  // all four
  terminal:    { type: 'terminal',    baseEdges: [0] },           // anchor stub (N)
};

/** Live edges of `type` after `rotation` 90° clockwise steps. */
export function getEdges(type: PieceType, rotation: number): EdgeIndex[] {
  const r = ((rotation % 4) + 4) % 4;
  return PIECES[type].baseEdges.map(e => (((e + r) % 4) as EdgeIndex));
}

/** Set form of getEdges — convenient for membership tests. */
export function getEdgeSet(type: PieceType, rotation: number): Set<EdgeIndex> {
  return new Set(getEdges(type, rotation));
}

/** Edge opposite to `e` (the edge a neighbour presents back). */
export function oppositeEdge(e: EdgeIndex): EdgeIndex {
  return ((e + 2) % 4) as EdgeIndex;
}

/** Axial deltas keyed by exit-edge index. */
export const DIRECTIONS: ReadonlyArray<{ dr: number; dc: number }> = [
  { dr: -1, dc:  0 }, // 0 = N
  { dr:  0, dc:  1 }, // 1 = E
  { dr:  1, dc:  0 }, // 2 = S
  { dr:  0, dc: -1 }, // 3 = W
];

/** True if some rotation of `type` activates BOTH e1 and e2 simultaneously.
 *  Used by isStillSolvable() to ask "could this tile route entry→exit?". */
export function canConnectEdges(type: PieceType, e1: EdgeIndex, e2: EdgeIndex): boolean {
  if (e1 === e2) return false;
  for (let r = 0; r < 4; r++) {
    const set = getEdgeSet(type, r);
    if (set.has(e1) && set.has(e2)) return true;
  }
  return false;
}

/** Pixel positions (in a 100×100 viewBox) of each edge midpoint — used by
 *  CircuitTile to draw the centre-to-edge endpoint dots and tile traces.
 *
 *  Sit AT the cell border (0/100) so dots from adjacent tiles meet
 *  exactly at the shared edge. The earlier `10`-inset version (R6) left a
 *  ~20-unit visual gap between connecting tiles, leading players to
 *  rotate pieces "into alignment" by visual cue when the puzzle was
 *  already mathematically connected — or vice versa, never realising the
 *  game already detected their solution. */
export const EDGE_POSITIONS: Record<EdgeIndex, { x: number; y: number }> = {
  0: { x: 50, y:   0 },  // N
  1: { x: 100, y: 50 },  // E
  2: { x: 50, y: 100 },  // S
  3: { x:  0, y: 50 },   // W
};
