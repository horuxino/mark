import { Extension } from '@tiptap/core';
import { Plugin, PluginKey } from '@tiptap/pm/state';
import { Decoration, DecorationSet } from '@tiptap/pm/view';

export const findPluginKey = new PluginKey('markFind');

export function findRanges(text, query, offset = 0) {
  if (!query) return [];
  const literal = query.replace(/[.*+?^$(){}|[\]\\]/g, '\\$&');
  return Array.from(text.matchAll(new RegExp(literal, 'giu')), match => ({
    from: offset + match.index, to: offset + match.index + match[0].length,
  }));
}

export function nextIndex(matches, start) {
  if (!matches.length) return -1;
  return Math.max(0, matches.findIndex(m => m.from >= start));
}

function collectMatches(doc, query) {
  if (!query) return [];
  const matches = [];
  let text = '';
  let offset = 0;
  function flush() {
    for (const match of findRanges(text, query, offset)) matches.push(match);
    text = '';
  }
  // Un cambio de formato puede dividir una misma palabra en varios nodos.
  doc.descendants((node, pos) => {
    if (!node.isText) return;
    if (pos !== offset + text.length) {
      if (text) flush();
      offset = pos;
    }
    text += node.text;
  });
  if (text) flush();
  return matches;
}

export const FindExtension = Extension.create({
  name: 'markFind',

  addStorage() {
    return {
      query: '',
      matches: [],
      activeIndex: -1,
    };
  },

  addCommands() {
    return {
      setFindQuery:
        (query, start = 0) =>
        ({ state, dispatch }) => {
          const matches = collectMatches(state.doc, query);
          const activeIndex = nextIndex(matches, start);
          this.storage.query = query;
          this.storage.matches = matches;
          this.storage.activeIndex = activeIndex;
          if (dispatch) {
            dispatch(state.tr.setMeta(findPluginKey, { query, matches, activeIndex }));
          }
          return true;
        },

      stepFindMatch:
        (delta) =>
        ({ state, dispatch }) => {
          const { matches, activeIndex, query } = this.storage;
          if (!matches.length) return false;
          const next = (activeIndex + delta + matches.length) % matches.length;
          this.storage.activeIndex = next;
          if (dispatch) {
            dispatch(state.tr.setMeta(findPluginKey, { query, matches, activeIndex: next }));
          }
          return true;
        },

      clearFind:
        () =>
        ({ state, dispatch }) => {
          this.storage.query = '';
          this.storage.matches = [];
          this.storage.activeIndex = -1;
          if (dispatch) {
            dispatch(state.tr.setMeta(findPluginKey, { query: '', matches: [], activeIndex: -1 }));
          }
          return true;
        },
    };
  },

  addProseMirrorPlugins() {
    const ext = this;
    return [
      new Plugin({
        key: findPluginKey,
        state: {
          init() {
            return DecorationSet.empty;
          },
          apply(tr, oldSet) {
            const meta = tr.getMeta(findPluginKey);
            let query = ext.storage.query;
            let matches = ext.storage.matches;
            let activeIndex = ext.storage.activeIndex;

            if (meta) {
              query = meta.query;
              matches = meta.matches;
              activeIndex = meta.activeIndex;
            } else if (tr.docChanged && query) {
              matches = collectMatches(tr.doc, query);
              activeIndex = matches.length ? Math.min(Math.max(activeIndex, 0), matches.length - 1) : -1;
              ext.storage.matches = matches;
              ext.storage.activeIndex = activeIndex;
            } else if (!meta) {
              return oldSet;
            }

            if (!query || !matches.length) {
              return DecorationSet.empty;
            }

            const decos = matches.map((m, i) =>
              Decoration.inline(m.from, m.to, {
                class: i === activeIndex ? 'mark-find-active' : 'mark-find-match',
              })
            );
            return DecorationSet.create(tr.doc, decos);
          },
        },
        props: {
          decorations(state) {
            return this.getState(state);
          },
        },
      }),
    ];
  },
});
