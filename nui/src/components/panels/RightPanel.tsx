import { DebriefBox } from '../widgets/DebriefBox';
import { PanelCorners } from '../widgets/PanelCorners';
import { PiecesLegend } from '../widgets/PiecesLegend';
import { TerminalLog } from '../widgets/TerminalLog';
import type { LocaleStrings } from '../../types/messages';

type Props = {
  difficulty: string;
  locale: LocaleStrings;
};

export function RightPanel({ difficulty, locale }: Props) {
  return (
    <aside className="relative w-56 flex flex-col gap-3 p-3 bg-vzu-panel border border-vzu-panel-border min-h-0">
      <PanelCorners />
      <TerminalLog locale={locale} />
      <PiecesLegend locale={locale} />
      <DebriefBox difficulty={difficulty} locale={locale} />
    </aside>
  );
}
