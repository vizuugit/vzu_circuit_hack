import SpinnerTerminal from '../../assets/spinner_terminal.svg?react';
import type { LocaleStrings } from '../../types/messages';

type Props = {
  /** 0..1 lock-in progress while a valid path is held. */
  lockInProgress: number;
  pathFound: boolean;
  onCancel: () => void;
  onRestart: () => void;
  locale: LocaleStrings;
};

export function BottomBar({ lockInProgress, pathFound, onCancel, onRestart, locale }: Props) {
  const pct = Math.round(lockInProgress * 100);
  const fillRatio = pathFound ? lockInProgress : 0;
  return (
    <div className="flex items-center gap-3 mt-2">
      <button
        type="button"
        onClick={onCancel}
        className="px-4 py-2 border border-vzu-panel-border bg-vzu-panel text-vzu-text-dim hover:text-vzu-red hover:border-vzu-red text-xs font-mono tracking-[0.2em] transition-colors whitespace-nowrap"
      >
        {locale.esc_cancelar ?? '[ESC] cancel'}
      </button>

      {/* Mid section: HACKING label + REAL progress bar (a div whose width
          tracks lockInProgress, not block characters with a fixed natural
          width). `flex-1` here AND on the inner bar wrapper lets the bar
          stretch the full available space between the two action buttons. */}
      <div className="flex-1 bg-vzu-surface border border-vzu-panel-border px-4 py-2 flex items-center gap-3 min-w-0">
        <SpinnerTerminal
          className={`w-4 h-4 text-vzu-green-bright shrink-0 ${pathFound ? 'animate-spin' : 'opacity-40'}`}
          style={{ animationDuration: '2s' }}
        />
        <span className="text-vzu-green text-[11px] font-bold tracking-[0.35em] glow-green-soft whitespace-nowrap shrink-0">
          {locale.hackeando ?? 'HACKING...'}
        </span>

        {/* The actual bar: a flex-1 track with an absolutely positioned fill
            that animates its width. Replaces the block-char ProgressBar
            whose natural pixel width was fixed at `segments × char-width`. */}
        <div className="flex-1 h-3 bg-vzu-bg border border-vzu-panel-border relative overflow-hidden">
          <div
            className="absolute inset-y-0 left-0 transition-[width] duration-100 ease-linear"
            style={{
              width: `${fillRatio * 100}%`,
              background: 'linear-gradient(90deg, #00FF41 0%, #80FF80 100%)',
              boxShadow: '0 0 12px rgba(0, 255, 65, 0.6)',
            }}
          />
        </div>

        <span
          className="text-vzu-green-bright font-mono tabular-nums text-sm font-bold whitespace-nowrap text-right shrink-0"
          style={{ minWidth: '3.5ch' }}
        >
          {pct}%
        </span>
      </div>

      <button
        type="button"
        onClick={onRestart}
        className="px-4 py-2 border border-vzu-panel-border bg-vzu-panel text-vzu-text-dim hover:text-vzu-green hover:border-vzu-green text-xs font-mono tracking-[0.2em] transition-colors whitespace-nowrap"
      >
        {locale.r_reiniciar ?? '[R] restart'}
      </button>
    </div>
  );
}
