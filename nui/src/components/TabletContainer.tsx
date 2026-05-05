import { useState, type ReactNode } from 'react';
// WebP at q90 — visually indistinguishable from the source PNG but ~10×
// smaller, which matters because the asset is inlined as a data URI in the
// JS bundle (assetsInlineLimit in vite.config.ts).
import tabletFrameUrl from '../assets/tablet_frame.webp';

type Props = {
  children: ReactNode;
};

/**
 * Floating tablet frame that wraps every gameplay phase. The asset is a
 * WebP with a true transparent screen cutout; `children` render BEHIND the
 * tablet image on a black backplate, with the bezel artwork overlaying the
 * rectangular UI edges so its rounded corners do the masking.
 *
 * Screen-area insets below were measured against the actual transparent
 * region of `src/assets/tablet_frame.webp` (1400 × 875). Re-run the
 * Pillow probe in the agent transcript if the asset is replaced with a
 * differently-proportioned tablet — the values must match the new
 * cutout bounds or the UI will visibly clip into the bezel.
 *
 * Layout strategy: we use the `<img>` itself as the size anchor (its
 * `width: min(1400px, 92vw)` plus natural aspect ratio gives the wrapper
 * its dimensions). This avoids CSS `aspect-ratio` which has been known to
 * misbehave in older Chromium / CEF builds.
 */
const INSET = {
  top:    '14%',
  left:   '9%',
  right:  '9%',
  bottom: '12.5%',
} as const;

export function TabletContainer({ children }: Props) {
  const [imgFailed, setImgFailed] = useState(false);

  return (
    <div className="fixed inset-0 flex items-center justify-center pointer-events-auto z-10">
      {/* Backdrop: a faint haze so the GTA scene stays mostly readable —
          the player must still spot incoming threats while hacking.
          ~12% black tint, no blur. Adjust the alpha here if you want the
          tablet to pop more (higher alpha = darker world). */}
      <div className="absolute inset-0 bg-black/[0.12]" />

      {/* Tablet wrapper: an inline-block whose dimensions follow the <img>.
          When the image fails to load we render an explicit width/height
          fallback so the children are still positioned correctly. */}
      <div
        className="relative inline-block"
        style={{
          filter: 'drop-shadow(0 30px 80px rgba(0, 0, 0, 0.9))',
          width: imgFailed ? 'min(1400px, 92vw)' : undefined,
          height: imgFailed ? 'min(885px, calc(92vw / 1.581))' : undefined,
          maxHeight: '92vh',
        }}
      >
        {/* Children render BEHIND the tablet PNG. The PNG has a true
            transparent screen cutout with rounded corners, so the bezel
            artwork naturally masks the rectangular edges of the UI. */}
        <div
          className="absolute overflow-hidden bg-black"
          style={{
            top:    INSET.top,
            left:   INSET.left,
            right:  INSET.right,
            bottom: INSET.bottom,
          }}
        >
          {children}
        </div>

        {/* Tablet frame PNG on top. `pointer-events-none` so clicks pass
            through to the UI behind. The PNG sets the wrapper's
            dimensions via its `width` + natural aspect ratio. */}
        <img
          src={tabletFrameUrl}
          alt=""
          className="relative block pointer-events-none select-none"
          style={{
            width: 'min(1400px, 92vw)',
            height: 'auto',
            maxHeight: '92vh',
            display: imgFailed ? 'none' : 'block',
          }}
          draggable={false}
          onError={() => setImgFailed(true)}
        />

        {/* Fallback bezel — only paints when the PNG fails to load. */}
        {imgFailed ? (
          <div
            className="absolute inset-0 border-2 border-vzu-green rounded-2xl pointer-events-none"
            style={{ boxShadow: '0 0 24px rgba(0, 255, 65, 0.4)' }}
          />
        ) : null}
      </div>
    </div>
  );
}
