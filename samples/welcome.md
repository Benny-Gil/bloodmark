---
title: Welcome to Bloodmark
tags: [bloodmark, showcase]
aliases:
  - Start here
created: 2026-12-27
published: true
---

# Welcome to Bloodmark

Bloodmark edits **Obsidian** and *GitHub Flavored Markdown* notes, ***both at once***, in a ~~web~~ native window. This note uses ==every supported feature== once. #showcase #markdown/obsidian

%%This comment must not appear in the preview.%%

## Links and embeds

- A wikilink: [[architecture]]
- A wikilink with an alias: [[architecture|How it works]]
- A wikilink to a heading: [[architecture#Packages|the packages]]
- A web link: [GitHub Flavored Markdown](https://github.github.com/gfm/)

![[architecture]]

## Tasks

- [x] Open a vault
- [ ] Click this checkbox in the preview
  - [ ] A nested task

1. First
2. Second

## Table

| Feature | Syntax | Status |
|:--------|:------:|-------:|
| Highlight | `==text==` | ready |
| Tag | `#tag` | ready |
| Math | `$x$` | ready |

## Alerts and callouts

> [!NOTE]
> A GitHub alert with **bold** text.

> [!WARNING]
> Save the note before you close the window.

> [!tip]- A closed callout
> This text is hidden until you open the callout.
>
> - It can hold a list.

> [!info]+ An open callout
> You can close this callout.

> A plain quote.

## Diagrams

```mermaid
flowchart LR
    A[Markdown] --> B{Parser}
    B -->|blocks| C[Preview]
    B -->|mermaid| D[Diagram]
    D --> C
```

```mermaid
sequenceDiagram
    participant E as Editor
    participant V as Vault
    E->>V: save_note
    V-->>E: done
    Note over E,V: poll_changed finds external edits
```

## Math

Inline math: $E=mc^2$.

$$
\int_{-\infty}^{\infty} e^{-x^2}\,dx = \sqrt{\pi}
$$

## Code

```rust
fn main() {
    println!("Hello from a code block"); // highlighted
}
```

---

The end.
