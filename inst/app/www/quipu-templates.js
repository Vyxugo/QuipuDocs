// Fase 6, entrega 5: plantillas compactas sin romper los fileInput de Shiny.
(function () {
  'use strict';
  const files = [
    {id:'up_docx', box:'qp_word_upload', status:'qp_word_upload_status', example:'usar_oficio'},
    {id:'up_img', box:'qp_cert_upload', status:'qp_cert_upload_status', example:'usar_cert'}
  ];
  const timers = new Map();
  function update(item, state, message, filename) {
    const box = document.getElementById(item.box);
    const status = document.getElementById(item.status);
    if (!box || !status) return;
    if (timers.has(item.id)) { clearTimeout(timers.get(item.id)); timers.delete(item.id); }
    box.classList.toggle('is-uploading', state === 'uploading');
    box.classList.toggle('is-ready', state === 'ready');
    status.hidden = !message;
    status.textContent = message || '';
    status.title = filename || '';
    // El mensaje confirma la carga brevemente; nunca deja una barra de progreso
    // visible ni publica el nombre del archivo en la interfaz.
    if (state === 'ready') {
      timers.set(item.id, setTimeout(() => {
        status.hidden = true;
        status.textContent = '';
        status.title = '';
        timers.delete(item.id);
      }, 3500));
    }
  }
  for (const item of files) {
    $(document).on('change', '#' + item.id, function () {
      const file = this.files && this.files[0];
      update(item, file ? 'uploading' : 'empty', file ? 'Uploading…' : '');
    });
    $(document).on('click', '#' + item.example, () => update(item, 'empty', ''));
  }
  $(document).on('shiny:inputchanged', function (event) {
    const item = files.find(it => it.id === event.name);
    if (!item) return;
    const file = Array.isArray(event.value) ? event.value[0] : event.value;
    if (file && file.name) update(item, 'ready', 'File uploaded', file.name);
    else update(item, 'empty', '');
  });
}());
