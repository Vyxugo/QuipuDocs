// Shared Quipu browser controls and session-local translations.

// Browser messages are supplied by the current Shiny session, never globally.
(function () {
  'use strict';
  const fallbackEnglish = {
    "ui.browser.data_uploading": "Uploading file…",
    "ui.browser.data_ready": "File ready to load",
    "ui.browser.template_uploading": "Uploading template…",
    "ui.browser.template_uploaded": "Template uploaded",
    "ui.browser.background_uploading": "Uploading background…",
    "ui.browser.background_uploaded": "Background uploaded",
    "ui.browser.qr_source_missing": "Select QR source",
    "ui.browser.image_source_missing": "Select image source",
    "ui.browser.media_unavailable": "Image not available",
    "ui.browser.qr_alt": "QR code",
    "ui.browser.mapped_image_alt": "Mapped image",
    "ui.browser.background_alt": "Certificate background",
    "ui.browser.edit_manual_text": "Edit manual text",
    "ui.browser.object_type_text": "Text",
    "ui.browser.object_type_image": "Image",
    "ui.browser.object_type_qr": "QR code",
    "ui.browser.zoom_fit": "Fit",
    "ui.browser.pdf_page": "PDF page",
    "ui.browser.pdf_preview_failed": "Could not load the PDF preview.",
    "ui.browser.pdf_preview_update_failed": "Preview could not be updated. The previous version may still be shown.",
    "ui.browser.pdf_render_failed": "Could not redraw the PDF preview.",
    "ui.browser.studio_saving": "Saving…",
    "ui.browser.studio_saved": "Saved",
    "ui.browser.studio_error": "Save failed"
};
  let language = 'en';
  let translations = fallbackEnglish;

  function translate(key, ...args) {
    const template = Object.prototype.hasOwnProperty.call(translations, key) ?
      translations[key] : fallbackEnglish[key];
    if (typeof template !== 'string') return key;
    let index = 0;
    return template.replace(/%[sd%]/g, token => token === '%%' ? '%' :
      String(args[index++] ?? ''));
  }

  function setCatalog(message) {
    if (!message || !['en', 'es'].includes(message.language) ||
        !message.messages || typeof message.messages !== 'object') return;
    const updated = Object.assign(Object.create(null), fallbackEnglish);
    for (const key of Object.keys(message.messages)) {
      if ((Object.prototype.hasOwnProperty.call(fallbackEnglish, key) ||
           /^ui\.static\.[a-z0-9_]+$/.test(key)) &&
          typeof message.messages[key] === 'string') {
        updated[key] = message.messages[key];
      }
    }
    language = message.language;
    translations = updated;
    document.documentElement.lang = language;
    document.dispatchEvent(new CustomEvent('quipu:language-changed',
      {detail: {language}}));
  }

  window.QuipuI18n = Object.freeze({t: translate, language: () => language});
  Shiny.addCustomMessageHandler('quipu_i18n_catalog', setCatalog);
}());

// Certificate preview is read-only. Objects are moved exclusively in Studio.
// Synchronize the native color picker with the Shiny input.
$(document).on('input change', '#el_color', function() { Shiny.setInputValue('el_color', this.value); });
Shiny.addCustomMessageHandler('setColor', function(c) { $('#el_color').val(c); Shiny.setInputValue('el_color', c); });


// The Word PDF preview is managed by quipu-pdf.js (persistent PDF.js viewer).

// Word Studio quick navigation: same IDs and generation handlers as before.
// These controls only navigate; they never generate a document implicitly.
(function () {
  'use strict';
  function activateTab(tab) {
    if (!['template', 'fields', 'settings'].includes(tab)) return;
    document.querySelectorAll('.qp-word-tab').forEach(el => {
      const active = el.dataset.wordTab === tab;
      el.classList.toggle('is-active', active);
      el.setAttribute('aria-selected', String(active));
    });
    document.querySelectorAll('.qp-word-pane').forEach(el =>
      el.classList.toggle('is-active', el.dataset.wordPane === tab));
  }
  $(document).on('click', '.qp-word-tab', function () { activateTab(this.dataset.wordTab); });
  $(document).on('click', '#qp_word_fields_jump', function () { activateTab('fields'); });
  $(document).on('click', '#qp_pdf_settings_jump', function () { activateTab('settings'); });
  Shiny.addCustomMessageHandler('quipu_word_settings', function () { activateTab('settings'); });
  let drag = null;
  $(document).on('pointerdown', '#qp_word_sidebar_splitter', function (event) {
    if (window.matchMedia('(max-width:900px)').matches) return;
    const grid = this.closest('.qp-word-workspace');
    drag = {grid, startX:event.clientX, width:grid.querySelector('.qp-word-sidebar').getBoundingClientRect().width};
    this.setPointerCapture(event.pointerId);
  });
  $(document).on('pointermove', '#qp_word_sidebar_splitter', function (event) {
    if (!drag) return;
    drag.grid.style.setProperty('--qp-word-sidebar-width',
      Math.max(260, Math.min(490, drag.width + event.clientX - drag.startX)) + 'px');
    window.dispatchEvent(new Event('resize'));
  });
  $(document).on('pointerup pointercancel', '#qp_word_sidebar_splitter', function () {drag = null;});
  $(document).on('keydown', '#qp_word_sidebar_splitter', function (event) {
    if (!['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
    event.preventDefault();
    const grid = this.closest('.qp-word-workspace');
    const width = grid.querySelector('.qp-word-sidebar').getBoundingClientRect().width;
    grid.style.setProperty('--qp-word-sidebar-width',
      Math.max(260, Math.min(490, width + (event.key === 'ArrowRight' ? 20 : -20))) + 'px');
    window.dispatchEvent(new Event('resize'));
  });
}());

// DATA preview: expose full values on hover even when long cells are truncated.
// This does not touch the underlying spreadsheet or DataTables edit events.
$(document).on('mouseenter', '.qp-data-table-area table.dataTable tbody td', function () {
  if (!this.hasAttribute('title')) this.title = (this.textContent || '').trim();
});


// Reveal scrollbars only while users interact with a scrollable panel.
(function () {
  'use strict';
  const SCROLL_TARGETS = [
    '.qp-data-page .qp-data-import > .card-body',
    '.qp-data-page .qp-data-preview .qp-data-table-area',
    '.qp-data-table-area .dataTables_scrollBody',
    '.qp-word-side-body',
    '.qp-studio-sidebar-body',
    '.qp-studio-viewport',
    '.qp-studio-export.is-studio-drawer',
    '.qp-pdf-install-log pre',
    '.qp-studio-formatbar.is-visible',
    '.modal .modal-body',
    'body.bslib-page-navbar > nav.navbar .navbar-collapse'
  ].join(', ');
  const idleTimers = new WeakMap();
  const IDLE_MS = 1250;

  function getScrollContainer(target) {
    if (!(target instanceof Element)) return null;
    return target.closest(SCROLL_TARGETS);
  }

  function canScroll(el) {
    return !!el && (el.scrollHeight > el.clientHeight + 1 ||
      el.scrollWidth > el.clientWidth + 1);
  }

  function revealTab(el) {
    if (!canScroll(el)) return;
    el.classList.add('qp-scroll-active');
    const previous = idleTimers.get(el);
    if (previous !== undefined) window.clearTimeout(previous);
    idleTimers.set(el, window.setTimeout(function () {
      el.classList.remove('qp-scroll-active');
      idleTimers.delete(el);
    }, IDLE_MS));
  }

  // Capture scroll events because they do not bubble.
  document.addEventListener('scroll', function (event) {
    const el = getScrollContainer(event.target);
    if (el && el === event.target) revealTab(el);
  }, { capture: true, passive: true });

  // Reveal a scrollbar when the pointer reaches its active edge.
  document.addEventListener('pointermove', function (event) {
    if (event.pointerType && event.pointerType !== 'mouse' && event.pointerType !== 'pen') return;
    const el = getScrollContainer(event.target);
    if (!canScroll(el)) return;
    const rect = el.getBoundingClientRect();
    const nearVertical = el.scrollHeight > el.clientHeight + 1 &&
      event.clientX >= rect.right - 16 && event.clientX <= rect.right;
    const nearHorizontal = el.scrollWidth > el.clientWidth + 1 &&
      event.clientY >= rect.bottom - 16 && event.clientY <= rect.bottom;
    if (nearVertical || nearHorizontal) revealTab(el);
  }, { passive: true });

  // Reveal the same scrollbar when navigating with the keyboard.
  document.addEventListener('keydown', function (event) {
    if (!['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight',
           'PageUp', 'PageDown', 'Home', 'End', ' '].includes(event.key)) return;
    const el = getScrollContainer(event.target);
    if (el) revealTab(el);
  }, { capture: true });
}());
