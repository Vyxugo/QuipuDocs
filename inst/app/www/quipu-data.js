// Fase 6.3: estado de carga del archivo sin cambiar el enlace reactivo de Shiny.
(function () {
  'use strict';
  const uploadId = 'qp_data_upload';
  const statusId = 'qp_archivo_status';

  function setState(state, message, fileName) {
    const box = document.getElementById(uploadId);
    const status = document.getElementById(statusId);
    if (!box || !status) return;
    box.classList.toggle('is-uploading', state === 'uploading');
    box.classList.toggle('is-ready', state === 'ready');
    status.hidden = !message;
    status.textContent = message || '';
    status.title = fileName || '';
  }

  $(document).on('change', '#archivo', function () {
    if (!this.files || this.files.length === 0) {
      setState('empty', '');
      return;
    }
    setState('uploading', 'Uploading file…');
  });

  // Shiny publishes file metadata only after its upload has completed.
  $(document).on('shiny:inputchanged', function (event) {
    if (event.name !== 'archivo') return;
    const value = event.value;
    const file = Array.isArray(value) ? value[0] : value;
    if (!file || !file.name) {
      setState('empty', '');
      return;
    }
    setState('ready', 'File ready to load', file.name);
  });
}());


// Fase 6 · Entrega 5 — sincronización de columnas en el área DATA.
// DataTables con scrollX usa tablas separadas para cabecera y registros.
// Ajustar después del montaje/reactividad y al cambiar el tamaño evita
// desalineación sin modificar datos, selección, edición ni columnas.
(function () {
  'use strict';
  let pending = null;
  const SELECTOR = '.ch-data-table-area table.dataTable';

  function syncVisibleTables() {
    pending = null;
    if (!$.fn.dataTable || !$.fn.dataTable.isDataTable) return;
    $(SELECTOR).each(function () {
      // Al alternar Manual / Excel, el panel inactivo es invisible.
      // Un ajuste con ancho cero invalidaría sus dimensiones.
      if (!this.isConnected || !this.getClientRects().length ||
          !$.fn.dataTable.isDataTable(this)) return;
      $(this).DataTable().columns.adjust();
    });
  }

  function queueSync() {
    if (pending !== null) window.clearTimeout(pending);
    pending = window.setTimeout(function () {
      window.requestAnimationFrame(syncVisibleTables);
    }, 70);
  }

  // Las tablas dinámicas se reconstruyen al cargar hojas u otros datos.
  $(document).on('init.dt', SELECTOR, queueSync);
  // Las pestañas de Shiny y los paneles condicionales cambian visibilidad.
  $(document).on('shown.bs.tab', queueSync);
  $(document).on('change', 'input[name="origen"]', queueSync);
  $(document).on('shiny:value', function (event) {
    if (event.target && (event.target.id === 'tabla' ||
        event.target.id === 'tabla_manual')) queueSync();
  });
  window.addEventListener('resize', queueSync, { passive: true });
}());
