// Word template and certificate background upload notices.
(function () {
  'use strict';
  const files = [
    {id:'up_docx', box:'qp_word_upload', status:'qp_word_upload_status', example:'usar_oficio'},
    {id:'up_img', box:'qp_cert_upload', status:'qp_cert_upload_status', example:'usar_cert'}
  ];
  const timers = new Map();
  const states = new Map();
  const tr = key => window.QuipuI18n.t(key);
  function updateTemplateState(item, state, key, filename) {
    states.set(item.id, {state, key: key || '', filename: filename || ''});
    const box = document.getElementById(item.box);
    const status = document.getElementById(item.status);
    if (!box || !status) return;
    if (timers.has(item.id)) { clearTimeout(timers.get(item.id)); timers.delete(item.id); }
    box.classList.toggle('is-uploading', state === 'uploading');
    box.classList.toggle('is-ready', state === 'ready');
    status.hidden = !key;
    status.textContent = key ? tr(key) : '';
    status.title = filename || '';
    // Clear the upload notice after confirmation; keep the file input intact.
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
      updateTemplateState(item, file ? 'uploading' : 'empty', file ? (item.id === 'up_docx' ? 'ui.browser.template_uploading' :
        'ui.browser.background_uploading') : '');
    });
    $(document).on('click', '#' + item.example, () => updateTemplateState(item, 'empty', ''));
  }
  $(document).on('shiny:inputchanged', function (event) {
    const item = files.find(it => it.id === event.name);
    if (!item) return;
    const file = Array.isArray(event.value) ? event.value[0] : event.value;
    if (file && file.name) updateTemplateState(item, 'ready', item.id === 'up_docx' ? 'ui.browser.template_uploaded' :
      'ui.browser.background_uploaded', file.name);
    else updateTemplateState(item, 'empty', '');
  });
  document.addEventListener('quipu:language-changed', () => {
    for (const item of files) {
      const saved = states.get(item.id);
      if (saved && saved.key) {
        const status = document.getElementById(item.status);
        if (status && !status.hidden) status.textContent = tr(saved.key);
      }
    }
  });
}());
