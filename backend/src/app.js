import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import compression from 'compression';
import morgan from 'morgan';
import { env, isProd } from './config/env.js';
import { apiLimiter } from './middleware/rateLimit.js';
import { notFoundHandler, errorHandler } from './middleware/errorHandler.js';
import { UPLOAD_DIR } from './middleware/upload.js';
import apiRoutes from './routes/index.js';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const PUBLIC_DIR = join(dirname(fileURLToPath(import.meta.url)), '..', 'public');

export function createApp() {
  const app = express();

  // Hosts like Render terminate TLS at a proxy. Without this, req.protocol is
  // "http" (so saved image URLs become http:// and browsers block them as
  // mixed content) and express-rate-limit sees every client as the same IP.
  app.set('trust proxy', 1);

  // Allow images to be embedded cross-origin (the Flutter app loads them).
  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.use(compression());

  // CORS first, so it also applies to the static /uploads responses.
  // In development the Flutter web app runs on a random localhost port, so we
  // allow all origins; in production we use the configured allowlist.
  //
  // The Savarun admin sites are always allowed, however CORS_ORIGINS is set,
  // so the standalone admin service can reach the API without extra env setup.
  const ADMIN_ORIGINS = [
    'https://admin-savarun-production.up.railway.app',
    'https://admin.savarun.com',
  ];
  const allowlist = env.corsOrigins.length
    ? [...new Set([...env.corsOrigins, ...ADMIN_ORIGINS])]
    : null; // null = no allowlist configured → allow all (unchanged behaviour)

  app.use(
    cors({
      origin(origin, cb) {
        // No Origin header (same-origin, curl, native app) → allow.
        if (!origin) return cb(null, true);
        // Dev, or prod with no allowlist configured → allow all (as before).
        if (!isProd || !allowlist) return cb(null, true);
        return cb(null, allowlist.includes(origin));
      },
      credentials: true,
    })
  );

  app.use(express.json({ limit: '1mb' }));
  app.use(morgan(isProd ? 'combined' : 'dev'));

  // Serve uploaded images statically at /uploads/<filename>.
  app.use('/uploads', express.static(UPLOAD_DIR));

  // Health check (no auth) — handy for uptime monitors & load balancers.
  app.get('/health', (_req, res) => res.json({ ok: true, uptime: process.uptime() }));

  // Marketing website (React + Vite, source in /website, built into
  // public/web). It only uses same-origin module scripts and stylesheets plus
  // Google Fonts, which helmet's default CSP allows. Keep this list in sync
  // with the routes in website/src/App.jsx.
  const WEB_DIR = join(PUBLIC_DIR, 'web');
  const WEBSITE_ROUTES = ['/', '/features', '/how-it-works', '/for-brands', '/faq', '/about', '/contact'];
  // Hashed bundles never change, so they can be cached for long; images for a week.
  app.use('/web-assets', express.static(join(WEB_DIR, 'web-assets'), { maxAge: '1y', immutable: true }));
  app.use('/site', express.static(join(WEB_DIR, 'site'), { maxAge: '7d' }));
  app.get(WEBSITE_ROUTES, (_req, res) => {
    res.set('Cache-Control', 'no-cache');
    res.sendFile(join(WEB_DIR, 'index.html'));
  });

  // Legal pages linked from the store listings. Self-contained HTML with
  // inline CSS only (no scripts), which helmet's default CSP allows.
  const page = (file) => (_req, res) => res.sendFile(join(PUBLIC_DIR, file));
  app.get('/privacy-policy', page('privacy-policy.html'));
  app.get('/terms', page('terms.html'));
  app.get('/account-deletion', page('account-deletion.html'));
  app.get('/child-safety', page('child-safety.html'));

  // Admin website (Flutter web build of app/lib/main_admin.dart, built with
  // --base-href /admin/ into public/admin; see app/ADMIN_WEB.md). helmet's
  // default CSP would block Flutter's CanvasKit (gstatic CDN), WebAssembly
  // and the Firebase Auth calls, so the CSP header is dropped for /admin only.
  // Everything there is public static files; data comes from /api/admin,
  // which requires an admin token.
  const ADMIN_DIR = join(PUBLIC_DIR, 'admin');
  app.use('/admin', (_req, res, next) => {
    res.removeHeader('Content-Security-Policy');
    next();
  });
  app.get('/admin', (req, res, next) => (req.path === '/admin' && !req.originalUrl.endsWith('/') ? res.redirect(301, '/admin/') : next()));
  app.use('/admin', express.static(ADMIN_DIR, { index: 'index.html', maxAge: '1h' }));
  // SPA fallback (the site uses #/ routes, but keep deep links safe).
  app.get(/^\/admin\/.*/, (_req, res) => res.sendFile(join(ADMIN_DIR, 'index.html')));

  // All API endpoints live under /api and share the general rate limiter.
  app.use('/api', apiLimiter, apiRoutes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
