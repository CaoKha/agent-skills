#!/usr/bin/env bash
# lean-mode's slop-check.sh on a throwaway repo.
. "$(dirname "$0")/lib.sh"
S=$(cd "$(dirname "$0")/.." && pwd)/skills/lean-mode/scripts/slop-check.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

git init -q -b main "$T/r"
cd "$T/r" || exit 1
printf 'export const a = 1 // old comment\nexport type BaseType = number\n' >a.ts
git add a.ts && git commit -q -m base
base=$(git rev-parse HEAD)

run "$S" "$base"
check "no change is clean" equals "$rc" 0

cat >b.ts <<'EOF'
import { a as imported } from './a'
import {
  type BaseType,
} from './a'
export { a as alias } from './a'
export * from './a'
export const b = 2
export function f<T>(value: T) { return value }
f(b)
EOF
git add b.ts && git commit -q -m clean
printf "import { b, f } from './b'\nf({\n  b,\n})\n" >uses.ts
cat >checks.rs <<'EOF'
pub use crate::somewhere::forwarded;
#[tokio::test(
    flavor = "current_thread"
)]
async fn checks_behavior() {}
EOF
printf 'export default function Page() {}\n' >page.ts
run "$S" "$base"
check "clean code is clean" equals "$rc" 0
check "skips imports and re-exports" lacks <(echo "$out") "b.ts:"
check "skips a type-only import member" lacks <(echo "$out") "one-caller: BaseType"
check "skips Rust test names and re-exports" lacks <(echo "$out") "checks.rs:"
check "skips default exports" lacks <(echo "$out") "page.ts:"
check "skips symbols with two uses" lacks <(echo "$out") "one-caller:"

cat >c.ts <<'EOF'
// explains the next line
const x: any = 1
console.log(x)
// @ts-ignore
it.skip('later', () => {})
const y = 2 // TODO: remove
/** a doc comment */
EOF
git add c.ts
printf 'def g():\n    # why\n    return 1  # noqa\n' >d.py
printf '# Notes\n<!-- not checked in markdown -->\n' >e.md
printf 'export function helperOne(n: number) { return n + 1 }\n' >helper.ts
printf 'export function helperTwo(n: number) { return n + 2 }\n' >h2.ts
cat >main.ts <<'EOF'
import { helperOne } from './helper'
import {
  helperTwo
} from './h2'
export { helperOne } from './helper'
export {
  helperTwo as forwarded,
} from './h2'
helperOne(helperTwo(1))
EOF
cat >main.rs <<'EOF'
mod a {
    pub fn rust_one() {}
    pub fn rust_after_nested() {}
    pub mod b {
        pub fn rust_nested() {}
    }
}
use a::rust_one;
use a::{
    b::{rust_nested},
    rust_after_nested
};
fn main() {
    rust_one();
    rust_nested();
    rust_after_nested();
}
EOF
printf 'export function utfPathName() {}\nutfPathName()\n' >café.ts
run "$S" "$base"
check "slop exits 1" equals "$rc" 1
check "finds a comment" has <(echo "$out") "c.ts:1: comment:"
check "finds any" has <(echo "$out") "c.ts:2: any:"
check "finds debug output" has <(echo "$out") "c.ts:3: debug:"
check "finds a suppression" has <(echo "$out") "c.ts:4: suppression:"
check "finds a skipped test" has <(echo "$out") "c.ts:5: skipped-test:"
check "finds a TODO" has <(echo "$out") "c.ts:6: todo:"
check "finds a doc comment" has <(echo "$out") "c.ts:7: doc-comment:"
check "sees untracked files" has <(echo "$out") "d.py:2: comment:"
check "finds a noqa" has <(echo "$out") "d.py:3: suppression:"
check "skips markdown" lacks <(echo "$out") "e.md"
check "skips lines already on the base" lacks <(echo "$out") "a.ts"
check "flags a symbol with one use" has <(echo "$out") "c.ts:2: one-caller: x (1 use)"
check "flags a symbol with zero uses" has <(echo "$out") "c.ts:6: one-caller: y (0 uses)"
check "skips Rust main" lacks <(echo "$out") "one-caller: main ("
check "ignores a single-line import and re-export" has <(echo "$out") "helper.ts:1: one-caller: helperOne (1 use)"
check "ignores a multi-line import without a trailing comma and re-export" has <(echo "$out") "h2.ts:1: one-caller: helperTwo (1 use)"
check "ignores a Rust use" has <(echo "$out") "main.rs:2: one-caller: rust_one (1 use)"
check "ignores a nested Rust use member" has <(echo "$out") "one-caller: rust_nested (1 use)"
check "ignores a Rust use member after a nested group" has <(echo "$out") "one-caller: rust_after_nested (1 use)"
check "flags an untracked non-ASCII path" has <(echo "$out") "café.ts:1: one-caller: utfPathName (1 use)"
check "counts the findings" has <(echo "$out") "slop-check: 17 finding(s)"

git add -- café.ts
run "$S" "$base"
check "flags a tracked non-ASCII path" has <(echo "$out") "café.ts:1: one-caller: utfPathName (1 use)"
run env SLOP_CHECK_LIMIT=2 "$S" "$base"
check "caps the listing" has <(echo "$out") "... 15 more"

run "$S" no-such-ref
check "an unknown base is an error" equals "$rc" 2

cat >impl.rs <<'EOF'
pub struct Port(u16);
impl std::str::FromStr for Port {
    type Err = ();
    fn from_str(s: &str) -> Result<Self, ()> {
        s.parse().map(Port).map_err(|_| ())
    }
}
impl Port {
    pub fn inherent_once(&self) {}
}
EOF
cat >safety.rs <<'EOF'
fn touch() {
    // SAFETY: only one thread runs here.
    // It sets the variable once.
    unsafe { std::env::set_var("A", "1") };
    // a plain comment
}
EOF
run "$S" "$base"
check "skips a method in a trait impl" lacks <(echo "$out") "one-caller: from_str"
check "flags an inherent method" has <(echo "$out") "impl.rs:9: one-caller: inherent_once (0 uses)"
check "skips a SAFETY comment" lacks <(echo "$out") "safety.rs:2: comment"
check "skips the SAFETY comment's next lines" lacks <(echo "$out") "safety.rs:3: comment"
check "flags a comment after the unsafe block" has <(echo "$out") "safety.rs:5: comment"

done_testing
