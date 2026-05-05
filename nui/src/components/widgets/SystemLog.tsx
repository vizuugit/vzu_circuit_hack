import type { LocaleStrings } from '../../types/messages';

type Props = { locale: LocaleStrings };

const LINES: Array<{ key: string; fallback: string; tone: 'dim' | 'normal' | 'green' | 'bright' | 'muted' }> = [
  { key: 'syslog_01', fallback: 'connecting...',         tone: 'dim'    },
  { key: 'syslog_02', fallback: 'access: granted',       tone: 'green'  },
  { key: 'syslog_03', fallback: 'routing signal',        tone: 'normal' },
  { key: 'syslog_04', fallback: 'encryption: weak',      tone: 'normal' },
  { key: 'syslog_05', fallback: 'bypass: initiated',     tone: 'green'  },
  { key: 'syslog_06', fallback: 'find the path',         tone: 'bright' },
  { key: 'syslog_07', fallback: '...',                   tone: 'muted'  },
  { key: 'syslog_08', fallback: 'awaiting connection...', tone: 'muted'  },
];

const TONE_CLASS: Record<string, string> = {
  dim:    'text-vzu-text-dim',
  normal: 'text-vzu-text',
  green:  'text-vzu-green',
  bright: 'text-vzu-green-bright',
  muted:  'text-vzu-text-muted',
};

export function SystemLog({ locale }: Props) {
  const header = locale.syslog_header ?? '// target-system.log';
  return (
    <div className="bg-vzu-surface border border-vzu-panel-border p-3 flex-1 min-h-0 overflow-hidden">
      <div className="text-[10px] text-vzu-text-muted mb-2 font-mono">
        {header}
      </div>
      <div className="font-mono text-[11px] leading-relaxed flex flex-col gap-0.5">
        {LINES.map((l, i) => (
          <div key={l.key} className={`${TONE_CLASS[l.tone]} flex items-baseline gap-2`}>
            <span className="text-vzu-text-muted shrink-0">
              {String(i + 1).padStart(2, '0')}
            </span>
            <span>&gt;&gt;&gt; {locale[l.key] ?? l.fallback}</span>
          </div>
        ))}
      </div>
    </div>
  );
}
