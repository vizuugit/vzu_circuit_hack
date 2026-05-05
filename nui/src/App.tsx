import { AnimatePresence, motion } from 'framer-motion';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { CircuitGrid } from './components/CircuitGrid';
import { DifficultySelector } from './components/DifficultySelector';
import { LeftPanel } from './components/panels/LeftPanel';
import { RightPanel } from './components/panels/RightPanel';
import { BottomBar } from './components/panels/BottomBar';
import { PrepareScreen } from './components/PrepareScreen';
import { ResultScreen } from './components/ResultScreen';
import { TabletContainer } from './components/TabletContainer';
import { VZULogo } from './components/VZULogo';
import { useEscapeKey } from './hooks/useEscapeKey';
import { useNUIVisible } from './hooks/useNUIVisible';
import { fetchNui } from './hooks/useNUI';
import { preloadSounds, setSoundConfig, toggleMute, useSound } from './hooks/useSound';
import { generateGrid, type GenerationResult } from './utils/grid';
import { findPath, getConnectedFromStart } from './utils/pathfinder';
import type { Grid, Tile } from './utils/grid-types';
import type { DifficultyData, DifficultyKey, OpenPayload } from './types/messages';

type Phase = 'selecting' | 'preparing' | 'playing' | 'result';
type ResultState = { success: boolean; timeMs: number; reason?: string };

// ---------------------------------------------------------------------------
// Top-level orchestration. Owns NUI visibility, phase state, and routes
// the playing-phase props into the 4-panel layout. The previous build kept
// this logic split between App and HexGrid; the v2 redesign inlines it
// here so the body lives in one place.
// ---------------------------------------------------------------------------
export function App() {
  const { visible, data } = useNUIVisible();
  const [phase, setPhase] = useState<Phase>('selecting');
  const [chosenDifficulty, setChosenDifficulty] = useState<DifficultyData | null>(null);
  const [chosenKey, setChosenKey] = useState<DifficultyKey>('medium');
  const [result, setResult] = useState<ResultState | null>(null);
  const [restartTick, setRestartTick] = useState(0);
  const [muteToast, setMuteToast] = useState<{ visible: boolean; muted: boolean }>({
    visible: false,
    muted: false,
  });

  // Eager-load mp3s once. Browsers will defer the actual decode until the
  // first play(), but this lays out the network requests upfront so the
  // very first tile_rotate doesn't pay a cold-start penalty.
  useEffect(() => {
    preloadSounds();
  }, []);

  // Reset state every time the NUI opens. Also forwards the Lua-side
  // `data.sounds` payload into the SFX module so per-server volume tuning
  // takes effect on the same tick the puzzle opens.
  useEffect(() => {
    if (visible) {
      setResult(null);
      if (data?.sounds) {
        setSoundConfig(data.sounds);
      }
      if (data && !data.allowDifficultyPick) {
        setChosenDifficulty(data.difficultyData);
        setChosenKey(data.difficulty);
        setPhase('preparing');
      } else {
        setChosenDifficulty(null);
        setPhase('selecting');
      }
    }
  }, [visible, data]);

  // [M] toggle. Honours the per-server `Config.Sounds.AllowMute` flag —
  // the toast still flashes on a no-op so the player knows it was bound.
  useEffect(() => {
    if (!visible) return;
    const handler = (e: KeyboardEvent) => {
      if (e.key !== 'm' && e.key !== 'M') return;
      const allowed = (data as OpenPayload | null)?.sounds?.allowMute ?? true;
      if (!allowed) return;
      const newMuted = toggleMute();
      setMuteToast({ visible: true, muted: newMuted });
      window.setTimeout(() => setMuteToast(t => ({ ...t, visible: false })), 1500);
    };
    window.addEventListener('keydown', handler);
    return () => window.removeEventListener('keydown', handler);
  }, [visible, data]);

  const onPickDifficulty = useCallback((key: DifficultyKey) => {
    if (!data) return;
    const diff = data.difficulties[key];
    if (!diff) return;
    setChosenDifficulty(diff);
    setChosenKey(key);
    setPhase('preparing');
  }, [data]);

  const onPrepareDone = useCallback(() => {
    setPhase('playing');
  }, []);

  const onGameResult = useCallback((r: ResultState) => {
    setResult(r);
    setPhase('result');
  }, []);

  const onCancel = useCallback(() => {
    if (!visible) return;
    if (!data?.config?.allowEscape) return;
    fetchNui('cancel', { timeMs: 0 });
  }, [visible, data]);

  const onRestart = useCallback(() => {
    setRestartTick(t => t + 1);
    setPhase('preparing');
  }, []);

  const onResultDone = useCallback(() => {
    if (!result || !data) return;
    fetchNui('submit', {
      success: result.success,
      timeMs: result.timeMs,
      reason: result.reason,
    });
  }, [result, data]);

  // ESC -> cancel (only relevant during selecting / playing).
  useEscapeKey(onCancel, visible && phase !== 'result' && !!data?.config?.allowEscape);

  if (!visible || !data) return null;

  // Inner content of the tablet's screen area for any non-result phase.
  // CRT scan lines and vignette overlays + corner watermark live INSIDE the
  // tablet so the bezel of the device frames them visually.
  const screenChrome = (
    <>
      <div className="scan-lines-overlay absolute inset-0" />
      <div className="crt-vignette absolute inset-0" />
      {data.config.showBranding ? (
        <motion.div
          className="pointer-events-none absolute bottom-2 right-3 z-50"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          transition={{ duration: 0.4 }}
        >
          <VZULogo size="w-20" />
        </motion.div>
      ) : null}
    </>
  );

  return (
    <div className="fixed inset-0 text-vzu-text font-mono z-10 overflow-hidden">
      {muteToast.visible ? (
        <div
          className="fixed bottom-4 right-4 z-50 px-3 py-2 bg-vzu-surface border border-vzu-panel-border text-vzu-text text-xs font-mono tracking-[0.2em] uppercase pointer-events-none"
          style={{
            opacity: muteToast.visible ? 1 : 0,
            transition: 'opacity 200ms ease',
            color: muteToast.muted ? 'var(--vzu-red)' : 'var(--vzu-green-bright)',
            borderColor: muteToast.muted ? 'var(--vzu-red)' : 'var(--vzu-green-bright)',
          }}
        >
          {muteToast.muted ? 'SOUND OFF' : 'SOUND ON'}
        </div>
      ) : null}
      <AnimatePresence mode="wait">
        {phase === 'selecting' ? (
          <TabletContainer key="tab-select">
            <div className="absolute inset-0 bg-vzu-bg flex items-center justify-center">
              <DifficultySelector
                difficulties={data.difficulties}
                locale={data.locale}
                onPick={onPickDifficulty}
              />
              {screenChrome}
            </div>
          </TabletContainer>
        ) : phase === 'preparing' && chosenDifficulty ? (
          <TabletContainer key="tab-prepare">
            <div className="absolute inset-0 bg-vzu-bg flex items-center justify-center">
              <PrepareScreen locale={data.locale} onDone={onPrepareDone} />
              {screenChrome}
            </div>
          </TabletContainer>
        ) : phase === 'playing' && chosenDifficulty ? (
          <TabletContainer key={`tab-playing-${restartTick}`}>
            <div className="absolute inset-0 bg-vzu-bg">
              <PlayingShell
                difficulty={chosenDifficulty}
                difficultyKey={chosenKey}
                data={data}
                onResult={onGameResult}
                onCancel={onCancel}
                onRestart={onRestart}
              />
              {screenChrome}
            </div>
          </TabletContainer>
        ) : phase === 'result' && result ? (
          <TabletContainer key="tab-result">
            <div className="absolute inset-0 bg-vzu-bg flex items-center justify-center">
              <ResultScreen
                success={result.success}
                timeMs={result.timeMs}
                reason={result.reason}
                locale={data.locale}
                onDone={onResultDone}
                showBranding={data.config.showBranding}
              />
              {/* No screenChrome on result — branding lives inside ResultScreen */}
            </div>
          </TabletContainer>
        ) : null}
      </AnimatePresence>
    </div>
  );
}

// ---------------------------------------------------------------------------
// PlayingShell — owns the puzzle's runtime state (grid, rotations, timing,
// lock-in tracking) and renders the 4-panel layout.
// ---------------------------------------------------------------------------

type PlayingShellProps = {
  difficulty: DifficultyData;
  difficultyKey: DifficultyKey;
  data: { locale: Record<string, string>; config: { lockInDuration: number; allowEscape: boolean; allowReverse: boolean } };
  onResult: (r: ResultState) => void;
  onCancel: () => void;
  onRestart: () => void;
};

function PlayingShell({ difficulty, difficultyKey, data, onResult, onCancel, onRestart }: PlayingShellProps) {
  // Generate once per mount (PlayingShell is `key`ed by restartTick so a
  // restart fully remounts and produces a fresh puzzle).
  const generated: GenerationResult = useMemo(
    () => generateGrid(difficulty.gridSize, difficulty.minClicks, difficulty.maxClicks),
    [difficulty.gridSize, difficulty.minClicks, difficulty.maxClicks],
  );

  const [grid, setGrid] = useState<Grid>(() => cloneGrid(generated.grid));

  // SFX layer — owned by THIS shell so unmounting (restart / result transition)
  // automatically tears down the lock-in loop via the useSound cleanup.
  const { play, playLoop, stopLoop } = useSound();

  // Time tracking via a single rAF that owns the playing phase.
  const startedAtRef = useRef<number>(performance.now());
  const [now, setNow] = useState<number>(() => performance.now());
  useEffect(() => {
    let raf = 0;
    const tick = () => { setNow(performance.now()); raf = requestAnimationFrame(tick); };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, []);

  const elapsed = now - startedAtRef.current;
  const remainingMs = Math.max(0, difficulty.timeLimitMs - elapsed);

  // Path detection — re-runs whenever the grid (rotations) changes.
  const pathResult = useMemo(() => findPath(grid), [grid]);

  // Lock-in tracking.
  const [lockInProgress, setLockInProgress] = useState(0);
  const lockStartRef = useRef<number | null>(null);
  const submittedRef = useRef(false);

  useEffect(() => {
    if (submittedRef.current) return;
    if (pathResult.found) {
      if (lockStartRef.current == null) lockStartRef.current = performance.now();
      const dt = performance.now() - (lockStartRef.current ?? performance.now());
      const ratio = Math.min(1, dt / data.config.lockInDuration);
      setLockInProgress(ratio);
      if (ratio >= 1 && !submittedRef.current) {
        // Mark as submitted immediately so subsequent rAF ticks no-op,
        // but actually trigger the success transition only after a 200ms
        // delay. Without this gap, React swaps to the result screen on the
        // same frame that paints the bar at 100%, so the player sees the
        // bar disappear from ≈90% — the visual confirmation of "you locked
        // it in" is missing.
        submittedRef.current = true;
        const total = performance.now() - startedAtRef.current;
        window.setTimeout(() => {
          onResult({ success: true, timeMs: Math.round(total) });
        }, 200);
      }
    } else {
      lockStartRef.current = null;
      setLockInProgress(0);
    }
  }, [pathResult.found, now, data.config.lockInDuration, onResult]);

  // Time-out -> fail.
  useEffect(() => {
    if (submittedRef.current) return;
    if (remainingMs <= 0) {
      submittedRef.current = true;
      const total = performance.now() - startedAtRef.current;
      onResult({ success: false, timeMs: Math.round(total), reason: 'timeout' });
    }
  }, [remainingMs, onResult]);

  // Rotation handler. Anchors are not rotatable (CircuitTile also short-circuits
  // clicks for IN/OUT visually, but we double-check here for safety).
  const onRotateTile = useCallback((row: number, col: number, dir: 1 | -1) => {
    if (submittedRef.current) return;
    setGrid(prev => {
      const next = cloneGrid(prev);
      const tile = next.tiles.find(t => t.row === row && t.col === col);
      if (!tile || tile.isAnchor) return prev;
      const effective = dir === -1 && data.config.allowReverse ? -1 : 1;
      tile.rotation = (((tile.rotation + effective) % 4) + 4) % 4;
      return next;
    });
  }, [data.config.allowReverse]);

  // Set of coords on the closed path (empty when no full path).
  const pathSet = useMemo(() => {
    if (!pathResult.found) return new Set<string>();
    return new Set(pathResult.path.map(c => `${c.row},${c.col}`));
  }, [pathResult.found, pathResult.path]);

  // Tiles reachable from IN under the current rotations.
  const partialReach = useMemo(() => getConnectedFromStart(grid), [grid]);

  // ── SFX state-transition tracking ─────────────────────────────────────
  // We diff the previous path-state against the current one so we only
  // play a cue when the connectivity ACTUALLY moves forward (or back).
  // The first effect run records the initial state without firing — the
  // grid is already partially reachable from IN at mount, and a sterile
  // "path_partial" on open would feel like a phantom click.
  const prevConnectedRef = useRef(0);
  const prevPathFoundRef = useRef(false);
  const sfxInitRef       = useRef(false);
  useEffect(() => {
    const currentConnected  = partialReach.size;
    const currentPathFound  = pathResult.found;

    if (!sfxInitRef.current) {
      sfxInitRef.current        = true;
      prevConnectedRef.current  = currentConnected;
      prevPathFoundRef.current  = currentPathFound;
      return;
    }

    // Connectivity grew (and we don't yet have an end-to-end path) →
    // the player rotated something that wired a new tile in.
    if (currentConnected > prevConnectedRef.current && !currentPathFound) {
      play('path_partial');
    }

    // IN → OUT just closed. Big-moment cue, then slip into the lock-in
    // ambient loop on a 200ms tail so the two sounds don't collide.
    if (currentPathFound && !prevPathFoundRef.current) {
      play('path_complete');
      window.setTimeout(() => playLoop('lock_in_loop'), 200);
    }

    // Path broke (player un-rotated). Kill the lock-in loop immediately —
    // the lock-in progress bar has already snapped back to 0 in parallel.
    if (!currentPathFound && prevPathFoundRef.current) {
      stopLoop();
    }

    prevConnectedRef.current = currentConnected;
    prevPathFoundRef.current = currentPathFound;
  }, [partialReach, pathResult.found, play, playLoop, stopLoop]);

  // R key restarts the puzzle.
  useEffect(() => {
    const handler = (e: KeyboardEvent) => {
      if (e.key === 'r' || e.key === 'R') onRestart();
    };
    window.addEventListener('keydown', handler);
    return () => window.removeEventListener('keydown', handler);
  }, [onRestart]);

  return (
    <motion.div
      key="playing"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.18 }}
      className="absolute inset-0 flex flex-col p-4 gap-3 bg-circuit-pattern"
    >
      {/* Header */}
      <header className="flex items-center justify-between">
        <h1 className="text-vzu-green text-lg font-black tracking-[0.2em] flex items-center gap-2 glow-green">
          <span className="font-mono text-vzu-green-bright">{`>_`}</span>
          CIRCUIT HACK
        </h1>
        <div className="flex items-center gap-3">
          <span className="text-vzu-text-dim text-[10px] tracking-[0.3em] uppercase">
            {difficulty.label}
          </span>
        </div>
      </header>

      {/* 3-column body. */}
      <div className="flex-1 flex gap-3 min-h-0">
        <LeftPanel
          remainingMs={remainingMs}
          connected={partialReach.size}
          totalNodes={generated.walkLength}
          locale={data.locale}
        />
        <div className="flex-1 mx-auto flex max-w-3xl min-h-0 min-w-0">
          <CircuitGrid
            grid={grid}
            pathFound={pathResult.found}
            pathSet={pathSet}
            partialReach={partialReach}
            locale={data.locale}
            onRotateTile={onRotateTile}
          />
        </div>
        <RightPanel difficulty={difficultyKey} locale={data.locale} />
      </div>

      <BottomBar
        lockInProgress={lockInProgress}
        pathFound={pathResult.found}
        onCancel={onCancel}
        onRestart={onRestart}
        locale={data.locale}
      />
    </motion.div>
  );
}

// ---------------------------------------------------------------------------
// helpers
// ---------------------------------------------------------------------------

function cloneGrid(g: Grid): Grid {
  return {
    size: g.size,
    inCoord: { ...g.inCoord },
    outCoord: { ...g.outCoord },
    tiles: g.tiles.map((t): Tile => ({ ...t })),
  };
}
