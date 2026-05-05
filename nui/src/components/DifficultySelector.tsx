import { motion } from 'framer-motion';
import type { DifficultyData, DifficultyKey, LocaleStrings } from '../types/messages';

type Props = {
  difficulties: Record<string, DifficultyData>;
  locale: LocaleStrings;
  onPick: (key: DifficultyKey) => void;
};

const ORDER: DifficultyKey[] = ['easy', 'medium', 'hard'];

const LABEL_KEYS: Record<string, string> = {
  easy:   'difficulty_easy',
  medium: 'difficulty_medium',
  hard:   'difficulty_hard',
};
const DESC_KEYS: Record<string, string> = {
  easy:   'difficulty_easy_desc',
  medium: 'difficulty_medium_desc',
  hard:   'difficulty_hard_desc',
};

export function DifficultySelector({ difficulties, locale, onPick }: Props) {
  const keys = ORDER.filter(k => difficulties[k]);
  const title = locale.select_difficulty ?? 'SELECIONE A DIFICULDADE';

  return (
    <motion.div
      key="select"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.2 }}
      className="absolute inset-0 flex items-center justify-center"
    >
      <div className="glass scanlines relative w-[680px] py-10 px-10 border border-vzu-green/30">
        <div className="font-mono text-vzu-green-bright text-2xl font-black tracking-[0.4em] glow-green flex items-center gap-3 justify-center mb-2">
          <span>{`>_`}</span> CIRCUIT HACK
        </div>
        <h2 className="font-mono text-center text-vzu-green text-xs uppercase tracking-[0.5em] mb-8 glow-green-soft">
          {title}
        </h2>
        <div className="grid grid-cols-3 gap-3">
          {keys.map(k => {
            const data = difficulties[k];
            const label = locale[LABEL_KEYS[k] ?? ''] ?? data.label ?? k.toUpperCase();
            const desc  = locale[DESC_KEYS[k] ?? ''] ?? `${data.gridSize}x${data.gridSize} — ${(data.timeLimitMs / 1000) | 0}s`;
            return (
              <motion.button
                key={k}
                whileHover={{ y: -2 }}
                whileTap={{ scale: 0.98 }}
                onClick={() => onPick(k)}
                className="group relative flex flex-col items-start gap-2 py-5 px-4 bg-vzu-surface border border-vzu-panel-border hover:border-vzu-green transition-colors text-left"
              >
                <div className="text-[10px] tracking-[0.3em] text-vzu-text-muted font-mono">
                  // tier_{k}
                </div>
                <div className="text-2xl font-mono font-black tracking-[0.2em] text-vzu-green group-hover:text-vzu-green-bright glow-green-soft uppercase">
                  {label}
                </div>
                <div className="text-[11px] font-mono text-vzu-text-dim">
                  {desc}
                </div>
                <div className="text-[10px] font-mono text-vzu-text-muted mt-1">
                  &gt; clicks: {data.minClicks}–{data.maxClicks}
                </div>
              </motion.button>
            );
          })}
        </div>
      </div>
    </motion.div>
  );
}
