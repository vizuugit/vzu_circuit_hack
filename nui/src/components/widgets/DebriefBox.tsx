import { LightbulbIcon } from './icons';
import type { LocaleStrings } from '../../types/messages';

type Props = {
  difficulty: string;
  locale: LocaleStrings;
};

const KEY_BY_DIFFICULTY: Record<string, string> = {
  easy:   'debrief_easy',
  medium: 'debrief_medium',
  hard:   'debrief_hard',
};

const FALLBACK: Record<string, string> = {
  easy:   'Residential firewall, tier 1. Simple bypass, weak encryption.',
  medium: 'Corporate network, tier 2. Multi-node routing, medium encryption.',
  hard:   'Military-grade firewall, tier 3. Many nodes, high complexity. Proceed with care.',
};

export function DebriefBox({ difficulty, locale }: Props) {
  const key = KEY_BY_DIFFICULTY[difficulty];
  const text = (key && locale[key]) ?? FALLBACK[difficulty] ?? '';
  return (
    <div className="bg-vzu-surface border border-vzu-panel-border p-3">
      <div className="flex items-center gap-2 mb-2">
        <LightbulbIcon className="text-vzu-green-bright" size={13} />
        <h3 className="text-vzu-green text-[10px] font-bold tracking-[0.3em]">
          {locale.debrief ?? 'DEBRIEF'}
        </h3>
      </div>
      <p className="text-vzu-text text-[11px] leading-relaxed font-mono">{text}</p>
    </div>
  );
}
