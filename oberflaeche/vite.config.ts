import tailwindcss from '@tailwindcss/vite';
import react from '@vitejs/plugin-react';
import { colorSchemeInitScript } from '@eduksx/ui';
import { defineConfig, type Plugin } from 'vite';

/** Farbschema vor dem ersten Zeichnen setzen: als Datei, weil die Content-Security-Policy keine Skripte in der Seite erlaubt. */
const farbschema: Plugin = {
    name: 'farbschema',
    generateBundle() {
        this.emitFile({ type: 'asset', fileName: 'farbschema.js', source: colorSchemeInitScript() });
    },
    transformIndexHtml: () => [{ tag: 'script', attrs: { src: '/farbschema.js' }, injectTo: 'head-prepend' }],
};

export default defineConfig({
    plugins: [react(), tailwindcss(), farbschema],
    build: {
        rollupOptions: { input: ['index.html', 'system/index.html'] },
        // Schriften und Bilder nie als data:-Adresse einbetten (Content-Security-Policy)
        assetsInlineLimit: 0,
    },
});
