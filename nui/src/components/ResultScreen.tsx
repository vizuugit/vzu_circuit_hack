import { motion } from 'framer-motion';
import { useEffect } from 'react';
import VZULogoTerminal from '../assets/vzu_logo_terminal.svg?react';
import { useSound } from '../hooks/useSound';
import type { LocaleStrings } from '../types/messages';

type Props = {
  success: boolean;
  timeMs: number;
  reason?: string;
  locale: LocaleStrings;
  onDone: () => void;
  /** ms before auto-close. Default 3500. */
  autoCloseMs?: number;
  showBranding?: boolean;
};

export function ResultScreen({ success, timeMs, reason, locale, onDone, autoCloseMs = 3500, showBranding = true }: Props) {
  const { play, stopLoop } = useSound();

  // Fire the result SFX exactly once on mount; the parent re-mounts a fresh
  // ResultScreen on every transition so this isn't re-running per `success`.
  // We also stop any leftover loop owned by this hook instance — the
  // PlayingShell's lock-in loop is owned by a SIBLING hook instance, so the
  // call here is defensive only (no-ops if no loop exists for this hook).
  useEffect(() => {
    stopLoop();
    play(success ? 'success' : 'fail');
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    const id = window.setTimeout(onDone, autoCloseMs);
    return () => window.clearTimeout(id);
  }, [onDone, autoCloseMs]);

  const accent = success ? 'var(--vzu-green-bright)' : 'var(--vzu-red)';
  const titleKey = success ? 'acesso_concedido' : 'acesso_negado';
  const fallbackTitle = success ? 'ACCESS GRANTED' : 'ACCESS DENIED';
  const subtitle = success
    ? `> ${locale.success_subtitle ?? 'connection established'}`
    : `> ${reasonLabel(reason, locale)}`;

  return (
    <motion.div
      key="result"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.22 }}
      className="absolute inset-0 flex items-center justify-center"
    >
      <div
        className="glass scanlines relative w-[560px] py-12 px-10 flex flex-col items-center gap-4 border-2"
        style={{ borderColor: accent, boxShadow: `0 0 50px ${accent}55` }}
      >
        <motion.div
          animate={success ? { scale: [1, 1.06, 1] } : { x: [0, -10, 10, -8, 8, 0] }}
          transition={{ duration: success ? 0.6 : 0.45 }}
          className="flex items-center justify-center w-20 h-20 border-2 rounded-sm"
          style={{
            borderColor: accent,
            background: `${accent}14`,
            boxShadow: `0 0 26px ${accent}, inset 0 0 20px ${accent}55`,
          }}
        >
          <span className="font-mono text-4xl font-black" style={{ color: accent, textShadow: `0 0 12px ${accent}` }}>
            {success ? '✓' : '✕'}
          </span>
        </motion.div>

        <h1
          className="font-mono font-black text-3xl uppercase tracking-[0.3em]"
          style={{ color: accent, textShadow: `0 0 18px ${accent}aa` }}
        >
          {locale[titleKey] ?? fallbackTitle}
        </h1>
        <p className="font-mono text-sm text-vzu-text-dim tracking-widest">
          {subtitle}
        </p>

        <div className="mt-3 flex items-baseline gap-3 font-mono">
          <span className="text-[10px] uppercase tracking-[0.3em] text-vzu-text-muted">
            {locale.tempo ?? 'TIME'}
          </span>
          <span className="text-2xl tabular-nums text-vzu-text">
            {(timeMs / 1000).toFixed(2)}s
          </span>
        </div>

        {showBranding ? (
          <div className="mt-3 flex flex-col items-center gap-1">
            <VZULogoTerminal
              className="text-vzu-green opacity-70 w-32 h-auto"
              style={{ filter: 'drop-shadow(0 0 12px rgba(0, 255, 65, 0.4))' }}
            />
            <span className="font-mono uppercase tracking-[0.3em] text-[10px] text-vzu-text-muted mt-1">
              VZU — VECTOR ZEN UNDERGROUND
            </span>
          </div>
        ) : null}
      </div>
    </motion.div>
  );
}

function reasonLabel(reason: string | undefined, locale: LocaleStrings): string {
  switch (reason) {
    case 'timeout':       return locale.fail_timeout ?? 'time expired';
    case 'escape':        return locale.fail_escape  ?? 'cancelled';
    case 'rate_limited':  return locale.err_rate_limited ?? 'too many attempts';
    case 'too_fast':
    case 'bad_payload':
    case 'session_mismatch':
      return locale.fail_unknown ?? 'validation failed';
    default:
      return locale.fail_unknown ?? 'validation failed';
  }
}
