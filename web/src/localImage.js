import Image from '@tiptap/extension-image';

function isExternalOrDataUrl(src) {
  if (!src) return true;
  return /^(https?:|data:|blob:|mark-app:)/i.test(src);
}

export function resolveImageSrc(rawSrc, tabId) {
  if (!rawSrc || isExternalOrDataUrl(rawSrc)) return rawSrc;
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
              src: resolved,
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
