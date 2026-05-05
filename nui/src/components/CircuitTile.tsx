import { useEffect, useRef, useState } from 'react';
import { PipeRenderer } from './tile/PipeRenderer';
import { useSound } from '../hooks/useSound';
import type { Tile } from '../utils/grid-types';

export type ConnectionState = 'idle' | 'partial' | 'connected';

type Props = {
  tile: Tile;
  connectionState: ConnectionState;
  /** Total grid dimension — used to compute right/bottom edge shadows for
   *  the rightmost column and bottom row tiles. */
  gridSize: number;
  onLeftClick: () => void;
  onRightClick: () => void;
};

// ---------------------------------------------------------------------------
// Pipe-Dream three-tier colour system.
//
//   idle      — pipe has no current; reads as "background plumbing"
//   partial   — current has reached this pipe from IN; pulsing primary green
//   connected — closed IN→OUT path runs through this pipe; bright green
//               with stronger glow + the .tile-connected-glow CSS animation
// ---------------------------------------------------------------------------
type Tier = {
  fill:           string;
  stroke:         string;
  endpoint:       string;
  endpointStroke: string;
  glow:           boolean;
  glowColor:      string;
  containerExtra: string;
};

const TIER: Record<ConnectionState, Tier> = {
  idle: {
    fill:           '#1A3A1A',
    stroke:         '#0A1A0A',
    endpoint:       '#2A4A2A',
    endpointStroke: '#0A1A0A',
    glow:           false,
    glowColor:      'rgba(0, 0, 0, 0)',
    containerExtra: '',
  },
  partial: {
    fill:           '#00FF41',
    stroke:         '#003311',
    endpoint:       '#80FF80',
    endpointStroke: '#003311',
    glow:           true,
    glowColor:      'rgba(0, 255, 65, 0.65)',
    containerExtra: '',
  },
  connected: {
    fill:           '#80FF80',
    stroke:         '#005511',
    endpoint:       '#FFFFFF',
    endpointStroke: '#005511',
    glow:           true,
    glowColor:      'rgba(128, 255, 128, 0.95)',
    // Border electric pulses the inner stroke; flow pulses brightness +
    // drop-shadow on the inner pipe SVG (applied via the wrapper below).
    containerExtra: 'tile-border-electric',
  },
};

export function CircuitTile({ tile, connectionState, gridSize, onLeftClick, onRightClick }: Props) {
  // ----- IN / OUT anchors: labelled plates with a directional pipe stub ---- //
  // The pipe behind the IN / OUT label visually shows which side the cell
  // wires into the grid: IN's terminal points East (rotation 1) so its
  // endpoint sits on the right edge at (100, 50); OUT's points West
  // (rotation 3) so its endpoint sits on the left edge at (0, 50). These
  // rotations match the data set by `grid.ts` (anchor tiles) and the
  // pathfinder consumes the same `getEdges('terminal', 1) === [1]` logic.
  if (tile.isAnchor && tile.anchorRole === 'IN') {
    return (
      <div
        className="relative aspect-square bg-vzu-surface border-2 border-vzu-green flex items-center justify-center"
        style={{ boxShadow: '0 0 14px rgba(0, 255, 65, 0.6), inset 0 0 8px rgba(0, 255, 65, 0.25)' }}
      >
        <div className="absolute inset-0">
          <PipeRenderer
            type="terminal"
            rotation={1}
            fillColor="#00FF41"
            strokeColor="#003311"
            endpointColor="#80FF80"
            endpointStrokeColor="#003311"
            glow
            glowColor="rgba(0, 255, 65, 0.7)"
          />
        </div>
        {/* Label badge: opaque dark plate so the IN/OUT label reads cleanly
            against the bright pipe behind it. */}
        <span
          className="relative z-10 text-vzu-green font-black text-sm tracking-[0.25em] px-2 py-0.5 rounded-sm"
          style={{
            background: 'rgba(10, 26, 10, 0.92)',
            border: '1px solid rgba(0, 255, 65, 0.45)',
            boxShadow: '0 0 6px rgba(0, 0, 0, 0.6)',
            textShadow: '0 0 6px rgba(0, 255, 65, 0.55)',
          }}
        >
          IN
        </span>
      </div>
    );
  }
  if (tile.isAnchor && tile.anchorRole === 'OUT') {
    return (
      <div
        className="relative aspect-square bg-vzu-surface border-2 border-vzu-red flex items-center justify-center"
        style={{ boxShadow: '0 0 14px rgba(255, 51, 51, 0.6), inset 0 0 8px rgba(255, 51, 51, 0.25)' }}
      >
        <div className="absolute inset-0">
          <PipeRenderer
            type="terminal"
            rotation={3}
            fillColor="#FF3333"
            strokeColor="#330000"
            endpointColor="#FF8080"
            endpointStrokeColor="#330000"
            glow
            glowColor="rgba(255, 51, 51, 0.7)"
          />
        </div>
        <span
          className="relative z-10 text-vzu-red font-black text-sm tracking-[0.25em] px-2 py-0.5 rounded-sm"
          style={{
            background: 'rgba(26, 10, 10, 0.92)',
            border: '1px solid rgba(255, 51, 51, 0.45)',
            boxShadow: '0 0 6px rgba(0, 0, 0, 0.6)',
            textShadow: '0 0 6px rgba(255, 51, 51, 0.55)',
          }}
        >
          OUT
        </span>
      </div>
    );
  }

  // ----- Regular tile ----- //
  const tier = TIER[connectionState];
  const isConnected = connectionState === 'connected';
  const { play } = useSound();

  // Click pulse: brief scale bump on every rotation. State-driven so the
  // inner SVG rotation transition isn't disrupted (we'd lose the animation
  // if we forced a remount via key).
  const [pulse, setPulse] = useState(1);
  const initialRef = useRef(true);
  useEffect(() => {
    if (initialRef.current) { initialRef.current = false; return; }
    setPulse(1.06);
    const id = window.setTimeout(() => setPulse(1), 130);
    return () => window.clearTimeout(id);
  }, [tile.rotation]);

  const handleClick = () => {
    play('tile_rotate');
    onLeftClick();
  };
  const handleContext = (ev: React.MouseEvent) => {
    ev.preventDefault();
    play('tile_rotate');
    onRightClick();
  };

  return (
    <div
      className={`relative aspect-square cursor-pointer ${tier.containerExtra}`}
      onClick={handleClick}
      onContextMenu={handleContext}
      style={{
        // overflow visible so endpoint circles can bleed into adjacent
        // tiles' boundary, fusing the pipework into a continuous run.
        // We can't use `border` (would push endpoints apart) or a 4-side
        // inset shadow (each tile would draw its right edge AND the next
        // tile's left edge — a 2px doubled line at every shared boundary).
        //
        // Convention: each tile draws TOP + LEFT only. The right side of
        // any tile is drawn by its right neighbour's LEFT shadow; same
        // pattern for bottom. The bottom-row tiles therefore add their own
        // BOTTOM shadow, and the right-column tiles their own RIGHT
        // shadow, so the outer perimeter of the grid still gets a stroke.
        // Net result: every visible cell boundary is exactly 1px wide.
        overflow: 'visible',
        background: '#0A1A0A',
        boxShadow: isConnected
          ? undefined // .tile-border-electric paints its own animated outline
          : tileBorderShadow(tile.row, tile.col, gridSize),
        transform: `scale(${pulse})`,
        transformOrigin: 'center',
        transition: 'transform 130ms ease-out, box-shadow 200ms ease',
      }}
    >
      <div
        className={isConnected ? 'tile-connected-flow' : ''}
        style={{ width: '100%', height: '100%' }}
      >
        <PipeRenderer
          type={tile.type}
          rotation={tile.rotation}
          fillColor={tier.fill}
          strokeColor={tier.stroke}
          endpointColor={tier.endpoint}
          endpointStrokeColor={tier.endpointStroke}
          glow={tier.glow}
          glowColor={tier.glowColor}
        />
      </div>
    </div>
  );
}

/** Returns the inset box-shadow string drawing this cell's tile-grid
 *  outline. Top + left are always painted; bottom and right are only
 *  painted on the bottom row / right column so internal boundaries between
 *  tiles aren't double-stroked.
 *
 *  Each side is `inset` so the shadow is rendered INSIDE the cell box —
 *  zero impact on the box model, neighbouring tiles stay flush. */
function tileBorderShadow(row: number, col: number, gridSize: number): string {
  const COLOR = 'rgba(0, 255, 65, 0.18)';
  const sides: string[] = [
    `inset 1px 0 0 0 ${COLOR}`,   // left
    `inset 0 1px 0 0 ${COLOR}`,   // top
  ];
  if (col === gridSize - 1) sides.push(`inset -1px 0 0 0 ${COLOR}`); // right
  if (row === gridSize - 1) sides.push(`inset 0 -1px 0 0 ${COLOR}`); // bottom
  return sides.join(', ');
}
