// Run with: node tests/js/test-word-preview.cjs
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const source = fs.readFileSync(path.join(__dirname, '../../inst/app/www/quipu-pdf.js'), 'utf8');
const messages = new Map();
const listeners = new Map();
const status = {textContent: '', hidden: true, classList: {toggle() {}}};
const busy = {hidden: true};
const elements = {quipu_preview_status: status, quipu_preview_busy: busy};
const translate = (key) => ({'ui.browser.pdf_preview_failed':'Preview failed',
    'ui.browser.pdf_preview_update_failed':'Preview not updated',
    'ui.browser.pdf_page':'Page'})[key] || key;
const document = {
  baseURI: 'http://127.0.0.1/',
  getElementById(id) {return elements[id] || null;},
  querySelectorAll() {return [];},
  addEventListener(name, fn) {listeners.set(name, fn);}
};
const window = {
  QuipuI18n: {t: translate},
  addEventListener(name, fn) {listeners.set('window:' + name, fn);},
  setTimeout() {return 1;},
  clearTimeout() {}
};
const $ = () => ({on(name, fn) {listeners.set(name, fn);}});
vm.runInNewContext(source, {
  window, document, $, Shiny: {addCustomMessageHandler(name, fn) {messages.set(name, fn);}},
  console: {warn() {}}, Promise, setTimeout() {return 1;}, clearTimeout() {}
}, {filename: 'quipu-pdf.js'});
assert.equal(typeof messages.get('quipu_preview_error'), 'function');
assert.equal(typeof messages.get('quipu_preview_load'), 'function');
assert.equal(typeof listeners.get('shiny:inputchanged'), 'function');
assert.equal(typeof listeners.get('quipu:language-changed'), 'function');
messages.get('quipu_preview_error')({error_key:'errors.preview_failed'});
assert.equal(status.hidden, false);
assert.equal(status.textContent, 'Preview not updated');
assert.equal(busy.hidden, true);
listeners.get('quipu:language-changed')();
assert.equal(status.textContent, 'Preview not updated');
assert.match(source, /captureScrollPosition/);
assert.match(source, /setNativeViewer\(url, true\)/);
assert.match(source, /restoreScrollPosition/);
console.log('Quipu preview handlers and translated errors: OK');
