'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const file = path.join(__dirname, '../../inst/app/www/quipu-studio-state.js');
const window = {};
vm.runInNewContext(fs.readFileSync(file, 'utf8'), {window}, {filename: file});
const state = window.QuipuStudioState.create();
const text = {id: 'text-1', revision: 0, type: 'text', text: 'First', x: 10, y: 20,
  alignment: 'left', size: 24};
const image = {id: 'image-1', revision: 0, type: 'image', width: 20, height: 30};

assert.equal(state.replace([text, image]), true);
assert.equal(state.elements.length, 2);
state.selected = text.id;
assert.equal(state.selected, text.id);
assert.equal(state.version(text.id), 0);
state.update(text.id, {text: 'Updated'});
state.update(text.id, {alignment: 'justify'});
state.update(text.id, {x: 60, y: 70});
assert.equal(state.get(text.id).text, 'Updated');
assert.equal(state.get(text.id).alignment, 'justify');
assert.equal(state.get(text.id).x, 60);
assert.equal(state.get(text.id).y, 70);
assert.equal(state.version(text.id), 3);

// A delayed server render must not replace a newer committed revision.
state.accept(text.id, {revision: 3});
assert.equal(state.replace([{...text, revision: 2}, image]), true);
assert.equal(state.get(text.id).revision, 3);
assert.equal(state.get(text.id).text, 'Updated');
assert.equal(state.get(text.id).x, 60);

// Clearing text does not remove the text box.
state.update(text.id, {text: ''});
assert.equal(state.get(text.id).text, '');
assert.equal(state.elements.length, 2);

// Type transitions preserve identity; removal is a different operation.
state.update(image.id, {type: 'qr', size: 38});
assert.equal(state.get(image.id).type, 'qr');
assert.equal(state.get(image.id).size, 38);
assert.equal(state.remove(text.id), true);
assert.equal(state.selected, null);
assert.equal(state.get(text.id), null);
assert.equal(state.elements.length, 1);
assert.equal(state.insert({id: 'text-2', type: 'text', text: 'New'}), true);
assert.equal(state.insert({id: 'text-2'}), false);

// Invalid messages cannot silently duplicate or replace the model.
assert.equal(state.replace([{id: 'duplicate'}, {id: 'duplicate'}]), false);
assert.equal(state.elements.length, 2);
assert.equal(state.update('text-2', {id: 'hijacked'}), null);
assert.equal(state.get('text-2').id, 'text-2');

// Snapshots must not expose writable references to the live state.
const snapshot = state.snapshot();
snapshot[0].type = 'modified';
assert.equal(state.get(image.id).type, 'qr');
assert.equal(state.accept(image.id, {width: 42}).width, 42);
assert.equal(state.version(image.id), 5); // updates to other objects and server ACKs are excluded
console.log('Quipu studio state: OK');
