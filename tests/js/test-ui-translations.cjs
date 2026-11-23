// Run with: node tests/js/test-ui-translations.cjs
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const script = fs.readFileSync(path.join(__dirname, '../../inst/app/www/quipu-ui-i18n.js'), 'utf8');
const callbacks = {};
const label = {textContent:'', getAttribute: () => 'ui.static.test', setAttribute() {}};
let lang = 'en';
const window = {QuipuI18n: {t: key => key === 'ui.static.test' ?
  (lang === 'en' ? 'Name' : 'Nombre') : key}};
const document = {
  readyState: 'complete',
  querySelectorAll(selector) {return selector === '[data-quipu-i18n]' ? [label] : [];},
  addEventListener(name, callback) {callbacks[name] = callback;}
};
vm.runInNewContext(script, {window, document});
assert.equal(label.textContent, 'Name');
lang = 'es';
callbacks['quipu:language-changed']();
assert.equal(label.textContent, 'Nombre');
lang = 'en';
callbacks['quipu:language-changed']();
assert.equal(label.textContent, 'Name');
console.log('Quipu in-place bilingual UI switching: OK');
