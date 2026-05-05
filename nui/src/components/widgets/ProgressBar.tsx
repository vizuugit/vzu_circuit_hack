type Props = {
  /** 0..1 fill ratio. */
  value: number;
  /** Number of segments to render. */
  segments?: number;
};

/** Block-style progress bar — uses ▮▯ characters in a div for the
 *  authentic terminal look. Fill ratio rounds DOWN to keep the displayed
 *  segments deterministic with respect to the numeric percentage. */
export function ProgressBar({ value, segments = 16 }: Props) {
  const v = Math.max(0, Math.min(1, value));
  const filled = Math.floor(v * segments);
  const empty = segments - filled;
  return (
    <div className="font-mono text-vzu-green-bright tracking-tight" style={{ filter: 'drop-shadow(0 0 4px rgba(0,255,65,0.6))' }}>
      <span className="text-vzu-green-bright">{'█'.repeat(filled)}</span>
      <span className="text-vzu-text-muted">{'░'.repeat(empty)}</span>
    </div>
  );
}
