import CodeBlockLowlight from '@tiptap/extension-code-block-lowlight';
import { common, createLowlight } from 'lowlight';

const lowlight = createLowlight(common);

const LANGUAGES = [
  { value: '', label: 'texto' },
  { value: 'bash', label: 'bash' },
  { value: 'c', label: 'c' },
  { value: 'cpp', label: 'c++' },
  { value: 'css', label: 'css' },
  { value: 'diff', label: 'diff' },
  { value: 'go', label: 'go' },
  { value: 'html', label: 'html' },
  { value: 'java', label: 'java' },
  { value: 'javascript', label: 'javascript' },
  { value: 'json', label: 'json' },
  { value: 'kotlin', label: 'kotlin' },
  { value: 'markdown', label: 'markdown' },
  { value: 'php', label: 'php' },
  { value: 'python', label: 'python' },
  { value: 'ruby', label: 'ruby' },
  { value: 'rust', label: 'rust' },
  { value: 'sql', label: 'sql' },
  { value: 'swift', label: 'swift' },
  { value: 'typescript', label: 'typescript' },
  { value: 'xml', label: 'xml' },
  { value: 'yaml', label: 'yaml' },
];

const COPY_ICON = `<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.4"><rect x="5.25" y="5.25" width="8.5" height="8.5" rx="1.75"/><path d="M10.75 5.25V3.5A1.25 1.25 0 0 0 9.5 2.25h-6A1.25 1.25 0 0 0 2.25 3.5v6A1.25 1.25 0 0 0 3.5 10.75h1.75"/></svg>`;
const CHECK_ICON = `<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M3.25 8.5l3 3 6.5-6.75" stroke-linecap="round" stroke-linejoin="round"/></svg>`;

function copyCodeToClipboard(text) {
  if (window.webkit?.messageHandlers?.markBridge) {
    window.webkit.messageHandlers.markBridge.postMessage({
      type: 'copyText',
      text,
    });
    return;
  }
  navigator.clipboard?.writeText(text).catch(() => {});
}

export const MarkCodeBlock = CodeBlockLowlight.configure({
  lowlight,
  defaultLanguage: null,
}).extend({
  addNodeView() {
    return ({ node, editor, getPos }) => {
      const wrapper = document.createElement('div');
      wrapper.className = 'mark-code-block';

      const header = document.createElement('div');
      header.className = 'mark-code-header';
      header.contentEditable = 'false';

      const langSelect = document.createElement('select');
      langSelect.className = 'mark-code-lang';
      langSelect.setAttribute('aria-label', 'Lenguaje de código');

      let currentNode = node;

      const populateLanguages = (activeLang) => {
        langSelect.innerHTML = '';
        const normalized = (activeLang || '').toLowerCase();
        let found = false;
        for (const item of LANGUAGES) {
          const opt = document.createElement('option');
          opt.value = item.value;
          opt.textContent = item.label;
          if (item.value === normalized) {
            opt.selected = true;
            found = true;
          }
          langSelect.appendChild(opt);
        }
        if (normalized && !found) {
          const custom = document.createElement('option');
          custom.value = normalized;
          custom.textContent = normalized;
          custom.selected = true;
          langSelect.appendChild(custom);
        }
      };

      populateLanguages(node.attrs.language);

      langSelect.addEventListener('change', () => {
        if (typeof getPos !== 'function') return;
        const pos = getPos();
        if (typeof pos !== 'number') return;
        const lang = langSelect.value || null;
        editor.chain().focus().command(({ tr }) => {
          tr.setNodeMarkup(pos, undefined, {
            ...currentNode.attrs,
            language: lang,
          });
          return true;
        }).run();
      });

      const copyBtn = document.createElement('button');
      copyBtn.type = 'button';
      copyBtn.className = 'mark-code-copy';
      copyBtn.innerHTML = `${COPY_ICON}<span>Copiar</span>`;

      let resetTimer = null;
      copyBtn.addEventListener('click', (e) => {
        e.preventDefault();
        e.stopPropagation();
        copyCodeToClipboard(currentNode.textContent || '');
        copyBtn.classList.add('copied');
        copyBtn.innerHTML = `${CHECK_ICON}<span>Copiado</span>`;
        if (resetTimer) clearTimeout(resetTimer);
        resetTimer = setTimeout(() => {
          copyBtn.classList.remove('copied');
          copyBtn.innerHTML = `${COPY_ICON}<span>Copiar</span>`;
        }, 1600);
      });

      header.appendChild(langSelect);
      header.appendChild(copyBtn);

      const pre = document.createElement('pre');
      const code = document.createElement('code');
      pre.appendChild(code);

      wrapper.appendChild(header);
      wrapper.appendChild(pre);

      return {
        dom: wrapper,
        contentDOM: code,
        update(updatedNode) {
          if (updatedNode.type !== currentNode.type) return false;
          currentNode = updatedNode;
          const lang = (updatedNode.attrs.language || '').toLowerCase();
          if (langSelect.value !== lang) {
            populateLanguages(lang);
          }
          return true;
        },
        ignoreMutation(mutation) {
          return !pre.contains(mutation.target);
        },
      };
    };
  },
});
