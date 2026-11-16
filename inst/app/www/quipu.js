//  Quipu
//  open https://github.com/Vyxugo/quipu
//  authors .:  Victor-Hugo Baldera Chapoñan and Flavio Lozano-Isla 
//  date .: 2026-10-15

// Certificate Preview is read-only. Objects are moved exclusively in Studio.
// native color picker
$(document).on('input change', '#el_color', function() { Shiny.setInputValue('el_color', this.value); });
Shiny.addCustomMessageHandler('setColor', function(c) { $('#el_color').val(c); Shiny.setInputValue('el_color', c); });

// Quipu end code

// The Word PDF preview is managed by quipu-pdf.js (persistent PDF.js viewer).

// Word Studio quick navigation: same IDs and generation handlers as before.
// These controls only navigate; they never generate a document implicitly.
(function () {
  'use strict';
  function setTab(tab) {
    if (!['template', 'fields', 'settings'].includes(tab)) return;
    document.querySelectorAll('.ch-word-tab').forEach(el => {
      const active = el.dataset.wordTab === tab;
      el.classList.toggle('is-active', active);
      el.setAttribute('aria-selected', String(active));
    });
    document.querySelectorAll('.ch-word-pane').forEach(el =>
      el.classList.toggle('is-active', el.dataset.wordPane === tab));
  }
  $(document).on('click', '.ch-word-tab', function () { setTab(this.dataset.wordTab); });
  $(document).on('click', '#ch_word_fields_jump', function () { setTab('fields'); });
  Shiny.addCustomMessageHandler('chasqui_word_settings', function () { setTab('settings'); });
  let drag = null;
  $(document).on('pointerdown', '#ch_word_sidebar_splitter', function (event) {
    if (window.matchMedia('(max-width:900px)').matches) return;
    const grid = this.closest('.ch-word-workspace');
    drag = {grid, startX:event.clientX, width:grid.querySelector('.ch-word-sidebar').getBoundingClientRect().width};
    this.setPointerCapture(event.pointerId);
  });
  $(document).on('pointermove', '#ch_word_sidebar_splitter', function (event) {
    if (!drag) return;
    drag.grid.style.setProperty('--ch-word-sidebar-width',
      Math.max(260, Math.min(490, drag.width + event.clientX - drag.startX)) + 'px');
    window.dispatchEvent(new Event('resize'));
  });
  $(document).on('pointerup pointercancel', '#ch_word_sidebar_splitter', function () {drag = null;});
  $(document).on('keydown', '#ch_word_sidebar_splitter', function (event) {
    if (!['ArrowLeft', 'ArrowRight'].includes(event.key)) return;
    event.preventDefault();
    const grid = this.closest('.ch-word-workspace');
    const width = grid.querySelector('.ch-word-sidebar').getBoundingClientRect().width;
    grid.style.setProperty('--ch-word-sidebar-width',
      Math.max(260, Math.min(490, width + (event.key === 'ArrowRight' ? 20 : -20))) + 'px');
    window.dispatchEvent(new Event('resize'));
  });
}());

// DATA preview: expose full values on hover even when long cells are truncated.
// This does not touch the underlying spreadsheet or DataTables edit events.
$(document).on('mouseenter', '.ch-data-table-area table.dataTable tbody td', function () {
  if (!this.hasAttribute('title')) this.title = (this.textContent || '').trim();
});


// Fase 6: scrollbars internos de Quipu.
// La clase visual se activa solo durante la interacción y se retira tras 1.25 s.
// Delegación: admite controles reactivos de Shiny y tablas reconstruidas por DT.
// No modifica overflow, scrollTop/scrollLeft ni captura eventos de desplazamiento.
(function () {
  'use strict';
  const SCROLL_TARGETS = [
    '.qp-data-page .qp-data-import > .card-body',
    '.qp-data-page .qp-data-preview .ch-data-table-area',
    '.ch-data-table-area .dataTables_scrollBody',
    '.ch-word-side-body',
    '.ch-studio-sidebar-body',
    '.ch-studio-viewport',
    '.ch-studio-export.is-studio-drawer',
    '.ch-pdf-install-log pre',
    '.ch-studio-formatbar.is-visible',
    '.modal .modal-body',
    'body.bslib-page-navbar > nav.navbar .navbar-collapse'
  ].join(', ');
  const idleTimers = new WeakMap();
  const IDLE_MS = 1250;

  function scrollContainer(target) {
    if (!(target instanceof Element)) return null;
    return target.closest(SCROLL_TARGETS);
  }

  function canScroll(el) {
    return !!el && (el.scrollHeight > el.clientHeight + 1 ||
      el.scrollWidth > el.clientWidth + 1);
  }

  function reveal(el) {
    if (!canScroll(el)) return;
    el.classList.add('qp-scroll-active');
    const previous = idleTimers.get(el);
    if (previous !== undefined) window.clearTimeout(previous);
    idleTimers.set(el, window.setTimeout(function () {
      el.classList.remove('qp-scroll-active');
      idleTimers.delete(el);
    }, IDLE_MS));
  }

  // Los eventos scroll no burbujean, por eso se usa captura.
  document.addEventListener('scroll', function (event) {
    const el = scrollContainer(event.target);
    if (el && el === event.target) reveal(el);
  }, { capture: true, passive: true });

  // Permite descubrir y arrastrar la barra al acercar el puntero al borde.
  // Solo muestra el indicador de una caja que realmente tenga desbordamiento.
  document.addEventListener('pointermove', function (event) {
    if (event.pointerType && event.pointerType !== 'mouse' && event.pointerType !== 'pen') return;
    const el = scrollContainer(event.target);
    if (!canScroll(el)) return;
    const rect = el.getBoundingClientRect();
    const nearVertical = el.scrollHeight > el.clientHeight + 1 &&
      event.clientX >= rect.right - 16 && event.clientX <= rect.right;
    const nearHorizontal = el.scrollWidth > el.clientWidth + 1 &&
      event.clientY >= rect.bottom - 16 && event.clientY <= rect.bottom;
    if (nearVertical || nearHorizontal) reveal(el);
  }, { passive: true });

  // Los usuarios de teclado obtienen el mismo indicador mientras navegan.
  document.addEventListener('keydown', function (event) {
    if (!['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight',
           'PageUp', 'PageDown', 'Home', 'End', ' '].includes(event.key)) return;
    const el = scrollContainer(event.target);
    if (el) reveal(el);
  }, { capture: true });
}());
