// Shared types between grid.ts (generator) and pathfinder.ts (BFS) — kept in
// their own file so neither side has to import the other.

import type { PieceType } from './pieces';

export type Coord = { row: number; col: number };

export interface Tile {
  /** 0-indexed row (display A, B, C, ... = 0, 1, 2, ...). */
  row: number;
  /** 0-indexed column (display 1, 2, 3, ... = 0, 1, 2, ...). */
  col: number;
  type: PieceType;
  /** 0..3 (90° clockwise steps). */
  rotation: number;
  /** True for the IN / OUT anchor tiles — not user-rotatable, fixed type 'terminal'. */
  isAnchor: boolean;
  anchorRole?: 'IN' | 'OUT';
}

export interface Grid {
  size: number;
  tiles: Tile[];
  inCoord: Coord;
  outCoord: Coord;
}
