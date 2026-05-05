import { PIECES, type PieceType } from '../../utils/pieces';

type Props = {
  type: PieceType;
  rotation: number;
  fillColor: string;
  strokeColor: string;
  endpointColor: string;
  endpointStrokeColor?: string;
  glow?: boolean;
  glowColor?: string;
};

// ---------------------------------------------------------------------------
// Pipe Dream geometry constants. Everything below is in 100×100 viewBox
// units. Pipe width is 18 → walls at x = 41 / 59 (centred on x=50). Endpoint
// circles sit at the edge midpoint with radius 11 so they fully cover the
// half-width of the pipe (18 / 2 = 9) and bleed slightly past the tile
// boundary, meeting their neighbour's endpoint pixel-perfect.
// ---------------------------------------------------------------------------
const PIPE_W       = 18;
const PIPE_HALF    = PIPE_W / 2;          // 9
const CENTER       = 50;
const ENDPOINT_R   = 11;                  // > PIPE_HALF so the endpoint
                                          // visually caps the pipe end.
const NEAR  = CENTER - PIPE_HALF;         // 41
const FAR   = CENTER + PIPE_HALF;         // 59

/**
 * Single-path outline polygon for each piece type at rotation 0. Drawing a
 * single closed `<path>` (instead of multiple overlapping `<rect>`s) means
 * the stroke traces only the EXTERIOR of the union shape — no internal
 * lines visible where rectangles would otherwise overlap.
 *
 * All polygons are wound clockwise from the top-left of the vertical pipe.
 */
const PIPE_PATHS: Record<PieceType, string> = {
  // Full vertical pipe, edge-to-edge (N → S).
  straight:    `M ${NEAR} 0 L ${FAR} 0 L ${FAR} 100 L ${NEAR} 100 Z`,

  // L-shape: vertical pipe (top to centre) + horizontal pipe (centre to E).
  curve:       `M ${NEAR} 0 L ${FAR} 0 L ${FAR} ${NEAR} L 100 ${NEAR} L 100 ${FAR} L ${NEAR} ${FAR} Z`,

  // T: vertical (top to centre) + full horizontal arm.
  't-junction':`M ${NEAR} 0 L ${FAR} 0 L ${FAR} ${NEAR} L 100 ${NEAR} L 100 ${FAR} L 0 ${FAR} L 0 ${NEAR} L ${NEAR} ${NEAR} Z`,

  // Plus: full vertical + full horizontal.
  cross:       `M ${NEAR} 0 L ${FAR} 0 L ${FAR} ${NEAR} L 100 ${NEAR} L 100 ${FAR} L ${FAR} ${FAR} L ${FAR} 100 L ${NEAR} 100 L ${NEAR} ${FAR} L 0 ${FAR} L 0 ${NEAR} L ${NEAR} ${NEAR} Z`,

  // Half-pipe N → centre. Used only by IN/OUT anchors (rendered as plates
  // by CircuitTile, but the legend draws this so the icon roster stays
  // visually consistent).
  terminal:    `M ${NEAR} 0 L ${FAR} 0 L ${FAR} ${FAR} L ${NEAR} ${FAR} Z`,
};

/** Edge-midpoint endpoint coordinates. Sit AT the tile boundary (0 / 100)
 *  so neighbouring tiles' endpoints overlap and visually merge. */
const ENDPOINT_POSITIONS: Record<number, { x: number; y: number }> = {
  0: { x: 50, y:   0 },
  1: { x: 100, y: 50 },
  2: { x: 50, y: 100 },
  3: { x:  0, y: 50 },
};

export function PipeRenderer({
  type,
  rotation,
  fillColor,
  strokeColor,
  endpointColor,
  endpointStrokeColor,
  glow = false,
  glowColor,
}: Props) {
  const baseEdges = PIECES[type].baseEdges;
  const filterStr = glow
    ? `drop-shadow(0 0 10px ${glowColor ?? fillColor}) drop-shadow(0 0 20px ${glowColor ?? fillColor}66)`
    : 'none';

  return (
    <svg
      viewBox="0 0 100 100"
      className="w-full h-full"
      preserveAspectRatio="xMidYMid meet"
      style={{ overflow: 'visible', display: 'block' }}
    >
      <g
        style={{
          // Use the SVG viewBox as the transform reference (the default for
          // SVG elements anyway, but stated explicitly so older Chromium
          // builds in FiveM's CEF don't fall back to fill-box).
          transformBox: 'view-box',
          // Absolute viewBox coordinates for the pivot — the geometric
          // centre of the cell. With `view-box`, this resolves to (50, 50)
          // in the SVG's own coordinate system, REGARDLESS of where the
          // children's bounding box happens to be. The previous version
          // used `fill-box` + `center`, which on asymmetric shapes (like
          // `terminal` whose bbox is the upper half-pipe only) computed
          // the pivot off-centre and the piece "walked" when rotated.
          transformOrigin: '50px 50px',
          transform: `rotate(${rotation * 90}deg)`,
          transition: 'transform 0.25s cubic-bezier(0.16, 1, 0.3, 1)',
          willChange: 'transform',
          filter: filterStr,
        }}
      >
        {/* Invisible bbox anchor: a transparent 100×100 rect that forces
            the rotation group's geometric centre onto (50, 50) regardless
            of the actual pipe shape. Belt-and-suspenders alongside the
            `view-box` transform-box above — covers any browser that
            silently falls back to `fill-box`. */}
        <rect
          x={0} y={0} width={100} height={100}
          fill="transparent"
          stroke="none"
          pointerEvents="none"
        />

        {/* Pipe body: single closed path, fill + stroke, rounded joins. */}
        <path
          d={PIPE_PATHS[type]}
          fill={fillColor}
          stroke={strokeColor}
          strokeWidth={2}
          strokeLinejoin="round"
          strokeLinecap="round"
          style={{ transition: 'fill 200ms ease, stroke 200ms ease' }}
        />

        {/* Endpoints: circles AT the tile boundary on each connected edge.
            Drawn after the pipe body so their stroke caps the pipe end
            cleanly. Adjacent tiles' endpoint circles meet at the shared
            edge and visually fuse. */}
        {baseEdges.map(edge => {
          const p = ENDPOINT_POSITIONS[edge];
          return (
            <circle
              key={`endpoint-${edge}`}
              cx={p.x}
              cy={p.y}
              r={ENDPOINT_R}
              fill={endpointColor}
              stroke={endpointStrokeColor ?? strokeColor}
              strokeWidth={2}
              className={glow ? 'endpoint-connected' : undefined}
              style={{ transition: 'fill 200ms ease' }}
            />
          );
        })}
      </g>
    </svg>
  );
}
