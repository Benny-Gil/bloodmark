# Bloodmark

Fast native macOS Markdown and Mermaid editor written in Blood, with Obsidian and GitHub Flavored Markdown support.

## Features

- **Editor and live preview:** Edit, Split and Preview modes, with undo and redo, a text clipboard, and word and character counts.
- **GitHub Flavored Markdown:** tables, task lists, strikethrough, alerts, autolinks and fenced code. A click on a checkbox in the preview changes the note.
- **Obsidian syntax:** `[[wikilinks]]`, `![[embeds]]`, `==highlights==`, `#tags`, `%%comments%%`, properties and foldable callouts.
- **Diagrams, math and code:** Mermaid diagrams, LaTeX formulas and code colors for 12 language groups. A block with an error shows a message.
- **Vault:** a folder tree, a quick switcher and new notes. Bloodmark reads `.md` and `.markdown` files and respects `.gitignore`.
- **Safe files:** atomic saves, reload after an external edit, and a warning before a save can replace the text of another program.
- **Themes:** dark and light.

An image shows as a card with its name. Bloodmark does not draw the picture yet.

## Build and run

You need Blood 0.0.23, Clang 16 or later, and macOS 15 or later on Apple Silicon.

```sh
blood build bm.app.main -o bloodmark && ./bloodmark [path]
```

`path` is a vault folder or one note. Without a path, Bloodmark opens `samples`.

| Flag | Meaning |
|---|---|
| `--mode edit\|split\|preview` | The first view. The default is `split` |
| `--theme dark\|light` | The first theme. The default is `dark` |
| `--headless-render <png> --frames <n>` | Draws `n` frames without a window and saves a PNG file |

```sh
./bloodmark samples --mode preview --theme light --headless-render preview.png --frames 5
```

## Keyboard shortcuts

| Keys | Action |
|---|---|
| Command 1, 2, 3 | Edit, Split or Preview mode |
| Command E | Next mode |
| Command B | Show or hide the sidebar |
| Command O | Quick switcher. Use Up, Down, Enter and Escape in the list |
| Command N | New note. Enter creates it, and Escape cancels |
| Command S | Save |
| Command Z, Shift Command Z | Undo, redo |
| Command X, C, V, A | Cut, copy, paste, select all |

## Development

```sh
blood check
blood lint
blood test
```

[ARCHITECTURE.md](ARCHITECTURE.md) describes the packages, their contracts and the known problems of Blood v0.0.23.
