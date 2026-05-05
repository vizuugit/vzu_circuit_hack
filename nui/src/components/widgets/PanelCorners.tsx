import CornerTL from '../../assets/corner_tl.svg?react';
import CornerTR from '../../assets/corner_tr.svg?react';
import CornerBL from '../../assets/corner_bl.svg?react';
import CornerBR from '../../assets/corner_br.svg?react';

type Props = {
  /** Tailwind colour class (e.g. `text-vzu-green` / `text-vzu-green-dim`). */
  className?: string;
  /** Tailwind size class (e.g. `w-5 h-5`). */
  size?: string;
};

/** Cyberpunk corner brackets that decorate the four corners of a panel.
 *  Wrap inside an element with `position: relative` so they anchor to its
 *  edges. Uses `currentColor`, so colour is inherited from the wrapper or
 *  overridden via `className`. */
export function PanelCorners({
  className = 'text-vzu-green',
  size = 'w-5 h-5',
}: Props) {
  return (
    <div className={`pointer-events-none absolute inset-0 ${className}`} aria-hidden>
      <CornerTL className={`absolute top-0 left-0 ${size}`} />
      <CornerTR className={`absolute top-0 right-0 ${size}`} />
      <CornerBL className={`absolute bottom-0 left-0 ${size}`} />
      <CornerBR className={`absolute bottom-0 right-0 ${size}`} />
    </div>
  );
}
