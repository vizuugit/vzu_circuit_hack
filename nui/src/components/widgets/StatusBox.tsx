import { ClockIcon, CodeIcon, LinkIcon } from './icons';
import type { LocaleStrings } from '../../types/messages';

type Props = {
  /** Remaining time in milliseconds. */
  remainingMs: number;
  /** Tiles currently reachable from IN. */
  connected: number;
  /** Tiles on the canonical IN→OUT walk. */
  totalNodes: number;
  locale: LocaleStrings;
};

function formatTime(ms: number): string {
  const total = Math.max(0, Math.ceil(ms / 1000));
  const m = Math.floor(total / 60);
  const s = total % 60;
  if (m === 0) return `${s}s`;
  return `${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
}

export function StatusBox({ remainingMs, connected, totalNodes, locale }: Props) {
  const danger = remainingMs > 0 && remainingMs < 5000;
  // `connected` (= partialReach BFS size from IN) can legitimately exceed
  // the canonical walk length when the player rotates filler tiles into
  // dead-end branches that get reached from IN but never lead to OUT.
  // Display-cap it so the readout never reads "16/10" — that ratio breaks
  // the player's mental model of progress.
  const safeTotal = Math.max(1, totalNodes);
  const cappedConnected = Math.max(0, Math.min(connected, safeTotal));
  return (
    <div className="bg-vzu-surface border border-vzu-panel-border p-3">
      <h3 className="text-vzu-text-dim text-[10px] font-bold tracking-[0.3em] mb-3 uppercase">
        {locale.status ?? 'STATUS'}
      </h3>
      <div className="flex flex-col gap-2 text-xs">
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-2 text-vzu-text-dim">
            <ClockIcon className="text-vzu-green-dim" />
            <span>{locale.tempo ?? 'TIME'}</span>
          </div>
          <span
            className={`font-mono font-bold tabular-nums ${danger ? 'text-vzu-red glow-red' : 'text-vzu-green glow-green-soft'}`}
          >
            {formatTime(remainingMs)}
          </span>
        </div>
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-2 text-vzu-text-dim">
            <LinkIcon className="text-vzu-green-dim" />
            <span>{locale.conectividade ?? 'CONNECTIVITY'}</span>
          </div>
          <span className="text-vzu-green font-mono tabular-nums">
            {cappedConnected}<span className="text-vzu-text-muted">/{safeTotal}</span>
          </span>
        </div>
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-2 text-vzu-text-dim">
            <CodeIcon className="text-vzu-green-dim" />
            <span>{locale.nos_ativos ?? 'ACTIVE NODES'}</span>
          </div>
          <span className="text-vzu-green font-mono">{safeTotal}</span>
        </div>
      </div>
    </div>
  );
}
