import Divider from '../../assets/divider.svg?react';
import { PanelCorners } from '../widgets/PanelCorners';
import { StatusBox } from '../widgets/StatusBox';
import { SystemLog } from '../widgets/SystemLog';
import type { LocaleStrings } from '../../types/messages';

type Props = {
  remainingMs: number;
  connected: number;
  totalNodes: number;
  locale: LocaleStrings;
};

export function LeftPanel({ remainingMs, connected, totalNodes, locale }: Props) {
  return (
    <aside className="relative w-60 flex flex-col gap-3 p-3 bg-vzu-panel border border-vzu-panel-border min-h-0">
      <PanelCorners />
      {/* OBJECTIVE */}
      <div>
        <h3 className="text-vzu-green text-[11px] font-bold tracking-[0.3em] uppercase mb-2 glow-green-soft">
          {locale.objetivo ?? 'OBJECTIVE'}
        </h3>
        <p className="text-vzu-text text-xs leading-relaxed font-mono">
          {(locale.conecte_objetivo ?? 'Connect INPUT → OUTPUT by rotating the circuits.')
            .split(/(\bENTRADA\b|\bSAÍDA\b|\bINPUT\b|\bOUTPUT\b)/)
            .map((part, i) => {
              if (part === 'ENTRADA' || part === 'INPUT') {
                return <span key={i} className="text-vzu-green font-bold">{part}</span>;
              }
              if (part === 'SAÍDA' || part === 'OUTPUT') {
                return <span key={i} className="text-vzu-red font-bold">{part}</span>;
              }
              return <span key={i}>{part}</span>;
            })}
        </p>
      </div>

      <Divider className="text-vzu-green-dim w-full opacity-50" />
      <SystemLog locale={locale} />
      <StatusBox
        remainingMs={remainingMs}
        connected={connected}
        totalNodes={totalNodes}
        locale={locale}
      />
    </aside>
  );
}
