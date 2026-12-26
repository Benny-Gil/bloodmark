---
title: Architecture
tags:
  - bloodmark
  - design
---

# Architecture

This note is the target of the links in [[welcome]].

## Packages

| Package | Job |
|---|---|
| `bm.doc` | Parses Markdown |
| `bm.diagram` | Lays out Mermaid, code and math |
| `bm.vault` | Finds, loads and saves notes |
| `bm.app` | Draws the window |

```mermaid
flowchart TD
    app[bm.app] --> doc[bm.doc]
    app --> diagram[bm.diagram]
    app --> vault[bm.vault]
```

> [!IMPORTANT]
> Only `bm.app` uses the window. #design

Go back to [[welcome#Tasks|the tasks]].
