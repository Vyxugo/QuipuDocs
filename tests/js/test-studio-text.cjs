'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const web = name => fs.readFileSync(path.join(__dirname, '../../inst/app/www', name), 'utf8');
const editor = web('quipu-studio.js');
const start = editor.indexOf('  function endInlineTextEdit(save) {');
const end = editor.indexOf('  function applyStudioMessage(msg) {', start);
assert.ok(start > 0 && end > start);
assert.doesNotMatch(editor, /pendingText|quipu_studio_text_ack/);
const server = fs.readFileSync(path.join(__dirname,
  '../../inst/app/modules/server/certificate_formatting.R'), 'utf8');
const handler = server.slice(server.indexOf('observeEvent(input$studio_text_action, {'));
assert.match(handler, /expected_revision = a\$base_revision/);
assert.match(handler, /quipu_studio_model_ack/);
assert.match(handler, /\.studio_update_plain_text\(previous, a\$text\)/);

const window = {};
vm.runInNewContext(web('quipu-studio-state.js'), {window});
vm.runInNewContext(web('quipu-studio-sync.js'), {window, setTimeout, clearTimeout});
const studioState = window.QuipuStudioState.create();
studioState.insert({id:'title',type:'text',text:'Start',revision:0,editable:true});
const sent = [];
const sync = window.QuipuStudioSync.create({
  send(input,payload) {sent.push({input,payload});return true;},
  timeoutMs:30000
});
const context = {
  inlineEdit:null, studioState, studioSync:sync, deferred:null,
  recordHistory() {},
  drawStudio() {}, updateTextToolbar() {}, applyStudioMessage() {},
};
vm.runInNewContext(editor.slice(start,end), context);
function edit(text, save=true) {
  const previous = studioState.get('title').text;
  const content = {innerText:text, removeAttribute() {}};
  context.inlineEdit = {id:'title',before:previous,content,
    node:{classList:{remove() {}}}};
  vm.runInNewContext('endInlineTextEdit(' + save + ')', context);
}

edit('First revision');
assert.equal(studioState.get('title').text,'First revision');
assert.equal(sent.length,1);
assert.equal(sent[0].input,'studio_text_action');
assert.equal(sent[0].payload.text,'First revision');
// Editing again before receiving the first ACK must never block.
edit('Second revision');
edit('Final revision');
assert.equal(studioState.get('title').text,'Final revision');
assert.equal(sent.length,1);
assert.equal(sync.hasPending('title'),true);
sync.acknowledge({id:'title',nonce:sent[0].payload.nonce,
  accepted:true,state:{revision:1}});
assert.equal(sent.length,2);
assert.equal(sent[1].payload.text,'Final revision');
assert.equal(sent[1].payload.base_revision,1);
sync.acknowledge({id:'title',nonce:sent[1].payload.nonce,
  accepted:true,state:{revision:2}});
assert.equal(sync.hasPending('title'),false);
assert.equal(studioState.get('title').text,'Final revision');

// An abandoned edit and invalid dynamic markers must preserve the saved text.
edit('Unfinished', false);
assert.equal(studioState.get('title').text,'Final revision');
edit('{{invalid}}');
assert.equal(studioState.get('title').text,'Final revision');
edit('A'.repeat(5001));
assert.equal(studioState.get('title').text,'Final revision');
assert.equal(sent.length,2);
// Empty content is valid manual text, not an object deletion.
edit('');
assert.equal(studioState.get('title').text,'');
assert.equal(sent.length,3);
// Independent formatting and geometry must follow the text revision, not replace it.
sync.enqueue('title', 2, 'studio_format_action',
  {field:'alignment',value:'justify'}, 'format:alignment');
sync.enqueue('title', 2, 'studio_action',
  {kind:'resize',x:65,y:42,text_width:30,text_height:12}, 'geometry');
assert.equal(sent.length,3);
sync.acknowledge({id:'title',nonce:sent[2].payload.nonce,
  accepted:true,state:{revision:3}});
assert.equal(sent[3].input,'studio_format_action');
assert.equal(sent[3].payload.base_revision,3);
sync.acknowledge({id:'title',nonce:sent[3].payload.nonce,
  accepted:true,state:{revision:4}});
assert.equal(sent[4].input,'studio_action');
assert.equal(sent[4].payload.base_revision,4);
sync.acknowledge({id:'title',nonce:sent[4].payload.nonce,
  accepted:true,state:{revision:5}});
assert.equal(sync.hasPending(),false);
assert.equal(studioState.get('title').text,'');
console.log('Quipu studio text: OK');
