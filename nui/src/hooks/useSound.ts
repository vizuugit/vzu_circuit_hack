import { useCallback, useEffect, useRef } from 'react';
import { fetchNui } from './useNUI';
import type { SoundConfig } from '../types/messages';

declare const GetParentResourceName: () => string;

// Bridges any console.log/warn/error in this module straight back to the
// FiveM F8 console via a Lua-side `sfxLog` callback. Lets the user diagnose
// SFX issues without enabling NUI devtools (which is gated in production).
function sfxLog(msg: string, level: 'log' | 'warn' | 'error' = 'log') {
  // eslint-disable-next-line no-console
  console[level](msg);
  // Fire-and-forget; don't block the audio path on a failed POST.
  void fetchNui('sfxLog', { msg, level }).catch(() => { /* no-op */ });
}

// ---------------------------------------------------------------------------
// SFX layer for the Circuit Hack NUI.
//
// Audio assets ship in `sounds/*.mp3` at the resource root and are referenced
// by relative URL from the bundled NUI HTML at `nui/dist/index.html` — a
// `../../sounds/<name>.mp3` walk lands on the right file under the FiveM
// CEF resource virtual filesystem.
//
// Browser autoplay policy:
//   The very first `audio.play()` may reject until the page receives a user
//   gesture. In FiveM CEF the puzzle is opened immediately after a player
//   interaction (target click / keypress) and the difficulty selector or
//   first tile click furnishes the gesture, so production paths never hit
//   the rejection. The `.catch(() => {})` swallows the rare dev-mode case.
//
// Memory:
//   Per-event Audio elements are cached for the lifetime of the page so we
//   don't re-decode mp3s on every play. One-shots are cloned (cheap, just a
//   copy of the element shell) so they can overlap; loops use the cached
//   instance directly.
// ---------------------------------------------------------------------------

const SOUND_NAMES = [
  'tile_rotate',
  'path_partial',
  'path_complete',
  'lock_in_loop',
  'success',
  'fail',
] as const;

export type SoundName = typeof SOUND_NAMES[number];

const DEFAULT_CONFIG: SoundConfig = {
  enabled: true,
  masterVolume: 0.6,
  volumes: {
    tile_rotate:   0.5,
    path_partial:  0.6,
    path_complete: 0.8,
    lock_in_loop:  0.4,
    success:       0.9,
    fail:          0.7,
  },
  allowMute: true,
};

// Module-scoped state. Components share one mute/config across the app —
// the hook is a thin per-instance wrapper that exposes play/playLoop/stopLoop.
let globalSoundConfig: SoundConfig = { ...DEFAULT_CONFIG };
let muted = false;
const audioCache: Record<string, HTMLAudioElement> = {};

/** Replace (merging-in) the active SFX config. Called by App.tsx when the
 *  Lua-side `data.sounds` payload arrives via `SendNUIMessage('open')`. */
export function setSoundConfig(partial: Partial<SoundConfig>): void {
  globalSoundConfig = {
    ...globalSoundConfig,
    ...partial,
    volumes: { ...globalSoundConfig.volumes, ...(partial.volumes ?? {}) },
  };
}

export function getSoundConfig(): SoundConfig {
  return globalSoundConfig;
}

export function toggleMute(): boolean {
  muted = !muted;
  return muted;
}

export function isMuted(): boolean {
  return muted;
}

function getResourceName(): string {
  try {
    if (typeof GetParentResourceName === 'function') return GetParentResourceName();
  } catch {
    // GetParentResourceName isn't bound in browser-dev mode.
  }
  return 'vzu_circuit_hack';
}

function audioPath(name: SoundName | string): string {
  // Use the absolute CFX NUI URL so the audio works regardless of how the
  // page was navigated to (relative paths sometimes resolve to the wrong
  // base in CEF, e.g. when the bundle is hot-reloaded).
  // Files declared in `fxmanifest.files` are reachable at
  // `https://cfx-nui-<resource>/<path>`.
  return `https://cfx-nui-${getResourceName()}/sounds/${name}.mp3`;
}

function getOrCreateAudio(name: SoundName | string): HTMLAudioElement {
  let el = audioCache[name];
  if (!el) {
    const url = audioPath(name);
    sfxLog(`[VZU SFX] creating Audio for ${name} -> ${url}`);
    el = new Audio(url);
    el.preload = 'auto';
    // Defensive: some CEF builds spuriously kick off playback when an
    // <audio> element finishes decoding. Pin everything to a stopped
    // state explicitly so the first puzzle open is silent.
    el.autoplay = false;
    el.muted = false;
    el.loop = false;
    el.pause();
    try { el.currentTime = 0; } catch { /* not yet seekable */ }
    el.addEventListener('error', () => {
      sfxLog(
        `[VZU SFX] LOAD ERROR for ${name} src=${el!.currentSrc} networkState=${el!.networkState} readyState=${el!.readyState}`,
        'error',
      );
    });
    el.addEventListener('canplaythrough', () => {
      sfxLog(`[VZU SFX] ready: ${name}`);
      // Some CEF builds advance the playhead during decoding. Reset to 0
      // and pause again here so the FIRST `play()` starts cleanly from
      // the head with no leading silence/click.
      try {
        el!.pause();
        el!.currentTime = 0;
      } catch { /* ignore */ }
    }, { once: true });
    audioCache[name] = el;
  }
  return el;
}

/** Eager-load every shipped sound. Called once on App mount. */
export function preloadSounds(): void {
  for (const name of SOUND_NAMES) {
    getOrCreateAudio(name);
  }
}

function effectiveVolume(name: string): number {
  const perEvent = globalSoundConfig.volumes[name] ?? 0.5;
  const v = perEvent * globalSoundConfig.masterVolume;
  return Math.max(0, Math.min(1, v));
}

export function useSound() {
  // Track THIS component instance's loop separately from the module cache,
  // so a parent can independently start/stop a loop without stomping on a
  // child's instance.
  const loopRef = useRef<HTMLAudioElement | null>(null);

  const play = useCallback((name: SoundName | string) => {
    if (!globalSoundConfig.enabled || muted) {
      sfxLog(`[VZU SFX] play ${name} SKIPPED (enabled=${globalSoundConfig.enabled} muted=${muted})`);
      return;
    }
    const base = getOrCreateAudio(name);
    // cloneNode for overlapping one-shots — multiple `tile_rotate` clicks
    // in fast succession should layer rather than abort the previous play.
    const audio = base.cloneNode(true) as HTMLAudioElement;
    const vol = effectiveVolume(name);
    audio.volume = vol;
    sfxLog(`[VZU SFX] play ${name} vol=${vol.toFixed(2)}`);
    audio.play().catch(err => {
      sfxLog(`[VZU SFX] play(${name}) rejected: ${err?.name} ${err?.message}`, 'warn');
    });
  }, []);

  const playLoop = useCallback((name: SoundName | string) => {
    if (!globalSoundConfig.enabled || muted) {
      sfxLog(`[VZU SFX] playLoop ${name} SKIPPED`);
      return;
    }

    // Stop any prior loop owned by this hook instance.
    if (loopRef.current) {
      loopRef.current.pause();
      loopRef.current.currentTime = 0;
      loopRef.current.loop = false;
    }

    const audio = getOrCreateAudio(name);
    audio.loop = true;
    audio.currentTime = 0;
    const vol = effectiveVolume(name);
    audio.volume = vol;
    sfxLog(`[VZU SFX] playLoop ${name} vol=${vol.toFixed(2)}`);
    audio.play().catch(err => {
      sfxLog(`[VZU SFX] playLoop(${name}) rejected: ${err?.name} ${err?.message}`, 'warn');
    });
    loopRef.current = audio;
  }, []);

  const stopLoop = useCallback(() => {
    const cur = loopRef.current;
    if (cur) {
      cur.pause();
      cur.currentTime = 0;
      cur.loop = false;
      loopRef.current = null;
    }
  }, []);

  // Belt-and-braces: if the parent component unmounts while a loop is
  // playing, this hook tears it down. Without this the lock-in-loop can
  // outlive the puzzle if the NUI is force-closed mid-stabilise.
  useEffect(() => {
    return () => { stopLoop(); };
  }, [stopLoop]);

  return { play, playLoop, stopLoop };
}
