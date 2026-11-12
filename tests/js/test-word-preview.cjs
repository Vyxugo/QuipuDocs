// Run with: node tests/js/test-word-preview.cjs
// Verifies that Word uses a single native PDF view; no DOCX/HTML renderer.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const messages = {};
const events = {};
const pdf = {
  src: '',
  removeAttribute(key) { if (key === 'src') this.src = ''; },
  getAttribute(key) { return key === 'src' ? this.src : null; }
};
const status = {
  textContent: '', hidden: true, classList: {toggle() {}}
};
const busy = {hidden: true};
const context = {
  Shiny: {addCustomMessageHandler(name, handler) {messages[name] = handler;}},
  window: {addEventListener() {}},
  document: {getElementById(id) {
    return {chasqui_pdf_viewer: pdf, chasqui_preview_status: status, chasqui_preview_busy: busy}[id] || null;
  }},
  $() { return {on(name, handler) {
    if (name === 'shiny:inputchanged') events.changed = handler;
  }}; }
};
const script = path.resolve(__dirname, '../../inst/app/www/chasqui.js');
vm.runInNewContext(fs.readFileSync(script, 'utf8'), context);
assert.equal(typeof messages.chasqui_preview_load, 'function');
assert.equal(typeof messages.chasqui_preview_error, 'function');
assert.equal(typeof events.changed, 'function');
events.changed({name: 'map_fecha'});
assert.equal(busy.hidden, false);
messages.chasqui_preview_load({mode: 'pdf', url: '/private/document.pdf?rev=2'});
assert.equal(pdf.src, '/private/document.pdf?rev=2#toolbar=1&navpanes=0&zoom=100');
assert.equal(status.hidden, true);
assert.equal(busy.hidden, true);
events.changed({name: 'render_qr_enlace'});
assert.equal(busy.hidden, false);
messages.chasqui_preview_error({error: 'conversion failed'});
assert.equal(pdf.src, '/private/document.pdf?rev=2#toolbar=1&navpanes=0&zoom=100');
assert.equal(status.hidden, false);
assert.equal(busy.hidden, true);
assert.match(status.textContent, /conversion failed/);
console.log('Single PDF preview preserves last valid revision on errors: OK');
