# Architecture

Bloodmark is a native macOS editor for Obsidian and GitHub Flavored Markdown notes. It is a Blood v0.0.23 workspace with five packages.

| Package | Folder | Job | Host access |
|---|---|---|---|
| `bm.doc` | `doc/` | Parses Markdown into `Doc` | none (`caps: []`) |
| `bm.diagram` | `diagram/` | Lays out Mermaid, code and math as plain geometry and SVG | none (`caps: []`) |
| `bm.vault` | `vault/` | Scans, searches, loads, saves and polls notes | `.Env`, `.Fs` |
| `bm.quicklook` | `quicklook/` | Renders standalone HTML5 + inline SVG for Quick Look (`@export` staticlib) | none (`caps: []`) |
| `bm.app` | `app/` | Draws the window and owns the state | all, through `main` |

`bm.app` depends on `bm.doc`, `bm.diagram` and `bm.vault`. `bm.quicklook` depends on `bm.doc` and `bm.diagram`. `bm.doc`, `bm.diagram` and `bm.vault` do not depend on each other.

## Rules for changes

- Keep a change in the folder of one package when you can.
- Keep the public signatures in this document. If you must change one, change `app/` and this document in the same commit.
- All packages share `package.lock` and `workspace.blood`. Open an issue before you add a dependency.
- Put new tests in a `*_tests.blood` file in the folder of the package.

Run this gate before you commit:

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood pkg lock
blood check
blood lint
blood test
blood build bm.app.main -o /tmp/bloodmark-smoke
```

Render one frame to a file without a window:

```sh
/tmp/bloodmark-smoke samples --headless-render /tmp/bloodmark.png --frames 5
```

## Dependencies

`workspace.blood` pins `toolchain: "0.0.23"`. It has no `grants`, because no transitive package asks for more access than its parent has.

| Package | Direct dependencies |
|---|---|
| `bm.doc` | `md`, `yaml` |
| `bm.diagram` | `mermaid`, `color`, `syntax`, `math.tex` |
| `bm.vault` | `fuzzy`, `walk` (`caps: [.Env, .Fs]`, `allow_ffi: true`) |
| `bm.quicklook` | `bm.doc`, `bm.diagram` (`caps: []`, `ffi: Ffi { symbols: ["bm_ql_render_html"] }`) |
| `bm.app` | `bm.doc`, `bm.diagram`, `bm.vault` (`allow_ffi: true`), `ui` (`allow_ffi: true`, `allow_callbacks: ["blood_ui_live_relayout_cb"]`), `ui.app` (`allow_ffi: true`) |

`package.lock` pins 19 packages to the tag `v0.0.23`, commit `f3fc22cb0beab5bef698feaf274a7d472deb61af`. The packages that you do not name directly are `abi`, `ansi`, `html`, `xml`, `ui.authority`, `ui.doc`, `ui.handoff`, `ui.render_plan` and `ui.tokens`.

## `bm.doc`

```blood
pub fn parse(src: str) -> Doc
pub fn toggle_task(src: str, byte_offset: u64) -> Option<str>
pub fn link_spots(src: str) -> Vec<LinkSpot>
pub fn Span.len(s: Span) -> u64
```

`doc/types.blood` defines the model:

- `Doc { frontmatter: Option<Frontmatter>, blocks: Vec<Block>, toc: Vec<TocEntry>, tags: Vec<str> }`
- `Frontmatter { span, raw, properties: Vec<Property>, error: Option<str> }`
- `Property { key, value: PropertyValue }`. `PropertyValue` is `Empty`, `Text(str)`, `Number(str)`, `Bool(bool)` or `List(Vec<str>)`.
- `TocEntry { level, text, slug, span }`
- `Block { span, kind: BlockKind }`. `BlockKind` is `Heading { level, slug, inlines }`, `Paragraph(Vec<Inline>)`, `Quote(Vec<Block>)`, `Callout(Callout)`, `List(List)`, `Table(Table)`, `CodeBlock { lang, code }`, `MermaidBlock(str)`, `MathBlock(str)`, `EmbedBlock(LinkTarget)` or `Rule`.
- `Callout { kind, title, foldable, default_open, body }`
- `List { ordered, start, tight, items: Vec<ListItem> }`, `ListItem { span, task: Option<TaskItem>, blocks }`, `TaskItem { checked, offset }`
- `Table { alignments: Vec<Alignment>, headers: Vec<TableCell>, rows: Vec<Vec<TableCell>> }`, `TableCell { span, inlines }`, `Alignment` (`None`, `Left`, `Center`, `Right`)
- `Inline { span, kind: InlineKind }`. `InlineKind` is `Text`, `Em`, `Strong`, `Del`, `Highlight`, `Code`, `Tag`, `InlineMath`, `Link { url, title, children }`, `WikiLink(LinkTarget)`, `Embed(LinkTarget)`, `Image { url, alt, title }` or `Break { hard }`.
- `LinkTarget { target, heading: Option<str>, alias: Option<str> }`

The contract:

- `parse` never fails. Text that it does not recognize becomes a paragraph.
- Every `Span` is a half-open byte range in the original source, with the frontmatter included.
- `TaskItem.offset` is the byte between `[` and `]`. `toggle_task` returns `.None` for any other byte.
- `%%comments%%` do not appear in the model.
- `link_spots` gives each wikilink and embed as `LinkSpot { span, target }`. The span covers only the path part, so a change of it keeps the heading and the alias. Links in the properties are included. Code, formulas and comments are not.

`md` finds the blocks, and `doc/inlines.blood` parses the inline text, because `md` does not know the Obsidian syntax. `doc/emphasis.blood` applies the CommonMark delimiter rules to `*` and `_`:

- `***both***` and `___both___` give `Em` around `Strong`. `**_both_**` gives `Strong` around `Em`, and `*__both__*` gives `Em` around `Strong`.
- An underscore inside a word, such as `snake_case`, is plain text.
- A delimiter without a partner stays in the text.

## `bm.diagram`

```blood
pub enum DiagramTheme { Dark, Light }
pub enum MermaidRender { Ready(mermaid.Scene), Failed { message: str, line: u32, col: u32 } }
pub enum MermaidSvg { Ready(str), Failed { message: str, line: u32, col: u32 } }
pub struct CodeSpan { start: u64, end: u64, tone: syntax.Tone, color: color.Rgba }
pub struct HighlightedLine { text: str, spans: Vec<CodeSpan> }
pub enum MathRender { Ready { layout: math.tex.MathBox, ink: color.Rgba }, Failed { tex: str, message: str } }

pub fn layout_mermaid(src: str, theme: DiagramTheme, max_width: f32) -> MermaidRender
pub fn render_mermaid_svg(src: str, theme: DiagramTheme, max_width: f32) -> MermaidSvg
pub fn highlight_code(lang: str, code: str, theme: DiagramTheme) -> Vec<HighlightedLine>
pub fn render_math(tex: str, display: bool, theme: DiagramTheme) -> MathRender
pub fn pretty_math(tex: str) -> str
```

No function fails. Bad input gives `Failed`, and the preview shows its message.

- `mermaid.Scene` has a top-left origin with y down. Multiply by `scene.fit_scale` when you paint.
- `render_mermaid_svg` calls `mermaid.to_svg_bare` with the same `DiagramTheme` palette as `layout_mermaid`. It returns a static `<svg>` fragment without scripts or `foreignObject`, escaping XML text in labels.
- `math.tex.MathBox` has a baseline origin with y up. Subtract y from the baseline when you paint.
- `color.Rgba` and `ui.Color` both hold linear `r`, `g`, `b`, `a` values. Copy the fields without a conversion.
- `CodeSpan` ranges are byte ranges in `HighlightedLine.text`. They cover the line without gaps.

- `pretty_math` turns common LaTeX into readable Unicode. `MathRender.Failed.message` starts with this text and then gives the reason.

`highlight_code` uses `pkg/syntax`. The names ignore case:

| Language | Names |
|---|---|
| Blood | `blood` |
| Rust | `rust`, `rs` |
| Swift | `swift` |
| Kotlin | `kotlin`, `kt`, `kts` |
| WebScript | `javascript`, `js`, `jsx`, `mjs`, `cjs`, `typescript`, `ts`, `tsx`, `mts`, `cts` |
| Python | `python`, `python3`, `py`, `py3` |
| Shell | `shell`, `sh`, `bash`, `zsh`, `ksh`, `fish`, `console` |
| Json | `json`, `jsonc`, `json5` |
| C | `c`, `h`, `cc`, `cpp`, `cxx`, `c++`, `hpp`, `hxx`, `m`, `mm`, `objc`, `obj-c`, `objectivec`, `objective-c` |
| Sql | `sql`, `tsql`, `mysql`, `plsql`, `sqlite`, `sqlite3`, `postgres`, `postgresql` |
| Config | `yaml`, `yml`, `toml` |
| Diff | `diff`, `patch`, `udiff` |

`pkg/syntax` has no lexer for `markdown`, `html`, `css` or `go`. These names, and all unknown names, give one plain span for each line.

## `bm.vault`

```blood
pub struct VaultEntry { rel: str, name: str, is_dir: bool, depth: u64 }
pub struct SwitchMatch { rel: str, name: str, score: i64 }
pub struct Vault { root: str, entries: Vec<VaultEntry>, index: Map<str, Vec<u64>> }
pub enum ChangeKind { Created, Modified, Removed }
pub struct Change { path: str, kind: ChangeKind }
pub struct PollState { .. }
pub struct BadNotePath { path: str, reason: str }
pub enum EmbedLoad {
    Note { rel: str, content: str, chain: Vec<str> }
    Attachment(str)
    Missing
    Cycle(str)
    TooDeep
    Unreadable(str)
}
pub struct Move { from: str, to: str }
pub enum Retarget { Keep, Hidden, Change(str), Impossible }
pub const MAX_EMBED_DEPTH: u64 = 5

pub fn scan_vault(root: str) -> Vault needs { std.sys.Fs } fails { std.sys.IoError }
pub fn quick_switch(vault: Vault, query: str, limit: u64) -> Vec<SwitchMatch>
pub fn resolve_wikilink(vault: Vault, from_rel: str, target: str) -> Option<str>
pub fn load_embed(vault: Vault, from_rel: str, target: str, chain: Vec<str>, max_depth: u64) -> EmbedLoad needs { std.sys.Fs }
pub fn load_note(path: str) -> str needs { std.sys.Fs } fails { std.sys.IoError, std.Malformed }
pub fn save_note(path: str, content: str) needs { std.sys.Fs } fails { std.sys.IoError }
pub fn create_note(root: str, rel_path: str, initial_content: str) -> str needs { std.sys.Fs } fails { std.sys.IoError, BadNotePath }
pub fn create_folder(root: str, rel_path: str) -> str needs { std.sys.Fs } fails { std.sys.IoError, BadNotePath }
pub fn poll_changed(mut state: PollState, paths: Vec<str>) -> Vec<Change> needs { std.sys.Fs }
pub fn mark_saved(mut state: PollState, path: str) needs { std.sys.Fs }
pub fn PollState.new() -> PollState
pub fn PollState.accept(mut state: PollState, path: str) needs { std.sys.Fs }
pub fn plan_move(vault: Vault, rel: str, typed: str) -> Move fails { BadNotePath }
pub fn retarget(before: Vault, after: Vault, m: Move, from_rel: str, target: str) -> Retarget
pub fn Vault.moved(vault: Vault, m: Move) -> Vault
pub fn Move.apply(m: Move, rel: str) -> str
pub fn Move.holds(m: Move, rel: str) -> bool
pub fn is_at_or_below(rel: str, folder: str) -> bool
pub fn VaultEntry.is_note(e: VaultEntry) -> bool
pub fn is_note_path(rel: str) -> bool
pub fn display_name(rel: str) -> str
```

`load_note`, `save_note`, `poll_changed` and `mark_saved` take full paths. Join `vault.root` and `rel` with `std.path.join`.

### Scan and search

- A note has the extension `.md` or `.markdown`, in any case.
- `scan_vault` skips hidden files and `node_modules`, and respects `.gitignore`. It lists attachments too, so an embed can find an image. If `root` is a file, the vault holds only that file.
- A folder comes directly before its contents. In each folder the order is folders, notes, other files. Each group is alphabetical and ignores case.
- `quick_switch` ignores case and returns notes only. It reads operators such as `!` and `^` as plain text. Each word must match the name or the path, and a match in the name has a higher score. An empty query gives the first notes in alphabetical order. A `limit` of 0 gives an empty result.

### Links and embeds

- `resolve_wikilink` ignores `#heading` and `|alias` in the target.
- The nearest match wins: the folder of the note, then the closest parent folder, then the shortest path.
- A target with a folder must match that folder. `[[wrong/note]]` does not fall back to a `note` in a different folder.
- `load_embed` loads one level. The caller parses `content` and calls again for each embed in it. Pass an empty `chain` for the open note, and pass `rel` and `chain` of `EmbedLoad.Note` for the next level.
- The chain finds a cycle, so one note can still appear two times side by side.

### Rename

These functions do not use the disk. `bm.app` does the rename and writes the notes.

- `plan_move` refuses a name that is empty, that has a path separator, that a scan hides, or that a sibling has. `a.md` and `a.markdown` count as the same name.
- `retarget` compares the resolution of one link before and after the move. `Keep` means that the link is still correct. `Hidden` means that the link named a different file, and that the new name is now nearer.
- `Change` keeps the style of the link: a plain name, a path or an extension. When the plain name finds a different note, the new target has a path.

### Changes on the disk

- `save_note` is atomic: a crash does not leave a partial note. It keeps links and file permissions. It does not look for an external edit.
- `create_note` makes the missing folders, adds `.md` when the path has no note extension, and returns the relative path. An existing file gives an `IoError` of the kind `Exists`.
- `create_note` fails with `BadNotePath` for a path that is empty or absolute, that leaves the vault, that a scan hides, or that contains `:`, `\`, or a control character. `reason` is text for the user.
- `create_folder` makes missing parent folders and applies the same `BadNotePath` and symlink-escape checks as `create_note`. An existing folder or file gives an `IoError` of the kind `Exists`.
- `poll_changed` reports nothing on the first call for a path. A folder is `Modified` only when an entry in it appears or goes away. Scan the vault again after that.
- Call `mark_saved` for the note directly after `save_note` or `create_note`. Do not call it for the folder, because that hides a new file of another program.

### Why live reload polls

`pkg/watch` works on macOS: a test received an event for a new file. `bm.vault` does not use it for these reasons:

- `Watch.next_batch` needs `std.os.Libc` and `std.sys.Clock`. `bm.vault` would need an `ffi: Ffi {}` block, and every caller would need both services.
- `Watch` is linear, so the window state cannot hold it as a plain field.
- A test with `std.sys.MemFs` cannot cover it.
- It reports the root folder as the first event, and it reports paths below `/private/var` for a root below `/var`.

Polling needs only `std.sys.Fs`. The window has few open files, so a `stat` for each one is cheap.

## `bm.quicklook`

```blood
pub const MAX_INPUT_BYTES: u64 = 1_048_576
pub const MAX_OUTPUT_BYTES: u64 = 16_777_216
pub const STATUS_OK: i32 = 0
pub const STATUS_BUFFER_TOO_SMALL: i32 = 1
pub const STATUS_OUTPUT_TOO_LARGE: i32 = 2

pub struct Options { pub title: str = "", pub truncated_from_bytes: u64 = 0 }

pub fn render_html(markdown: str, opts: Options = Options {}) -> str
@export("bm_ql_render_html")
pub fn render_html_cabi(markdown: [u8], title: [u8], truncated_from_bytes: u64, mut out: [u8], mut out_len: u64) -> i32
```

- **In-process static library:** `scripts/bundle-macos.sh` builds `bm.quicklook` with `blood build bm.quicklook --emit staticlib --emit-header ...` and links it directly into `macos/BloodmarkQuickLook/PreviewProvider.swift` (`BloodmarkQuickLook.appex`). The Quick Look extension spawns no subprocesses and needs only `com.apple.security.app-sandbox` and `com.apple.security.files.user-selected.read-only`.
- **Self-contained output:** emits HTML5 with inline CSS matching Bloodmark's light and dark palettes (`@media (prefers-color-scheme: dark)`), a `Content-Security-Policy` of `default-src 'none'; style-src 'unsafe-inline';`, dual light/dark bare inline `<svg>` Mermaid diagrams, baseline-aligned `currentColor` inline `<svg>` math from `math.tex.MathBox`, syntax token spans, `<details>` for frontmatter and foldable callouts, and static cards for images and note embeds (no `<img>` tags, no network access, no filesystem reads).
- **Security and resource bounds:** escapes HTML in text, headings, code, frontmatter, callouts, math, and titles; allows only `#fragment`, `http://`, `https://`, and `mailto:` URLs without spaces or control bytes; truncates input at 1 MB, caps rendered output at 16 MB, and limits Mermaid diagrams (32), math renders (200), syntax highlighting (256 KB), and nesting depth (64).
- **Extension lifecycle:** `PreviewProvider` uses `QLPreviewProvider` with `QLIsDataBasedPreview = true` returning `.html` via `QLPreviewReply`, calls `blood_thread_enter()` / `blood_thread_leave()` per request, checks `blood_last_trap_code()`, and retries once if `STATUS_BUFFER_TOO_SMALL` is returned.

## `bm.app`

| File | Job |
|---|---|
| `main.blood` | Reads the arguments, opens the vault and runs `ui.app.Runner` |
| `state.blood` | `Shell` (the state), `Msg`, and `on`, the only function that changes the state |
| `desk.blood` | The `Desk` service: the text clipboard, web links, the settings file, rename, the Trash and Finder |
| `files.blood` | The file actions of the sidebar: the context menu, rename with its link updates, the Trash and Finder |
| `outline.blood` | The outline panel and the current section |
| `prefs.blood` | `Prefs`: the settings that stay between launches |
| `find.blood` | Find in the open note: the search and the bar |
| `sync.blood` | `settle`, the step after each frame: reveal a match, follow a heading and align the panes |
| `open_docs.blood`, `native/` | The `OpenDocs` service: the files and folders that Finder sends |
| `native_files.blood`, `native/` | The `NativeFiles` and `ContextClicks` services: a safe rename, the Trash and right clicks |
| `editor.blood`, `editor_view.blood` | The editor model, and its drawing and input |
| `shell.blood` | The toolbar, the sidebar, the status line and the dialogs |
| `prepared.blood` | Diagrams, code colors, formulas, links and embeds that stay between frames |
| `preview.blood`, `flow.blood`, `figures.blood` | The blocks, the wrapped rich text and the canvas figures |
| `look.blood` | The colors and the font faces |

The data flow is: `bm.vault.load_note`, then `bm.doc.parse`, then `Prepared.gather`, then `draw`. `draw` does not touch the disk. `on` uses only `std.sys.Fs` and `Desk`, so the tests drive the window with `ui.Scene`, `std.sys.MemFs` and a clipboard in a file.

### Editor

The app owns a `ui.doc.Document` and puts `v.on_input` on the container inside `ui.app.Runner`. It does not use `v.editor`, for the reason in the `ui` section below. The app draws the caret and the selection on a monospace cell grid.

`Desk.Live` calls the macOS text clipboard through `ui.WindowHost`. `Desk.open_url` accepts only `http`, `https` and `mailto` links. It rejects a link that has a space or a control character.

### Find

- `Shell.find` holds the query and the matches. `reparse` searches again after each change of the text, so an offset never points into old text.
- The active match is also the editor selection. `Esc` closes the bar and keeps this selection. When the caret is not on the active match, the next step continues from the caret.
- Preview mode has no editor. `Cmd+F` changes it to Split mode, and a change to Preview mode closes Find.
- An ASCII query ignores ASCII case. Other queries use Unicode simple case folding.

### Scroll sync

- `main` calls `settle` after each turn, because only then the scene has the positions of the last frame. The test rig calls it too.
- `ScrollMap` joins the first row of each block with the top of the same block in the preview. Between two blocks the position is proportional. The last screen of the editor closes the remaining distance, so both panes reach their ends together.
- `Shell.aligned` holds both offsets after the last alignment. The pane that differs from it is the pane that the user moved. `settle` stores its own moves there, so they do not come back as input.
- When a layout change shortens the preview, `ui` moves its offset. `settle` does not read that as a scroll of the user.
- Edit mode and Preview mode do not move the hidden pane. Split mode then follows the pane that moved.
- Only `draw` can measure text with the real font. The editor keeps its number of columns as the width of an empty node, and `drawn_grid` reads it.

### Outline

- The rows come from `Doc.toc`. `mark_section` runs after `settle` has aligned the panes. It reads the editor offset, or the preview offset in Preview mode.
- The reading line is at the top of the pane and moves to the bottom during the last screen, so each heading gets its turn. After a click, `Shell.section_hold` keeps the mark on that heading until the user scrolls.
- The panel is 210pt wide at 100% scale, and a maximum of 30% of the room next to the sidebar.

### Settings

- The file has one `key=value` line for each setting: `theme`, `font_size`, `ui_scale_pct`, `mode`, `sidebar`, `sidebar_w`, `outline`, `split_ratio`, `last_vault` and `last_note`. The path is `~/Library/Application Support/Bloodmark/prefs.txt`, or `$XDG_CONFIG_HOME/bloodmark/prefs.txt` (default `~/.config`) on other systems.
- The order is: flag, saved setting, default. A bad line, a missing file or a missing vault gives the default without an error.
- `on` starts a 500ms timer after a change, and a quit writes at once. The write is atomic. It reads the file again and replaces only the settings that changed in this window, so a flag for one launch does not go to the file.
- A path from Finder arrives after the first frame, so it replaces the saved vault and note on a cold launch. On each open, the new vault and note become the saved ones.
- `Desk.read_prefs` and `Desk.write_prefs` are the only access. `--headless-render` turns both off, and the tests use a memory disk.

### Files

- **New notes and folders:** The sidebar pins bordered, icon-bearing `Note` (`bm.vault.create_note`) and `Folder` (`bm.vault.create_folder`, `Cmd+Shift+N`) action buttons above a horizontal separator and the scrollable tree (with compact toolbar `doc.badge.plus` / `folder.badge.plus` icon buttons appearing whenever the sidebar is collapsed, and clicking them without an open vault opens the Open Folder modal). Folder rows expose a `+` button to create a note directly in that folder. The status line shows the `BadNotePath` reason, and the input field stays open.
- **Switching folders:** The toolbar folder button (`Cmd+Shift+O`) opens a modal accepting a folder path (`~` supported) or launching the native macOS folder picker (`Desk.pick_folder` via `osascript`). Dirty clean edits flush before switching; unresolved conflicts block switching.
- **Finder and `open -a`:** `pkg/ui` has no open-file method on its `NSApplication` delegate, so AppKit refuses each document with an alert. `native/open_documents.m` replaces the AppKit handler for `kAEOpenDocuments` and keeps the last path. After each turn, `main.blood` takes the path and sends `Msg.OpenPath`. A note in the open vault opens there. Any other note opens with its folder as the vault, and a folder becomes the vault. The rules of "Switching folders" apply. A path that Bloodmark cannot read leaves the open note as it is. Linux and Windows link `native/desktop_stub.c`.
- **Context menu:** The macOS view of `pkg/ui` has only `mouseDown:`, so `on_input` never receives a right click. `native/context_click.m` keeps the place of a right click or a Control-click. After each turn, `main.blood` gives it to `context_click`, which finds the sidebar row in the last frame.
- **Rename:** `commit_rename` saves the clean edits, plans all link changes, and only then renames the item. `Desk.rename_file` uses `RENAME_EXCL`, so it never replaces a file. A note that another program changed after the plan stays as it is, and the status line names it. Text in memory gets the same link changes, and a conflict stays a conflict.
- **Trash:** `Desk.trash_file` uses `NSFileManager.trashItemAtURL`. Edits that are not on the disk stop the action. When the open note goes to the Trash, the window has no open note, and the editor accepts no text.
- **Saves & autosave:** Dirty edits schedule a 700ms debounced autosave (`Cmds.after`) keyed by `edit_seq`. Switching notes, creating a note, switching folders, or closing the window flushes pending clean edits immediately. Manual save uses `Cmd+S` (no Save button in the toolbar). Both autosave and manual `Cmd+S` check `poll_changed` and compare the disk against `note.saved`, pausing autosave on external conflicts without overwriting and calling `mark_saved` directly after `save_note`.
- **Embeds:** `Prepared` calls `load_embed` with `MAX_EMBED_DEPTH`. It keeps one result for each chain and target, because the same target can be a cycle in one place only. Each result without a note shows a card.
- **Embed limit:** One page loads a maximum of 64 embedded notes. The others show a card.
- **Conflicted notes:** A note with an unresolved external conflict stays parked in memory when another note opens.

### Window chrome & zoom

- **Traffic-light clearance:** `main.blood` configures `WindowKind.Standard` with `toolbar: .Unified {}` (native macOS unified titlebar that stashes/restores automatically in fullscreen), and `shell.blood` enforces a native-point left inset of at least `84pt` (`TRAFFIC_LIGHT_INSET`) and toolbar height of at least `48pt` even when UI scale is zoomed down.
- **Font size & UI scale:** Content font size (`11..=28pt`, default `15pt`) uses `Cmd+=` / `Cmd+-` / `Cmd+0`, and interface scale (`80..=150%`, default `100%`) uses `Opt+Cmd+=` / `Opt+Cmd+-` / `Opt+Cmd+0`, plus clickable status bar controls (`Text` and `UI`).
- **Resizable split & sidebar dividers:** Both the Editor/Preview divider (ratio `0.2..=0.8`, default `0.5`, minimum pane width `180pt * ui_scale`) and the sidebar divider (`160..=420pt`, default `240pt`, keeping `>= 320pt` for the main pane) provide a `7pt` pointer-captured drag target with hover/drag highlight, `PointerCursor.ResizeEW`, double-click reset to default, and dynamic Mermaid `max_width` recomputation (quantized to `16pt` steps during live drag).
- **Hover mouse cursors:** `desired_cursor(s, w)` resolves `ui.PointerCursor` across every window surface and applies it in `main.blood` via `Window.set_cursor`: active divider drags lock `.ResizeEW`, active editor drags lock `.Text`, hovered dividers show `.ResizeEW`, the editor text area (not the line-number gutter) and all text fields show `.Text`, enabled interactive controls/links/checkboxes/headers/modal actions show `.Pointer`, and static chrome, gutters, modal backdrops, and disabled controls (zoom `−`/`+` at bounds) return to `.Default`.

### Command line

| Argument | Meaning |
|---|---|
| `[path]` | A vault folder or one note. The default is the last vault, then `samples` |
| `--mode edit\|split\|preview` | The first view. The default is `split` |
| `--theme dark\|light` | The first theme. The default is `dark` |
| `--font-size <pt>` | Initial font size (`11..=28`, default `15`) |
| `--ui-scale <pct>` | Initial interface scale (`80..=150`, default `100`) |
| `--split <pct>` | Initial split ratio percent (`20..=80`, default `50`) |
| `--sidebar-width <pt>` | Initial sidebar width in base points (`160..=420`, default `240`) |
| `--outline show\|hide` | The outline panel. The default is `hide` |
| `--find <text>` | Opens Find with this text |
| `--headless-render <png>` | Renders to a file without a window. The `ui` host reads this flag |
| `--frames <n>` | The number of frames for `--headless-render` |

## Blood v0.0.23 quirks

### Packages

- **`allow_ffi` must be on every `Dep` in the chain.** `walk` declares FFI, so `bm.vault` needs `allow_ffi: true` on `walk`, and `bm.app` needs it on `bm.vault`. Without the second flag, `blood check` refuses about 50 definitions inside `walk`. The message names the wrong `Dep`.
- **`caps` on a workspace `Dep` must cover what the member declares.** `bm.app` lists `caps: [.Env, .Fs]` for `bm.vault`.
- **A member with no `.blood` file stops every command** in the workspace, also for other members.
- `bm.app` can name types such as `mermaid.Scene` without its own `Dep` on `mermaid`.
- Each `blood pkg add` resolves the network again. To add several packages, edit `package.blood` and run `blood pkg lock` one time.

### Language

- `src[a..b]` borrows `src`, even with the type `str`. Write `.clone()` when you store or return it.
- `try f()` makes a `Result` only when `f` has one failure type. For two types, write `let x: Option<T> = try f()`.
- The method for lower case is `s.lower()`, not `s.to_lower()`.
- `for x in v` does not accept the `view Vec<T>` from `Map.get_view`. Use an index loop.

### `yaml` and `md`

- `yaml.Doc.next_sibling` does not stop at the end of the parent. Use `next_child(parent, current)`.
- `yaml` reads frontmatter with no other problem, so a custom YAML parser is not necessary.
- `md.parse_events` gives events and not a tree. `batch.source_span(span)` maps an event to the source, and `batch.sources[i]` gives the raw range of event `i`. A test in `doc/doc_tests.blood` fixes this behavior.
- `md` does not know Obsidian syntax: wikilinks, embeds, highlights, tags, callouts, comments and math. `md.Inline` events have no source span.

### `ui`

- **`v.editor` does not accept typing under `ui.app.run`.** It draws the text and takes the focus. Only `ui.Scene.edit_document` changes a `SharedDocument`, and `ui.app.run` does not give the scene to the app.
- To edit text, keep a `ui.doc.Document` in the state, draw it, and put `v.on_input` on the container. `bm.app` uses this method.
- An alternative is `ui.app.Runner`: take the window slot with `take_slot`, call `edit_document` on `slot.session.scene`, and give the slot back with `restore_slot`. No test covers this method.
- An editor pane must be mounted for the window that draws it. The first window of `ui.app.run` and `ui.Scene.open` has the number 1. A wrong number draws nothing and gives no error.
- `v.paint_rect` and `v.paint_text` draw nothing after the first child of the group. Declare children last.
- `Scene.rect_of` searches all nodes. For many blocks, read `slab.shown` in one pass.
- `v.canvas` draws a maximum of 256 strokes and 128 triangles. Use `v.tris` for a large Mermaid scene.
- `math.tex` contains no font. The current layout uses `FallbackMetrics`. For exact glyphs, load an OpenType MATH font and call `typeset_font`.
