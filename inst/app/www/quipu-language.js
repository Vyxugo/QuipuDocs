// Quipu language menu, independent of other browser modules.
(function () {
  'use strict';

  const labels = Object.freeze({en: 'English', es: 'Español'});
  let activeLanguage = 'en';

  function parts() {
    const root = document.querySelector('.qp-language-select');
    if (!root) return null;
    const trigger = root.querySelector('#qp-language-trigger');
    const current = root.querySelector('#qp-language-current');
    const menu = document.getElementById('qp-language-options');
    if (!trigger || !current || !menu) return null;
    return {root, trigger, current, menu,
      options: Array.from(menu.querySelectorAll('[data-language][role="option"]'))};
  }

  function synchronize(ui, value) {
    if (!Object.prototype.hasOwnProperty.call(labels, value)) return;
    activeLanguage = value;
    if (!ui) return;
    ui.root.dataset.language = value;
    ui.current.textContent = labels[value];
    for (const option of ui.options) {
      const selected = option.dataset.language === value;
      option.classList.toggle('is-selected', selected);
      option.setAttribute('aria-selected', String(selected));
    }
  }

  function positionMenu(ui) {
    if (!ui || ui.menu.hidden) return;
    const rect = ui.trigger.getBoundingClientRect();
    const menuWidth = ui.menu.offsetWidth;
    const menuHeight = ui.menu.offsetHeight;
    const left = Math.max(8, Math.min(rect.right - menuWidth,
      window.innerWidth - menuWidth - 8));
    const below = rect.bottom + 6;
    const top = below + menuHeight <= window.innerHeight - 8 ? below :
      Math.max(8, rect.top - menuHeight - 6);
    ui.menu.style.left = left + 'px';
    ui.menu.style.top = top + 'px';
  }

  function openMenu(ui, preferredIndex) {
    if (!ui) return;
    synchronize(ui, activeLanguage);
    ui.menu.hidden = false;
    ui.menu.classList.add('is-open', 'is-floating');
    document.body.appendChild(ui.menu);
    ui.trigger.setAttribute('aria-expanded', 'true');
    positionMenu(ui);
    const selectedIndex = ui.options.findIndex(option =>
      option.dataset.language === activeLanguage);
    const index = Number.isInteger(preferredIndex) ? preferredIndex :
      Math.max(0, selectedIndex);
    // Focus must not scroll the document and trigger a premature close.
    if (ui.options[index]) ui.options[index].focus({preventScroll: true});
  }

  function closeMenu(ui, restoreFocus = false) {
    if (!ui || ui.menu.hidden) return;
    ui.menu.hidden = true;
    ui.menu.classList.remove('is-open', 'is-floating');
    ui.menu.style.removeProperty('top');
    ui.menu.style.removeProperty('left');
    ui.root.appendChild(ui.menu);
    ui.trigger.setAttribute('aria-expanded', 'false');
    if (restoreFocus) ui.trigger.focus({preventScroll: true});
  }

  function selectLanguage(ui, value) {
    if (!Object.prototype.hasOwnProperty.call(labels, value)) return;
    synchronize(ui, value);
    closeMenu(ui, true);
    if (window.Shiny && typeof window.Shiny.setInputValue === 'function') {
      window.Shiny.setInputValue('language', value, {priority: 'event'});
    }
  }

  // Use delegated capture listeners: the navbar may be rendered after this script.
  document.addEventListener('click', function (event) {
    const ui = parts();
    if (!ui) return;
    const target = event.target;
    if (ui.trigger.contains(target)) {
      event.preventDefault();
      event.stopPropagation();
      if (ui.menu.hidden) openMenu(ui);
      else closeMenu(ui, true);
      return;
    }
    const option = target.closest &&
      target.closest('.qp-language-option[data-language]');
    if (option && ui.menu.contains(option)) {
      event.preventDefault();
      event.stopPropagation();
      selectLanguage(ui, option.dataset.language);
      return;
    }
    if (!ui.menu.hidden && !ui.root.contains(target) &&
        !ui.menu.contains(target)) closeMenu(ui);
  }, true);

  document.addEventListener('keydown', function (event) {
    const ui = parts();
    if (!ui) return;
    if (event.target === ui.trigger) {
      if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
        event.preventDefault();
        openMenu(ui, event.key === 'ArrowDown' ? 0 : ui.options.length - 1);
      } else if (event.key === 'Escape') {
        closeMenu(ui, true);
      }
      // The native button handles Enter and Space, so there is no double toggle.
      return;
    }
    if (ui.menu.hidden || !ui.menu.contains(event.target)) return;
    const current = ui.options.indexOf(document.activeElement);
    let index = null;
    if (event.key === 'ArrowDown') index = current + 1;
    if (event.key === 'ArrowUp') index = current - 1;
    if (event.key === 'Home') index = 0;
    if (event.key === 'End') index = ui.options.length - 1;
    if (index !== null && ui.options.length) {
      event.preventDefault();
      ui.options[(index + ui.options.length) % ui.options.length]
        .focus({preventScroll: true});
    } else if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      const option = ui.options.includes(document.activeElement) ?
        document.activeElement : ui.options[0];
      if (option) selectLanguage(ui, option.dataset.language);
    } else if (event.key === 'Escape') {
      event.preventDefault();
      closeMenu(ui, true);
    } else if (event.key === 'Tab') {
      closeMenu(ui);
    }
  }, true);

  document.addEventListener('pointerdown', function (event) {
    const ui = parts();
    if (ui && !ui.menu.hidden && !ui.root.contains(event.target) &&
        !ui.menu.contains(event.target)) closeMenu(ui);
  }, true);

  // Do not close on scroll: focusing an item can produce scroll events.
  // Reposition the popup instead of undoing the user's open action.
  document.addEventListener('scroll', function () {
    const ui = parts();
    if (ui && !ui.menu.hidden) positionMenu(ui);
  }, true);
  window.addEventListener('resize', function () {
    const ui = parts();
    if (ui && !ui.menu.hidden) positionMenu(ui);
  });

  document.addEventListener('quipu:language-changed', function (event) {
    const value = event.detail && event.detail.language;
    if (Object.prototype.hasOwnProperty.call(labels, value)) {
      synchronize(parts(), value);
    }
  });

  function publishLanguage() {
    const ui = parts();
    if (window.QuipuI18n &&
        typeof window.QuipuI18n.language === 'function') {
      synchronize(ui, window.QuipuI18n.language());
    }
    if (window.Shiny && typeof window.Shiny.setInputValue === 'function') {
      window.Shiny.setInputValue('language', activeLanguage, {priority: 'event'});
    }
  }

  // jQuery is optional at load time; scripts may execute before Shiny connects.
  document.addEventListener('shiny:connected', publishLanguage);
  if (window.jQuery) window.jQuery(document).on('shiny:connected', publishLanguage);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function () {
      const ui = parts();
      if (ui) synchronize(ui, activeLanguage);
    }, {once: true});
  } else {
    synchronize(parts(), activeLanguage);
  }
}());
