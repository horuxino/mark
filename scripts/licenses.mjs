import { readFileSync, readdirSync } from 'node:fs';

const read = file => readFileSync(file, 'utf8').trim();
const license = read('LICENSE');
console.log('MarkTilo\n\n' + license);
const groups = new Map();
for (const [dir, pkg] of Object.entries(JSON.parse(read('web/package-lock.json')).packages)) {
  if (!dir || pkg.dev || dir.startsWith('node_modules/@types/')) continue;
  const path = 'web/' + dir;
  const { name, version } = JSON.parse(read(path + '/package.json'));
  if (version !== pkg.version) throw Error('Versión inesperada de ' + name);
  // Los paquetes de TipTap remiten a la licencia MIT del repositorio común.
  const text = name.startsWith('@tiptap/')
    ? license.replace(/^Copyright .*$/m, 'Copyright (c) 2025, Tiptap GmbH')
    : read(path + '/' + readdirSync(path).find(f => /^(license|licence|copying)/i.test(f)));
  if (!groups.has(text)) groups.set(text, []);
  groups.get(text).push(name + ' ' + version);
}
for (const [text, names] of groups) console.log('\n\n' + names.join(', ') + '\n\n' + text);
