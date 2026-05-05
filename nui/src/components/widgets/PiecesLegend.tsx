import { PipeRenderer } from '../tile/PipeRenderer';
import type { PieceType } from '../../utils/pieces';
import type { LocaleStrings } from '../../types/messages';

type Props = { locale: LocaleStrings };

const ORDER: PieceType[] = ['straight', 'curve', 't-junction', 'cross', 'terminal'];

/** Mini-grid showing the five pipe shapes in their base orientation. The
 *  preview uses a dim "idle" palette so the legend reads as informational
 *  rather than competing with the live grid for attention. */
export function PiecesLegend({ locale }: Props) {
  return (
    <div className="bg-vzu-surface border border-vzu-panel-border p-3">
      <h3 className="text-vzu-green text-[10px] font-bold tracking-[0.3em] mb-2">
        {locale.pecas_disponiveis ?? 'PEÇAS DISPONÍVEIS'}
      </h3>
      <div className="grid grid-cols-5 gap-1.5">
        {ORDER.map(type => (
          <div
            key={type}
            className="aspect-square border border-vzu-panel-border bg-vzu-bg flex items-center justify-center"
            title={type}
          >
            <PipeRenderer
              type={type}
              rotation={0}
              fillColor="#2A4A2A"
              strokeColor="#0A1A0A"
              endpointColor="#3A6A3A"
              endpointStrokeColor="#0A1A0A"
              glow={false}
            />
          </div>
        ))}
      </div>
    </div>
  );
}
