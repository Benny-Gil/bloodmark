<p align="center">
  <img src="docs/logo.png" width="128" height="128" alt="Bloodmark logo" />
</p>

# Bloodmark

A native macOS editor with a live preview for Obsidian and GitHub Flavored Markdown notes, written in [Blood](https://github.com/anomalyco/blood) and drawn with Metal.

![Bloodmark Demo](docs/demo.gif)

> [!WARNING]
> Bloodmark is pre-alpha software, and it uses a pre-alpha language. Keep a backup of your notes.

## Features

- **Editor and live preview:** Edit, Split and Preview modes. The preview changes with each keystroke. In Split mode, a scroll of one pane moves the other pane to the same place. The editor has undo, redo, a text clipboard, and word and character counts.
- **Find in the note:** <kbd>⌘F</kbd> marks all matches and shows a match counter. The search ignores case until you turn on `Aa`.
- **File actions in the sidebar:** a right click on a note or a folder can rename it, move it to the Trash or show it in Finder. A rename also updates the wikilinks and embeds that point to the item.
- **Outline:** <kbd>⇧⌘L</kbd> shows the headings of the note. A click goes to the heading, and the panel marks the current section.
- **Settings that stay:** Bloodmark remembers the theme, the mode, the sizes, the sidebar, the outline, the split and the last note.
- **GitHub Flavored Markdown:** tables, task lists, strikethrough, alerts, autolinks and fenced code. A click on a checkbox in the preview changes the note.
- **Obsidian syntax:** `[[wikilinks]]`, `![[embeds]]`, `==highlights==`, `#tags`, `%%comments%%`, YAML properties and foldable callouts.
- **Diagrams, math and code:** Mermaid diagrams, LaTeX formulas in STIX Two Math, and code colors for 12 language groups. A block with an error shows a message.
- **Vault and quick switcher:** a folder tree, a fuzzy note search and new notes. Bloodmark reads `.md` and `.markdown` files and respects `.gitignore`.
- **Safe files:** atomic saves and live reload after an external edit. Bloodmark shows a warning before a save can replace the text of another program.
- **Themes:** dark and light.
- **Finder:** open a note or a folder with **Open With → Bloodmark**, a drop on the app icon, or `open -a Bloodmark <path>`. A selection of many files opens the last one.
- **macOS Quick Look:** press `Space` on `.md` or `.markdown` files in Finder, Spotlight or Desktop to preview GFM, Obsidian syntax, callouts, properties, syntax highlighting, math and Mermaid diagrams as inline SVG (no network requests).

## Requirements

- macOS 15 or later on Apple Silicon
- Xcode Command Line Tools 16.3 or later (`xcode-select --install`)
- [Blood 0.0.23](https://github.com/anomalyco/blood/releases/tag/v0.0.23)

## Build and run

```sh
git clone https://github.com/Benny-Gil/bloodmark.git
cd bloodmark
blood build bm.app.main -o bloodmark && ./bloodmark samples
```

The general form is `./bloodmark [path] [flags]`. `path` is a vault folder or one note. Without a path, Bloodmark opens the last vault and note, or `samples` when there is none.

| Flag | Meaning |
|---|---|
| `--mode edit\|split\|preview` | The first view. The default is the last mode, or `split` |
| `--theme dark\|light` | The first theme. The default is the last theme, or `dark` |
| `--outline show\|hide` | Shows or hides the outline |
| `--find <text>` | Opens Find with this text |
| `--headless-render <png> --frames <n>` | Draws a maximum of `n` frames without a window and saves the last one as a PNG file. It does not read or write the settings |

Bloodmark keeps its settings in `~/Library/Application Support/Bloodmark/prefs.txt`. A flag wins over a saved setting for that launch. Delete the file to go back to the defaults.

```sh
./bloodmark samples --mode preview --theme light --headless-render preview.png --frames 5
```

### macOS app bundle and Quick Look

To package the compiled binary, icon, and sandboxed `BloodmarkQuickLook.appex` preview extension into `Bloodmark.app` (installed to `~/Applications/Bloodmark.app` by default):

```sh
./scripts/bundle-macos.sh
open -a Bloodmark
```

The script compiles `bm.quicklook` as a static library, links it directly into `Contents/PlugIns/BloodmarkQuickLook.appex` with `swiftc`, signs inside-out (extension with App Sandbox entitlements, then app bundle), verifies the signature, and registers the bundle with LaunchServices and PlugInKit.

To enable previews in Finder, Spotlight and Desktop, turn on **Bloodmark Quick Look** under **System Settings → General → Login Items & Extensions → Quick Look**. If another Markdown Quick Look extension is installed, disable the other one or keep Bloodmark selected there.

| Option / env | Meaning |
|---|---|
| `--build` | Compile `bloodmark` (`blood build bm.app.main`) before bundling |
| `--binary <path>` / `BLOODMARK_BIN` | Package an existing `bloodmark` binary |
| `--output <path>` / `BLOODMARK_APP` | Choose a different `.app` destination |
| `--no-quicklook` | Skip building and embedding `BloodmarkQuickLook.appex` |
| `CODESIGN_IDENTITY` | Signing identity (defaults to `-` for local ad-hoc signing; non-ad-hoc identities enable hardened runtime) |

Without `CODESIGN_IDENTITY`, the script produces a locally ad-hoc-signed bundle (no Developer ID signature or notarization), which is intended for local use on your own Mac.

## Keyboard shortcuts

| Keys | Action |
|---|---|
| <kbd>⌘1</kbd> <kbd>⌘2</kbd> <kbd>⌘3</kbd> | Edit, Split or Preview mode |
| <kbd>⌘E</kbd> | Next mode |
| <kbd>⌘B</kbd> | Show or hide the sidebar |
| <kbd>⇧⌘L</kbd> | Show or hide the outline |
| <kbd>⌘O</kbd> | Quick switcher. Use <kbd>↑</kbd>, <kbd>↓</kbd>, <kbd>Return</kbd> and <kbd>Esc</kbd> in the list |
| <kbd>⌘N</kbd> | New note. <kbd>Return</kbd> creates it, and <kbd>Esc</kbd> cancels |
| <kbd>⌘S</kbd> | Save |
| <kbd>⌘F</kbd> | Find in the note. A selection on one line becomes the search text. In Preview mode, the window changes to Split mode |
| <kbd>⌘G</kbd> <kbd>⇧⌘G</kbd> | Next or previous match. In the Find field, <kbd>Return</kbd> and <kbd>⇧Return</kbd> do the same |
| <kbd>Esc</kbd> | Close Find and go back to the editor at the match |
| <kbd>⌘Z</kbd> <kbd>⇧⌘Z</kbd> | Undo, redo |
| <kbd>⌘X</kbd> <kbd>⌘C</kbd> <kbd>⌘V</kbd> <kbd>⌘A</kbd> | Cut, copy, paste, select all |

## Architecture

Bloodmark is a Blood workspace with five packages. The first three do not depend on each other.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/diagram/stack-dark.png">
  <img alt="Bloodmark architecture: macOS Finder opens notes in bm.app (Metal UI and AppKit shim) or previews them through the Swift Quick Look extension linked to bm.quicklook. Both share bm.doc (Markdown and Obsidian parsing) and bm.diagram (Mermaid, syntax highlighting, and LaTeX math). bm.app reads and writes vault notes via bm.vault and stores preferences in prefs.txt." src="docs/diagram/stack.png">
</picture>

The diagram source is [docs/diagram/stack.html](docs/diagram/stack.html) (generated from [docs/diagram/stack.sd](docs/diagram/stack.sd)).

| Package | Job |
|---|---|
| [`bm.doc`](doc/) | Parses Markdown into a document model. It has no host access |
| [`bm.diagram`](diagram/) | Lays out Mermaid, code and math as plain geometry and SVG. It has no host access |
| [`bm.vault`](vault/) | Scans, searches, loads, saves and polls notes |
| [`bm.quicklook`](quicklook/) | Exports self-contained HTML5 + inline SVG for the macOS Quick Look extension (`macos/BloodmarkQuickLook/`) |
| [`bm.app`](app/) | Draws the window and owns the state |

[ARCHITECTURE.md](ARCHITECTURE.md) describes the contracts of the packages and the known problems of Blood 0.0.23.

Run these commands before you send a change:

```sh
blood check
blood lint
blood test
```

## Status and known limits

- **Images:** an image shows as a card with its name. Bloodmark does not draw the picture.
- **Section embeds of the same note:** `![[#Heading]]` shows a card that says that a note cannot be inside itself. `![[note#Heading]]` works for a different note.
- **Embedded notes:** a checkbox in an embedded note shows its state, but it does not react to a click.
- **Platform:** Bloodmark supports macOS on Apple Silicon only. There is no signed app or installer.
- **Language:** a new Blood version can break the build, because Blood has no compatibility promise before 1.0. `workspace.blood` pins version 0.0.23.

## Contributing

Bug reports, documentation fixes, feature proposals, and pull requests (including cross-platform work such as Linux support) are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, the verification gate, and the pull request format.

## License

Bloodmark has the [MIT License](LICENSE).
