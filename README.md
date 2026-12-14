<div align="center">
  <img src="docs/icon.png" alt="Mark App Icon" width="112" height="112" />
  <h1>Mark</h1>
  <p>
    <strong>A minimalist, 1.4 MB native macOS Markdown editor — built for calm reading and live writing.</strong><br />
    <em>Un editor de Markdown nativo, minimalista y de solo 1.4 MB para macOS — pensado para leer y escribir sin distracciones.</em>
  </p>
  <p>
    <a href="#english">English</a> · <a href="#español">Español</a> · <a href="../../releases/latest">Download / Descargar</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-1c1b19?style=flat-square" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Size-1.4%20MB-0066cc?style=flat-square" alt="1.4 MB" />
    <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20WebKit-1c1b19?style=flat-square" alt="Swift + WebKit" />
    <img src="https://img.shields.io/badge/License-MIT-227345?style=flat-square" alt="MIT License" />
  </p>
</div>

<br />

<p align="center">
  <img src="docs/preview.png" alt="Mark single-document editorial view" width="840" />
</p>

<p align="center">
  <img src="docs/preview-tabs.png" alt="Mark multi-tab view with syntax-highlighted code blocks and tables" width="840" />
</p>

---

## English

### Why Mark?

Double-clicking a `.md` file on macOS shouldn't launch a 300 MB IDE or a slow Electron wrapper. **Mark** is a featherweight (**1.4 MB**) native AppKit + system WebKit application that launches instantaneously and renders Markdown with clean, editorial typography — just like Apple TextEdit, refined for modern Markdown.

### Features

- **Live WYSIWYG + Instant Raw Mode (`⌘/`)** — Read beautifully rendered Markdown immediately, click anywhere to edit in place, or switch to raw Markdown source at any time.
- **Single-Window Tabs** — Every `.md` file you open from Finder (or drag onto the window) opens as a sleek tab inside the same window. With a single file open, the titlebar stays distraction-free.
- **Safe Manual Saving (`⌘S`)** — Reading never touches files on disk or dirties your Git working tree. Unsaved changes show a subtle dot indicator and prompt before closing.
- **Live Auto-Reload** — When an external editor, script, or AI coding agent updates an open file on disk, Mark reloads smoothly while preserving scroll position (or shows a non-intrusive banner if you have unsaved edits).
- **Essential GitHub Flavored Markdown** — Syntax-highlighted code blocks with one-click **Copy**, editable tables with contextual row/column controls, clickable checklists, and relative local images.
- **Editorial Design** — Automatic macOS Light & Dark mode, quick Sans / Serif typography toggle (`New York` / `SF Pro`), floating in-document Find (`⌘F`), and zoom controls (`⌘=` / `⌘-` / `⌘0`).

### Download & Install

1. Download the latest `Mark-macOS-arm64.zip` from **[Releases](../../releases/latest)**.
2. Unzip and drag **Mark.app** into `/Applications`.
3. Because Mark is distributed ad-hoc signed (without a paid Apple Developer notarization certificate), remove the macOS quarantine flag once:
   ```bash
   xattr -cr /Applications/Mark.app
   ```
4. *(Optional)* Set Mark as your default app for `.md`, `.markdown`, `.mdown`, and `.mkd` files — either via Finder (*Get Info → Open with → Mark → Change All…*) or by running:
   ```bash
   swift scripts/set_default.swift
   ```

### Build from Source

Requires macOS 14+, Swift Command Line Tools (`xcode-select --install`), and Node.js 20+:

```bash
git clone https://github.com/horuxino/mark.git
cd mark
cd web && npm install && cd ..
./scripts/build_app.sh
cp -R dist/Mark.app /Applications/Mark.app
```

### Keyboard Shortcuts

| Action | Shortcut |
| --- | --- |
| New Tab / New Document | `⌘T` / `⌘N` |
| Open File | `⌘O` |
| Save / Save As | `⌘S` / `⇧⌘S` |
| Reload from Disk | `⇧⌘R` |
| Toggle Raw Markdown | `⌘/` |
| Find in Document | `⌘F` |
| Bold / Italic / Link / Inline Code | `⌘B` / `⌘I` / `⌘K` / `` ⌘` `` |
| Headings 1 / 2 / 3 | `⌘1` / `⌘2` / `⌘3` |
| Bullet / Numbered / Checklist | `⇧⌘L` / `⇧⌘O` / `⇧⌘C` |
| Code Block / Insert Table | `⌥⌘K` / `⌥⌘T` |
| Zoom In / Out / Reset | `⌘=` / `⌘-` / `⌘0` |
| Next / Previous Tab | `⇧⌘]` / `⇧⌘[` |
| Close Tab | `⌘W` |

### Security & Privacy

- **100% Offline & Zero Telemetry** — No analytics, no auto-updaters, no external scripts, and `connect-src 'none'` enforced via Content Security Policy.
- **No Raw HTML Execution** — Raw HTML parsing is disabled (`html: false`) so opening untrusted Markdown files cannot inject arbitrary HTML or scripts.
- **Confined Local Image Access** — Relative images are served exclusively from within the open document's own directory (canonical symlink checks block `../` traversal, absolute paths, and non-image files).
- **Strict External Link Allowlist** — Only `http:`, `https:`, and `mailto:` links can be opened via `⌘+Click`.

---

## Español

### ¿Por qué Mark?

Hacer doble clic en un archivo `.md` en macOS no debería abrir un IDE pesado de 300 MB ni una app lenta en Electron. **Mark** es una aplicación nativa ultraligera (**1.4 MB**) construida con AppKit y el WebKit integrado en macOS que arranca al instante y muestra tus documentos con una estética editorial impecable — tan sencilla como TextEdit, pensada al 100% para Markdown.

### Características

- **Edición en vivo + modo Markdown crudo (`⌘/`)** — Al abrir un archivo lo ves siempre renderizado y bonito; haz clic en cualquier parte para editar al instante o pulsa `⌘/` para ver/editar el código Markdown crudo.
- **Una sola ventana con pestañas** — Cada `.md` que abras desde Finder (o arrastres a la ventana) se abre como una pestaña nueva dentro de la misma ventana. Con un solo documento abierto, la barra superior permanece completamente limpia.
- **Guardado manual seguro (`⌘S`)** — Abrir y leer jamás modifica el archivo en disco ni ensucia tus repositorios Git. Si hay cambios sin guardar, verás un indicador discreto y un aviso al cerrar.
- **Auto-recarga en vivo** — Si otro editor, script o agente de código modifica en disco un archivo que tienes abierto, Mark lo actualiza automáticamente conservando tu posición de lectura (o te muestra un aviso sutil si tenías ediciones sin guardar).
- **GitHub Flavored Markdown esencial** — Bloques de código con resaltado de sintaxis y botón **Copiar**, tablas editables con barra contextual, checklists clicables e imágenes locales relativas.
- **Diseño editorial nativo** — Modo claro y oscuro automático según macOS, selector rápido de tipografía Sans / Serif (`SF Pro` / `New York`), búsqueda flotante (`⌘F`) y control de zoom (`⌘=` / `⌘-` / `⌘0`).

### Descarga e instalación

1. Descarga el archivo `Mark-macOS-arm64.zip` más reciente desde **[Releases](../../releases/latest)**.
2. Descomprime y arrastra **Mark.app** a `/Applications`.
3. Al estar firmada localmente (sin certificado de pago de Apple Developer), retira el atributo de cuarentena de macOS una sola vez:
   ```bash
   xattr -cr /Applications/Mark.app
   ```
4. *(Opcional)* Configura Mark como tu aplicación predeterminada para `.md`, `.markdown`, `.mdown` y `.mkd` desde Finder (*Obtener información → Abrir con → Mark → Cambiar todo…*) o ejecutando:
   ```bash
   swift scripts/set_default.swift
   ```

### Compilar desde el código fuente

Requiere macOS 14+, Swift Command Line Tools (`xcode-select --install`) y Node.js 20+:

```bash
git clone https://github.com/horuxino/mark.git
cd mark
cd web && npm install && cd ..
./scripts/build_app.sh
cp -R dist/Mark.app /Applications/Mark.app
```

### Seguridad y privacidad

- **100% offline y cero telemetría** — Sin analíticas, sin conexiones salientes (`Content-Security-Policy: connect-src 'none'`) y sin recursos remotos.
- **Sin inyección de HTML crudo** — El renderizado de HTML crudo en Markdown está desactivado (`html: false`) para evitar XSS al abrir archivos de terceros.
- **Imágenes locales confinadas** — Solo se sirven formatos de imagen válidos dentro de la carpeta del propio documento (con verificación de rutas canónicas que bloquea `../`, rutas absolutas y archivos no imagen).
- **Lista blanca de enlaces externos** — Solo se permiten los esquemas `http:`, `https:` y `mailto:` al abrir enlaces con `⌘+Clic`.

---

## License / Licencia

MIT License — see [LICENSE](LICENSE).
