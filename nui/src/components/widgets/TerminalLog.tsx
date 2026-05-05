import { useEffect, useState } from 'react';
import { CloseIcon } from './icons';
import type { LocaleStrings } from '../../types/messages';

type Props = { locale: LocaleStrings };

const TERMINAL_LINES: Array<{ key: string; fallback: string }> = [
  { key: 'log_inicializando', fallback: '> initializing hack...' },
  { key: 'log_conectando',    fallback: '> connecting to target' },
  { key: 'log_sinal',         fallback: '> signal detected'      },
  { key: 'log_roteie',        fallback: '> route the circuit'    },
  { key: 'log_completar',     fallback: '> to complete the hack' },
];

const REVEAL_INTERVAL_MS = 320;

/** Live terminal panel with progressively-revealed lines and a blinking
 *  block cursor on the last row. Reveals one line every REVEAL_INTERVAL_MS
 *  starting at mount. */
export function TerminalLog({ locale }: Props) {
  const [shown, setShown] = useState(0);
  useEffect(() => {
    if (shown >= TERMINAL_LINES.length) return;
    const id = window.setTimeout(() => setShown(s => s + 1), REVEAL_INTERVAL_MS);
    return () => window.clearTimeout(id);
  }, [shown]);

  const title = locale.terminal_title ?? 'TERMINAL';

  return (
    <div className="bg-vzu-surface border border-vzu-panel-border p-3">
      <div className="flex justify-between items-center mb-2">
        <h3 className="text-vzu-green text-[10px] font-bold tracking-[0.3em]">{title}</h3>
        <button
          type="button"
          tabIndex={-1}
          aria-label="close terminal"
          className="text-vzu-text-muted hover:text-vzu-text-dim cursor-default"
          onClick={(e) => e.preventDefault()}
        >
          <CloseIcon size={12} />
        </button>
      </div>
      <div className="font-mono text-[11px] flex flex-col gap-0.5">
        {TERMINAL_LINES.slice(0, shown).map(l => (
          <div key={l.key} className="text-vzu-green">
            {locale[l.key] ?? l.fallback}
          </div>
        ))}
        {shown >= TERMINAL_LINES.length ? (
          <div className="text-vzu-green cursor-block">&gt;</div>
        ) : null}
      </div>
    </div>
  );
}
