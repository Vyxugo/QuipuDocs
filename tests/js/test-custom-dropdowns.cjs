// Static contract: browser behaviour is also exercised with Chromium.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const script = fs.readFileSync(path.join(root, 'inst/app/www/quipu-selectors.js'), 'utf8');
const ui = fs.readFileSync(path.join(root, 'inst/app/ui.R'), 'utf8');
const css = fs.readFileSync(path.join(root, 'inst/app/www/quipu.css'), 'utf8');
assert.match(ui, /quipu-selectors\.js/);
assert.match(script, /instance\.isOpen/);
assert.match(script, /instance\.close\(\)/);
assert.match(script, /if \(active === item\) \{ close\(false\); return; \}/);
assert.match(script, /dispatchEvent\(new Event\('change'/);
assert.match(script, /event\.key === 'Escape'/);
const additions = css.slice(css.indexOf('/* Reusable Quipu dropdowns'));
assert.ok(additions.length > 500);
assert.doesNotMatch(additions, /!important/);
console.log('Quipu dropdown contracts: OK');
