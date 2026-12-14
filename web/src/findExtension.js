import { Extension } from '@tiptap/core';
import { Plugin, PluginKey } from '@tiptap/pm/state';
import { Decoration, DecorationSet } from '@tiptap/pm/view';

export const findPluginKey = new PluginKey('markFind');

function collectMatches(doc, query) {
  const matches = [];
  if (!query) return matches;
  const needle = query.toLowerCase();
  doc.descendants((node, pos) => {
    if (!node.isText || !node.text) return;
    const hay = node.text.toLowerCase();
    let idx = 0;
    while ((idx = hay.indexOf(needle, idx)) !== -1) {
      matches.push({ from: pos + idx, to: pos + idx + needle.length });
      idx += Math.max(1, needle.length);
    }
  });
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
        (query) =>
        ({ state, dispatch }) => {
          const matches = collectMatches(state.doc, query);
          const activeIndex = matches.length > 0 ? 0 : -1;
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
