import { useEffect, useState } from 'react';
import type { OpenPayload } from '../types/messages';

type Visibility =
  | { visible: false; data: null }
  | { visible: true;  data: OpenPayload };

/**
 * Listens for `open` / `close` messages dispatched via SendNUIMessage from
 * client/main.lua. The shape of the payload is described in OpenPayload.
 */
export function useNUIVisible(): Visibility {
  const [state, setState] = useState<Visibility>({ visible: false, data: null });

  useEffect(() => {
    const handler = (event: MessageEvent) => {
      const msg = event.data as { action?: string; data?: OpenPayload };
      if (!msg || typeof msg.action !== 'string') return;
      if (msg.action === 'open' && msg.data) {
        setState({ visible: true, data: msg.data });
      } else if (msg.action === 'close') {
        setState({ visible: false, data: null });
      }
    };
    window.addEventListener('message', handler);
    return () => window.removeEventListener('message', handler);
  }, []);

  return state;
}
