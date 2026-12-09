#!/usr/bin/env bash
# Usage: slop-check.sh [base-ref]
# Checks added lines (committed, staged, unstaged, untracked) for comments,
# suppressions, skipped tests, debug output, TODOs, any, and one-caller symbols.
# Skips Rust trait impl methods and `// SAFETY:` comments with their following comment lines.
# Exits 1 when it finds something, 0 when clean, 2 on error.
set -uo pipefail

top=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "slop-check: not a git repository" >&2; exit 2; }
cd "$top" || exit 2

base=${1:-}
if [ -z "$base" ]; then
  for ref in origin/HEAD origin/main main origin/master master; do
    if git rev-parse -q --verify "$ref^{commit}" >/dev/null; then
      base=$(git merge-base HEAD "$ref") && break
    fi
  done
fi
base=${base:-HEAD}
git rev-parse -q --verify "$base^{commit}" >/dev/null || { echo "slop-check: unknown base '$base'" >&2; exit 2; }

limit=${SLOP_CHECK_LIMIT:-50}

import_scan='
  BEGIN {
    js_import = "^[ \t]*import([ \t{*\"\047]|$)"
    rust_use = "^[ \t]*(pub(\\([^)]*\\))?[ \t]+)?use[ \t]"
    js_export = "^[ \t]*export[ \t]*(type[ \t]+)?"
    from = "[ \t]*from[ \t]*[\"\047]"
  }
  function in_import(f, l,    line, braces, n, start, depth, reexport, k) {
    if (!(f in import_scanned)) {
      import_scanned[f] = 1
      while ((getline line < f) > 0) {
        n++
        if (start && depth == 0) {
          if (line ~ /^[ \t]*(\/\/.*)?$/) continue
          if (line !~ ("^" from)) start = 0
        }
        braces = line
        gsub(/"[^"]*"|\047[^\047]*\047|\/\/.*/, "", braces)
        if (!start) {
          if (braces !~ /\{/ ||
              !(line ~ js_import || line ~ rust_use || line ~ (js_export "\\{"))) continue
          start = n
          depth = 0
          reexport = line ~ js_export
        }
        depth += gsub(/\{/, "", braces) - gsub(/\}/, "", braces)
        if (depth > 0 || (reexport && line !~ ("(^|\\})" from))) continue
        for (k = start; k <= n; k++) import_member[f, k] = 1
        start = 0
      }
      close(f)
    }
    return (f, l) in import_member
  }
'

findings=$({
  git -c core.quotePath=false diff -U0 --no-color --no-ext-diff "$base" -- || exit 2
  git ls-files -z --others --exclude-standard | while IFS= read -r -d '' f; do
    [ -f "$f" ] || continue
    git -c core.quotePath=false diff -U0 --no-color --no-ext-diff --no-index /dev/null "$f" || [ "$?" -eq 1 ] || exit 2
  done
} | awk '
  /^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); sub(/\t$/, "", f); next }
  /^@@/ { match($0, /\+[0-9]+/); n = substr($0, RSTART + 1, RLENGTH - 1); next }
  /^\+/ { print f "\t" n "\t" substr($0, 2); n++ }
' | awk -F'\t' "$import_scan"'
  function rust_trait_impl(f, l,    line, n, depth, start, opened, code) {
    if (!(f in impl_scanned)) {
      impl_scanned[f] = 1
      start = -1
      while ((getline line < f) > 0) {
        n++
        code = line
        gsub(/"([^"\\]|\\.)*"|\047([^\047\\]|\\.)\047|\/\/.*/, "", code)
        if (start < 0 && code ~ /^[ \t]*(unsafe[ \t]+)?impl([ \t<]).*[ \t]for[ \t]/) { start = depth; opened = 0 }
        else if (start >= 0) trait_fn[f, n] = 1
        depth += gsub(/\{/, "", code)
        if (start >= 0 && depth > start) opened = 1
        depth -= gsub(/\}/, "", code)
        if (start >= 0 && opened && depth <= start) start = -1
      }
      close(f)
    }
    return (f, l) in trait_fn
  }

  function rust_test(f, l,    line, n, test_attr, is_test, in_attr) {
    if (!(f in scanned)) {
      scanned[f] = 1
      test_attr = "^[ \t]*#\\[([[:alnum:]_]+::)*([[:alnum:]_]*_)?(test|test_case|rstest)([^[:alnum:]_]|$)"
      while ((getline line < f) > 0) {
        n++
        while (in_attr || line ~ /^[ \t]*#\[/) {
          if (line ~ test_attr) is_test = 1
          in_attr = !sub(/^[^]]*\][ \t]*/, "", line)
          if (in_attr) break
        }
        if (in_attr || line ~ /^[ \t]*(\/\/|$)/) continue
        if (is_test) test_fn[f, n] = 1
        is_test = 0
      }
      close(f)
    }
    return (f, l) in test_fn
  }

  {
    f = $1; l = $2; t = substr($0, length($1) + length($2) + 3)
    if (f ~ /(\.md|\.mdx|\.txt|\.lock|\.snap|\.svg|-lock\.json|-lock\.yaml|\.sum)$/) next
    e = f; sub(/.*\//, "", e); e = (e ~ /\./) ? tolower(substr(e, match(e, /\.[^.]*$/) + 1)) : ""
    cstyle = e ~ /^(js|jsx|ts|tsx|mjs|cjs|mts|cts|go|rs|java|kt|kts|swift|c|h|cc|cpp|hpp|cs|scala|dart|php|css|scss|less|vue|svelte|astro|zig|proto)$/
    hstyle = e ~ /^(py|sh|bash|zsh|fish|rb|yml|yaml|toml|r|pl|ex|exs|tf|nix|ini|conf)$/ || f ~ /(^|\/)(Dockerfile|Makefile|Justfile)$/

    cat = ""
    if (t ~ /@ts-(ignore|expect-error|nocheck)|eslint-disable|biome-ignore|oxlint-disable|# *type: *ignore|# *noqa|# *pyright: *ignore|\/\/ *nolint|#\[allow\(|@SuppressWarnings|istanbul ignore|c8 ignore/)
      cat = "suppression"
    else if (t ~ /(describe|it|test|context)\.(skip|only|todo)\(|(^|[^A-Za-z0-9_.])x(it|describe|test)\(|@pytest\.mark\.(skip|xfail)|t\.Skip\(|#\[ignore\]|@Disabled/)
      cat = "skipped-test"
    else if (t ~ /console\.(log|debug|trace)\(|(^|[^A-Za-z0-9_])debugger *;?[ \t]*$|dbg!\(|breakpoint\(\)/)
      cat = "debug"
    else if (t ~ /(TODO|FIXME|XXX|HACK)([^A-Za-z]|$)/)
      cat = "todo"
    else if (e ~ /^(ts|tsx|mts|cts|vue|svelte)$/ && t ~ /(: *any|as any|<any>|any\[\])([^A-Za-z0-9_]|$)/)
      cat = "any"
    else if (cstyle && t ~ /^[ \t]*(\/\*\*|\/\/\/)/)
      cat = "doc-comment"
    else if ((cstyle && (t ~ /^[ \t]*(\/\/|\/\*|\*\/|\*( |$))/ || t ~ /[;{}),][ \t]+\/\/ /)) || (hstyle && t ~ /^[ \t]*#/ && !(l == 1 && t ~ /^#!/)) || (e == "sql" && t ~ /^[ \t]*--/) || t ~ /^[ \t]*<!--/)
      cat = "comment"
    if (cat == "comment" && (t ~ /^[ \t]*\/\/[ \t]*SAFETY:/ || ((f in safety) && safety[f] == l - 1 && t ~ /^[ \t]*\/\//))) {
      safety[f] = l
      cat = ""
    }

    decl = t
    if (cat != "") {
      sub(/^[ \t]+/, "", t)
      if (length(t) > 120) t = substr(t, 1, 117) "..."
      print f "\t" l "\t" cat "\t" t
    }

    if (e ~ /^(js|jsx|ts|tsx|mjs|cjs|mts|cts)$/) {
      if (decl ~ /^[ \t]*export[ \t]+default([^A-Za-z0-9_$]|$)/) next
      sub(/^(export[ \t]+|declare[ \t]+|abstract[ \t]+)+/, "", decl)
      sub(/^const[ \t]+enum[ \t]+/, "enum ", decl)
      if (decl ~ /^[ \t]*class[ \t]+extends[ \t]/) next
      if (decl ~ /^[ \t]*type[ \t]/ &&
          decl !~ /^[ \t]*type[ \t]+[A-Za-z_$][A-Za-z0-9_$]*[ \t]*[=<]/) next
      if (!sub(/^(const|let)[ \t]+/, "", decl) &&
          !sub(/^[ \t]*((async[ \t]+)?function[ \t*]+|(type|interface|class|enum)[ \t]+)/, "", decl)) next
    } else if (e == "rs") {
      sub(/^[ \t]*(#\[[^]]*\][ \t]*)*/, "", decl)
      sub(/^pub(\([^)]*\))?[ \t]+/, "", decl)
      sub(/^((async|const|unsafe)[ \t]+|extern([ \t]+"[^"]+")?[ \t]+)+/, "", decl)
      if (decl ~ /^fn[ \t]+(r#)?main([^A-Za-z0-9_]|$)/ ||
          (decl ~ /^fn[ \t]/ && (rust_test(f, l) || rust_trait_impl(f, l)))) next
      if (!sub(/^(fn|struct|enum|trait|type)[ \t]+(r#)?/, "", decl)) next
    } else next
    if (match(decl, /^[A-Za-z_$][A-Za-z0-9_$]*/) && !in_import(f, l))
      print f "\t" l "\tone-caller\t" substr(decl, 1, RLENGTH)
  }
') || exit 2

names=$(printf '%s\n' "$findings" | awk -F'\t' '$3 == "one-caller" { print $4 }' | sort -u) || exit 2
{
  printf '%s\n\n' "$findings"
  if [ -n "$names" ]; then
    git -c core.quotePath=false grep -H -I -n -w -F --untracked --exclude-standard \
      --no-color --no-heading --no-break -f <(printf '%s\n' "$names") || [ "$?" -eq 1 ]
  fi
} | awk -F'\t' -v limit="$limit" "$import_scan"'
  !searching && NF {
    finding[++n] = $0
    if ($3 == "one-caller") {
      symbols[$4] = 1
      own[$1 ":" $2, $4] = 0
    }
    next
  }
  !searching { searching = 1; next }
  match($0, /:[0-9]+:/) {
    f = substr($0, 1, RSTART - 1)
    l = substr($0, RSTART + 1, RLENGTH - 2)
    location = f ":" l
    line = substr($0, RSTART + RLENGTH)
    if (line ~ js_import || line ~ rust_use || line ~ ("^[ \t]*\\}" from) ||
        line ~ (js_export "(\\{[^}]*\\}|\\*[^;]*)" from)) next
    if (in_import(f, l)) next
    count = split(line, tokens, /[^A-Za-z0-9_$]+/)
    for (j = 1; j <= count; j++) {
      name = tokens[j]
      if (!(name in symbols)) continue
      uses[name]++
      if ((location, name) in own) own[location, name]++
    }
  }
  function report(f, l, cat, t) {
    c++
    if (c <= limit) printf "%s:%s: %s: %s\n", f, l, cat, t
  }
  END {
    for (i = 1; i <= n; i++) {
      split(finding[i], fields, "\t")
      f = fields[1]; l = fields[2]; cat = fields[3]
      t = substr(finding[i], length(f) + length(l) + length(cat) + 4)
      if (cat == "one-caller") {
        count = uses[t] - own[f ":" l, t]
        if (count > 1) continue
        t = t " (" count (count == 1 ? " use)" : " uses)")
      }
      report(f, l, cat, t)
    }
    if (c > limit) printf "... %d more (set SLOP_CHECK_LIMIT to see them)\n", c - limit
    if (c > 0) { printf "slop-check: %d finding(s)\n", c; exit 1 }
    print "slop-check: clean"
  }
'
status=("${PIPESTATUS[@]}")
[ "${status[0]}" -eq 0 ] || exit 2
exit "${status[1]}"
