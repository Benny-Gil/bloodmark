# Bloodmark

Fast native macOS Markdown and Mermaid editor written in Blood, with Obsidian and GitHub flavored Markdown support.

The project is at an early stage. The window shows a vault, the source and a plain preview. It does not edit text yet.

## Build and run

You need Blood 0.0.23, Clang 16 or later, and macOS 15 or later on Apple Silicon.

```sh
blood test
blood build bm.app.main -o ./bloodmark
./bloodmark samples
```

[ARCHITECTURE.md](ARCHITECTURE.md) describes the packages, their contracts and the known problems of Blood v0.0.23.
