#!/bin/zsh
# The git pathspecs of what goes into the DMG (sourced, not run).
# Side effects: none
# Callers: scripts/release/pending.sh.
# A commit that touches these paths is a product change (docs/internal/Releasing.md, "Khi nào phát
# beta"): the app and input method sources and resources, the packages' sources, project.yml and
# scripts/build/; tests and CLAUDE.md files are excluded.
#
#   product_paths   array of pathspecs, for `git log … -- $product_paths` and `git diff … -- $product_paths`

product_paths=(
  'Apps' ':(exclude,glob)Apps/*/Tests/**' ':(exclude,glob)Apps/**/CLAUDE.md'
  ':(glob)Packages/*/Sources/**' ':(glob)Packages/*/Package.swift'
  'project.yml' 'scripts/build'
)
