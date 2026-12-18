import './styles.css';
import { Editor } from '@tiptap/core';
import StarterKit from '@tiptap/starter-kit';
import Link from '@tiptap/extension-link';
import TaskList from '@tiptap/extension-task-list';
import TaskItem from '@tiptap/extension-task-item';
import Table from '@tiptap/extension-table';
import TableRow from '@tiptap/extension-table-row';
import TableHeader from '@tiptap/extension-table-header';
import TableCell from '@tiptap/extension-table-cell';
import Placeholder from '@tiptap/extension-placeholder';
import { Markdown } from 'tiptap-markdown';
import { MarkCodeBlock } from './codeBlockView.js';
import { createLocalImageExtension } from './localImage.js';
import { FindExtension, findRanges, nextIndex } from './findExtension.js';

const tabs = new Map();
let activeTabId = null;
let currentZoomPx = 16.5;
let toastTimer = null;

const editorRoot = document.getElementById('editor-root');
const conflictBanner = document.getElementById('conflict-banner');
const conflictReloadBtn = document.getElementById('conflict-reload');
const conflictKeepBtn = document.getElementById('conflict-keep');
const findBar = document.getElementById('find-bar');
const findInput = document.getElementById('find-input');
const replaceToggle = document.getElementById('replace-toggle');
const replaceRow = document.getElementById('replace-row');
const replaceInput = document.getElementById('replace-input');
const replaceOne = document.getElementById('replace-one');
const replaceAll = document.getElementById('replace-all');
const findCount = document.getElementById('find-count');
const findPrevBtn = document.getElementById('find-prev');
const findNextBtn = document.getElementById('find-next');
const findCloseBtn = document.getElementById('find-close');
const linkPopover = document.getElementById('link-popover');
const linkInput = document.getElementById('link-input');
const linkApplyBtn = document.getElementById('link-apply');
const linkRemoveBtn = document.getElementById('link-remove');
const tableBar = document.getElementById('table-bar');
const toastEl = document.getElementById('toast');

function postToSwift(payload) {
  try {
    window.webkit?.messageHandlers?.markBridge?.postMessage(payload);
  } catch (_) {}
}

function showToast(message) {
  if (!message) return;
  toastEl.textContent = message;
  toastEl.classList.remove('hidden', 'fade-out');
  if (toastTimer) clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    toastEl.classList.add('fade-out');
    setTimeout(() => toastEl.classList.add('hidden'), 240);
  }, 1700);
}

function autoResizeTextarea(ta) {
  ta.style.height = 'auto';
  ta.style.height = `${Math.max(ta.scrollHeight, window.innerHeight * 0.72)}px`;
}

function getActiveTab() {
  return activeTabId ? tabs.get(activeTabId) || null : null;
}

function getTabMarkdown(tab) {
  if (!tab) return null;
  if (!tab.isDirty) {
    return tab.originalContent;
  }
  if (tab.isRaw) {
    return tab.textarea.value;
  }
  return tab.editor.storage.markdown.getMarkdown();
}

function syncConflictBanner() {
  const tab = getActiveTab();
  if (tab && tab.pendingDiskContent !== null) {
    conflictBanner.classList.remove('hidden');
  } else {
    conflictBanner.classList.add('hidden');
  }
}

function syncTableBar() {
  const tab = getActiveTab();
  if (!tab || tab.isRaw || !tab.editor) {
    tableBar.classList.add('hidden');
    return;
  }
  if (tab.editor.isActive('table')) {
    tableBar.classList.remove('hidden');
  } else {
    tableBar.classList.add('hidden');
  }
}

function setTabDirty(tab, dirty) {
  if (tab.isDirty === dirty) return;
  tab.isDirty = dirty;
  postToSwift({
    type: 'dirtyChanged',
    tabId: tab.id,
    isDirty: dirty,
  });
}

function createTabPanel(id, initialContent = '') {
  const panel = document.createElement('div');
  panel.className = 'tab-panel';
  panel.dataset.tabId = id;

  const wysiwygHost = document.createElement('div');
  wysiwygHost.className = 'wysiwyg-host';

  const rawHost = document.createElement('div');
  rawHost.className = 'raw-host';

  const textarea = document.createElement('textarea');
  textarea.className = 'raw-textarea';
  textarea.spellcheck = false;
  textarea.placeholder = 'Escribe en Markdown…';
  textarea.value = initialContent;
  rawHost.appendChild(textarea);

  panel.appendChild(wysiwygHost);
  panel.appendChild(rawHost);
  editorRoot.appendChild(panel);

  const tab = {
    id,
    panel,
    wysiwygHost,
    textarea,
    editor: null,
    originalContent: initialContent,
    isDirty: false,
    isRaw: false,
    rawEditedSinceSwitch: false,
    suppressDirty: true,
    pendingDiskContent: null,
  };

  const editor = new Editor({
    element: wysiwygHost,
    content: initialContent,
    extensions: [
      StarterKit.configure({
        codeBlock: false,
        heading: { levels: [1, 2, 3, 4, 5, 6] },
      }),
      MarkCodeBlock,
      Link.configure({
        openOnClick: false,
        autolink: true,
        linkOnPaste: true,
        protocols: ['http', 'https', 'mailto'],
        validate: (href) => /^(https?:\/\/|mailto:)/i.test(href),
        HTMLAttributes: {
          rel: 'noopener noreferrer',
        },
      }),
      createLocalImageExtension(() => tab.id),
      TaskList,
      TaskItem.configure({
        nested: true,
      }),
      Table.configure({
        resizable: false,
      }),
      TableRow,
      TableHeader,
      TableCell,
      Placeholder.configure({
        placeholder: 'Empieza a escribir…',
      }),
      Markdown.configure({
        html: false,
        tightLists: true,
        bulletListMarker: '-',
        linkify: false,
        breaks: false,
        transformPastedText: true,
        transformCopiedText: true,
      }),
      FindExtension,
    ],
    editorProps: {
      handleClick(view, pos, event) {
        const anchor = event.target?.closest?.('a');
        if (anchor && (event.metaKey || event.ctrlKey)) {
          const href = anchor.getAttribute('href');
          if (href) {
            event.preventDefault();
            postToSwift({ type: 'openExternalURL', url: href });
            return true;
          }
        }
        return false;
      },
      attributes: {
        spellcheck: 'true',
      },
    },
    onUpdate() {
      if (tab.suppressDirty) return;
      setTabDirty(tab, true);
      if (tab.id === activeTabId && tab.editor.storage.markFind.query) updateFindCount(tab);
    },
    onSelectionUpdate() {
      if (tab.id === activeTabId) {
        syncTableBar();
      }
    },
    onFocus() {
      if (tab.id === activeTabId) {
        syncTableBar();
      }
    },
  });

  tab.editor = editor;
  // Allow TipTap initial mount transaction to settle before tracking edits
  queueMicrotask(() => {
    tab.suppressDirty = false;
  });

  // Raw textarea handlers
  textarea.addEventListener('input', () => {
    autoResizeTextarea(textarea);
    tab.rawEditedSinceSwitch = true;
    setTabDirty(tab, textarea.value !== tab.originalContent);
    if (!findBar.classList.contains('hidden') && findInput.value) {
      runFind(findInput.value, textarea.selectionStart, false);
    }
  });

  textarea.addEventListener('keydown', (e) => {
    if (e.key === 'Tab') {
      e.preventDefault();
      const start = textarea.selectionStart;
      const end = textarea.selectionEnd;
      textarea.setRangeText('  ', start, end, 'end');
      textarea.dispatchEvent(new Event('input'));
    }
  });

  // Click empty padding area below document focuses editor cleanly
  panel.addEventListener('mousedown', (e) => {
    if (e.target === panel) {
      if (tab.isRaw) {
        textarea.focus();
      } else {
        editor.commands.focus('end');
      }
    }
  });

  tabs.set(id, tab);
  return tab;
}

/* ---------- Find Bar ---------- */

let rawFind = { matches: [], activeIndex: -1 };

function scrollActiveFindMatchIntoView(tab) {
  if (!tab || tab.isRaw) return;
  requestAnimationFrame(() => {
    const activeEl = tab.panel.querySelector('.mark-find-active');
    if (activeEl) {
      activeEl.scrollIntoView({ block: 'center', behavior: 'smooth' });
    }
  });
}

function updateFindCount(tab, reveal = false) {
  const { matches, activeIndex } = tab.isRaw ? rawFind : tab.editor.storage.markFind;
  findCount.textContent = findInput.value ? (activeIndex + 1) + '/' + matches.length : '';
  replaceOne.disabled = replaceAll.disabled = !matches.length;
  if (!reveal || activeIndex < 0) return;
  if (tab.isRaw) {
    const { from, to } = matches[activeIndex];
    tab.textarea.setSelectionRange(from, to);
  } else {
    scrollActiveFindMatchIntoView(tab);
  }
}

function runFind(query, start = 0, reveal = true) {
  const tab = getActiveTab();
  if (!tab) return;
  if (tab.isRaw) {
    const matches = findRanges(tab.textarea.value, query);
    rawFind = { matches, activeIndex: nextIndex(matches, start) };
  } else {
    tab.editor.commands.setFindQuery(query, start);
  }
  updateFindCount(tab, reveal);
}

function stepFind(delta) {
  const tab = getActiveTab();
  if (!tab || !findInput.value) return;
  if (tab.isRaw) {
    const n = rawFind.matches.length;
    if (!n) return;
    rawFind.activeIndex = (rawFind.activeIndex + delta + n) % n;
  } else {
    tab.editor.commands.stepFindMatch(delta);
  }
  updateFindCount(tab, true);
}

function replaceMatches(all) {
  const tab = getActiveTab();
  if (!tab || !findInput.value) return;
  const { matches, activeIndex } = tab.isRaw ? rawFind : tab.editor.storage.markFind;
  const current = matches[activeIndex];
  if (!current) return;
  const value = replaceInput.value;
  const ranges = all ? matches : [current];
  if (tab.isRaw) {
    const area = tab.textarea;
    const source = area.value;
    const from = ranges[0].from;
    const to = ranges.at(-1).to;
    let last = from;
    let replacement = '';
    for (const match of ranges) {
      replacement += source.slice(last, match.from) + value;
      last = match.to;
    }
    // Una sola edición para que se pueda deshacer todo con ⌘Z.
    area.focus({ preventScroll: true });
    area.setSelectionRange(from, to);
    if (!document.execCommand('insertText', false, replacement)) {
      area.setRangeText(replacement, from, to, 'end');
      area.dispatchEvent(new Event('input'));
    }
    replaceInput.focus();
  } else {
    const tr = tab.editor.state.tr;
    // De atrás hacia delante para conservar las posiciones originales.
    for (let i = ranges.length - 1; i >= 0; i--) {
      tr.insertText(value, ranges[i].from, ranges[i].to);
    }
    tab.editor.view.dispatch(tr);
  }
  runFind(findInput.value, all ? 0 : current.from + value.length);
}

function showReplace(visible) {
  replaceToggle.setAttribute('aria-expanded', String(visible));
  replaceRow.classList.toggle('hidden', !visible);
}

replaceToggle.addEventListener('click', () => {
  showReplace(replaceRow.classList.contains('hidden'));
  findInput.focus();
});
replaceOne.addEventListener('click', () => replaceMatches(false));
replaceAll.addEventListener('click', () => replaceMatches(true));
replaceInput.addEventListener('keydown', e => {
  if (e.key === 'Enter' && !e.isComposing) {
    e.preventDefault();
    replaceMatches(false);
  }
});

function closeFind() {
  findBar.classList.add('hidden');
  findCount.textContent = '';
  const tab = getActiveTab();
  if (tab) {
    tab.editor.commands.clearFind();
    if (tab.isRaw) tab.textarea.focus();
    else tab.editor.commands.focus();
  }
}

findInput.addEventListener('input', () => runFind(findInput.value));
findInput.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    e.preventDefault();
    stepFind(e.shiftKey ? -1 : 1);
  } else if (e.key === 'Escape') {
    e.preventDefault();
    closeFind();
  }
});
findNextBtn.addEventListener('click', () => stepFind(1));
findPrevBtn.addEventListener('click', () => stepFind(-1));
findCloseBtn.addEventListener('click', closeFind);

/* ---------- Link Popover (Cmd+K) ---------- */

function openLinkPopover() {
  const tab = getActiveTab();
  if (!tab || tab.isRaw) return;
  const currentHref = tab.editor.getAttributes('link').href || '';
  linkInput.value = currentHref;
  linkPopover.classList.remove('hidden');
  linkInput.focus();
  linkInput.select();
}

function closeLinkPopover() {
  linkPopover.classList.add('hidden');
  const tab = getActiveTab();
  tab?.editor?.commands.focus();
}

function applyLink() {
  const tab = getActiveTab();
  if (!tab || tab.isRaw) return;
  let url = linkInput.value.trim();
  if (!url) {
    tab.editor.chain().focus().extendMarkRange('link').unsetLink().run();
  } else {
    if (!/^(https?:\/\/|mailto:)/i.test(url)) {
      if (/^[a-z][a-z0-9+.-]*:/i.test(url)) {
        closeLinkPopover();
        return;
      }
      url = `https://${url}`;
    }
    tab.editor.chain().focus().extendMarkRange('link').setLink({ href: url }).run();
  }
  closeLinkPopover();
}

linkApplyBtn.addEventListener('click', applyLink);
linkRemoveBtn.addEventListener('click', () => {
  const tab = getActiveTab();
  tab?.editor?.chain().focus().extendMarkRange('link').unsetLink().run();
  closeLinkPopover();
});
linkInput.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    e.preventDefault();
    applyLink();
  } else if (e.key === 'Escape') {
    e.preventDefault();
    closeLinkPopover();
  }
});

/* ---------- Contextual Table Bar ---------- */

tableBar.addEventListener('click', (e) => {
  const btn = e.target.closest('button[data-table-action]');
  if (!btn) return;
  const tab = getActiveTab();
  if (!tab || tab.isRaw) return;
  const action = btn.dataset.tableAction;
  const chain = tab.editor.chain().focus();
  if (typeof chain[action] === 'function') {
    chain[action]().run();
    syncTableBar();
  }
});

/* ---------- Conflict Banner ---------- */

conflictReloadBtn.addEventListener('click', () => {
  const tab = getActiveTab();
  if (!tab || tab.pendingDiskContent === null) return;
  const content = tab.pendingDiskContent;
  tab.pendingDiskContent = null;
  window.MarkBridge.reloadTab(tab.id, content, true);
});

conflictKeepBtn.addEventListener('click', () => {
  const tab = getActiveTab();
  if (!tab || tab.pendingDiskContent === null) return;
  postToSwift({ type: 'diskAccepted', tabId: tab.id, content: tab.pendingDiskContent });
  tab.pendingDiskContent = null;
  syncConflictBanner();
});

/* ---------- Global keyboard fallbacks ---------- */

window.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    if (!linkPopover.classList.contains('hidden')) {
      e.preventDefault();
      closeLinkPopover();
    } else if (!findBar.classList.contains('hidden')) {
      e.preventDefault();
      closeFind();
    }
  }
});

/* ---------- Public Bridge called from Swift ---------- */

window.MarkBridge = {
  showToast,
  openTab({ id, content = '', activate = true }) {
    let tab = tabs.get(id);
    if (!tab) {
      tab = createTabPanel(id, content);
    }
    if (activate) {
      this.activateTab(id);
      requestAnimationFrame(() => {
        tab.panel.scrollTop = 0;
      });
    }
  },

  activateTab(id) {
    if (activeTabId === id && tabs.has(id)) return;
    if (activeTabId && tabs.has(activeTabId)) {
      const previous = tabs.get(activeTabId);
      previous.panel.classList.remove('active');
      if (previous.editor.storage.markFind.query) previous.editor.commands.clearFind();
    }
    activeTabId = id;
    const tab = tabs.get(id);
    if (!tab) return;
    tab.panel.classList.add('active');
    if (tab.isRaw) {
      autoResizeTextarea(tab.textarea);
    }
    syncConflictBanner();
    syncTableBar();
    postToSwift({ type: 'rawModeChanged', tabId: tab.id, isRaw: tab.isRaw });
    if (!findBar.classList.contains('hidden') && findInput.value) {
      runFind(findInput.value);
    }
  },

  closeTab(id) {
    const tab = tabs.get(id);
    if (!tab) return;
    tab.editor.destroy();
    tab.panel.remove();
    tabs.delete(id);
    if (activeTabId === id) {
      activeTabId = null;
      syncConflictBanner();
      syncTableBar();
    }
  },

  reloadTab(id, content, discardEdits = false) {
    const tab = tabs.get(id);
    if (!tab) return;
    if (tab.isDirty && !discardEdits) {
      this.showConflict(id, content);
      return;
    }
    const savedScroll = tab.panel.scrollTop;
    tab.originalContent = content;
    tab.pendingDiskContent = null;
    tab.suppressDirty = true;
    tab.rawEditedSinceSwitch = false;
    tab.textarea.value = content;
    tab.editor.commands.setContent(content, false);
    if (tab.isRaw) {
      autoResizeTextarea(tab.textarea);
    }
    queueMicrotask(() => {
      tab.suppressDirty = false;
      setTabDirty(tab, false);
      tab.panel.scrollTop = savedScroll;
      syncConflictBanner();
      postToSwift({ type: 'diskAccepted', tabId: id, content });
      if (tab.id === activeTabId) {
        if (!findBar.classList.contains('hidden')) runFind(findInput.value);
        showToast('Actualizado desde disco');
      }
    });
  },

  showConflict(id, diskContent) {
    const tab = tabs.get(id);
    if (!tab) return;
    tab.pendingDiskContent = diskContent;
    if (tab.id === activeTabId) {
      syncConflictBanner();
    }
  },

  refreshImages(id) {
    const tab = tabs.get(id);
    if (!tab) return;
    for (const img of tab.panel.querySelectorAll('img[src^="mark-app://local"]')) {
      img.src = img.src;
    }
  },

  markSaved(id, savedContent) {
    const tab = tabs.get(id);
    if (!tab) return false;
    const unchanged = getTabMarkdown(tab) === savedContent;
    tab.originalContent = savedContent;
    tab.pendingDiskContent = null;
    setTabDirty(tab, !unchanged);
    syncConflictBanner();
    if (unchanged && tab.id === activeTabId) showToast('Guardado');
    return unchanged;
  },

  getTabContent(id) {
    const tab = tabs.get(id);
    return getTabMarkdown(tab);
  },

  toggleRawMode() {
    const tab = getActiveTab();
    if (!tab) return;

    if (!tab.isRaw) {
      if (tab.editor.storage.markFind.query) tab.editor.commands.clearFind();
      const md = getTabMarkdown(tab);
      tab.textarea.value = md;
      tab.rawEditedSinceSwitch = false;
      tab.isRaw = true;
      tab.panel.classList.add('is-raw');
      autoResizeTextarea(tab.textarea);
      tab.textarea.focus();
    } else {
      const rawText = tab.textarea.value;
      const shouldReparse = tab.rawEditedSinceSwitch;
      tab.isRaw = false;
      tab.panel.classList.remove('is-raw');
      if (shouldReparse) {
        tab.suppressDirty = true;
        tab.editor.commands.setContent(rawText, false);
        queueMicrotask(() => {
          tab.suppressDirty = false;
        });
      }
      tab.editor.commands.focus();
    }

    syncTableBar();
    postToSwift({ type: 'rawModeChanged', tabId: tab.id, isRaw: tab.isRaw });
    if (!findBar.classList.contains('hidden') && findInput.value) {
      runFind(findInput.value);
    }
  },

  setFontFamily(family) {
    document.body.classList.toggle('font-serif', family === 'serif');
  },

  setZoom(deltaOrReset) {
    if (deltaOrReset === 0) {
      currentZoomPx = 16.5;
    } else {
      currentZoomPx = Math.min(25, Math.max(12.5, currentZoomPx + deltaOrReset));
    }
    document.documentElement.style.setProperty('--font-size', `${currentZoomPx}px`);
    const tab = getActiveTab();
    if (tab?.isRaw) autoResizeTextarea(tab.textarea);
  },

  openFind(replace = false) {
    showReplace(replace);
    findBar.classList.remove('hidden');
    findInput.focus();
    findInput.select();
    runFind(findInput.value);
  },

  execFormat(action) {
    const tab = getActiveTab();
    if (!tab) return;

    if (tab.isRaw) {
      // Allow native undo/redo in raw textarea
      if (action === 'undo') document.execCommand('undo');
      if (action === 'redo') document.execCommand('redo');
      return;
    }

    const ed = tab.editor;
    switch (action) {
      case 'bold':
        ed.chain().focus().toggleBold().run();
        break;
      case 'italic':
        ed.chain().focus().toggleItalic().run();
        break;
      case 'strike':
        ed.chain().focus().toggleStrike().run();
        break;
      case 'code':
        ed.chain().focus().toggleCode().run();
        break;
      case 'link':
        openLinkPopover();
        break;
      case 'h1':
        ed.chain().focus().toggleHeading({ level: 1 }).run();
        break;
      case 'h2':
        ed.chain().focus().toggleHeading({ level: 2 }).run();
        break;
      case 'h3':
        ed.chain().focus().toggleHeading({ level: 3 }).run();
        break;
      case 'bulletList':
        ed.chain().focus().toggleBulletList().run();
        break;
      case 'orderedList':
        ed.chain().focus().toggleOrderedList().run();
        break;
      case 'taskList':
        ed.chain().focus().toggleTaskList().run();
        break;
      case 'blockquote':
        ed.chain().focus().toggleBlockquote().run();
        break;
      case 'codeBlock':
        ed.chain().focus().toggleCodeBlock().run();
        break;
      case 'table':
        ed.chain().focus().insertTable({ rows: 3, cols: 3, withHeaderRow: true }).run();
        break;
      case 'undo':
        ed.chain().focus().undo().run();
        break;
      case 'redo':
        ed.chain().focus().redo().run();
        break;
      default:
        break;
    }
  },
};

// Notify Swift that web bundle is initialized and ready for tabs
postToSwift({ type: 'ready' });
