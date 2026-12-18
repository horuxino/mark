import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';
import { resolveImageSrc } from '../web/src/localImage.js';

test('La política de imágenes excluye Internet en las dos capas', () => {
  for (const file of ['web/index.html', 'Sources/Mark/MarkSchemeHandler.swift']) {
    const source = readFileSync(file, 'utf8');
    assert.match(source, /img-src 'self' mark-app: data:['";]/);
    for (const rule of ['connect', 'object', 'frame']) assert.ok(source.includes(rule + "-src 'none'"));
  }
});

test('Solo se muestran imágenes locales o incrustadas', () => {
  for (const src of ['https://example.invalid/a.png', 'http://example.invalid/b', '//example.invalid/c', 'file:///a', 'mark-app://local?tab=otra', '../foto.png']) {
    assert.equal(resolveImageSrc(src, 't'), null);
  }
  assert.equal(resolveImageSrc('foto 1.png', 't'), 'mark-app://local?tab=t&path=foto%201.png');
  assert.equal(resolveImageSrc('data:image/png;base64,abc', 't'), 'data:image/png;base64,abc');
});

// Ejecuta el puente real sin crear ventanas ni escribir archivos.
function editor() {
  const element = { addEventListener() {}, classList: { add() {}, remove() {} } };
  const ctx = vm.createContext({ window: element, document: { getElementById: () => element } });
  const source = readFileSync('web/src/main.js', 'utf8');
  vm.runInContext(source.slice(source.indexOf('const tabs =')), ctx);
  const tab = { id: 'a', originalContent: 'antes', isDirty: true, isRaw: true, textarea: { value: 'ahora' }, pendingDiskContent: null };
  vm.runInContext('tabs', ctx).set(tab.id, tab);
  return { tab, bridge: ctx.window.MarkBridge };
}

test('Distingue una pestaña ausente de un documento vacío', () => {
  const { tab, bridge } = editor();
  assert.equal(bridge.getTabContent('otra'), null);
  tab.textarea.value = '';
  assert.equal(bridge.getTabContent(tab.id), '');
  assert.equal(bridge.markSaved(tab.id, ''), true);
  assert.equal(tab.isDirty, false);
});

test('Una edición durante el guardado queda pendiente', () => {
  const { tab, bridge } = editor();
  const saved = bridge.getTabContent(tab.id);
  tab.textarea.value = 'después';
  assert.equal(bridge.markSaved(tab.id, saved), false);
  assert.equal(tab.originalContent, 'ahora');
  assert.equal(tab.isDirty, true);
  assert.equal(bridge.getTabContent(tab.id), 'después');
});

test('La recarga automática respeta una edición recién iniciada', () => {
  const { tab, bridge } = editor();
  bridge.reloadTab(tab.id, 'externo');
  assert.equal(tab.pendingDiskContent, 'externo');
  assert.equal(bridge.getTabContent(tab.id), 'ahora');
});

test('Búsqueda literal sin distinguir mayúsculas y con posiciones Unicode correctas', async () => {
  const { findRanges } = await import('../web/src/findExtension.js');
  assert.deepEqual(findRanges('İa+a A+A', 'a+a'), [{ from: 1, to: 4 }, { from: 5, to: 8 }]);
  assert.deepEqual(findRanges('😀[x]', '[x]', 10), [{ from: 12, to: 15 }]);
  assert.deepEqual(findRanges('texto', ''), []);
});
