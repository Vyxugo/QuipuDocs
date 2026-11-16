// Run with: node tests/js/test-word-preview.cjs
// Verifies Word PDF preview event routing after separating PDF.js into quipu-pdf.js.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const messages = {};
const events = {};
const status = {textContent: '', hidden: true, classList: {toggle() {}}};
const busy = {hidden: true};
const context = {
  Shiny: {addCustomMessageHandler(name, fn) {messages[name] = fn;}},
  window: {addEventListener() {}},
  document: {
    baseURI: 'http://127.0.0.1/',
    getElementById(id) {
      return {chasqui_preview_status: status, chasqui_preview_busy: busy}[id] || null;
    },
    addEventListener() {}
  },
  $(document) {return {on(name, fn) { if (name === 'shiny:inputchanged') events.changed = fn; }};}
};
const script = fs.readFileSync(path.resolve(__dirname, '../../inst/app/www/quipu-pdf.js'), 'utf8');
vm.runInNewContext(script, context);
assert.equal(typeof messages.chasqui_preview_load, 'function');
assert.equal(typeof messages.chasqui_preview_error, 'function');
assert.equal(typeof events.changed, 'function');
assert.match(script, /PDF.js/);
assert.match(script, /capturePosition/);
assert.match(script, /restorePosition/);
events.changed({name: 'map_fecha'});
assert.equal(busy.hidden, true); // No viewer mounted, no premature render.
messages.chasqui_preview_error({error: 'conversion failed'});
assert.equal(status.hidden, false);
assert.match(status.textContent, /conversion failed/);
assert.equal(busy.hidden, true);
console.log('Quipu PDF.js handlers, status and preserved viewer state: OK');
