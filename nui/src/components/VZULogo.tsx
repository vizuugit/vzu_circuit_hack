import { motion } from 'framer-motion';
import VZULogoTerminal from '../assets/vzu_logo_terminal.svg?react';

type Props = {
  className?: string;
  /** Tailwind size class for width. Height auto-scales via the SVG viewBox. */
  size?: string;
  /** Show a small caption next to the mark. */
  showCaption?: boolean;
  /** Optional colour class (currentColor). */
  colorClass?: string;
};

/**
 * Compact VZU corner watermark — the terminal-styled SVG mark, tinted via
 * currentColor. Replaces the v1 PNG-with-fallback dance: an inline SVG can
 * never 404, never paints a gray box, and tints cleanly with the theme.
 */
export function VZULogo({
  className = '',
  size = 'w-24',
  showCaption = false,
  colorClass = 'text-vzu-green-dim',
}: Props) {
  return (
    <motion.div
      className={`flex items-center gap-2 select-none ${className} ${colorClass}`}
      initial={{ opacity: 0, y: 4 }}
      animate={{ opacity: 0.6, y: 0 }}
      whileHover={{ opacity: 1 }}
      transition={{ duration: 0.4, ease: 'easeOut' }}
      style={{ filter: 'drop-shadow(0 0 8px rgba(0, 255, 65, 0.35))' }}
    >
      <VZULogoTerminal className={`${size} h-auto`} />
      {showCaption ? (
        <span className="font-mono uppercase tracking-[0.25em] text-[10px] text-vzu-text-muted">
          VECTOR ZEN UNDERGROUND
        </span>
      ) : null}
    </motion.div>
  );
}
