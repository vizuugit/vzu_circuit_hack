/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  theme: {
    extend: {
      colors: {
        // Backgrounds
        'vzu-bg':            '#0A0F0A',
        'vzu-surface':       '#0F1A0F',
        'vzu-panel':         '#0D140D',
        'vzu-panel-border':  '#1F2F1F',

        // Greens (Matrix-style primary palette)
        'vzu-green':         '#00FF41',
        'vzu-green-dim':     '#00AA2A',
        'vzu-green-bright':  '#80FF80',
        'vzu-green-glow':    'rgba(0, 255, 65, 0.4)',

        // Reds (used for OUT anchor + fail states)
        'vzu-red':           '#FF3333',
        'vzu-red-dim':       '#AA2020',

        // Text tiers
        'vzu-text':          '#C0FFC0',
        'vzu-text-dim':      '#608060',
        'vzu-text-muted':    '#3A4A3A',

        // Legacy accents (kept for stray references; not primary anymore)
        'vzu-cyan':          '#00D9FF',
        'vzu-magenta':       '#FF00FF',
        'vzu-success':       '#00FF88',
        'vzu-fail':          '#FF0055',
      },
      fontFamily: {
        mono: ['"Fira Code"', '"JetBrains Mono"', '"Courier New"', 'ui-monospace', 'monospace'],
        display: ['"Fira Code"', '"JetBrains Mono"', '"Courier New"', 'monospace'],
      },
      keyframes: {
        'pulse-glow': {
          '0%, 100%': { filter: 'drop-shadow(0 0 12px rgba(0, 255, 65, 0.85))' },
          '50%':      { filter: 'drop-shadow(0 0 22px rgba(0, 255, 65, 1))'   },
        },
        'cursor-blink': {
          '0%, 49%':  { opacity: '1' },
          '50%, 100%': { opacity: '0' },
        },
        'scan': {
          '0%, 100%': { transform: 'translateY(-100%)' },
          '50%':      { transform: 'translateY(100%)' },
        },
      },
      animation: {
        'pulse-glow':  'pulse-glow 1.2s ease-in-out infinite',
        'cursor':      'cursor-blink 1.0s steps(1, end) infinite',
        'scan':        'scan 4s linear infinite',
      },
    },
  },
  plugins: [],
};
