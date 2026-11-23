'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '../../');
const catalog = language => JSON.parse(fs.readFileSync(
  path.join(root, 'inst/app/i18n', `${language}.json`), 'utf8'));
const english = catalog('en');
const spanish = catalog('es');
const server = fs.readFileSync(path.join(root, 'inst/app/server.R'), 'utf8');
const keys = [
  'ui.certificate.media_source_default',
  'ui.certificate.value_from',
  'ui.certificate.manual_text_hint',
  'ui.certificate.dynamic_fields_in_text',
  'ui.certificate.manual_value',
  'ui.certificate.shared_marker_hint',
  'ui.static.data_source'
];
for (const key of keys) {
  assert.ok(typeof english[key] === 'string' && english[key].trim(), key);
  assert.ok(typeof spanish[key] === 'string' && spanish[key].trim(), key);
  assert.ok(server.includes(`t("${key}")`), `${key} must be localized in R`);
}
assert.deepEqual(Object.keys(english).sort(), Object.keys(spanish).sort());
console.log('Certificate source translations: OK');
