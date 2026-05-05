import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import svgr from 'vite-plugin-svgr';

// FiveM serves NUI from the resource itself, so all asset URLs must be
// relative to index.html. `base: './'` produces ./assets/foo.js paths
// instead of /assets/foo.js (which would 404 inside the iframe).
//
// vite-plugin-svgr lets us `import Foo from './foo.svg?react'` and use the
// SVG as a React component (for currentColor tinting via className).
export default defineConfig({
  plugins: [react(), svgr()],
  base: './',
  // Explicit so anything in public/ (e.g. images/vzu_logo.png) is copied
  // verbatim into dist/ during build.
  publicDir: 'public',
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    chunkSizeWarningLimit: 1024,
    // Inline EVERY asset directly into the JS bundle as a base64 data URI
    // (1 MB ceiling covers the 423 KB tablet_frame.png and keeps headroom
    // for future additions). This sidesteps FiveM's NUI file-serving
    // pipeline entirely — no HTTP request, no cache-busting, no fxmanifest
    // wildcard match. The bundle gets ~600 KB heavier but downloads once.
    assetsInlineLimit: 1024 * 1024,
    rollupOptions: {
      output: {
        // Filenames carry a content hash so CEF (which caches NUI assets
        // very aggressively) is forced to re-fetch on each rebuild. The
        // fxmanifest uses wildcards so the hashed names match transparently.
        manualChunks: undefined,
        entryFileNames: 'assets/index-[hash].js',
        chunkFileNames: 'assets/[name]-[hash].js',
        assetFileNames: 'assets/[name]-[hash].[ext]',
      },
    },
  },
  server: {
    port: 5173,
  },
});
