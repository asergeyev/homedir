#!/usr/bin/env bash
# PreToolUse(Bash) — warn-only tool-choice nudge for Go identifier searches done with rg/grep.
# Never blocks: exits 0 without a permissionDecision, so the normal permission
# flow still decides the call, and the guidance reaches the model as context.
# Downgraded from deny to warn 2026-08-05 (see use-gopls-lsp in the memory vault).
# 2026-10-12: judged per simple command, not over the whole string. A search that only
# filters piped output (`make test | rg FAIL`) is skipped, and the Go scope must be on
# the search itself, not on some other part of the command. It used to fire on ~45% of
# Bash calls.
# 2026-12-02: a cheap regex pre-filter, then Python parses the search's arguments: Go
# scope must come from a type, glob, include or path (a `!*.go` exclusion no longer
# counts), and the pattern must look like a Go identifier (a mixedCaps hump as in
# newClient or NewClient, or a func/type declaration). Text, quoted string literals,
# single capitalised words, snake_case and ALL-CAPS stay quiet.
set -uo pipefail

payload=$(cat)
cmd=$(printf '%s' "$payload" | jq -r '.tool_input.command // ""')

search_re='(^|[[:space:](])(rg|grep)([[:space:]]|$)'
printf '%s' "$cmd" | grep -Eq "$search_re" || exit 0

# One simple command per line, "P " when fed by a pipe, else "S ". Separators and comments
# inside quotes are left alone; newlines inside quotes become spaces.
segments=$(printf '%s' "$cmd" | awk '
  BEGIN { RS = "\001"; kind = "S"; seg = ""; q = "" }
  function flush(next_kind) {
    if (seg ~ /[^[:space:]]/) print kind " " seg
    seg = ""; kind = next_kind
  }
  {
    n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1); d = substr($0, i + 1, 1)
      if (q == "'\''") { if (c == "'\''") q = ""; seg = seg (c == "\n" ? " " : c); continue }
      if (q == "\"") {
        if (c == "\\") { seg = seg c d; i++; continue }
        if (c == "\"") q = ""
        seg = seg (c == "\n" ? " " : c); continue
      }
      if (c == "\\") { seg = seg c d; i++; continue }
      if (c == "'\''" || c == "\"") { q = c; seg = seg c; continue }
      if (c == "#" && (seg !~ /[^[:space:]]/ || substr(seg, length(seg), 1) ~ /[[:space:]]/)) {
        while (i <= n && substr($0, i, 1) != "\n") i++
        flush("S"); continue
      }
      if (c == "|" && d == "|") { flush("S"); i++; continue }
      if (c == "&" && d == "&") { flush("S"); i++; continue }
      if (c == "|") { flush("P"); continue }
      if (c == ";" || c == "\n") { flush("S"); continue }
      seg = seg c
    }
    flush("S")
  }')

# Exit 0 when the search is Go-scoped and its pattern looks like a Go identifier, else 1.
# argv: the search command, then the previous command (an xargs file list's source).
read -r -d '' judge <<'PY'
import re, shlex, sys

seg, prev = sys.argv[1], sys.argv[2]
# Start at the search tool itself, past do/then/if, assignments, `$(`, xargs and the like.
m = re.search(r"(?:^|[\s(`])((?:[^\s'\"]*/)?(?:rg|grep))(?=\s|$)", seg)
if not m:
    sys.exit(1)
head = seg[:m.start(1)]
try:
    words = shlex.split(seg[m.start(1):])
except ValueError:
    sys.exit(0)  # unparsable: keep the old behaviour and nudge
if head.count("(") > head.count(")") or head.count("`") % 2:
    words[-1] = words[-1].rstrip(")`")  # the close of a $( ... ) or `...` around the search
if "--files" in words:
    sys.exit(1)  # lists files, searches no pattern
tool = words[0].rsplit("/", 1)[-1]
short_val = set("efgtTmABCrjMEd") if tool == "rg" else set("efmABCdD")
long_val = {"--regexp", "--file", "--glob", "--iglob", "--type", "--type-not", "--max-count",
            "--after-context", "--before-context", "--context", "--replace", "--threads",
            "--max-columns", "--encoding", "--max-depth", "--max-filesize", "--sort", "--sortr",
            "--type-add", "--type-clear", "--colors", "--context-separator", "--path-separator",
            "--pre", "--pre-glob", "--ignore-file", "--engine", "--include", "--exclude",
            "--exclude-dir"}
patterns, types, globs, paths = [], [], [], []
i, rest = 1, False
while i < len(words):
    w = words[i]
    i += 1
    if rest or w == "-" or not w.startswith("-"):
        paths.append(w)
        continue
    if w == "--":
        rest = True
        continue
    if w.startswith("--"):
        name, eq, val = w.partition("=")
        if name in long_val:
            if not eq and i < len(words):
                val = words[i]
                i += 1
            if name == "--regexp":
                patterns.append(val)
            elif name in ("--type",):
                types.append(val)
            elif name in ("--glob", "--iglob", "--include"):
                globs.append(val)
        continue
    flags = w[1:]
    for j, ch in enumerate(flags):
        if ch in short_val:
            val = flags[j + 1:]
            if not val and i < len(words):
                val = words[i]
                i += 1
            if ch == "e":
                patterns.append(val)
            elif ch == "t":
                types.append(val)
            elif ch == "g":
                globs.append(val)
            break
if not patterns and paths:
    patterns.append(paths.pop(0))

decl = re.compile(r"(^|[\^(|\\b\s])(func|type)\s")
go = ("go" in types
      or any(not g.startswith("!") and g.endswith(".go") for g in globs)
      or any(re.search(r"\.go$", p) for p in paths)
      or re.search(r"\.go\b|--go\b|(-t|--type)[ =]?go\b", prev) is not None
      or any(decl.search(p) for p in patterns))
if not go:
    sys.exit(1)
for p in patterns:
    if decl.search(p):
        sys.exit(0)
    if '"' in p:
        continue  # a quoted string literal: text
    for alt in p.split("|"):
        if re.search(r"[A-Za-z][ \t]+[A-Za-z]", alt):
            continue  # a phrase: text, not an identifier
        alt = re.sub(r"\\.", " ", alt)  # \b, \( and \. only separate tokens
        for tok in re.findall(r"[A-Za-z_][A-Za-z0-9_]*", alt):
            if "_" not in tok and re.search(r"[a-z][A-Z]", tok):
                sys.exit(0)
sys.exit(1)
PY

go_re='\.go([^A-Za-z0-9_]|$)|--go([^A-Za-z0-9_-]|$)|(-t|--type)[ =]?go([^A-Za-z0-9_]|$)|(func|type)[[:space:]]+[A-Za-z_]'
fire=0
prev=""
while IFS= read -r line; do
  kind=${line%% *}
  seg=${line#* }
  read -r first _ <<<"$seg"
  scope=$seg
  from=""
  if [ "$kind" = P ]; then
    case "$first" in
      rg | grep) prev=$seg; continue ;; # filters piped output, searches no files
      xargs) scope="$prev $seg"; from=$prev ;; # file list comes from the previous command
    esac
  fi
  if printf '%s' "$seg" | grep -Eq "$search_re" && printf '%s' "$scope" | grep -Eq "$go_re" \
    && python3 -I -c "$judge" "$seg" "$from" </dev/null; then
    fire=1
    break
  fi
  prev=$seg
done <<<"$segments"
[ "$fire" -eq 1 ] || exit 0

nudge='Go identifier search with rg/grep (warn only; it is running). For identifier lookups gopls is better: go_symbol_references (every reference, before changing a definition), go_search (a symbol by approximate name), go_package_api (a package API). rg stays right for text, unknown names, a broken build or files outside the build. See use-gopls-lsp in the memory vault.'

jq -n --arg ctx "$nudge" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    additionalContext: $ctx
  }
}'
exit 0
