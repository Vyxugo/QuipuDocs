'use strict';
// Run with: node tests/js/test-browser-upload-i18n.cjs
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const pathTo = name => path.resolve(__dirname, '../../inst/app/www', name);
const eventHandlers = new Map();
const shinyHandlers = new Map();
const jqueryHandlers = [];
const elements = new Map();
function element(id) {
  if (!elements.has(id)) elements.set(id, {
    id, textContent: '', title: '', hidden: false,
    classList: {add() {}, remove() {}, toggle() {}},
    files: [],
  });
  return elements.get(id);
}
const document = {
  documentElement: {lang: 'en'},
  addEventListener(type, cb) {
    const bucket = eventHandlers.get(type) || [];
    bucket.push(cb); eventHandlers.set(type, bucket);
  },
  dispatchEvent(event) {
    for (const cb of eventHandlers.get(event.type) || []) cb(event);
  },
  getElementById: element,
  querySelectorAll() {return [];},
};
function $(target) {
  return {
    on(...args) {
      jqueryHandlers.push({name: args[0], selector: args.length > 2 ? args[1] : null,
        callback: args[args.length - 1]});
      return this;
    },
    val() {return this;},
  };
}
$.fn = {};
const Shiny = {
  addCustomMessageHandler(type, cb) { shinyHandlers.set(type, cb); },
  setInputValue() {},
};
const window = {
  Shiny,
  addEventListener() {},
  matchMedia() {return {matches: false};},
  setTimeout,
  clearTimeout,
  requestAnimationFrame() {},
  dispatchEvent() {},
};
const sandbox = {window, document, Shiny, $, setTimeout, clearTimeout, Map,
  WeakMap, CustomEvent: class CustomEvent { constructor(type, options) {
    this.type = type;this.detail = options?.detail;
  }}, Element: class Element {}, Event: class Event {}, console};
for (const name of ['quipu.js','quipu-data.js','quipu-templates.js','quipu-pdf.js'])
  vm.runInNewContext(fs.readFileSync(pathTo(name), 'utf8'), sandbox, {filename:name});
assert.equal(typeof shinyHandlers.get('quipu_i18n_catalog'), 'function');
assert.equal(window.QuipuI18n.t('ui.browser.data_uploading'), 'Uploading file…');
const upload = jqueryHandlers.find(x => x.name === 'change' && x.selector === '#archivo');
assert.ok(upload);
upload.callback.call({files:[{name:'students.xlsx'}]});
assert.equal(element('qp_archivo_status').textContent, 'Uploading file…');
const message = Object.fromEntries([
  ['ui.browser.data_uploading','Subiendo archivo…'],
  ['ui.browser.data_ready','Archivo listo para cargar'],
  ['ui.browser.template_uploading','Subiendo plantilla…'],
]);
shinyHandlers.get('quipu_i18n_catalog')({language:'es',messages:message});
assert.equal(document.documentElement.lang, 'es');
assert.equal(element('qp_archivo_status').textContent, 'Subiendo archivo…');
const uploadedTemplate = jqueryHandlers.find(x => x.name === 'change' && x.selector === '#up_docx');
assert.ok(uploadedTemplate);
uploadedTemplate.callback.call({files:[{name:'template.docx'}]});
assert.equal(element('qp_word_upload_status').textContent, 'Subiendo plantilla…');
shinyHandlers.get('quipu_i18n_catalog')({language:'en',messages:{}});
assert.equal(element('qp_archivo_status').textContent, 'Uploading file…');
assert.equal(element('qp_word_upload_status').textContent, 'Uploading template…');
shinyHandlers.get('quipu_preview_error')({error: 'Internal convert error'});
assert.equal(element('quipu_preview_status').textContent,
  'Preview could not be updated. The previous version may still be shown.');
shinyHandlers.get('quipu_i18n_catalog')({language:'es',messages:{
  'ui.browser.pdf_preview_update_failed':'No se pudo actualizar la vista previa. Es posible que aún se muestre la versión anterior.'
}});
assert.equal(element('quipu_preview_status').textContent,
  'No se pudo actualizar la vista previa. Es posible que aún se muestre la versión anterior.');
console.log('Browser translation and upload notices: OK');
