'use strict';
const assert = require('assert');
const fs = require('fs');
const path = require('path');
const vm = require('vm');

const source = fs.readFileSync(path.join(__dirname, '../../inst/app/www/quipu-download.js'), 'utf8');
const run = async (response) => {
  let listener;
  const saved = [], opened = [];
  const link = {
    href: 'http://site/session/1/download/ms_dl_docx?w=', dataset: {},
    classList: {contains: () => false}, getAttribute: () => 'x',
    setAttribute() {}, removeAttribute() {}
  };
  vm.runInNewContext(source, {
    console: {error() {}}, setTimeout() {}, decodeURIComponent, Error,
    URL: {createObjectURL: () => 'blob:file', revokeObjectURL() {}},
    window: {open: address => opened.push(address)},
    fetch: async () => response,
    document: {
      addEventListener: (name, action) => { listener = action; },
      body: {appendChild() {}},
      createElement: () => ({click() { saved.push([this.href, this.download]); }, remove() {}})
    }
  });
  let prevented = false;
  listener({target: {closest: () => link}, preventDefault: () => { prevented = true; }});
  await new Promise(resolve => setImmediate(resolve));
  assert.ok(prevented);
  assert.strictEqual(link.dataset.quipuBusy, undefined);
  return {saved, opened};
};
const answer = header => ({ok: true, blob: async () => ({}), headers: {get: () => header}});
(async () => {
  let result = await run(answer('attachment; filename="art_journal.docx"'));
  assert.deepStrictEqual(result.saved, [['blob:file', 'art_journal.docx']]);
  result = await run(answer("attachment; filename=\"x\"; filename*=UTF-8''art%C3%ADculo.docx"));
  assert.strictEqual(result.saved[0][1], 'artículo.docx');
  result = await run({ok: false, status: 500});
  assert.strictEqual(result.saved.length, 0);
  assert.strictEqual(result.opened.length, 1);
  console.log('hosted download ok');
})().catch(error => { console.error(error); process.exit(1); });
