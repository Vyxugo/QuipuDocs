// Run with: node tests/js/test-language-selector.cjs
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const rootPath = path.resolve(__dirname, '../..');
const source = fs.readFileSync(path.join(rootPath,
  'inst/app/www/quipu-language.js'), 'utf8');
const ui = fs.readFileSync(path.join(rootPath,
  'inst/app/ui.R'), 'utf8');
assert.match(ui, /quipu_asset\("quipu-language\.js"\)/);

const listeners = new Map();
const sent = [];
let focused = null;
const events = [];
function addListener(type, fn) {
  const callbacks = listeners.get(type) || [];
  callbacks.push(fn); listeners.set(type, callbacks);
}
function fire(type, target, additional = {}) {
  for (const listener of listeners.get(type) || []) {
    listener({type, target, preventDefault() {}, stopPropagation() {},
      ...additional});
  }
}
function classes() {
  const values = new Set();
  return {add(...names) {names.forEach(name => values.add(name));},
    remove(...names) {names.forEach(name => values.delete(name));},
    toggle(name, selected) {if (selected) values.add(name); else values.delete(name);},
    contains(name) {return values.has(name);}};
}
function element(dataset = {}) {
  const attributes = new Map();
  const styles = new Map();
  return {dataset, hidden: false, classList: classes(), textContent: '',
    style: {removeProperty(key) {styles.delete(key);},
      set left(value) {styles.set('left', value);},
      set top(value) {styles.set('top', value);}},
    getAttribute(key) {return attributes.get(key);},
    setAttribute(key, value) {attributes.set(key, value);},
    focus(options) {
      focused = this;
      if (!options?.preventScroll) fire('scroll', this);
    },
    contains(target) {return this === target;},
    closest(selector) {return selector === '.qp-language-option[data-language]' &&
      this.dataset.language ? this : null;}
  };
}
const en = element({language: 'en'});
const es = element({language: 'es'});
const trigger = element();
trigger.getBoundingClientRect = () => ({right: 750, bottom: 48, top: 10});
const current = element();
const menu = element();
menu.hidden = true;
menu.offsetWidth = 180;
menu.offsetHeight = 96;
menu.querySelectorAll = () => [en, es];
menu.contains = target => target === menu || target === en || target === es;
const languageRoot = element();
languageRoot.querySelector = key => ({
  '#qp-language-trigger': trigger,
  '#qp-language-current': current
})[key];
languageRoot.appendChild = node => {node.parent = languageRoot;};
languageRoot.contains = target => target === languageRoot || target === trigger ||
  target === current || (menu.parent === languageRoot && menu.contains(target));
menu.parent = languageRoot;
const body = {appendChild(node) {node.parent = this;}};
const doc = {
  readyState: 'complete', body,
  querySelector(query) {return query === '.qp-language-select' ? languageRoot : null;},
  getElementById(key) {return key === 'qp-language-options' ? menu : null;},
  addEventListener: addListener,
  get activeElement() {return focused;}
};
const win = {
  innerWidth: 1100, innerHeight: 800,
  addEventListener(type, cb) {events.push({type, cb});},
  Shiny: {setInputValue(...args) {sent.push(args);}},
  QuipuI18n: {language() {return 'en';}}
};
vm.runInNewContext(source, {window: win, document: doc});
assert.equal(current.textContent, 'English');
fire('shiny:connected', doc);
assert.equal(sent.at(-1)[1], 'en');
fire('click', trigger);
assert.equal(menu.hidden, false);
assert.equal(menu.parent, body);
assert.equal(menu.classList.contains('is-open'), true);
assert.equal(focused, en);
assert.equal(trigger.getAttribute('aria-expanded'), 'true');
fire('scroll', en);
assert.equal(menu.hidden, false, 'Scrolling must not close an open picker');
fire('keydown', en, {key: 'ArrowDown'});
assert.equal(focused, es);
fire('keydown', es, {key: 'Enter'});
assert.equal(menu.hidden, true);
assert.equal(menu.parent, languageRoot);
assert.equal(sent.at(-1)[1], 'es');
assert.equal(current.textContent, 'Español');
fire('click', trigger);
assert.equal(menu.hidden, false);
fire('keydown', es, {key: 'Escape'});
assert.equal(menu.hidden, true);
fire('click', trigger);
fire('pointerdown', element());
assert.equal(menu.hidden, true);
const countBefore = sent.length;
fire('quipu:language-changed', doc, {detail: {language: 'en'}});
assert.equal(current.textContent, 'English');
assert.equal(sent.length, countBefore,
  'Updating the label from the server must not resend input');
const css = fs.readFileSync(path.join(rootPath,
  'inst/app/www/quipu.css'), 'utf8');
const selectorCss = css.slice(css.indexOf('/* Quipu language menu:'));
assert.ok(!selectorCss.includes('!' + 'important'));
assert.match(selectorCss, /\.qp-language-menu\.is-open/);
console.log('Quipu standalone language picker: OK');
