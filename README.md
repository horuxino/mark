<div align="center">
  <img src="docs/icon.png" alt="MarkTilo App Icon" width="112" height="112" />
  <h1>MarkTilo</h1>
  <p>
    <a href="https://github.com/horuxino/MarkTilo/releases/download/v1.1.1/MarkTilo-1.1.1.dmg"><img src="docs/descargar.svg" alt="Descargar MarkTilo 1.1.1 para macOS (DMG, 847 KB)" width="268" height="48" /></a>
  </p>
  <p>
    <strong>A minimalist, 1.57 MB native macOS Markdown editor — built for calm reading and live writing.</strong><br />
    <em>Un editor de Markdown nativo, minimalista y de solo 1,57 MB para macOS — pensado para leer y escribir sin distracciones.</em>
  </p>
  <p>
    <a href="#english">English</a> · <a href="#español">Español</a> · <a href="#descarga-e-instalación">Cómo instalar</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14%2B%20Apple%20Silicon-1c1b19?style=flat-square" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Size-1.57%20MB-0066cc?style=flat-square" alt="1.57 MB" />
    <img src="https://img.shields.io/badge/Stack-Swift%20%2B%20WebKit-1c1b19?style=flat-square" alt="Swift + WebKit" />
    <img src="https://img.shields.io/badge/License-MIT-227345?style=flat-square" alt="MIT License" />
  </p>
</div>

<br />

*Capturas de la versión anterior, Mark. / Screenshots from the previous release, Mark.*

<p align="center">
  <img src="docs/preview.png" alt="MarkTilo single-document editorial view" width="840" />
</p>

<p align="center">
  <img src="docs/preview-tabs.png" alt="MarkTilo multi-tab view with syntax-highlighted code blocks and tables" width="840" />
</p>

---

## English

### Why MarkTilo?

Open a Markdown file in Finder and start reading. Click anywhere to edit, or switch to the source with `⌘/`. MarkTilo uses AppKit and the WebKit built into macOS. Its menus are in Spanish. Open **Ayuda → Atajos de teclado** to see the shortcuts.

### Features

- **Live WYSIWYG + Instant Raw Mode (`⌘/`)** — Read beautifully rendered Markdown immediately, click anywhere to edit in place, or switch to raw Markdown source at any time.
- **Single-Window Tabs** — Every `.md` file you open from Finder (or drag onto the window) opens as a sleek tab inside the same window. With a single file open, the titlebar stays distraction-free.
- **Safe Manual Saving (`⌘S`)** — Reading never touches files on disk or dirties your Git working tree. Unsaved changes show a subtle dot indicator and prompt before closing.
- **Live Auto-Reload** — When an external editor, script, or AI coding agent updates an open file on disk, MarkTilo reloads smoothly while preserving scroll position (or shows a non-intrusive banner if you have unsaved edits).
- **Essential GitHub Flavored Markdown** — Syntax-highlighted code blocks with one-click **Copy**, editable tables with contextual row/column controls, clickable checklists, and relative local images.
- **Editorial Design** — Automatic macOS Light & Dark mode, quick Sans / Serif typography toggle (`New York` / `SF Pro`), floating in-document Find (`⌘F`), and zoom controls (`⌘=` / `⌘-` / `⌘0`).

### Download & Install

1. Download the disk image from **Releases → MarkTilo 1.1.1 → Assets**. Open `MarkTilo-1.1.1.dmg` on an Apple Silicon Mac running macOS 14 or later.
2. Drag **MarkTilo.app** to **Applications** and eject the disk image. File associations stay under your control.
3. This build is signed locally and has no Apple notarization. If macOS blocks launch, check the source and checksum before considering [Apple’s guidance](https://support.apple.com/guide/mac-help/mh40616/mac). Managed Macs may restrict this.

### Build from Source

Requires macOS 14+, Swift Command Line Tools (`xcode-select --install`), and Node.js 20+:

```bash
cd web && npm ci && cd ..
./scripts/build_dmg.sh
./Tests/integration.sh
```

### Keyboard Shortcuts

| Action | Shortcut |
| --- | --- |
| New Tab / New Document | `⌘T` / `⌘N` |
| Open File | `⌘O` |
| Save / Save As | `⌘S` / `⇧⌘S` |
| Reload from Disk | `⇧⌘R` |
| Toggle Raw Markdown | `⌘/` |
| Find / Find and replace | `⌘F` / `⌥⌘F` |
| Copy full Markdown, including unsaved edits | `⇧⌘M` |
| Show character count and UTF-8 byte size | `⇧⌘I` |
| Bold / Italic / Link / Inline Code | `⌘B` / `⌘I` / `⌘K` / `` ⌘` `` |
| Headings 1 / 2 / 3 | `⌘1` / `⌘2` / `⌘3` |
| Bullet / Numbered / Checklist | `⇧⌘L` / `⇧⌘O` / `⇧⌘C` |
| Code Block / Insert Table | `⌥⌘K` / `⌥⌘T` |
| Zoom In / Out / Reset | `⌘=` / `⌘-` / `⌘0` |
| Next / Previous Tab | `⇧⌘]` / `⇧⌘[` |
| Close Tab | `⌘W` |

### Security & Privacy

- The editor works offline and has no analytics. Remote images are blocked. Their references are kept in Markdown. Opening external links is a user action.
- WebKit uses an in-memory data store. The app does not explicitly add documents to Recents. macOS may still keep its own history. Files remain plain text.
- App Sandbox restricts file access. If local images are missing, use **Archivo → Permitir imágenes de la carpeta…** to grant access to the document folder for this session. The sandbox includes the network client entitlement for WebKit startup. The editor blocks web connections and remote resources.

---

## Español

### ¿Por qué MarkTilo?

Abre un archivo Markdown desde Finder para leerlo. Haz clic para editar o pulsa `⌘/` para ver el texto original. MarkTilo usa AppKit y el WebKit integrado en macOS.

### Atajos útiles

Las tres acciones están en **Edición**. En **Ayuda → Atajos de teclado** puedes consultar el resto.

| Acción | Atajo |
| --- | --- |
| Buscar y reemplazar una coincidencia o todas | `⌥⌘F` |
| Copiar todo el Markdown, incluidos los cambios sin guardar | `⇧⌘M` |
| Ver el total de caracteres y el tamaño en bytes UTF-8 | `⇧⌘I` |

El recuento incluye espacios, saltos de línea y signos de Markdown. Al copiar aparece un aviso breve con el total. La búsqueda funciona en las dos vistas. Para buscar también entre los símbolos de formato, usa la vista de código.

### Características

- **Edición en vivo + modo Markdown crudo (`⌘/`)** — Al abrir un archivo ves el texto con formato. Puedes editarlo directamente o cambiar a la vista de código.
- **Una sola ventana con pestañas** — Cada `.md` que abras desde Finder (o arrastres a la ventana) se abre como una pestaña nueva dentro de la misma ventana. Con un solo documento abierto, la barra superior permanece completamente limpia.
- **Guardado manual seguro (`⌘S`)** — Abrir y leer jamás modifica el archivo en disco ni ensucia tus repositorios Git. Si hay cambios sin guardar, verás un indicador discreto y un aviso al cerrar.
- **Auto-recarga en vivo** — Si otro editor, script o agente de código modifica en disco un archivo que tienes abierto, MarkTilo lo actualiza automáticamente conservando tu posición de lectura (o te muestra un aviso sutil si tenías ediciones sin guardar).
- **GitHub Flavored Markdown esencial** — Bloques de código con resaltado de sintaxis y botón **Copiar**, tablas editables con barra contextual, checklists clicables e imágenes locales relativas.
- **Diseño editorial nativo** — Modo claro y oscuro automático según macOS, selector rápido de tipografía Sans / Serif (`SF Pro` / `New York`), búsqueda flotante (`⌘F`) y control de zoom (`⌘=` / `⌘-` / `⌘0`).

### Descarga e instalación

1. En **Releases → MarkTilo 1.1.1 → Assets**, descarga y abre `MarkTilo-1.1.1.dmg` en un Mac con Apple Silicon y macOS 14 o posterior.
2. Arrastra **MarkTilo.app** a **Aplicaciones** y expulsa la imagen de disco. Puedes conservar la versión anterior.
3. Esta versión tiene firma local y carece de notarización de Apple. Si macOS la bloquea, comprueba el origen y la suma de verificación antes de consultar la [guía de Apple](https://support.apple.com/es-es/guide/mac-help/-mh40616/mac). En equipos gestionados puede haber restricciones.

### Compilar desde el código fuente

Requiere macOS 14+, Swift Command Line Tools (`xcode-select --install`) y Node.js 20+:

```bash
cd web && npm ci && cd ..
./scripts/build_dmg.sh
./Tests/integration.sh
```

### Seguridad y privacidad

- El editor funciona sin conexión, sin analíticas. Bloquea las imágenes remotas y conserva sus referencias en Markdown. Los enlaces externos se abren a petición del usuario.
- WebKit usa memoria temporal. MarkTilo deja de añadir archivos a Recientes de forma explícita. macOS puede mantener su propio historial. Los documentos se guardan en texto plano.
- El aislamiento de macOS limita el acceso a los archivos. Si faltan imágenes, usa **Archivo → Permitir imágenes de la carpeta…** y selecciona la carpeta del documento para esta sesión. El permiso de cliente de red permite iniciar WebKit. El editor bloquea las conexiones web y la carga de recursos externos.
- Si otro programa cambia el documento, puedes recargarlo o mantener tus ediciones y guardar después. Usa **Guardar como…** para conservar ambas versiones.

---

## License / Licencia

MIT License — see [LICENSE](LICENSE).
