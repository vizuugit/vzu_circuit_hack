import { AnimatePresence, motion } from 'framer-motion';
import { useEffect, useState } from 'react';
import VZULogoHero from '../assets/vzu_logo_hero.svg?react';
import type { LocaleStrings } from '../types/messages';

type Props = {
  locale: LocaleStrings;
  onDone: () => void;
};

const STEP_MS = 700;

/**
 * Pre-game splash. Terminal-themed: ASCII brand mark, status line, and a
 * 3 → 2 → 1 → GO countdown that hands control to the playing phase.
 */
export function PrepareScreen({ locale, onDone }: Props) {
  const [count, setCount] = useState(3);

  useEffect(() => {
    if (count === 0) {
      const id = window.setTimeout(onDone, 350);
      return () => window.clearTimeout(id);
    }
    const id = window.setTimeout(() => setCount(c => c - 1), STEP_MS);
    return () => window.clearTimeout(id);
  }, [count, onDone]);

  const heading = locale.preparing_title ?? 'INITIALIZING HACK';
  const goLabel = locale.preparing_go ?? 'GO';
  const subtitle = locale.preparing_subtitle ?? '// establishing secure connection...';

  return (
    <motion.div
      key="prepare"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.2 }}
      className="absolute inset-0 flex items-center justify-center"
    >
      <div className="glass scanlines relative w-[640px] py-12 px-10 flex flex-col items-center gap-6 border border-vzu-green/30">
        <VZULogoHero
          className="text-vzu-green w-80 h-auto"
          style={{ filter: 'drop-shadow(0 0 30px rgba(0, 255, 65, 0.45))' }}
        />
        <p className="font-mono text-vzu-green text-sm uppercase tracking-[0.4em] glow-green-soft">
          {heading}
        </p>
        <AnimatePresence mode="wait">
          <motion.div
            key={count}
            initial={{ scale: 1.4, opacity: 0 }}
            animate={{ scale: 1, opacity: 1 }}
            exit={{ scale: 0.6, opacity: 0 }}
            transition={{ duration: 0.28, ease: 'easeOut' }}
            className="font-mono text-7xl font-black tabular-nums leading-none"
            style={{
              color: count === 0 ? '#80FF80' : '#00FF41',
              textShadow:
                count === 0
                  ? '0 0 28px rgba(128, 255, 128, 1), 0 0 48px rgba(0, 255, 65, 0.7)'
                  : '0 0 18px rgba(0, 255, 65, 0.7)',
            }}
          >
            {count > 0 ? count : goLabel}
          </motion.div>
        </AnimatePresence>
        <div className="font-mono text-[11px] text-vzu-text-muted tracking-widest">
          {subtitle}
        </div>
      </div>
    </motion.div>
  );
}
