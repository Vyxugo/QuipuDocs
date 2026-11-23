// Run with: node tests/js/test-browser-static-labels.cjs
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
const root = path.resolve(__dirname, '../..');
const en = JSON.parse(fs.readFileSync(path.join(root, 'inst/app/i18n/en.json')));
const es = JSON.parse(fs.readFileSync(path.join(root, 'inst/app/i18n/es.json')));
const keys = Object.keys(en).filter(k => k.startsWith('ui.static.'));
const dataKey = keys.find(k => en[k] === 'Data');
const helpKey = keys.find(k => en[k] === 'Help');
assert(dataKey && helpKey);
const listeners = new Map();
const handlers = new Map();
const textNode = {textContent: 'Data', getAttribute(name) {return name === 'data-quipu-i18n' ? dataKey : undefined;}};
const titleNode = {values: {'data-quipu-i18n-title': helpKey}, setAttribute(k,v) {this.values[k] = v;}, getAttribute(k){return this.values[k];}};
const doc = {
  readyState: 'complete', documentElement: {lang: 'en'},
  addEventListener(type, fn) {let items=listeners.get(type)||[];items.push(fn);listeners.set(type,items);},
  dispatchEvent(event) {(listeners.get(event.type)||[]).forEach(fn=>fn(event));},
  querySelectorAll(selector) {
    if (selector === '[data-quipu-i18n]') return [textNode];
    if (selector === '[data-quipu-i18n-title]') return [titleNode];
    return [];
  }
};
class CustomEvent {constructor(type, options) {this.type=type;this.detail=options.detail;}}
const ctx = {document: doc, window: {}, Shiny:{addCustomMessageHandler(k,fn){handlers.set(k,fn);}}, CustomEvent};
vm.createContext(ctx);
let main = fs.readFileSync(path.join(root,'inst/app/www/quipu.js'),'utf8');
main = main.split('// Certificate preview is read-only.')[0];
vm.runInContext(main, ctx);
vm.runInContext(fs.readFileSync(path.join(root, 'inst/app/www/quipu-ui-i18n.js'),'utf8'), ctx);
assert.equal(textNode.textContent, 'Data');
handlers.get('quipu_i18n_catalog')({language:'es',messages:{[dataKey]:es[dataKey],[helpKey]:es[helpKey]}});
assert.equal(textNode.textContent, 'Datos');
assert.equal(titleNode.values.title, 'Ayuda');
assert.equal(doc.documentElement.lang, 'es');
handlers.get('quipu_i18n_catalog')({language:'en',messages:{[dataKey]:en[dataKey],[helpKey]:en[helpKey]}});
assert.equal(textNode.textContent, 'Data');
assert.equal(titleNode.values.title, 'Help');
console.log('Browser language switching: passed');
