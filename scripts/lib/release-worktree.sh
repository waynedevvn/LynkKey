#!/bin/zsh
# The persistent git worktree that scripts/dev/install-app.sh builds Release in (sourced, not run;
# needs scripts/lib/log.sh sourced first).
# Side effects: as scripts/dev/install-app.sh, which sources it
#
#   lynkkey_worktree_prepare REPO WORKTREE COMMIT
#       Puts WORKTREE on COMMIT, detached: `main` is checked out in the main tree, so the
#       worktree never holds a branch. A missing directory is created (stale worktree records
#       pruned first, `**/.claude/worktrees/` added to the repo's info/exclude once, and the
#       ignored Config/Local.xcconfig, the per-developer signing team, copied in). An existing one
#       is moved to COMMIT, unless tracked files in it have uncommitted changes: then it
#       stops with status 1 naming the path and touches nothing. Nothing here deletes it.

lynkkey_worktree_prepare() { # repo worktree commit
  local repo=$1 wt=$2 commit=$3 sha
  sha=$(git -C "$repo" rev-parse --verify --quiet "$commit^{commit}") \
    || { log_error "Không thấy commit $commit trong repo."; return 1; }
  if [[ ! -e $wt ]]; then
    git -C "$repo" worktree prune
    mkdir -p "${wt:h}"
    local out
    out=$(git -C "$repo" worktree add --detach "$wt" "$sha" 2>&1) \
      || { log_error "Không tạo được worktree $wt."; log_hint "${(@f)out}"; return 1; }
    _lynkkey_worktree_exclude "$repo"
  elif [[ ! -e $wt/.git ]]; then
    log_error "$wt có sẵn nhưng không phải worktree của git."
    log_hint "Xoá thư mục đó rồi chạy lại: script tạo lại worktree."
    return 1
  elif [[ -n $(git -C "$wt" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
    log_error "Worktree $wt có thay đổi chưa commit: script không xoá hay đặt lại chúng."
    log_hint "Commit hoặc bỏ thay đổi trong $wt rồi chạy lại."
    return 1
  else
    git -C "$wt" checkout --quiet --detach "$sha" \
      || { log_error "Không chuyển được $wt sang $commit."; return 1; }
  fi
  if [[ -f $repo/Config/Local.xcconfig ]]; then
    mkdir -p "$wt/Config"
    cp "$repo/Config/Local.xcconfig" "$wt/Config/Local.xcconfig"
  fi
  return 0
}

# Git reads info/exclude from the common directory, so one line covers every worktree.
_lynkkey_worktree_exclude() { # repo
  local common file
  common=$(git -C "$1" rev-parse --path-format=absolute --git-common-dir) || return 0
  file=$common/info/exclude
  mkdir -p "${file:h}"
  grep -Eq '^[^#].*\.claude/worktrees' "$file" 2>/dev/null && return 0
  print -r -- '**/.claude/worktrees/' >> "$file"
}
