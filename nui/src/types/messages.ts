// Messages exchanged between the Lua client and the React app.

export type DifficultyKey = 'easy' | 'medium' | 'hard' | string;

export type DifficultyData = {
  gridSize: number;
  timeLimitMs: number;
  /** Lower bound of the click-range the generator targets. */
  minClicks: number;
  /** Upper bound (inclusive) of the click-range the generator targets. */
  maxClicks: number;
  label: string;
};

export type UIConfig = {
  /** v1 sent a `colors` block consumed by the neon hex theme. v2 ignores
   *  these — the terminal palette is owned by the bundle's tailwind tokens.
   *  We keep the field optional so older Lua configs still parse. */
  colors?: Record<string, string>;
  glowIntensity?: number;
  particles?: boolean;
  shake?: boolean;
  hexagonStyle?: string;
  showBranding: boolean;
  soundsEnabled?: boolean;
  masterVolume?: number;
  lockInDuration: number;
  allowEscape: boolean;
  allowReverse: boolean;
};

export type LocaleStrings = Record<string, string>;

export type SoundConfig = {
  enabled: boolean;
  masterVolume: number;
  volumes: Record<string, number>;
  allowMute: boolean;
};

export type OpenPayload = {
  sessionId: string;
  difficulty: DifficultyKey;
  difficultyData: DifficultyData;
  difficulties: Record<string, DifficultyData>;
  allowDifficultyPick: boolean;
  config: UIConfig;
  locale: LocaleStrings;
  sounds?: SoundConfig;
};

export type IncomingMessage =
  | { action: 'open'; data: OpenPayload }
  | { action: 'close' };

export type SubmitResultPayload = {
  success: boolean;
  timeMs: number;
  reason?: string;
};
