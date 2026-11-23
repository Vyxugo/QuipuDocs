// Shared dropdown behaviour for Quipu's Shiny selectors.
// Keep the original SELECT as the authoritative Shiny input; only its view
// is replaced in certificate controls. Selectize inputs retain Selectize.
(function () {
  'use strict';

  const NATIVE_TARGETS = [
    '#studio_font_family',
    '#studio_media_field',
    '#studio_source_select select',
    '#studio_mapeo select'
  ].join(', ');
  let nextId = 0;
  let active = null;
  let scanQueued = false;

  function isNativeTarget(select) {
    return select && select.matches(NATIVE_TARGETS) && !select.multiple &&
      !select.classList.contains('selectized') && !select.selectize;
  }

  function close(restoreFocus) {
    if (!active) return;
    const item = active;
    active = null;
    item.trigger.setAttribute('aria-expanded', 'false');
    item.trigger.removeAttribute('aria-activedescendant');
    item.menu.remove();
    if (restoreFocus && item.trigger.isConnected) item.trigger.focus();
  }

  function choices(item) {
    return Array.from(item.select.options).map((option, index) => ({
      index, value: option.value, label: option.textContent.trim(),
      disabled: option.disabled || option.parentElement.disabled === true
    }));
  }

  function sync(item) {
    if (!item.select.isConnected) {
      if (active === item) close(false);
      return;
    }
    const selected = item.select.selectedOptions[0];
    item.text.textContent = selected ? selected.textContent.trim() : '';
    item.trigger.disabled = item.select.disabled;
    if (item.select.disabled && active === item) close(false);
    if (active === item) draw(item);
  }

  function position(item) {
    if (!item.menu.isConnected) return;
    const rect = item.trigger.getBoundingClientRect();
    const width = Math.min(Math.max(rect.width, 150), window.innerWidth - 16);
    const below = window.innerHeight - rect.bottom;
    const above = rect.top;
    const maxHeight = Math.min(260, Math.max(95, Math.max(below, above) - 12));
    const placeAbove = below < Math.min(170, maxHeight) && above > below;
    item.menu.style.width = width + 'px';
    item.menu.style.left = Math.max(8, Math.min(rect.left, window.innerWidth - width - 8)) + 'px';
    item.menu.style.maxHeight = maxHeight + 'px';
    item.menu.style.top = placeAbove ? 'auto' : Math.min(window.innerHeight - 8, rect.bottom + 5) + 'px';
    item.menu.style.bottom = placeAbove ? Math.max(8, window.innerHeight - rect.top + 5) + 'px' : 'auto';
  }

  function highlight(item, index) {
    const options = choices(item);
    if (!options.length) return;
    const number = Math.max(0, Math.min(index, options.length - 1));
    if (options[number].disabled) return;
    item.highlighted = number;
    item.menu.querySelectorAll('[role="option"]').forEach(option => {
      option.classList.toggle('is-highlighted', Number(option.dataset.index) === number);
    });
    const option = item.menu.querySelector('[data-index="' + number + '"]');
    if (option) {
      item.trigger.setAttribute('aria-activedescendant', option.id);
      option.scrollIntoView({block: 'nearest'});
    }
  }

  function move(item, direction) {
    const options = choices(item);
    if (!options.length) return;
    let index = item.highlighted;
    for (let tries = 0; tries < options.length; tries++) {
      index = (index + direction + options.length) % options.length;
      if (!options[index].disabled) { highlight(item, index); return; }
    }
  }

  function selectOption(item, index) {
    const option = choices(item)[index];
    if (!option || option.disabled) return;
    if (item.select.value !== option.value) {
      item.select.value = option.value;
      // Shiny and the studio's mapping listener both observe this event.
      item.select.dispatchEvent(new Event('change', {bubbles: true}));
    }
    sync(item);
    close(true);
  }

  function draw(item) {
    item.menu.replaceChildren();
    choices(item).forEach(option => {
      const node = document.createElement('div');
      node.id = item.menu.id + '-option-' + option.index;
      node.className = 'qp-select-option';
      node.dataset.index = String(option.index);
      node.setAttribute('role', 'option');
      node.setAttribute('aria-selected', String(item.select.value === option.value));
      node.setAttribute('aria-disabled', String(option.disabled));
      node.textContent = option.label;
      if (item.select.value === option.value) node.classList.add('is-selected');
      node.addEventListener('mousedown', event => event.preventDefault());
      node.addEventListener('click', () => selectOption(item, option.index));
      item.menu.appendChild(node);
    });
    position(item);
    highlight(item, item.highlighted);
  }

  function open(item) {
    if (item.select.disabled || !item.trigger.isConnected) return;
    if (active === item) { close(false); return; }
    close(false);
    active = item;
    item.highlighted = Math.max(0, item.select.selectedIndex);
    item.menu = document.createElement('div');
    item.menu.id = item.menuId;
    item.menu.className = 'qp-select-menu';
    item.menu.setAttribute('role', 'listbox');
    document.body.appendChild(item.menu);
    item.trigger.setAttribute('aria-expanded', 'true');
    draw(item);
  }

  function enhance(select) {
    if (select.dataset.qpSelectorReady === 'yes' || !isNativeTarget(select)) return;
    select.dataset.qpSelectorReady = 'yes';
    select.classList.add('qp-select-native');
    select.setAttribute('aria-hidden', 'true');
    select.tabIndex = -1;
    const wrapper = document.createElement('div');
    wrapper.className = 'qp-select-control';
    const trigger = document.createElement('button');
    trigger.type = 'button';
    trigger.className = 'qp-select-trigger';
    trigger.setAttribute('role', 'combobox');
    trigger.setAttribute('aria-haspopup', 'listbox');
    trigger.setAttribute('aria-expanded', 'false');
    const text = document.createElement('span');
    text.className = 'qp-select-text';
    const arrow = document.createElement('span');
    arrow.className = 'qp-select-chevron';
    arrow.setAttribute('aria-hidden', 'true');
    wrapper.appendChild(trigger);
    trigger.append(text, arrow);
    select.insertAdjacentElement('afterend', wrapper);
    const item = {select, trigger, text, highlighted: 0, menu: null,
      menuId: 'qp-select-options-' + (++nextId)};
    trigger.setAttribute('aria-controls', item.menuId);
    const label = select.id ? document.querySelector('label[for="' + CSS.escape(select.id) + '"]') : null;
    if (label) {
      const labelId = label.id || (label.id = 'qp-select-label-' + nextId);
      trigger.setAttribute('aria-labelledby', labelId);
      label.addEventListener('click', event => {
        event.preventDefault();
        trigger.focus();
        open(item);
      });
    } else trigger.setAttribute('aria-label', select.getAttribute('aria-label') || 'Choose option');
    trigger.addEventListener('click', () => open(item));
    trigger.addEventListener('keydown', event => {
      if (event.key === 'Escape' && active === item) {
        event.preventDefault(); close(true);
      } else if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        event.preventDefault();
        if (active !== item) open(item);
        else move(item, event.key === 'ArrowDown' ? 1 : -1);
      } else if (active === item && (event.key === 'Enter' || event.key === ' ')) {
        event.preventDefault(); selectOption(item, item.highlighted);
      } else if (active !== item && (event.key === 'Enter' || event.key === ' ')) {
        event.preventDefault(); open(item);
      } else if (active === item && (event.key === 'Home' || event.key === 'End')) {
        event.preventDefault(); highlight(item, event.key === 'Home' ? 0 : select.options.length - 1);
      } else if (event.key === 'Tab' && active === item) close(false);
    });
    select.addEventListener('change', () => sync(item));
    new MutationObserver(() => sync(item)).observe(select,
      {childList: true, subtree: true, attributes: true,
       attributeFilter: ['disabled', 'selected', 'label']});
    sync(item);
  }

  function scan() {
    scanQueued = false;
    document.querySelectorAll(NATIVE_TARGETS).forEach(enhance);
    if (active && !active.select.isConnected) close(false);
  }
  function queueScan() {
    if (!scanQueued) {
      scanQueued = true;
      requestAnimationFrame(scan);
    }
  }

  // Selectize's default control can stay open when its arrow is clicked again.
  // Intercept only this closing gesture; normal opening/keyboard behaviour is
  // still delegated to Selectize, including after Shiny replaces a control.
  document.addEventListener('mousedown', event => {
    if (event.button !== 0) return;
    const input = event.target.closest('.selectize-control.single .selectize-input');
    if (!input) return;
    const control = input.closest('.selectize-control');
    const select = control && control.parentElement.querySelector('select.selectized');
    const instance = select && select.selectize;
    if (instance && instance.isOpen) {
      event.preventDefault();
      event.stopImmediatePropagation();
      instance.close();
    }
  }, true);

  document.addEventListener('pointerdown', event => {
    if (active && !active.trigger.contains(event.target) &&
        !active.menu.contains(event.target)) close(false);
  }, true);
  window.addEventListener('resize', () => { if (active) position(active); });
  document.addEventListener('scroll', event => {
    if (active && (!active.menu || !active.menu.contains(event.target))) close(false);
  }, true);

  function start() {
    scan();
    new MutationObserver(queueScan).observe(document.body, {childList: true, subtree: true});
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', start, {once: true});
  } else start();
}());
