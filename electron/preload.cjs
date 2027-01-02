// ============================================================
// RUSTGAME — Electron preload (isolated world, runs before page)
// .cjs: the package is "type": "module", so CommonJS is required.
// Exposes ONLY the runtime flag the game needs to pick its scheme
// (desktop by default) and to gate web-only layers (ads, SW).
// No Node APIs leak into the page.
// ============================================================

const { contextBridge } = require('electron');

// With contextIsolation the preload has its own `window`; only the bridge
// reaches the page. Exposed before any page script executes.
contextBridge.exposeInMainWorld('RASHID_RUNTIME', 'electron');
