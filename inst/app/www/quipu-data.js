// Data uploads and responsive table layout.
(function () {
  'use strict';
  const uploadId = 'qp_data_upload';
  const statusId = 'qp_archivo_status';
  const tr = key => window.QuipuI18n.t(key);
  let currentStatus = {state: 'empty', key: '', filename: ''};

  function setDataState(state, key, fileName) {
    currentStatus = {state, key: key || '', filename: fileName || ''};
    const box = document.getElementById(uploadId);
    const status = document.getElementById(statusId);
    if (!box || !status) return;
    box.classList.toggle('is-uploading', state === 'uploading');
    box.classList.toggle('is-ready', state === 'ready');
    status.hidden = !key;
    status.textContent = key ? tr(key) : '';
    status.title = fileName || '';
  }

  $(document).on('change', '#archivo', function () {
    if (!this.files || this.files.length === 0) {
      setDataState('empty', '');
      return;
    }
    setDataState('uploading', 'ui.browser.data_uploading');
  });

  // Shiny publishes file metadata only after its upload has completed.
  $(document).on('shiny:inputchanged', function (event) {
    if (event.name !== 'archivo') return;
    const value = event.value;
    const file = Array.isArray(value) ? value[0] : value;
    if (!file || !file.name) {
      setDataState('empty', '');
      return;
    }
    setDataState('ready', 'ui.browser.data_ready', file.name);
  });
  document.addEventListener('quipu:language-changed', () => {
    if (currentStatus.key) setDataState(currentStatus.state, currentStatus.key,
      currentStatus.filename);
  });
}());


// DataTables uses separate header and body tables when scrollX is enabled.
(function () {
  'use strict';
  let pending = null;
  const SELECTOR = '.qp-data-table-area table.dataTable';

  function syncVisibleDataTables() {
    pending = null;
    if (!$.fn.dataTable || !$.fn.dataTable.isDataTable) return;
    $(SELECTOR).each(function () {
      // Skip hidden tables to avoid storing zero-width columns.
      if (!this.isConnected || !this.getClientRects().length ||
          !$.fn.dataTable.isDataTable(this)) return;
      $(this).DataTable().columns.adjust();
    });
  }

  function queueTableSync() {
    if (pending !== null) window.clearTimeout(pending);
    pending = window.setTimeout(function () {
      window.requestAnimationFrame(syncVisibleDataTables);
    }, 70);
  }

  // Recalculate widths when dynamic tables are recreated.
  $(document).on('init.dt', SELECTOR, queueTableSync);
  // Tab and conditional panel changes also alter available width.
  $(document).on('shown.bs.tab', queueTableSync);
  // A conditional Shiny output can become visible without a tab change.
  $(document).on('shiny:visualchange', function (event) {
    if (event.target && event.target.id === 'tabla') queueTableSync();
  });
  $(document).on('change', 'input[name="origen"]', queueTableSync);
  $(document).on('shiny:value', function (event) {
    if (event.target && (event.target.id === 'tabla' ||
        event.target.id === 'tabla_manual')) queueTableSync();
  });
  window.addEventListener('resize', queueTableSync, { passive: true });
}());
