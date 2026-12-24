// Browser save status translations
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '../..');
const browser = fs.readFileSync(path.join(root, 'inst/app/www/quipu.js'), 'utf8');
const ui = fs.readFileSync(path.join(root, 'inst/app/ui.R'), 'utf8');
const catalogs = Object.fromEntries(['en', 'es'].map(language => [language,
  JSON.parse(fs.readFileSync(path.join(root, `inst/app/i18n/${language}.json`), 'utf8'))]));

const required = ['ui.browser.studio_saving', 'ui.browser.studio_saved',
  'ui.browser.studio_error'];
for (const key of required) {
  for (const language of ['en', 'es']) {
    assert.equal(typeof catalogs[language][key], 'string', `${language}: ${key}`);
    assert.ok(catalogs[language][key].length > 0, `${language}: ${key}`);
  }
}

assert.match(ui, /tags\$script\(src = quipu_asset\("quipu\.js"\)\)/);
assert.ok(ui.indexOf('quipu_asset("quipu.js")') < ui.indexOf('quipu-studio.js'));

const start = browser.indexOf('(function () {');
const end = browser.indexOf('}());', start);
assert.ok(start >= 0 && end > start);
const handlers = new Map();
const context = {
  window: {},
  document: {documentElement: {lang: 'en'}, dispatchEvent() {}},
  CustomEvent: class CustomEvent {
    constructor(type, options) {this.type = type; this.detail = options.detail;}
  },
  Shiny: {addCustomMessageHandler(name, callback) {handlers.set(name, callback);}}
};
vm.runInNewContext(browser.slice(start, end + 5), context);
const translate = context.window.QuipuI18n.t;
assert.equal(translate('ui.browser.studio_saved'), 'Saved');
assert.equal(translate('ui.browser.studio_saving'), 'Saving…');
assert.equal(translate('ui.browser.studio_error'), 'Save failed');

const setCatalog = handlers.get('quipu_i18n_catalog');
assert.equal(typeof setCatalog, 'function');
setCatalog({language: 'es', messages: catalogs.es});
assert.equal(translate('ui.browser.studio_saved'), 'Guardado');
assert.equal(translate('ui.browser.studio_saving'), 'Guardando…');
assert.equal(translate('ui.browser.studio_error'), 'Error al guardar');
setCatalog({language: 'en', messages: catalogs.en});
assert.equal(translate('ui.browser.studio_saved'), 'Saved');

console.log('Quipu certificate save status translations: OK');
