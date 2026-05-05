import { Fragment, useMemo } from 'react';
import { CircuitTile, type ConnectionState } from './CircuitTile';
import type { Grid, Tile } from '../utils/grid-types';
import type { LocaleStrings } from '../types/messages';

type Props = {
  grid: Grid;
  pathFound: boolean;
  pathSet: Set<string>;
  partialReach: Set<string>;
  locale: LocaleStrings;
  onRotateTile: (row: number, col: number, dir: 1 | -1) => void;
};

const coordKey = (row: number, col: number) => `${row},${col}`;

/** Indexed lookup table for O(1) tile-by-coord retrieval. Tiles never move
 *  during a session so we memoise it. */
function buildTileIndex(grid: Grid): Map<string, Tile> {
  const m = new Map<string, Tile>();
  for (const t of grid.tiles) m.set(coordKey(t.row, t.col), t);
  return m;
}

export function CircuitGrid({
  grid,
  pathFound,
  pathSet,
  partialReach,
  locale,
  onRotateTile,
}: Props) {
  const index = useMemo(() => buildTileIndex(grid), [grid]);
  const size = grid.size;

  // Column header: 1-indexed numbers across the top.
  // Row header:    A, B, C, ... down the left edge.
  const headerCols = Array.from({ length: size }, (_, i) => i + 1);
  const headerRows = Array.from({ length: size }, (_, i) => String.fromCharCode(65 + i));

  return (
    <main className="flex-1 flex flex-col gap-2 min-h-0 min-w-0">
      <div className="flex items-center justify-between">
        <h2 className="text-vzu-green text-xs font-bold tracking-[0.3em] uppercase glow-green-soft">
          {locale.rede_alvo ?? 'TARGET NETWORK'}
        </h2>
        <span className="text-vzu-text-dim text-[10px] tracking-widest">
          {size}×{size}
        </span>
      </div>

      <div className="relative bg-vzu-surface border border-vzu-panel-border p-4 flex-1 flex items-center justify-center scanlines overflow-hidden min-h-0 min-w-0">
        {/* Square wrapper that scales to the SMALLER of the available width
            or height. `aspect-square` + `max-w-full` + `max-h-full` lets
            the browser pick whichever bound activates first; the result is
            a perfect square that fits the rectangular play area. `min-h-0`
            / `min-w-0` on the ancestor flex container is required so
            `max-h-full` actually constrains (otherwise flex items refuse
            to shrink below their intrinsic content size and the 8x8 hard
            layout pushes row E past the bottom edge). */}
        <div
          className="grid max-w-full max-h-full"
          style={{
            aspectRatio: '1 / 1',
            height: '100%',
            gridTemplateColumns: `28px repeat(${size}, minmax(0, 1fr))`,
            gridTemplateRows:    `20px repeat(${size}, minmax(0, 1fr))`,
            // gap: 0 so adjacent tiles' endpoint circles overlap exactly
            // at the shared edge — the Pipe-Dream-style endpoints visually
            // fuse into a continuous run instead of leaving a thin alley
            // of background between them. The 1px column gaps for the
            // header row/col are enough separation; tile-to-tile uses 0.
            gap: '0',
          }}
        >
          {/* (0,0) corner */}
          <div />
          {/* Column headers across the top row */}
          {headerCols.map(n => (
            <div
              key={`col-${n}`}
              className="flex items-end justify-center text-vzu-text-dim text-[11px] font-mono tracking-tight"
            >
              {n}
            </div>
          ))}
          {/* Each row: row label cell + N tile cells */}
          {headerRows.map((rowLabel, rowIdx) => (
            <Fragment key={`row-${rowLabel}`}>
              <div className="flex items-center justify-center text-vzu-text-dim text-[11px] font-mono">
                {rowLabel}
              </div>
              {Array.from({ length: size }, (_, colIdx) => {
                const tile = index.get(coordKey(rowIdx, colIdx));
                if (!tile) return <div key={`empty-${rowIdx}-${colIdx}`} />;
                const k = coordKey(rowIdx, colIdx);
                const state: ConnectionState =
                  pathFound && pathSet.has(k)
                    ? 'connected'
                    : partialReach.has(k)
                    ? 'partial'
                    : 'idle';
                return (
                  <CircuitTile
                    key={`tile-${rowIdx}-${colIdx}`}
                    tile={tile}
                    connectionState={state}
                    gridSize={size}
                    onLeftClick={() => onRotateTile(rowIdx, colIdx, 1)}
                    onRightClick={() => onRotateTile(rowIdx, colIdx, -1)}
                  />
                );
              })}
            </Fragment>
          ))}
        </div>
      </div>
    </main>
  );
}
