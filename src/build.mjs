// Writes index.html from src/app.html, stamped with a hash so open apps notice a new version.
// The recipes are not in the page: they live in Supabase and are fetched after login.
// Usage: node src/build.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
const page = readFileSync(new URL('app.html', import.meta.url), 'utf8');
if (!page.includes('{{VERSION}}')) throw new Error('placeholder missing: VERSION');
const version = createHash('sha256').update(page).digest('hex').slice(0, 12);
writeFileSync(new URL('../index.html', import.meta.url), page.replace('{{VERSION}}', version));
console.log('index.html written, version', version);
