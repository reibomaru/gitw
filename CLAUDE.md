# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

`gw` is a Git Worktree Manager implemented as a single zsh script (`gw.zsh`). It simplifies git worktree operations using a `repo@branch` naming convention — worktrees are created as sibling directories to the base repo, named `<base-path>@<branch>`.

## Architecture

The entire tool lives in `gw.zsh`, structured as:
- **Helper functions** (`_gw_*`): Internal utilities for path resolution, branch detection, fetching, and error handling
- **Command functions** (`gw-*`): Each subcommand is a standalone function (e.g., `gw-new`, `gw-go`, `gw-del`)
- **Main dispatcher** (`gw()`): Routes `gw <command>` to the corresponding `gw-<command>` function
- **Zsh completion** (`_gw_completion`): Tab-completion with branch names for relevant subcommands

## Key Design Patterns

- Worktree paths follow the convention: `<base-worktree-path>@<branch-name>`
- The base path is always the first entry from `git worktree list`
- `_gw_is_worktree` distinguishes linked worktrees from the base by checking if `$PWD` starts with `<base>@`
- Commands that navigate (`gw-go`, `gw-new`, `gw-get`, `gw-home`, `gw-del`) use `cd` directly since this is sourced into the shell, not run as a subprocess
- `gw-go` is the smart entry point: it tries existing worktrees first, then remote branches (`gw-get`), then creates new ones (`gw-new`); with no args it launches `fzf` for interactive selection

## Usage

The script is sourced into a zsh session (e.g., `source gw.zsh`), not executed directly. This is required because commands like `gw go` need to change the shell's working directory.
