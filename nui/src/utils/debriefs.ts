// Static debrief copy keyed by difficulty. Rendered inside the right-side
// DebriefBox during the playing phase. Keep these short — three lines max
// at the rendered font size.

export const DEBRIEFS: Record<string, { pt: string; en: string }> = {
  easy: {
    pt: 'Sistema firewall residencial nível 1. Bypass simples, baixa criptografia.',
    en: 'Residential firewall, tier 1. Simple bypass, weak encryption.',
  },
  medium: {
    pt: 'Sistema corporativo nível 2. Routing multi-nó, criptografia média.',
    en: 'Corporate network, tier 2. Multi-node routing, medium encryption.',
  },
  hard: {
    pt: 'Sistema firewall militar nível 3. Múltiplos nós, alta complexidade. Procede com cautela.',
    en: 'Military-grade firewall, tier 3. Many nodes, high complexity. Proceed with care.',
  },
};

export function debriefFor(difficulty: string, lang: 'pt' | 'en' = 'en'): string {
  const entry = DEBRIEFS[difficulty];
  if (!entry) return '';
  return entry[lang] ?? entry.en;
}
