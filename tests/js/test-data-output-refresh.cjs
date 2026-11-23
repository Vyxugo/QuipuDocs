"use strict";
// Run with: node tests/js/test-data-output-refresh.cjs
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");
const handlers = [];
let adjusted = 0;
const table = {
  isConnected: true,
  getClientRects() { return [1]; }
};
const document = { addEventListener() {}, getElementById() { return null; } };
function $(target) {
  return {
    on(events, selector, fn) {
      handlers.push({events, fn: typeof selector === "function" ? selector : fn});
      return this;
    },
    each(fn) {
      if (typeof target === "string") fn.call(table);
      return this;
    },
    DataTable() {
      return {columns: {adjust() { adjusted += 1; }}};
    }
  };
}
$.fn = {dataTable: {isDataTable() { return true; }}};
const window = {
  QuipuI18n: {t(key) { return key; }},
  setTimeout(fn) { fn(); return 1; },
  clearTimeout() {},
  requestAnimationFrame(fn) { fn(); },
  addEventListener() {}
};
const code = fs.readFileSync(path.resolve(__dirname,
  "../../inst/app/www/quipu-data.js"), "utf8");
vm.runInNewContext(code, {window, document, $, console});
const handler = handlers.find(item => item.events === "shiny:visualchange");
assert.ok(handler, "DATA must refresh when Shiny reveals the preview");
handler.fn({target: {id: "tabla"}});
assert.equal(adjusted, 1, "DataTables columns must be recalculated");
console.log("DATA output refresh: OK");
