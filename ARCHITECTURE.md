# Architecture

Bloodmark is a native macOS editor for Obsidian and GitHub Flavored Markdown notes. It is a Blood v0.0.23 workspace with four packages.

| Package | Folder | Job | Host access |
|---|---|---|---|
| `bm.doc` | `doc/` | Parses Markdown into `Doc` | none (`caps: []`) |
| `bm.diagram` | `diagram/` | Lays out Mermaid, code and math as plain geometry | none (`caps: []`) |
| `bm.vault` | `vault/` | Scans, searches, loads, saves and polls notes | `.Env`, `.Fs` |
| `bm.app` | `app/` | Draws the window and owns the state | all, through `main` |

`bm.app` depends on the other three packages. Those three do not depend on each other.

## Rules for parallel work

- Change only the files in the folder of your package.
- Keep the public signatures in this document. If you must change one, change `app/` and this document in the same commit, and tell the coordinator.
- `package.lock` and `workspace.blood` are shared. Do not add a dependency without a message to the coordinator.
- Put new tests in new `*_tests.blood` files in your folder.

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
| `bm.app` | `bm.doc`, `bm.diagram`, `bm.vault` (`allow_ffi: true`), `ui` (`allow_ffi: true`, `allow_callbacks: ["blood_ui_live_relayout_cb"]`), `ui.app` (`allow_ffi: true`) |

`package.lock` pins 19 packages to the tag `v0.0.23`, commit `f3fc22cb0beab5bef698feaf274a7d472deb61af`. The packages that you do not name directly are `abi`, `ansi`, `html`, `xml`, `ui.authority`, `ui.doc`, `ui.handoff`, `ui.render_plan` and `ui.tokens`.

## `bm.doc`

```blood
pub fn parse(src: str) -> Doc
pub fn toggle_task(src: str, byte_offset: u64) -> Option<str>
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

`toggle_task` and the frontmatter reader are complete. `parse` is a stub: it knows ATX headings and plain paragraphs only, and it makes the slugs `h0`, `h1` and so on.

## `bm.diagram`

```blood
pub enum DiagramTheme { Dark, Light }
pub enum MermaidRender { Ready(mermaid.Scene), Failed { message: str, line: u32, col: u32 } }
pub struct CodeSpan { start: u64, end: u64, tone: syntax.Tone, color: color.Rgba }
pub struct HighlightedLine { text: str, spans: Vec<CodeSpan> }
pub enum MathRender { Ready { layout: math.tex.MathBox, ink: color.Rgba }, Failed { tex: str, message: str } }

pub fn layout_mermaid(src: str, theme: DiagramTheme, max_width: f32) -> MermaidRender
pub fn highlight_code(lang: str, code: str, theme: DiagramTheme) -> Vec<HighlightedLine>
pub fn render_math(tex: str, display: bool, theme: DiagramTheme) -> MathRender
```

No function fails. Bad input gives `Failed`, and the preview shows its message.

- `mermaid.Scene` has a top-left origin with y down. Multiply by `scene.fit_scale` when you paint.
- `math.tex.MathBox` has a baseline origin with y up. Subtract y from the baseline when you paint.
- `color.Rgba` and `ui.Color` both hold linear `r`, `g`, `b`, `a` values. Copy the fields without a conversion.
- `CodeSpan` ranges are byte ranges in `HighlightedLine.text`. They cover the line without gaps.

All three functions work. The code palette is a stub with three colors.

## `bm.vault`

```blood
pub struct VaultEntry { rel: str, name: str, is_dir: bool, depth: u64 }
pub struct SwitchMatch { rel: str, name: str, score: i64 }
pub struct Vault { root: str, entries: Vec<VaultEntry>, index: Map<str, Vec<u64>> }
pub enum ChangeKind { Created, Modified, Removed }
pub struct Change { path: str, kind: ChangeKind }
pub struct PollState { .. }

pub fn scan_vault(root: str) -> Vault needs { std.sys.Fs } fails { std.sys.IoError }
pub fn quick_switch(vault: Vault, query: str, limit: u64) -> Vec<SwitchMatch>
pub fn resolve_wikilink(vault: Vault, from_rel: str, target: str) -> Option<str>
pub fn load_note(path: str) -> str needs { std.sys.Fs } fails { std.sys.IoError, std.Malformed }
pub fn save_note(path: str, content: str) needs { std.sys.Fs } fails { std.sys.IoError }
pub fn poll_changed(mut state: PollState, paths: Vec<str>) -> Vec<Change> needs { std.sys.Fs }
pub fn PollState.new() -> PollState
pub fn PollState.accept(mut state: PollState, path: str) needs { std.sys.Fs }
pub fn VaultEntry.is_note(e: VaultEntry) -> bool
```

- `scan_vault` skips hidden files and respects `.gitignore`. It lists attachments too, so an embed can find an image.
- `resolve_wikilink` takes the target without `#heading` and `|alias`. `bm.doc.LinkTarget.target` has this form.
- `load_note`, `save_note` and `poll_changed` take full paths. Join `vault.root` and `rel` with `std.path.join`.
- `poll_changed` reports nothing on the first call for a path. Add the vault folders to `paths` to find new files, and scan again when a folder is `Modified`.
- Call `state.accept(path)` after `save_note`. The next poll then does not report the write of the app.

### Why live reload polls

`pkg/watch` works on macOS: a test received an event for a new file. `bm.vault` does not use it for these reasons:

- `Watch.next_batch` needs `std.os.Libc` and `std.sys.Clock`. `bm.vault` would need an `ffi: Ffi {}` block, and every caller would need both services.
- `Watch` is linear, so the window state cannot hold it as a plain field.
- A test with `std.sys.MemFs` cannot cover it.
- It reports the root folder as the first event, and it reports paths below `/private/var` for a root below `/var`.

Polling needs only `std.sys.Fs`. The window has few open files, so a `stat` for each one is cheap.

## `bm.app`

- `app/shell.blood` holds `Shell` (the state), `Msg`, `draw` and `on`. These functions do not touch the disk, so a test can run them without a window.
- `app/main.blood` provides the host services, opens the vault from the first argument, and handles messages that need the disk.
- `app/app_tests.blood` drives the shell with `ui.Scene`, `ui.FakeShell` and `ui.Window.headless`.

The data flow is: `bm.vault.load_note`, then `Shell.show`, then `bm.doc.parse`, then `draw`. The preview calls `bm.diagram` for each code, Mermaid and math block. The stub draws one text line for each block.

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
- To edit text, keep a `ui.doc.Document` in the state, draw it, and put `v.on_input` on the container. Send a message for `.Text` and `.Key`, and call `Document.apply` in `on`. A headless test of this method passed for text and Enter. The app must draw the caret and the selection.
- An alternative is `ui.app.Runner`: take the window slot with `take_slot`, call `edit_document` on `slot.session.scene`, and give the slot back with `restore_slot`. No test covers this method.
- An editor pane must be mounted for the window that draws it. The first window of `ui.app.run` and `ui.Scene.open` has the number 1. A wrong number draws nothing and gives no error.
- `v.canvas` draws a maximum of 256 strokes and 128 triangles. Use `v.tris` for a large Mermaid scene.
- `math.tex` contains no font. The current layout uses `FallbackMetrics`. For exact glyphs, load an OpenType MATH font and call `typeset_font`.
