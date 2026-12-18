import Image from '@tiptap/extension-image';

export function resolveImageSrc(rawSrc, tabId) {
  if (!rawSrc) return null;
  if (/^data:image\//i.test(rawSrc)) return rawSrc;
  if (/^(?:[a-z][\w+.-]*:|[~/])/i.test(rawSrc.trim()) || rawSrc.split('/').includes('..')) return null;
  const encoded = encodeURIComponent(rawSrc);
  return `mark-app://local?tab=${encodeURIComponent(tabId)}&path=${encoded}`;
}

export function createLocalImageExtension(getTabId) {
  return Image.extend({
    addAttributes() {
      return {
        ...this.parent?.(),
        src: {
          default: null,
          parseHTML: (el) => el.getAttribute('data-raw-src') || el.getAttribute('src'),
          renderHTML: (attrs) => {
            const raw = attrs.src || '';
            const resolved = resolveImageSrc(raw, getTabId());
            return {
              ...(resolved ? { src: resolved } : { title: 'Imagen bloqueada por privacidad' }),
              'data-raw-src': raw,
            };
          },
        },
      };
    },
    addStorage() {
      return {
        markdown: {
          serialize(state, node) {
            const rawSrc = node.attrs.src || '';
            const alt = state.esc(node.attrs.alt || '');
            const title = node.attrs.title ? ` "${node.attrs.title.replace(/"/g, '\\"')}"` : '';
            state.write(`![${alt}](${rawSrc}${title})`);
          },
          parse: {},
        },
      };
    },
  }).configure({
    inline: false,
    allowBase64: true,
  });
}
