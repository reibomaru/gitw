#!/usr/bin/env zsh
# gw - Git Worktree Manager
# Simplifies git worktree operations with repo@branch naming convention

# ─── Helpers ───────────────────────────────────────────────────────────

_gw_base_path() {
  git worktree list 2>/dev/null | head -1 | awk '{print $1}'
}

_gw_worktree_path() {
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && return 1
  echo "${base}@${1}"
}

_gw_is_worktree() {
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && return 1
  [[ "$PWD" != "$base" && "$PWD" == "${base}@"* ]]
}

_gw_current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

_gw_remote_head() {
  local ref
  ref=$(git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null)
  if [[ -n "$ref" ]]; then
    echo "${ref#refs/remotes/}"
  else
    echo "origin/main"
  fi
}

_gw_fetch() {
  git fetch --all --prune --quiet 2>/dev/null
}

_gw_worktree_branches() {
  git worktree list 2>/dev/null | awk 'NR>1 {print $3}' | tr -d '[]'
}

_gw_err() {
  echo "gw: $*" >&2
  return 1
}

# ─── Commands ──────────────────────────────────────────────────────────

gw-new() {
  local branch="" from_ref=""

  # Parse arguments
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --from)
        from_ref="$2"
        shift 2
        ;;
      *)
        if [[ -z "$branch" ]]; then
          branch="$1"
        fi
        shift
        ;;
    esac
  done

  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  # Default branch name
  [[ -z "$branch" ]] && branch="wip-${RANDOM}"

  # Default start point: remote HEAD
  if [[ -z "$from_ref" ]]; then
    _gw_fetch
    from_ref=$(_gw_remote_head)
  elif [[ "$from_ref" == "HEAD" ]]; then
    from_ref=$(git rev-parse HEAD)
  fi

  local wt_path=$(_gw_worktree_path "$branch")

  if [[ -d "$wt_path" ]]; then
    _gw_err "worktree already exists: $wt_path"
    return 1
  fi

  git worktree add -b "$branch" "$wt_path" "$from_ref" || return 1
  echo "Created worktree: $wt_path"
  cd "$wt_path"
}

gw-get() {
  local branch="$1"
  [[ -z "$branch" ]] && { _gw_err "usage: gw get <branch>"; return 1; }

  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  local wt_path=$(_gw_worktree_path "$branch")

  if [[ -d "$wt_path" ]]; then
    echo "Worktree already exists, moving to: $wt_path"
    cd "$wt_path"
    return 0
  fi

  _gw_fetch

  # Check if the remote branch exists
  if ! git rev-parse --verify "origin/${branch}" &>/dev/null; then
    _gw_err "remote branch not found: origin/${branch}"
    return 1
  fi

  git worktree add --track -b "$branch" "$wt_path" "origin/${branch}" || return 1
  echo "Checked out remote branch: $wt_path"
  cd "$wt_path"
}

gw-go() {
  local branch="$1"
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  # No argument: fzf selection
  if [[ -z "$branch" ]]; then
    if ! command -v fzf &>/dev/null; then
      _gw_err "fzf is required for interactive selection"
      return 1
    fi

    local worktrees
    worktrees=$(git worktree list 2>/dev/null | awk '{
      path = $1
      branch = $3
      gsub(/\[|\]/, "", branch)
      print branch "\t" path
    }')

    local selected
    selected=$(echo "$worktrees" | fzf --prompt="gw> " --with-nth=1 --delimiter='\t' --preview='git -C {2} log --oneline -10')
    [[ -z "$selected" ]] && return 0

    local target_path
    target_path=$(echo "$selected" | awk -F'\t' '{print $2}')
    cd "$target_path"
    return 0
  fi

  # With argument: try existing worktree first
  local wt_path=$(_gw_worktree_path "$branch")
  if [[ -d "$wt_path" ]]; then
    cd "$wt_path"
    return 0
  fi

  # Check if it's the base branch
  local base_branch
  base_branch=$(git -C "$base" rev-parse --abbrev-ref HEAD 2>/dev/null)
  if [[ "$branch" == "$base_branch" ]]; then
    cd "$base"
    return 0
  fi

  # Try to get from remote, otherwise create new
  _gw_fetch
  if git rev-parse --verify "origin/${branch}" &>/dev/null; then
    echo "Tracking remote branch: $branch"
    gw-get "$branch"
  else
    echo "Creating new branch: $branch"
    gw-new "$branch"
  fi
}

gw-home() {
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }
  cd "$base"
}

gw-del() {
  local force=""
  [[ "$1" == "-f" ]] && force="-f"

  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  if ! _gw_is_worktree; then
    _gw_err "not in a linked worktree (currently in base or not a worktree)"
    return 1
  fi

  local branch=$(_gw_current_branch)
  local wt_path="$PWD"

  # Move to base first
  cd "$base"

  # Remove worktree
  if [[ -n "$force" ]]; then
    git worktree remove --force "$wt_path" || return 1
  else
    git worktree remove "$wt_path" || return 1
  fi

  # Delete the branch
  if [[ -n "$force" ]]; then
    git branch -D "$branch" 2>/dev/null
  else
    git branch -d "$branch" 2>/dev/null
  fi

  echo "Deleted worktree and branch: $branch"
}

gw-ls() {
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }
  git worktree list
}

gw-gone() {
  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  _gw_fetch

  local gone_branches=()
  local line branch

  # Find branches whose upstream is gone
  while IFS= read -r line; do
    branch=$(echo "$line" | awk '{print $1}')
    [[ -n "$branch" ]] && gone_branches+=("$branch")
  done < <(git branch -vv 2>/dev/null | grep ': gone\]')

  if [[ ${#gone_branches[@]} -eq 0 ]]; then
    echo "No gone branches found."
    return 0
  fi

  echo "Gone branches:"
  for branch in "${gone_branches[@]}"; do
    echo "  $branch"
  done

  echo ""
  read -q "?Delete these worktrees and branches? [y/N] " || { echo; return 0; }
  echo

  for branch in "${gone_branches[@]}"; do
    local wt_path=$(_gw_worktree_path "$branch")
    if [[ -d "$wt_path" ]]; then
      # If we're in this worktree, move to base first
      if [[ "$PWD" == "$wt_path"* ]]; then
        cd "$base"
      fi
      git worktree remove "$wt_path" 2>/dev/null && echo "Removed worktree: $wt_path"
    fi
    git branch -d "$branch" 2>/dev/null && echo "Deleted branch: $branch"
  done
}

gw-link() {
  local target="$1"
  [[ -z "$target" ]] && { _gw_err "usage: gw link <path>"; return 1; }

  local base=$(_gw_base_path)
  [[ -z "$base" ]] && { _gw_err "not in a git repository"; return 1; }

  if ! _gw_is_worktree; then
    _gw_err "not in a linked worktree"
    return 1
  fi

  local src="${base}/${target}"
  local dest="${PWD}/${target}"

  if [[ ! -e "$src" ]]; then
    _gw_err "source not found: $src"
    return 1
  fi

  if [[ -e "$dest" ]]; then
    _gw_err "destination already exists: $dest"
    return 1
  fi

  # Create parent directory if needed
  local parent_dir
  parent_dir=$(dirname "$dest")
  [[ ! -d "$parent_dir" ]] && mkdir -p "$parent_dir"

  ln -s "$src" "$dest" || return 1
  echo "Linked: $dest -> $src"
}

gw-cc() {
  if [[ -n "$1" ]]; then
    gw-go "$1" || return 1
  fi
  claude
}

# ─── Main dispatcher ──────────────────────────────────────────────────

gw() {
  local cmd="$1"
  shift 2>/dev/null

  case "$cmd" in
    new)  gw-new "$@" ;;
    get)  gw-get "$@" ;;
    go)   gw-go "$@" ;;
    home) gw-home "$@" ;;
    del)  gw-del "$@" ;;
    ls)   gw-ls "$@" ;;
    gone) gw-gone "$@" ;;
    link) gw-link "$@" ;;
    cc)   gw-cc "$@" ;;
    *)
      cat <<'HELP'
gw - Git Worktree Manager

Usage: gw <command> [args]

Commands:
  new [branch] [--from REF]  Create worktree + branch (default: wip-$RANDOM from remote HEAD)
  get <branch>               Checkout remote branch as worktree
  go  [branch]               Navigate to worktree (fzf if no args, auto-create if missing)
  home                       Return to base worktree
  del [-f]                   Delete current worktree + branch
  ls                         List all worktrees
  gone                       Delete worktrees for merged (gone) branches
  link <path>                Symlink file/directory from base worktree
  cc [branch]                Launch Claude Code (optionally in a worktree)
HELP
      ;;
  esac
}

# ─── Completion ────────────────────────────────────────────────────────

_gw_completion() {
  local -a subcmds
  subcmds=(
    'new:Create worktree + branch'
    'get:Checkout remote branch as worktree'
    'go:Navigate to worktree'
    'home:Return to base worktree'
    'del:Delete current worktree + branch'
    'ls:List all worktrees'
    'gone:Delete merged branch worktrees'
    'link:Symlink from base worktree'
    'cc:Launch Claude Code'
  )

  if (( CURRENT == 2 )); then
    _describe 'command' subcmds
    return
  fi

  case "${words[2]}" in
    go|get|cc)
      local -a branches
      # Worktree branches
      local wt_branches
      wt_branches=($(_gw_worktree_branches 2>/dev/null))
      # Remote branches (strip origin/ prefix)
      local remote_branches
      remote_branches=($(git branch -r 2>/dev/null | grep -v 'HEAD' | sed 's|^ *origin/||'))
      # Merge and deduplicate
      branches=($(echo "${wt_branches[@]}" "${remote_branches[@]}" | tr ' ' '\n' | sort -u))
      _describe 'branch' branches
      ;;
    new)
      # Complete --from flag
      if [[ "${words[CURRENT-1]}" == "--from" ]]; then
        local -a refs
        refs=(HEAD $(git for-each-ref --format='%(refname:short)' refs/heads/ refs/tags/ 2>/dev/null))
        _describe 'ref' refs
      else
        _arguments '--from[Start point for new branch]:ref:'
      fi
      ;;
    del)
      _arguments '-f[Force delete]'
      ;;
    link)
      local base=$(_gw_base_path 2>/dev/null)
      if [[ -n "$base" ]]; then
        _files -W "$base"
      fi
      ;;
  esac
}

compdef _gw_completion gw
