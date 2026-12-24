// Quipu certificate studio: local DOM canvas, no remote scripts or uploads.
// Only the export engine in R produces final PNG/PDF. Canvas edits are estimates
// and are persisted by object ID after pointerup; preview is the exact R render.
(function () {
  'use strict';
  let background = null;
  const studioState = window.QuipuStudioState.create();
  const studioHistory = window.QuipuStudioHistory.create();
  const elements = studioState.elements;
  const removedObjects = new Map();
  const pendingCopies = new Map();
  let objectSequence = 0;
  let zoom = 1; // multiplier relative to the fitted page, never saved to the design
  let touchPinch = null;
  let drag = null;
  let deferred = null;
  let sidebarDrag = null;
  let activeTab = 'data';
  let wasCertificateActive = false;
  let inlineEdit = null;
  let lastRenderRevision = -1;
  let mappingSequence = 0;
  let mappingEpoch = 0;
  const confirmedSequence = new Map();
  const mirroredChanges = new WeakSet();
  const pendingSources = new Map();
  const canonicalSources = new Map();
  const pendingManual = new Map();
  const studioSync = window.QuipuStudioSync.create({
    send(input, payload) {
      if (!window.Shiny?.setInputValue) return false;
      Shiny.setInputValue(input, payload, {priority: 'event'});
      return true;
    },
    onChange(status) {
      syncStatus = status;
      updateSaveStatus();
    },
    onSettled(message, hasMore) {
      if (message.removed) studioState.confirmRemoval(message.id);
      if (message.created && pendingCopies.has(message.created.id)) {
        pendingCopies.delete(message.created.id);
        studioSync.resume(message.created.id, message.created.revision);
      }
      if (message.state && studioState.isRemoved(message.id)) {
        // An ACK must not restore a locally deleted object.
      } else if (hasMore || drag?.id === message.id) {
        // The browser may already contain a newer local edit, including the
        // position of an object that is still being dragged.
        studioState.accept(message.id, {revision: message.state.revision});
      } else {
        applyServerState(message.state);
      }
      if (!studioSync.hasPending() && deferred && !drag && !inlineEdit) {
        const next = deferred;
        deferred = null;
        applyStudioMessage(next);
      } else drawStudio();
      updateTextToolbar();
    },
    onRebase(message) {
      studioState.accept(message.id, {revision: message.state.revision});
    },
    onFailure(details) {
      if (details.reason === 'rejected' && details.input === 'studio_object_action') {
        const action = details.payload;
        if (action.kind === 'delete') {
          const previous = removedObjects.get(details.id);
          if (previous) {
            studioState.restore(previous.element, previous.index);
            removedObjects.delete(details.id);
            studioSync.skipRejected(details.id, details.message?.state?.revision);
            drawStudio();
          }
        } else if (action.kind === 'duplicate') {
          studioState.remove(action.new_id);
          studioSync.drop(action.new_id);
          pendingCopies.delete(action.new_id);
          studioSync.skipRejected(details.id, details.message?.state?.revision);
          drawStudio();
        } else if (action.kind === 'create') {
          studioState.remove(details.id);
          studioSync.drop(details.id);
          drawStudio();
        }
      }
      console.warn('Quipu studio edit not confirmed:', details.reason, details.id);
      if (window.Shiny?.setInputValue)
        Shiny.setInputValue('studio_sync_error',
          {id: details.id, reason: details.reason, nonce: Date.now()},
          {priority: 'event'});
    }
  });
  const $id = id => document.getElementById(id);
  const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
  const getStage = () => $id('studio_canvas');
  const tr = key => window.QuipuI18n.t(key);
  let syncStatus = 'saved';
  let pendingGuard = false;
  let disconnected = false;
  let guardedControl = null;
  let exportSequence = 0;
  const exportWaiters = new Map();
  let mappingWaiters = [];
  function updateHistoryButtons() {
    const undo = $id('studio_undo');
    const redo = $id('studio_redo');
    if (undo) undo.disabled = !studioHistory.canUndo;
    if (redo) redo.disabled = !studioHistory.canRedo;
  }
  function updateSaveStatus() {
    const node = $id('studio_save_status');
    if (!node) return;
    const pending = pendingSources.size || pendingManual.size;
    const state = disconnected || syncStatus === 'error' ? 'error' :
      (pending || pendingGuard || studioSync.hasPending()) ? 'saving' : 'saved';
    node.hidden = state === 'saved';
    node.textContent = node.hidden ? '' : tr('ui.browser.studio_' + state);
    node.dataset.status = state;
    const retry = $id('studio_retry');
    if (retry) retry.hidden = state !== 'error';
  }
  function notifyMappingWaiters() {
    updateSaveStatus();
    if (pendingSources.size || pendingManual.size) return;
    for (const resolve of mappingWaiters) resolve();
    mappingWaiters = [];
  }
  function waitForMappings(maxWaitMs = 30000) {
    if (!pendingSources.size && !pendingManual.size) return Promise.resolve();
    return new Promise((resolve, reject) => {
      let timer;
      const done = () => {clearTimeout(timer); resolve();};
      mappingWaiters.push(done);
      timer = setTimeout(() => {
        mappingWaiters = mappingWaiters.filter(waiter => waiter !== done);
        reject(new Error('timeout'));
      }, maxWaitMs);
    });
  }
  function cleanDesignElement(el) {
    return {id: el.id, revision: el.revision, type: el.type,
      text: el.template_text ?? el.text, x: el.x, y: el.y, size: el.size,
      color: el.color, alignment: el.alignment,
      font: el.font_source || el.font, bold: !!el.bold, italic: !!el.italic,
      text_width: el.text_width || 0, text_height: el.text_height || 0,
      image_width: el.width ?? el.image_width ?? 20,
      image_height: el.height ?? el.image_height ?? 25,
      image_fit: el.image_fit || 'fit',
      qr_background: el.qr_background || 'white',
      source_column: el.source_column || null};
  }
  function recordHistory(entry) {
    studioHistory.record(entry);
    updateHistoryButtons();
  }
  function applyHistoryCommand(command) {
    if (!command || !window.Shiny?.setInputValue) return false;
    const el = studioState.get(command.id);
    if (command.kind === 'update') {
      if (!el) return false;
      const field = command.field;
      const value = command.value;
      const local = field === 'font' ? 'font_source' :
        field === 'image_width' ? 'width' :
        field === 'image_height' ? 'height' : field;
      studioState.update(el.id, field === 'font' ? {font: value, font_source: value} :
        field === 'text' ? {text: value, template_text: value} : {[local]: value});
      if (['font','alignment','bold','italic'].includes(field) ||
          (['size','color'].includes(field) && el.type === 'text'))
        studioSync.enqueue(el.id, el.revision, 'studio_format_action',
          {field, value}, 'format:' + field);
      else studioSync.enqueue(el.id, el.revision, 'studio_property_action',
        {field, value}, 'property:' + field);
      if (field === 'type' && ['image','qr'].includes(value) &&
          typeof command.source_column === 'string' && command.source_column) {
        studioState.update(el.id, {source_column:command.source_column});
        studioSync.enqueue(el.id, el.revision, 'studio_property_action',
          {field:'source_column', value:command.source_column},
          'property:source_column');
      }
    } else if (command.kind === 'geometry') {
      if (!el) return false;
      studioState.update(el.id, command.geometry);
      const current = studioState.get(el.id);
      const geometry = {kind:'resize', x:current.x, y:current.y};
      if (current.type === 'image') {
        geometry.width = current.width; geometry.height = current.height;
      } else if (current.type === 'qr') geometry.size = current.size;
      else {
        geometry.text_width = current.text_width || 0;
        geometry.text_height = current.text_height || 0;
      }
      studioSync.enqueue(el.id, el.revision, 'studio_action', geometry, 'geometry');
    } else if (command.kind === 'remove') {
      if (!el) return false;
      removedObjects.set(el.id, {element:{...el},
        index:elements.findIndex(item => item.id === el.id)});
      studioState.remove(el.id, true);
      studioSync.enqueue(el.id, el.revision, 'studio_object_action',
        {kind:'delete'}, null);
    } else if (command.kind === 'restore') {
      if (el || !command.element) return false;
      const draft = {...command.element};
      if (!studioState.insert(draft, true, command.index)) return false;
      studioState.selected = draft.id;
      studioSync.enqueue(draft.id, draft.revision, 'studio_object_action',
        {kind:'restore', element:cleanDesignElement(draft),
          index:command.index}, null);
    } else return false;
    drawStudio();
    updateStudioSelection();
    return true;
  }
  function navigateHistory(redo) {
    if (drag || inlineEdit) return;
    const changed = redo ? studioHistory.redo(applyHistoryCommand) :
      studioHistory.undo(applyHistoryCommand);
    if (changed) updateHistoryButtons();
  }
  const HANDLE_DIRECTIONS = ['nw', 'n', 'ne', 'e', 'se', 's', 'sw', 'w'];
  const send = (action) => {
    if (window.Shiny && typeof Shiny.setInputValue === 'function') {
      action.nonce = Date.now() + Math.random();
      Shiny.setInputValue('studio_action', action, {priority: 'event'});
      return action.nonce;
    }
    return null;
  };
  // Never show a stale PDF layer after a local edit/resize, even if the
  // Shiny acknowledgement has not arrived yet. Use HTML only temporarily.
  function hasCurrentTextImage(el) {
    const s = el.text_image_state;
    return el.type === 'text' && !!el.text_image && !!s &&
      s.text === el.text && s.size === el.size &&
      s.color === el.color && s.font === (el.font_source || el.font) &&
      s.alignment === el.alignment && s.bold === !!el.bold &&
      s.italic === !!el.italic &&
      s.text_width === (el.text_width || 0) &&
      s.text_height === (el.text_height || 0) &&
      ((el.text_width || 0) > 0 || s.x === el.x) &&
      Number(el.text_image_width) > 0 && Number(el.text_image_height) > 0 &&
      Number(el.text_image_canvas_width) > 0 &&
      Number(el.text_image_canvas_height) > 0;
  }
  function getElementPosition(node, el, stage) {
    node.style.left = `${el.x}%`;
    node.style.top = `${el.y}%`;
    node.style.color = el.color || '#000000';
    if (el.type === 'image') {
      node.style.width = `${el.width}%`;
      node.style.height = `${el.height}%`;
      node.style.transform = 'translate(-50%, -50%)';
    } else if (el.type === 'qr') {
      node.style.width = `${clamp(el.size / 10, 1, 40)}%`;
      node.style.height = 'auto';
      node.style.aspectRatio = '1 / 1';
      node.style.transform = 'translate(-50%, -50%)';
    } else {
      const exact = hasCurrentTextImage(el);
      node.classList.toggle('has-text-raster', exact);
      node.style.height = exact ?
        `${el.text_image_height / el.text_image_canvas_height * 100}%` :
        el.text_height > 0 ? `${el.text_height}%` : 'auto';
      node.style.minHeight = exact ? '0' : 'max-content';
      node.style.display = 'flex';
      node.style.alignItems = 'center';
      node.style.width = exact ?
        `${el.text_image_width / el.text_image_canvas_width * 100}%` :
        el.text_width > 0 ? `${el.text_width}%` :
        el.alignment === 'justify' ? '65%' : 'max-content';
      node.style.maxWidth = exact ? 'none' : '100%';
      node.style.transform = 'translate(-50%, -50%)';
      node.style.textAlign = el.alignment === 'left' ? 'left' :
        el.alignment === 'right' ? 'right' : el.alignment === 'justify' ? 'justify' : 'center';
      node.style.textAlignLast = el.alignment === 'justify' ? 'left' : 'auto';
      node.style.fontFamily = el.font || 'serif';
      if (stage.clientWidth > 0)
        node.style.fontSize = `${Math.max(6, (el.size || 24) * stage.clientWidth / 1000)}px`;
      node.style.fontWeight = el.bold ? '700' : '400';
      node.style.fontStyle = el.italic ? 'italic' : 'normal';
    }
  }
  // Keep existing DOM nodes while changing geometry. Replacing every child on
  // every Shiny message caused visible blinking and lost selection/focus.
  function syncResizeHandles(node, isSelected) {
    node.classList.toggle('selected', isSelected);
    const grips = node.querySelectorAll('.qp-studio-handle');
    if (!isSelected) { grips.forEach(h => h.remove()); return; }
    if (grips.length === HANDLE_DIRECTIONS.length) return;
    grips.forEach(h => h.remove());
    HANDLE_DIRECTIONS.forEach(dir => {
      const grip = document.createElement('span');
      grip.className = 'qp-studio-handle qp-studio-handle-' + dir;
      grip.dataset.handle = dir;
      node.appendChild(grip);
    });
  }
  function renderStudioContent(node, el) {
    const selector = el.type === 'text' ? '.qp-studio-object-text' :
      el.src ? '.qp-studio-object-image' : '.qp-studio-missing';
    let content = node.querySelector(selector);
    if (!content) {
      node.replaceChildren();
      content = el.type === 'text' ? document.createElement('span') :
        el.src ? document.createElement('img') : document.createElement('span');
      content.className = el.type === 'text' ? 'qp-studio-object-text' :
        el.src ? 'qp-studio-object-image' : 'qp-studio-missing';
      node.appendChild(content);
    }
    if (el.type === 'text') {
      const value = typeof el.text === 'string' ? el.text : '';
      // Never destroy the active caret or selected text during a server refresh.
      if ((!inlineEdit || inlineEdit.id !== el.id) && content.textContent !== value)
        content.textContent = value;
      let raster = node.querySelector('.qp-studio-text-raster');
      if (!raster) {
        raster = document.createElement('img');
        raster.className = 'qp-studio-text-raster';
        raster.alt = '';
        raster.draggable = false;
        node.insertBefore(raster, content);
      }
      if (el.text_image && raster.getAttribute('src') !== el.text_image)
        raster.src = el.text_image;
    } else if (el.src) {
      if (content.getAttribute('src') !== el.src) content.src = el.src;
      content.alt = tr(el.type === 'qr' ? 'ui.browser.qr_alt' :
        'ui.browser.mapped_image_alt');
      content.draggable = false;
    } else {
      const key = el.error_key && /^ui\.browser\./.test(el.error_key) ?
        el.error_key : (el.error && el.error_key !== 'errors.studio_qr_empty' ?
        'ui.browser.media_unavailable' :
        el.type === 'qr' ? 'ui.browser.qr_source_missing' : 'ui.browser.image_source_missing');
      const value = tr(key);
      if (content.textContent !== value) content.textContent = value;
    }
  }
  function drawStudio() {
    const stage = getStage();
    if (!stage || !background) return;
    stage.style.aspectRatio = `${background.width} / ${background.height}`;
    let bg = stage.querySelector('.qp-studio-background');
    if (!bg) {
      bg = document.createElement('img');
      bg.className = 'qp-studio-background';
      bg.draggable = false;
      bg.alt = tr('ui.browser.background_alt');
      stage.prepend(bg);
    }
    if (bg.getAttribute('src') !== background.src) bg.src = background.src;
    const existing = new Map(Array.from(stage.querySelectorAll('.qp-studio-object'))
      .map(node => [node.dataset.id, node]));
    const keep = new Set();
    elements.forEach((el, order) => {
      keep.add(el.id);
      let node = existing.get(el.id);
      if (node && node.dataset.type !== el.type) { node.remove(); node = null; }
      if (!node) {
        node = document.createElement('div');
        node.className = 'qp-studio-object';
        node.dataset.id = el.id;
        node.dataset.type = el.type;
        node.tabIndex = 0;
        node.setAttribute('role', 'button');
      }
      node.dataset.order = String(order);
      node.setAttribute('aria-label', `${tr('ui.browser.object_type_' + el.type)} ${el.text || el.id}`);
      renderStudioContent(node, el);
      getElementPosition(node, el, stage);
      syncResizeHandles(node, el.id === studioState.selected);
      // Append only for a new object or an actual ordering change.
      if (stage.children[order + 1] !== node) stage.insertBefore(node, stage.children[order + 1] || null);
    });
    existing.forEach((node, id) => { if (!keep.has(id)) node.remove(); });
  }
  function updateStudioSelection() {
    const stage = getStage();
    if (!stage) return;
    stage.querySelectorAll('.qp-studio-object').forEach(node =>
      syncResizeHandles(node, node.dataset.id === studioState.selected));
    updateTextToolbar();
  }
  // No duplicate Shiny typography inputs: toolbar operates on the selected
  // object ID and R keeps the authoritative certificate object state.
  function getCurrentText() {
    const el = elements.find(e => e.id === studioState.selected);
    const editMode = document.querySelector('input[name="studio_mode"][value="edit"]:checked');
    return editMode && el?.type === 'text' ? el : null;
  }
  function updateTextToolbar() {
    const toolbar = $id('studio_formatbar');
    if (!toolbar) return;
    const el = getCurrentText();
    // The toolbar must never disappear: only its actions become unavailable.
    toolbar.classList.add('is-visible');
    toolbar.setAttribute('aria-disabled', String(!el));
    toolbar.querySelectorAll('button, input, select').forEach(control => {
      control.disabled = !el;
      if (!el && control.matches('[data-studio-format]')) {
        control.setAttribute('aria-pressed', 'false');
        control.classList.remove('is-active');
      }
    });
    if (!el) return;
    const font = $id('studio_font_family');
    if (font && document.activeElement !== font) {
      const source = el.font_source || el.font || 'serif';
      font.querySelectorAll('[data-imported-font]').forEach(opt => opt.remove());
      if (!Array.from(font.options).some(opt => opt.value === source)) {
        const custom = document.createElement('option');
        custom.value = source;
        custom.textContent = source;
        custom.dataset.importedFont = 'yes';
        font.appendChild(custom);
      }
      font.value = source;
    }
    const size = $id('studio_font_size');
    if (size && document.activeElement !== size) size.value = Math.round(el.size || 24);
    const color = $id('studio_font_color');
    if (color && document.activeElement !== color) color.value = /^#[a-f0-9]{6}$/i.test(el.color || '') ? el.color : '#000000';
    document.querySelectorAll('[data-studio-format]').forEach(button => {
      const field = button.dataset.studioFormat;
      const pressed = field === 'bold' ? !!el.bold :
        field === 'italic' ? !!el.italic :
        field === 'alignment' && (el.alignment || 'center') === button.dataset.value;
      button.setAttribute('aria-pressed', String(pressed));
      button.classList.toggle('is-active', !!pressed);
    });
    // Editing instructions belong in contextual tooltips, not the canvas.
  }
  function applyTextFormat(field, value) {
    const el = getCurrentText();
    if (!el || inlineEdit) return;
    const props = {size:'size', font:'font_source', color:'color',
      alignment:'alignment', bold:'bold', italic:'italic'};
    const key = props[field];
    if (!key) return;
    if (field === 'size' && (!Number.isFinite(value) || value < 6 || value > 400)) return;
    if (el[key] === value) return;
    recordHistory({undo:{kind:'update', id:el.id, field, value:el[key]},
      redo:{kind:'update', id:el.id, field, value},
      mergeKey:field === 'color' ? el.id + ':color' : null});
    studioState.update(el.id, field === 'font' ?
      {[key]: value, font: value} : {[key]: value});
    drawStudio();
    updateTextToolbar();
    studioSync.enqueue(el.id, el.revision, 'studio_format_action',
      {field, value}, 'format:' + field);
  }
  function beginInlineTextEdit(object) {
    if (inlineEdit || !object) return;
    const el = elements.find(e => e.id === object.dataset.id);
    if (!el || el.type !== 'text' || !el.editable ||
        !document.querySelector('input[name="studio_mode"][value="edit"]:checked')) return;
    const textNode = object.querySelector('.qp-studio-object-text');
    if (!textNode) return;
    if (drag) drag = null;
    studioState.selected = el.id;
    updateStudioSelection();
    switchStudioTab('properties');
    inlineEdit = {id:el.id, node:object, content:textNode, before:el.text};
    object.classList.add('is-editing');
    textNode.setAttribute('contenteditable', 'true');
    textNode.setAttribute('role', 'textbox');
    textNode.setAttribute('aria-label', tr('ui.browser.edit_manual_text'));
    textNode.setAttribute('aria-multiline', 'true');
    textNode.spellcheck = false;
    textNode.focus();
    const range = document.createRange();
    range.selectNodeContents(textNode);
    const selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
  }
  function endInlineTextEdit(save) {
    const active = inlineEdit;
    if (!active) return;
    inlineEdit = null;
    const el = studioState.get(active.id);
    const text = active.content.innerText.replace(/\r\n?/g, '\n');
    active.content.removeAttribute('contenteditable');
    active.content.removeAttribute('role');
    active.content.removeAttribute('aria-label');
    active.content.removeAttribute('aria-multiline');
    active.node.classList.remove('is-editing');
    if (!el) return;
    if (!save || text === active.before || text.includes('{{') ||
        text.includes('}}') || text.length > 5000) {
      studioState.accept(el.id, {text: active.before});
    } else {
      recordHistory({undo:{kind:'update',id:el.id,field:'text',value:active.before},
        redo:{kind:'update',id:el.id,field:'text',value:text}});
      studioState.update(el.id, {text, template_text:text});
      // Text, geometry and formatting share the object's revision queue.
      // The next edit can start without waiting for the previous ACK.
      studioSync.enqueue(el.id, el.revision, 'studio_text_action',
        {text}, 'text');
    }
    drawStudio();
    updateTextToolbar();
    if (deferred && !studioSync.hasPending()) {
      const next = deferred;
      deferred = null;
      applyStudioMessage(next);
    }
  }
  function applyStudioMessage(msg) {
    if (!getStage()) { deferred = msg; return; }
    if (Number.isFinite(msg.revision)) {
      if (msg.revision <= lastRenderRevision) return;
      lastRenderRevision = msg.revision;
    }
    if (msg.background && background?.src !== msg.background.src) {
      studioHistory.clear();
      updateHistoryButtons();
    }
    if (msg.background) background = msg.background;
    if (Array.isArray(msg.elements)) {
      studioState.replace(msg.elements);
      for (const id of removedObjects.keys()) {
        if (!studioState.isRemoved(id)) removedObjects.delete(id);
      }
    }
    if (!studioState.hasDraft(studioState.selected) &&
        (typeof msg.selected === 'string' || msg.selected === null))
      studioState.selected = msg.selected && studioState.get(msg.selected) ? msg.selected : null;
    drawStudio();
    applyCanvasZoom();
    updateTextToolbar();
  }
  function switchStudioTab(tab) {
    if (!['objects', 'properties', 'data'].includes(tab)) return;
    activeTab = tab;
    document.querySelectorAll('.qp-studio-tab').forEach(button => {
      const isActive = button.dataset.studioTab === tab;
      button.classList.toggle('is-active', isActive);
      button.setAttribute('aria-selected', String(isActive));
      button.tabIndex = isActive ? 0 : -1;
    });
    document.querySelectorAll('.qp-studio-pane').forEach(pane =>
      pane.classList.toggle('is-active', pane.dataset.studioPane === tab));
  }
  function syncWorkspaceMode() {
    const type = document.querySelector('input[name="tipo"]:checked')?.value;
    const active = type === 'imagen' && !!document.querySelector('.qp-studio');
    const word = type === 'word' && !!document.querySelector('.qp-word-workspace');
    document.body.classList.toggle('qp-studio-image-active', active);
    document.body.classList.toggle('qp-studio-word-active', word);
    if (active && !wasCertificateActive) switchStudioTab('data');
    wasCertificateActive = active;
    if (!active) toggleExportPanel(false);
    else requestAnimationFrame(applyCanvasZoom);
  }
  function toggleExportPanel(open) {
    const card = $id('qp_studio_export_card');
    const button = $id('studio_export_toggle');
    if (!card) return;
    const active = document.body.classList.contains('qp-studio-image-active') ||
      document.body.classList.contains('qp-studio-word-active');
    card.classList.toggle('is-studio-drawer', !!open && active);
    document.body.classList.toggle('qp-studio-export-open', !!open && active);
    requestAnimationFrame(applyCanvasZoom);
    if (button) button.setAttribute('aria-expanded', String(!!open));
    $id('qp_word_export_jump')?.setAttribute('aria-expanded', String(!!open && active));
  }
  function startSidebarResize(event) {
    const splitter = event.target.closest('#studio_sidebar_splitter');
    if (!splitter || window.matchMedia('(max-width:900px)').matches) return;
    const grid = splitter.closest('.qp-studio-grid');
    if (!grid) return;
    event.preventDefault();
    sidebarDrag = {grid, pointerId:event.pointerId, startX:event.clientX,
      startWidth:grid.querySelector('.qp-studio-sidebar')?.getBoundingClientRect().width || 350};
    try { splitter.setPointerCapture(event.pointerId); } catch (_) {}
  }
  function updateSidebarResize(event) {
    if (!sidebarDrag || event.pointerId !== sidebarDrag.pointerId) return;
    const max = Math.max(260, Math.min(480, sidebarDrag.grid.clientWidth - 340));
    const width = clamp(sidebarDrag.startWidth + event.clientX - sidebarDrag.startX, 260, max);
    sidebarDrag.grid.style.setProperty('--qp-studio-sidebar-width', Math.round(width) + 'px');
    applyCanvasZoom();
  }
  function endSidebarResize(event) {
    if (!sidebarDrag || event.pointerId !== sidebarDrag.pointerId) return;
    sidebarDrag = null;
    applyCanvasZoom();
  }
  // A resize changes the selected box, never its font size. Coordinates are
  // relative to the unscaled stage and are independent of browser zoom.
  function getResizeEdges(start, dir, dx, dy, minWidth, minHeight, maxW, maxH) {
    let {left, top, right, bottom} = start;
    if (dir.includes('w')) left = clamp(left + dx, 0, right - minWidth);
    if (dir.includes('e')) right = clamp(right + dx, left + minWidth, maxW);
    if (dir.includes('n')) top = clamp(top + dy, 0, bottom - minHeight);
    if (dir.includes('s')) bottom = clamp(bottom + dy, top + minHeight, maxH);
    return {left, top, right, bottom};
  }
  function resizeSquare(start, dir, dx, dy, stageW, stageH) {
    const current = start.right - start.left;
    // A QR uses one physical side length, regardless of certificate aspect.
    // Side handles resize it around the opposite side and vertical centre.
    const deltaW = (dir.includes('w') ? -dx : dir.includes('e') ? dx : 0);
    const deltaH = (dir.includes('n') ? -dy : dir.includes('s') ? dy : 0);
    const delta = (dir.length === 2 && Math.abs(deltaH) > Math.abs(deltaW)) ?
      deltaH : (dir === 'n' || dir === 's' ? deltaH : deltaW);
    const side = clamp(current + delta, stageW * .006, Math.min(stageW * .4, stageH));
    const cx = (start.left + start.right) / 2;
    const cy = (start.top + start.bottom) / 2;
    let left = dir.includes('w') ? start.right - side : dir.includes('e') ? start.left : cx - side / 2;
    let top = dir.includes('n') ? start.bottom - side : dir.includes('s') ? start.top : cy - side / 2;
    left = clamp(left, 0, Math.max(0, stageW - side));
    top = clamp(top, 0, Math.max(0, stageH - side));
    return {left, top, right: left + side, bottom: top + side};
  }
  function startCanvasPointer(event) {
    const stage = getStage();
    if (!stage || !stage.contains(event.target)) return;
    if (!document.querySelector('input[name="studio_mode"][value="edit"]:checked')) return;
    const object = event.target.closest('.qp-studio-object');
    if (inlineEdit) return;
    if (!object) {
      // Clicking empty certificate space clears the browser and Shiny selection.
      // Do not switch the user's chosen Data/Objects/Properties tab.
      if (studioState.selected !== null) {
        studioState.selected = null;
        updateStudioSelection();
        // Update Shiny's conditional Properties panel without waiting for a
        // geometry change. The existing radio control is then reconciled in R.
        if (window.Shiny?.setInputValue)
          Shiny.setInputValue('el_sel', '', {priority: 'event'});
        send({kind: 'deselect'});
      }
      return;
    }
    const el = elements.find(e => e.id === object.dataset.id);
    if (!el) return;
    event.preventDefault();
    const handle = event.target.closest('.qp-studio-handle');
    studioState.selected = el.id;
    updateStudioSelection();
    switchStudioTab('properties');
    // Selecting the same object a second time must also activate Properties.
    // Its Shiny conditional panels depend on el_sel, not on the canvas state.
    if (window.Shiny?.setInputValue)
      Shiny.setInputValue('el_sel', el.id, {priority: 'event'});
    send({kind: 'select', id: el.id});
    const stageRect = stage.getBoundingClientRect();
    const box = object.getBoundingClientRect();
    drag = {id: el.id, target: object, handle: handle?.dataset.handle || null,
      pointerId: event.pointerId, startX: event.clientX, startY: event.clientY,
      stageWidth: stageRect.width, stageHeight: stageRect.height,
      edges: {left: box.left - stageRect.left, top: box.top - stageRect.top,
        right: box.right - stageRect.left, bottom: box.bottom - stageRect.top},
      start: {...el}, moved: false};
    try { object.setPointerCapture(event.pointerId); } catch (_) {}
  }
  function moveCanvasPointer(event) {
    if (!drag || drag.pointerId !== event.pointerId) return;
    const stage = getStage();
    if (!stage) return;
    const dxPx = event.clientX - drag.startX;
    const dyPx = event.clientY - drag.startY;
    const dx = dxPx / Math.max(1, drag.stageWidth) * 100;
    const dy = dyPx / Math.max(1, drag.stageHeight) * 100;
    if (Math.abs(dxPx) + Math.abs(dyPx) < 2 && !drag.moved) return;
    drag.moved = true;
    const el = studioState.get(drag.id);
    if (!el) return;
    const next = {...el};
    if (!drag.handle) {
      next.x = clamp(drag.start.x + dx, 0, 100);
      next.y = clamp(drag.start.y + dy, 0, 100);
    } else {
      const isText = el.type === 'text';
      const content = isText ? drag.target.querySelector('.qp-studio-object-text') : null;
      const minWidth = isText ? Math.max(18, drag.stageWidth * .015) : Math.max(8, drag.stageWidth * .01);
      const minHeight = isText ? Math.max(18,
        drag.target.classList.contains('has-text-raster') ?
          Math.min(drag.stageHeight * .4, drag.target.getBoundingClientRect().height * .4) :
          content?.scrollHeight || 18) : Math.max(8, drag.stageHeight * .01);
      const bounds = el.type === 'qr' ?
        resizeSquare(drag.edges, drag.handle, dxPx, dyPx, drag.stageWidth, drag.stageHeight) :
        getResizeEdges(drag.edges, drag.handle, dxPx, dyPx, minWidth, minHeight,
          drag.stageWidth, drag.stageHeight);
      const width = bounds.right - bounds.left;
      const height = bounds.bottom - bounds.top;
      if (el.type === 'image') {
        next.width = clamp(width / drag.stageWidth * 100, 1, 100);
        next.height = clamp(height / drag.stageHeight * 100, 1, 100);
        next.x = clamp((bounds.left + bounds.right) / (2 * drag.stageWidth) * 100, 0, 100);
      } else if (el.type === 'qr') {
        next.size = clamp(width / drag.stageWidth * 1000, 6, 400);
        next.x = clamp((bounds.left + bounds.right) / (2 * drag.stageWidth) * 100, 0, 100);
      } else {
        // Text width/height are independent from font size. Preserve the
        // anchoring semantics of left/right/centred paragraphs.
        next.text_width = clamp(width / drag.stageWidth * 100, 1, 100);
        next.text_height = clamp(height / drag.stageHeight * 100, 0, 100);
        next.x = clamp((bounds.left + bounds.right) / (2 * drag.stageWidth) * 100, 0, 100);
      }
      next.y = clamp((bounds.top + bounds.bottom) / (2 * drag.stageHeight) * 100, 0, 100);
    }
    const geometry = !drag.handle ? {x: next.x, y: next.y} :
      el.type === 'image' ? {x: next.x, y: next.y, width: next.width, height: next.height} :
      el.type === 'qr' ? {x: next.x, y: next.y, size: next.size} :
      {x: next.x, y: next.y, text_width: next.text_width, text_height: next.text_height};
    studioState.update(el.id, geometry);
    getElementPosition(drag.target, el, stage);
  }
  function endCanvasPointer(event) {
    if (!drag || drag.pointerId !== event.pointerId) return;
    const active = drag;
    drag = null;
    if (active.moved) {
      const el = studioState.get(active.id);
      if (el) {
        // Always send a complete geometry snapshot. A later move must retain
        // the size established by an earlier, still-unconfirmed resize.
        const geometry = {kind: 'resize', x: el.x, y: el.y};
        if (el.type === 'image') {
          geometry.width = el.width;
          geometry.height = el.height;
        } else if (el.type === 'qr') {
          geometry.size = el.size;
        } else {
          geometry.text_width = el.text_width || 0;
          geometry.text_height = el.text_height || 0;
        }
        const previousGeometry = {x:active.start.x, y:active.start.y};
        const currentGeometry = {x:el.x, y:el.y};
        if (el.type === 'image') {
          previousGeometry.width = active.start.width;
          previousGeometry.height = active.start.height;
          currentGeometry.width = el.width; currentGeometry.height = el.height;
        } else if (el.type === 'qr') {
          previousGeometry.size = active.start.size;
          currentGeometry.size = el.size;
        } else {
          previousGeometry.text_width = active.start.text_width;
          previousGeometry.text_height = active.start.text_height;
          currentGeometry.text_width = el.text_width;
          currentGeometry.text_height = el.text_height;
        }
        recordHistory({undo:{kind:'geometry',id:el.id,geometry:previousGeometry},
          redo:{kind:'geometry',id:el.id,geometry:currentGeometry}});
        studioSync.enqueue(el.id, el.revision, 'studio_action', geometry, 'geometry');
      }
    } else if (deferred && !studioSync.hasPending()) {
      const next = deferred; deferred = null; applyStudioMessage(next);
    }
  }
  function applyServerState(state, updateText = false) {
    if (!state || !state.id) return;
    const el = elements.find(item => item.id === state.id);
    if (!el || !Number.isInteger(state.revision)) return;
    // Text data for dynamic fields remains owned by the render snapshot.
    const previousText = el.text;
    studioState.accept(el.id, {
      x: state.x, y: state.y, size: state.size,
      width: state.image_width, height: state.image_height,
      text_width: state.text_width, text_height: state.text_height,
      alignment: state.alignment, color: state.color,
      font_source: state.font, bold: state.bold, italic: state.italic,
      revision: state.revision, type: state.type,
      source_column: state.source_column,
      template_text: state.text ?? el.template_text,
    });
    if (updateText) studioState.accept(el.id, {text: state.text});
    else studioState.accept(el.id, {text: previousText});
  }
  function isPreviewMode() {
    const selectedMode = document.querySelector('input[name="studio_mode"]:checked')?.value || 'edit';
    const studio = $id('studio_canvas_shell');
    const exact = $id('studio_exact_preview');
    if (studio) studio.style.display = selectedMode === 'edit' ? '' : 'none';
    if (exact) exact.style.display = selectedMode === 'preview' ? 'block' : 'none';
    if (selectedMode !== 'edit' && inlineEdit) endInlineTextEdit(true);
    if (selectedMode === 'edit') applyCanvasZoom();
    updateTextToolbar();
  }
  function getFittedWidth() {
    const viewport = document.querySelector('.qp-studio-viewport');
    if (!viewport || !viewport.clientWidth || !viewport.clientHeight) return 0;
    const ratio = background?.width && background?.height ? background.width / background.height : 16 / 9;
    const styles = getComputedStyle(viewport);
    const innerW = Math.max(1, viewport.clientWidth - parseFloat(styles.paddingLeft || 0) -
      parseFloat(styles.paddingRight || 0) - 6);
    const innerH = Math.max(1, viewport.clientHeight - parseFloat(styles.paddingTop || 0) -
      parseFloat(styles.paddingBottom || 0) - 6);
    return Math.min(innerW, innerH * ratio);
  }
  function applyCanvasZoom() {
    const viewport = document.querySelector('.qp-studio-viewport');
    if (!viewport || !viewport.clientWidth || !viewport.clientHeight) return;
    const fitWidth = getFittedWidth();
    if (!fitWidth) return;
    const widthPx = Math.max(1, fitWidth * zoom);
    for (const id of ['studio_canvas_shell', 'studio_exact_preview']) {
      const node = $id(id);
      if (node && (!Number.isFinite(parseFloat(node.style.width)) ||
                   Math.abs(parseFloat(node.style.width) - widthPx) > 0.5))
        node.style.width = widthPx + 'px';
    }
    const stage = getStage();
    if (stage) {
      const nodes = new Map(Array.from(stage.querySelectorAll('.qp-studio-object'))
        .map(node => [node.dataset.id, node]));
      elements.forEach(el => {
        const node = nodes.get(el.id);
        if (node) getElementPosition(node, el, stage);
      });
    }
    const label = $id('studio_zoom_label');
    if (label) label.textContent = Math.abs(zoom - 1) < .001 ? tr('ui.browser.zoom_fit') :
      Math.round(widthPx / Math.max(1, background?.width || fitWidth) * 100) + '%';
  }
  // Keep the point underneath the fingers/cursor approximately stationary.
  // When the whole page fits, scrollbars remain at zero.
  function zoomAtPoint(next, clientX, clientY) {
    const viewport = document.querySelector('.qp-studio-viewport');
    const before = zoom;
    next = clamp(next, .3, 4);
    if (!viewport || Math.abs(next - before) < .001) return;
    const rect = viewport.getBoundingClientRect();
    const pivotX = clamp((clientX - rect.left + viewport.scrollLeft) /
      Math.max(1, viewport.scrollWidth), 0, 1);
    const pivotY = clamp((clientY - rect.top + viewport.scrollTop) /
      Math.max(1, viewport.scrollHeight), 0, 1);
    const oldW = viewport.scrollWidth, oldH = viewport.scrollHeight;
    zoom = next;
    applyCanvasZoom();
    viewport.scrollLeft += (viewport.scrollWidth - oldW) * pivotX;
    viewport.scrollTop += (viewport.scrollHeight - oldH) * pivotY;
  }
  function centerCanvasZoom(next) {
    const vp = document.querySelector('.qp-studio-viewport');
    if (!vp) return;
    const r = vp.getBoundingClientRect();
    zoomAtPoint(next, r.left + r.width / 2, r.top + r.height / 2);
  }
  function initZoomGestures() {
    const viewport = document.querySelector('.qp-studio-viewport');
    if (!viewport || viewport.dataset.zoomGestures === 'yes') return;
    viewport.dataset.zoomGestures = 'yes';
    // Browser/OS touchpad pinch normally produces ctrl+wheel on Chromium.
    // Regular two-finger scrolling must remain normal scrolling.
    viewport.addEventListener('wheel', event => {
      if (!(event.ctrlKey || event.metaKey)) return;
      event.preventDefault();
      zoomAtPoint(zoom * Math.exp(-event.deltaY * .012), event.clientX, event.clientY);
    }, {passive:false});
    const distance = touches => Math.hypot(touches[0].clientX - touches[1].clientX,
      touches[0].clientY - touches[1].clientY);
    const midpoint = touches => ({x:(touches[0].clientX + touches[1].clientX) / 2,
      y:(touches[0].clientY + touches[1].clientY) / 2});
    viewport.addEventListener('touchstart', event => {
      if (event.touches.length !== 2) return;
      if (drag) {
        const el = elements.find(e => e.id === drag.id);
        // The server may have confirmed a newer revision during the drag.
        if (el) Object.assign(el, drag.start, {revision: el.revision});
        drag = null; drawStudio();
      }
      touchPinch = {distance:Math.max(1, distance(event.touches)), startZoom:zoom};
      event.preventDefault();
    }, {passive:false});
    viewport.addEventListener('touchmove', event => {
      if (!touchPinch || event.touches.length !== 2) return;
      event.preventDefault();
      const mid = midpoint(event.touches);
      zoomAtPoint(touchPinch.startZoom * distance(event.touches) /
        touchPinch.distance, mid.x, mid.y);
    }, {passive:false});
    const finishPinch = event => {if (event.touches.length < 2) touchPinch = null;};
    viewport.addEventListener('touchend', finishPinch);
    viewport.addEventListener('touchcancel', finishPinch);
    if (window.ResizeObserver) {
      new ResizeObserver(() => { if (!drag && !inlineEdit) applyCanvasZoom(); }).observe(viewport);
    }
  }
  // Contextual toolbar: browser updates first; R confirms authoritative JSON.
  document.addEventListener('click', e => {
    const button = e.target.closest('[data-studio-format]');
    if (!button) return;
    e.preventDefault();
    const field = button.dataset.studioFormat;
    const el = getCurrentText();
    if (!el) return;
    const value = field === 'bold' ? !el.bold :
      field === 'italic' ? !el.italic : button.dataset.value;
    applyTextFormat(field, value);
  });
  // Native color pickers emit input while choosing; change may wait for dismissal.
  document.addEventListener('input', e => {
    if (e.target.id === 'studio_font_color') applyTextFormat('color', e.target.value);
  });
  document.addEventListener('change', e => {
    if (e.target.id === 'studio_font_family') applyTextFormat('font', e.target.value);
    else if (e.target.id === 'studio_font_size') applyTextFormat('size', Number(e.target.value));
    else if (e.target.id === 'studio_font_color') applyTextFormat('color', e.target.value);
  });
  document.addEventListener('dblclick', e => {
    const object = e.target.closest('.qp-studio-object');
    if (object && getStage()?.contains(object)) beginInlineTextEdit(object);
  });
  document.addEventListener('keydown', e => {
    if (!inlineEdit || !inlineEdit.content.contains(e.target)) return;
    if (e.key === 'Escape') { e.preventDefault(); endInlineTextEdit(false); }
    else if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); endInlineTextEdit(true); }
  });
  document.addEventListener('focusout', e => {
    if (inlineEdit && e.target === inlineEdit.content) endInlineTextEdit(true);
  });
  // Plain-text paste only; no foreign HTML can become certificate content.
  document.addEventListener('paste', e => {
    if (!inlineEdit || e.target !== inlineEdit.content) return;
    e.preventDefault();
    const text = (e.clipboardData?.getData('text/plain') || '').slice(0,5000);
    const sel = window.getSelection();
    if (!sel || !sel.rangeCount) return;
    const range = sel.getRangeAt(0);
    range.deleteContents();
    const node = document.createTextNode(text);
    range.insertNode(node);
    range.setStartAfter(node);
    range.collapse(true);
    sel.removeAllRanges();
    sel.addRange(range);
  });
  document.addEventListener('pointerdown', startSidebarResize);
  document.addEventListener('pointermove', updateSidebarResize);
  document.addEventListener('pointerup', endSidebarResize);
  document.addEventListener('pointercancel', endSidebarResize);
  document.addEventListener('pointerdown', startCanvasPointer);
  document.addEventListener('pointermove', moveCanvasPointer);
  document.addEventListener('pointerup', endCanvasPointer);
  document.addEventListener('pointercancel', endCanvasPointer);
  function createObjectId() {
    objectSequence += 1;
    const random = window.crypto?.randomUUID?.().replace(/-/g, '') ||
      Math.floor(Math.random() * 0xFFFFFFFF).toString(16);
    return `client_${Date.now().toString(36)}_${objectSequence}_${random}`;
  }

  function objectDraft(id, type, source = null) {
    if (source) return {...source, id, revision: 0,
      x: Math.min(100, source.x + 2), y: Math.min(100, source.y + 2)};
    const isText = type === 'text';
    const isQr = type === 'qr';
    return {id, revision: 0, type, text: isText ? tr('ui.certificate.new_text') :
      isQr ? '{{enlace}}' : '{{imagen}}', x: isText ? 50 : isQr ? 85 : 75,
      y: isText ? 50 : isQr ? 80 : 50, size: isText ? 24 : isQr ? 110 : 24,
      color: '#000000', font: 'serif', font_source: 'serif',
      alignment: 'center', bold: false, italic: false,
      text_width: 0, text_height: 0, width: 20, height: 25,
      image_width: 20, image_height: 25, image_fit: 'fit',
      qr_background: 'white', editable: isText, src: null};
  }

  document.addEventListener('click', event => {
    const button = event.target.closest('#studio_undo,#studio_redo');
    if (!button) return;
    event.preventDefault();
    navigateHistory(button.id === 'studio_redo');
  }, true);
  document.addEventListener('keydown', event => {
    if (!document.body.classList.contains('qp-studio-image-active') ||
        event.target.closest('input,textarea,[contenteditable="true"]')) return;
    if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
    const key = event.key.toLowerCase();
    if (key !== 'z' && key !== 'y') return;
    event.preventDefault();
    navigateHistory(key === 'y' || event.shiftKey);
  });
  function requestSynchronizationRecovery() {
    if (!window.Shiny?.setInputValue || disconnected) return;
    const entries = studioSync.pendingConfirmations();
    studioSync.retryDisconnected();
    if (entries.length) Shiny.setInputValue('studio_sync_probe',
      {entries, nonce:Date.now()}, {priority:'event'});
    for (const [field, item] of pendingSources)
      sendFieldMapping('source', field, item.value);
    for (const [field, item] of pendingManual)
      sendFieldMapping('manual', field, item.value);
    if (!studioSync.hasPending() && !pendingSources.size && !pendingManual.size)
      syncStatus = 'saved';
    updateSaveStatus();
  }
  document.addEventListener('click', event => {
    if (!event.target.closest('#studio_retry')) return;
    event.preventDefault();
    requestSynchronizationRecovery();
  }, true);
  function prepareExport(purpose) {
    return new Promise((resolve, reject) => {
      if (!window.Shiny?.setInputValue || disconnected) {
        reject(new Error('disconnected'));
        return;
      }
      const token = 'studio_' + (++exportSequence) + '_' + Date.now();
      const timer = setTimeout(() => {
        exportWaiters.delete(token);
        reject(new Error('timeout'));
      }, 30000);
      exportWaiters.set(token, {resolve, reject, timer});
      Shiny.setInputValue('studio_export_prepare', {token, purpose},
        {priority:'event'});
    });
  }
  // Confirmed export snapshots
  document.addEventListener('click', async event => {
    const button = event.target.closest('#dl_diseno,#studio_dl_config,#generar');
    if (!button || !document.body.classList.contains('qp-studio-image-active')) return;
    if (guardedControl === button) {guardedControl = null; return;}
    event.preventDefault();
    event.stopImmediatePropagation();
    if (pendingGuard) return;
    if (inlineEdit) endInlineTextEdit(true);
    pendingGuard = true;
    updateSaveStatus();
    try {
      await Promise.all([studioSync.waitForIdle(), waitForMappings()]);
      if (disconnected) throw new Error('disconnected');
      await prepareExport(button.id === 'generar' ? 'generate' :
        button.id === 'studio_dl_config' ? 'settings' : 'design');
      guardedControl = button;
      button.click();
    } catch (error) {
      syncStatus = 'error';
      console.warn('Quipu studio export not confirmed:', error.message);
    } finally {
      pendingGuard = false;
      updateSaveStatus();
    }
  }, true);
  // Structure changes use IDs rather than the server's currently selected
  // element. A source object's queued edits finish before copy or deletion.
  document.addEventListener('click', event => {
    const button = event.target.closest(
      '#el_add,#el_add_image,#el_add_qr,#el_duplicate,#el_del');
    if (!button || !document.body.classList.contains('qp-studio-image-active') ||
        !window.Shiny?.setInputValue) return;
    event.preventDefault();
    event.stopImmediatePropagation();

    const source = studioState.get(studioState.selected);
    if (button.id === 'el_del') {
      if (!source) return;
      recordHistory({undo:{kind:'restore',id:source.id,element:{...source},
        index:elements.findIndex(item => item.id === source.id)},
        redo:{kind:'remove',id:source.id}});
      removedObjects.set(source.id, {element: {...source},
        index: elements.findIndex(item => item.id === source.id)});
      studioState.remove(source.id, true);
      studioSync.enqueue(source.id, source.revision, 'studio_object_action',
        {kind: 'delete'}, null);
      drawStudio();
      updateStudioSelection();
      return;
    }
    if (button.id === 'el_duplicate' && !source) return;
    const isCopy = button.id === 'el_duplicate';
    const type = button.id === 'el_add_image' ? 'image' :
      button.id === 'el_add_qr' ? 'qr' : isCopy ? source.type : 'text';
    const id = createObjectId();
    const draft = objectDraft(id, type, isCopy ? source : null);
    recordHistory({undo:{kind:'remove',id},
      redo:{kind:'restore',id,element:{...draft},
        index:isCopy ? elements.findIndex(item => item.id === source.id) + 1 : elements.length}});
    if (isCopy) {
      studioSync.pause(id, 0);
      pendingCopies.set(id, source.id);
    }
    studioState.insert(draft, true, isCopy ?
      elements.findIndex(item => item.id === source.id) + 1 : elements.length);
    studioState.selected = id;
    if (isCopy) {
      studioSync.enqueue(source.id, source.revision, 'studio_object_action',
        {kind: 'duplicate', new_id: id}, null);
    } else {
      studioSync.enqueue(id, 0, 'studio_object_action',
        {kind: 'create', type}, null);
    }
    drawStudio();
    updateStudioSelection();
    switchStudioTab('properties');
  }, true);
  // Only genuine user interactions change mapping state. Programmatic
  // Shiny updateSelectInput() calls are not a new Source selection.
  function getMappingField(node) {
    if (!node || typeof node.id !== 'string') return null;
    if (node.id.startsWith('studio_src_')) return node.id.slice('studio_src_'.length);
    if (node.id.startsWith('map_')) return node.id.slice('map_'.length);
    return null;
  }
  function getManualField(node) {
    if (!node || typeof node.id !== 'string') return null;
    if (node.id.startsWith('studio_man_')) return node.id.slice('studio_man_'.length);
    if (node.id.startsWith('man_')) return node.id.slice('man_'.length);
    return null;
  }
  function sendFieldMapping(kind, field, value) {
    if (!document.body.classList.contains('qp-studio-image-active')) return;
    if (!field || typeof value !== 'string' || !window.Shiny) return;
    const seq = ++mappingSequence;
    if (kind === 'source') pendingSources.set(field, {seq, value});
    else pendingManual.set(field, {seq, value});
    updateSaveStatus();
    Shiny.setInputValue('studio_mapping_action',
      {kind, field, value, seq, epoch: mappingEpoch}, {priority: 'event'});
  }
  // Native selects must not be rebuilt to reflect server changes. Only touch
  // controls whose actual value differs; never interrupt the focused dropdown.
  function mirrorFieldSource(field, value, origin) {
    for (const id of ['map_' + field, 'studio_src_' + field]) {
      const other = $id(id);
      if (!other || other === origin || other.value === value ||
          document.activeElement === other) continue;
      if (!Array.from(other.options || []).some(opt => opt.value === value)) continue;
      // Keep both the real SELECT and its Shiny input binding up to date.
      // Mirroring must never be reported as a second user mapping action.
      mirroredChanges.add(other);
      try {
        if (other.selectize) other.selectize.setValue(value, true);
        else other.value = value;
        other.dispatchEvent(new Event('change', {bubbles: true}));
      } finally {
        mirroredChanges.delete(other);
      }
    }
  }
  function acceptFieldSource(field, value, sequence) {
    if (typeof field !== 'string' || typeof value !== 'string') return;
    const seq = Number(sequence || 0);
    const waiting = pendingSources.get(field);
    // An older ACK must not overwrite a newer ACK, even after the newer
    // pending request was cleared. That race previously reverted Source.
    if ((waiting && seq < waiting.seq) || seq < (confirmedSequence.get(field) || 0)) return;
    if (waiting && seq >= waiting.seq) pendingSources.delete(field);
    confirmedSequence.set(field, seq);
    notifyMappingWaiters();
    canonicalSources.set(field, value);
    mirrorFieldSource(field, value);
  }
  function syncFieldSources() {
    canonicalSources.forEach((value, field) => {
      if (!pendingSources.has(field)) mirrorFieldSource(field, value);
    });
  }
  // Shiny can replace a mapping panel after a new field is added. Restore its
  // canonical selection once, without rebuilding a dropdown while it is open.
  function watchSourcePanels() {
    if (typeof MutationObserver === 'undefined') return;
    for (const id of ['studio_source_select', 'studio_mapeo']) {
      const panel = $id(id);
      if (!panel || panel.dataset.sourceWatch === 'yes') continue;
      panel.dataset.sourceWatch = 'yes';
      new MutationObserver(() => syncFieldSources()).observe(panel,
        {childList:true, subtree:true});
    }
  }
  // Manual values are committed on every real input event. The R raster
  // renderer is debounced separately, but an immediate export now receives
  // the last typed value rather than waiting for a 250 ms browser timer.
  document.addEventListener('input', e => {
    if (!e.isTrusted) return;
    const field = getManualField(e.target);
    if (field) sendFieldMapping('manual', field, e.target.value);
  });
  // If server-side validation changed a focused selection, apply it after
  // the user finishes with the native dropdown rather than closing it.
  document.addEventListener('focusout', e => {
    if (getMappingField(e.target)) requestAnimationFrame(syncFieldSources);
  });
  document.addEventListener('change', e => {
    // Native SELECTs are used for certificate sources (selectize = FALSE).
    // Do not rely on isTrusted: Shiny/Selectize may emit synthetic changes.
    // Only mirrored changes are ignored; user changes always reach R.
    const field = getMappingField(e.target);
    if (field && !mirroredChanges.has(e.target)) {
      sendFieldMapping('source', field, e.target.value);
      mirrorFieldSource(field, e.target.value, e.target);
    }
    const manual = getManualField(e.target);
    if (manual && e.isTrusted) sendFieldMapping('manual', manual, e.target.value);
    if (e.target.id === 'studio_media_field' && window.Shiny) {
      const owner = e.target.closest('[data-studio-object-id]')?.dataset.studioObjectId;
      const object = owner && owner === studioState.selected ? studioState.get(owner) : null;
      if (object && ['image', 'qr'].includes(object.type))
        submitPropertyChange(owner, 'source_column', e.target.value);
    }
    if (e.target.name === 'studio_mode') isPreviewMode();
    if (e.target.name === 'tipo') syncWorkspaceMode();
    if (e.target.name === 'el_sel' && e.target.checked && e.target.value) switchStudioTab('properties');
  });
  document.addEventListener('click', e => {
    if (e.target.closest('#studio_insert_field')) {
      e.preventDefault();
      const input = $id('el_texto');
      const field = $id('el_campo')?.value;
      const kind = document.querySelector('input[name="el_tipo"]:checked')?.value;
      if (kind !== 'text' || !input || !field) return;
      const marker = '{{' + field + '}}';
      const start = input.selectionStart ?? input.value.length;
      const end = input.selectionEnd ?? start;
      const updated = input.value.slice(0, start) + marker + input.value.slice(end);
      input.value = updated;
      input.focus();
      input.setSelectionRange(start + marker.length, start + marker.length);
      input.dispatchEvent(new Event('input', {bubbles: true}));
      // INSERT is a programmatic edit; commit it through the same revision queue.
      if (studioState.selected) submitPropertyChange(studioState.selected, 'text', updated);
      return;
    }
    const tab = e.target.closest('.qp-studio-tab');
    if (tab) { switchStudioTab(tab.dataset.studioTab); return; }
    if (e.target.closest('#studio_export_toggle, #qp_word_export_jump')) {
      const card = $id('qp_studio_export_card');
      toggleExportPanel(!card?.classList.contains('is-studio-drawer')); return;
    }
    if (e.target.closest('#studio_export_close')) { toggleExportPanel(false); return; }
    const btn = e.target.closest('#studio_zoom_out,#studio_zoom_in,#studio_zoom_fit,#studio_zoom_100');
    if (!btn) return;
    if (btn.id === 'studio_zoom_fit') centerCanvasZoom(1);
    else if (btn.id === 'studio_zoom_100')
      centerCanvasZoom((background?.width || getFittedWidth()) / Math.max(1, getFittedWidth()));
    else centerCanvasZoom(zoom * (btn.id === 'studio_zoom_in' ? 1.2 : 1 / 1.2));
  });
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape') toggleExportPanel(false);
    const splitter = e.target.closest('#studio_sidebar_splitter');
    if (splitter && ['ArrowLeft', 'ArrowRight'].includes(e.key)) {
      e.preventDefault();
      const grid = splitter.closest('.qp-studio-grid');
      const current = grid.querySelector('.qp-studio-sidebar').getBoundingClientRect().width;
      grid.style.setProperty('--qp-studio-sidebar-width',
        clamp(current + (e.key === 'ArrowRight' ? 20 : -20), 260, 480) + 'px');
      applyCanvasZoom();
    }
  });

  const propertyFields = {
    el_tipo: 'type', el_texto: 'text', el_x: 'x', el_y: 'y',
    el_tam: 'size', el_ancho: 'text_width',
    el_alto_texto: 'text_height', el_image_width: 'image_width',
    el_image_height: 'image_height', el_image_fit: 'image_fit',
    el_qr_fondo: 'qr_background', el_color: 'color'
  };
  const numericProperties = new Set(['x', 'y', 'size', 'text_width',
    'text_height', 'image_width', 'image_height']);
  let propertyGesture = null;
  let lastPropertyEvent = null;
  let textPropertyOwner = null;
  let textPropertyValue = null;
  // A textarea change may finish as focus moves to a different canvas object.
  // Keep the original target ID until the field loses focus.
  document.addEventListener('focusin', event => {
    if (event.target.id === 'el_texto') {
      textPropertyOwner = studioState.selected;
      textPropertyValue = event.target.value;
    }
  }, true);
  document.addEventListener('focusout', event => {
    if (event.target.id === 'el_texto') {
      textPropertyOwner = null;
      textPropertyValue = null;
    }
  }, true);
  // Shiny's range sliders issue jQuery change events. Remember the actual
  // pointer/keyboard interaction so refreshes from updateSliderInput are not
  // mistaken for user edits.
  function getPropertyInputId(target) {
    if (!target?.closest) return null;
    if (target.name === 'el_tipo') return 'el_tipo';
    if (target.name === 'el_image_fit') return 'el_image_fit';
    if (target.name === 'el_qr_fondo') return 'el_qr_fondo';
    if (Object.prototype.hasOwnProperty.call(propertyFields, target.id)) return target.id;
    const container = target.closest('.shiny-input-container');
    const input = container?.querySelector('input[id^="el_"]');
    return input?.id && Object.prototype.hasOwnProperty.call(propertyFields, input.id) ?
      input.id : null;
  }
  for (const name of ['pointerdown', 'keydown']) {
    document.addEventListener(name, event => {
      const id = getPropertyInputId(event.target);
      if (event.isTrusted && id) propertyGesture = {id, time: Date.now()};
    }, true);
  }
  function submitPropertyChange(id, field, value) {
    if (!window.Shiny?.setInputValue || inlineEdit) return;
    const element = studioState.get(id);
    if (!element) return;
    const localField = field === 'image_width' ? 'width' :
      field === 'image_height' ? 'height' : field;
    if (element[localField] === value) return;
    recordHistory({undo:{kind:'update',id,field,
      value:field === 'text' ? (element.template_text ?? element.text) : element[localField],
      source_column:field === 'type' ? element.source_column : undefined},
      redo:{kind:'update',id,field,value,
        source_column:field === 'type' ? element.source_column : undefined},
      mergeKey:field === 'text' ? id + ':text' : null});
    studioState.update(id, field === 'text' ? {text:value,template_text:value} :
      {[localField]: value});
    drawStudio();
    updateTextToolbar();
    studioSync.enqueue(id, element.revision, 'studio_property_action',
      {field, value}, 'property:' + field);
  }
  function onPropertyControlChange(control, trusted) {
    const controlId = getPropertyInputId(control);
    if (!controlId) return;
    const objectId = controlId === 'el_texto' ?
      (textPropertyOwner || studioState.selected) : studioState.selected;
    if (!objectId) return;
    const userGesture = propertyGesture?.id === controlId &&
      Date.now() - propertyGesture.time < 3000;
    // Shiny may refresh the textarea programmatically while it has focus.
    // Only a real user event may modify certificate text.
    if (controlId === 'el_texto' ? !trusted : !trusted && !userGesture) return;
    if (control.type === 'radio' && !control.checked) return;
    const field = propertyFields[controlId];
    let value = control.value;
    if (numericProperties.has(field)) {
      value = Number(value);
      if (!Number.isFinite(value)) return;
    }
    if (controlId === 'el_texto' && value === textPropertyValue) return;
    if (controlId === 'el_texto') textPropertyValue = value;
    // Native and jQuery listeners may see the same change; send it once.
    const signature = [objectId, field, String(value)].join('\0');
    if (lastPropertyEvent?.signature === signature &&
        Date.now() - lastPropertyEvent.time < 75) return;
    lastPropertyEvent = {signature, time: Date.now()};
    submitPropertyChange(objectId, field, value);
  }
  // User input is saved as it is typed, not only on blur. The sync queue
  // consolidates consecutive text values while keeping other edits ordered.
  document.addEventListener('input', event => {
    if (event.target.id === 'el_texto')
      onPropertyControlChange(event.target, event.isTrusted);
  }, true);
  document.addEventListener('change', event => {
    onPropertyControlChange(event.target, event.isTrusted);
  }, true);
  if (window.jQuery) {
    // The server changes the document type too, for example with the example
    // buttons, and that only reaches the page as a Shiny event.
    window.jQuery(document).on('shiny:inputchanged.quipuMode', event => {
      if (event.name === 'tipo') setTimeout(syncWorkspaceMode, 0);
    });
    window.jQuery(document).on('change.quipuStudio',
      '#el_x,#el_y,#el_tam,#el_ancho,#el_alto_texto,#el_image_width,' +
      '#el_image_height,#el_color,#el_texto,#el_tipo,' +
      'input[name="el_tipo"],input[name="el_image_fit"],' +
      'input[name="el_qr_fondo"]', event => {
        onPropertyControlChange(event.target,
          !!event.originalEvent?.isTrusted);
      });
  }
  window.addEventListener('resize', () => {if (!drag) {drawStudio(); applyCanvasZoom();}});
  if (window.Shiny && typeof Shiny.addCustomMessageHandler === 'function') {
    Shiny.addCustomMessageHandler('quipu_studio_render', msg => {
      if (drag || studioSync.hasPending() || inlineEdit) deferred = msg;
      else applyStudioMessage(msg);
      isPreviewMode();
    });
    Shiny.addCustomMessageHandler('quipu_studio_ack', msg => studioSync.acknowledge(msg));
    Shiny.addCustomMessageHandler('quipu_studio_model_ack', msg => studioSync.acknowledge(msg));
    Shiny.addCustomMessageHandler('quipu_studio_select', id => {
      if (studioState.hasDraft(studioState.selected)) return;
      studioState.selected = id && studioState.get(id) ? id : null;
      updateStudioSelection();
    });
    Shiny.addCustomMessageHandler('quipu_studio_mapping_state', msg => {
      const epoch = Number(msg?.epoch || 0);
      if (epoch < mappingEpoch) return;
      if (epoch > mappingEpoch) {
        mappingEpoch = epoch;
        pendingSources.clear();
        pendingManual.clear();
        notifyMappingWaiters();
        confirmedSequence.clear();
        canonicalSources.clear();
      }
      const sources = msg?.sources || {};
      const seqs = msg?.last_seq || {};
      Object.keys(sources).forEach(field =>
        acceptFieldSource(field, sources[field], seqs[field] || 0));
      // A new data table/template removes obsolete mapping widgets.
      for (const field of canonicalSources.keys()) {
        if (!Object.prototype.hasOwnProperty.call(sources, field)) {
          canonicalSources.delete(field);
          pendingSources.delete(field);
        }
      }
      requestAnimationFrame(syncFieldSources);
    });
    Shiny.addCustomMessageHandler('quipu_studio_mapping_ack', msg => {
      if (!msg || typeof msg.field !== 'string' ||
          Number(msg.epoch) !== mappingEpoch) return;
      if (msg.kind === 'manual') {
        const waiting = pendingManual.get(msg.field);
        if (waiting && Number(msg.seq) >= waiting.seq) {
          pendingManual.delete(msg.field);
          notifyMappingWaiters();
        }
      } else acceptFieldSource(msg.field, msg.source, msg.seq);
    });
    Shiny.addCustomMessageHandler('quipu_studio_probe', msg =>
      studioSync.reconcileMissing(msg));
    Shiny.addCustomMessageHandler('quipu_studio_export_ready', msg => {
      const waiter = exportWaiters.get(msg?.token);
      if (!waiter) return;
      exportWaiters.delete(msg.token);
      clearTimeout(waiter.timer);
      if (msg.accepted === true) waiter.resolve();
      else waiter.reject(new Error('snapshot'));
    });
  }
  document.addEventListener('quipu:language-changed', () => {
    updateSaveStatus();
    drawStudio();
    applyCanvasZoom();
  });
  document.addEventListener('shiny:connected', () => {
    disconnected = false;
    requestSynchronizationRecovery();
    updateHistoryButtons();
    if (deferred) {const next = deferred; deferred = null; applyStudioMessage(next);}
    isPreviewMode();
    syncWorkspaceMode();
    switchStudioTab(activeTab);
    watchSourcePanels();
    syncFieldSources();
    initZoomGestures();
    applyCanvasZoom();
  });
  document.addEventListener('shiny:disconnected', () => {
    disconnected = true;
    updateSaveStatus();
  });
  // Initialize static controls in case the application starts already showing
  // the certificate tab before the first Shiny message arrives.
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', () => {
    syncWorkspaceMode(); switchStudioTab(activeTab); watchSourcePanels(); initZoomGestures(); applyCanvasZoom();
  });
  else {syncWorkspaceMode(); switchStudioTab(activeTab); watchSourcePanels(); initZoomGestures(); applyCanvasZoom();}
}());
