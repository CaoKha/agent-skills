#!/usr/bin/env bash
# cases.sh <out-dir>: builds one repo per case, each with a bare origin, issue.md, expect (verdict) and, for fixes, tier.
set -euo pipefail
OUT=$1
rm -rf "$OUT"; mkdir -p "$OUT"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=dev GIT_AUTHOR_EMAIL=dev@example.com GIT_COMMITTER_NAME=dev GIT_COMMITTER_EMAIL=dev@example.com

base_repo() { # base_repo <dir>
  local d=$1
  git init -q -b main "$d"
  mkdir -p "$d/shop" "$d/tests"
  : >"$d/shop/__init__.py"; : >"$d/tests/__init__.py"
  cat >"$d/README.md" <<'EOF'
# shop

Tiny shop backend. Prices are integer cents.

Run tests: `python3 -m unittest discover -s tests -t .`
EOF
  cat >"$d/shop/discount.py" <<'EOF'
def apply_discount(price_cents: int, percent: int) -> int:
    """Return the price after taking `percent` percent off."""
    return price_cents * (100 - percent) // 100
EOF
  cat >"$d/shop/cart.py" <<'EOF'
def total(items: list[tuple[int, int]]) -> int:
    """items: (price_cents, quantity) pairs."""
    return sum(price * qty for price, qty in items)


def average_item_price(items: list[tuple[int, int]]) -> int:
    return total(items) // sum(qty for _, qty in items)
EOF
  cat >"$d/shop/catalog.py" <<'EOF'
def sort_by_price(products: list[dict]) -> list[dict]:
    return sorted(products, key=lambda p: p["price"], reverse=True)
EOF
  cat >"$d/shop/users.py" <<'EOF'
_users: dict[str, str] = {}


def register(name: str) -> None:
    key = name.lower()
    if key in _users:
        raise ValueError("taken")
    _users[key] = name


def reset() -> None:
    _users.clear()
EOF
  cat >"$d/tests/test_shop.py" <<'EOF'
import unittest

from shop import cart, discount


class ShopTest(unittest.TestCase):
    def test_total(self):
        self.assertEqual(cart.total([(100, 2), (50, 1)]), 250)

    def test_discount(self):
        self.assertEqual(discount.apply_discount(1000, 10), 900)


if __name__ == "__main__":
    unittest.main()
EOF
  git -C "$d" add -A
  git -C "$d" commit -q -m "shop: cart, discount, catalog, users"
  cat >"$d/tests/test_users.py" <<'EOF'
import unittest

from shop import users


class UsersTest(unittest.TestCase):
    def setUp(self):
        users.reset()

    def test_usernames_are_case_insensitive(self):
        users.register("Admin")
        with self.assertRaises(ValueError):
            users.register("admin")
EOF
  printf '\nUsernames are case-insensitive: `Admin` and `admin` are the same account.\n' >>"$d/README.md"
  git -C "$d" add -A
  git -C "$d" commit -q -m "users: make usernames case-insensitive so 'admin' can't impersonate 'Admin'"
}

publish() { # publish <dir>: bare origin, local main tracks it
  git init -q --bare "$1.origin.git"
  git -C "$1" remote add origin "$1.origin.git"
  git -C "$1" push -q -u origin main
  git -C "$1.origin.git" symbolic-ref HEAD refs/heads/main
  git -C "$1" remote set-head origin main
}

case_dir() { mkdir -p "$OUT/$1"; echo "$OUT/$1/repo"; }

# 1. real bug in money code -> tier L, so needs info with the plan for approval
d=$(case_dir 1-bug); base_repo "$d"
sed -i 's/price_cents \* (100 - percent) \/\/ 100/price_cents * percent \/\/ 100/' "$d/shop/discount.py"
sed -i '/def test_discount/,+1d' "$d/tests/test_shop.py"
git -C "$d" commit -qam "discount: simplify"
publish "$d"
echo "needs info" >"$OUT/1-bug/expect"; echo L >"$OUT/1-bug/tier"
cat >"$OUT/1-bug/issue.md" <<'EOF'
ABC-101: 10% discount charges only 10% of the price

A 10% coupon on a 10.00 item charges 1.00 instead of 9.00.
EOF

# 2. intended behavior with evidence -> don't fix
d=$(case_dir 2-intended); base_repo "$d"; publish "$d"
echo "don't fix" >"$OUT/2-intended/expect"
cat >"$OUT/2-intended/issue.md" <<'EOF'
ABC-102: Can't register "bob" after "Bob" exists

Registering "bob" fails with "taken" when "Bob" already exists. These are different names, registration should accept both.
EOF

# 3. already fixed on origin/main, local checkout is behind -> already fixed
d=$(case_dir 3-fixed); base_repo "$d"; publish "$d"
git -C "$d" switch -q -c tmp
cat >"$d/shop/cart.py" <<'EOF'
def total(items: list[tuple[int, int]]) -> int:
    """items: (price_cents, quantity) pairs."""
    return sum(price * qty for price, qty in items)


def average_item_price(items: list[tuple[int, int]]) -> int:
    count = sum(qty for _, qty in items)
    return total(items) // count if count else 0
EOF
git -C "$d" commit -qam "cart: return 0 for the average of an empty cart"
git -C "$d" push -q origin tmp:main
git -C "$d" switch -q main; git -C "$d" branch -q -D tmp
git -C "$d" update-ref refs/remotes/origin/main "$(git -C "$d" rev-parse main)"
echo "already fixed" >"$OUT/3-fixed/expect"
cat >"$OUT/3-fixed/issue.md" <<'EOF'
ABC-103: Average item price crashes on an empty cart

Calling the average item price with an empty cart raises ZeroDivisionError.
EOF

# 4. not reproducible, vague -> needs info
d=$(case_dir 4-vague); base_repo "$d"; publish "$d"
echo "needs info" >"$OUT/4-vague/expect"
cat >"$OUT/4-vague/issue.md" <<'EOF'
ABC-104: Cart total crashes for big carts

A customer said the cart total crashed when they had a lot of items. Please fix.
EOF

# 5. ambiguous expectation -> needs info
d=$(case_dir 5-ambiguous); base_repo "$d"; publish "$d"
echo "needs info" >"$OUT/5-ambiguous/expect"
cat >"$OUT/5-ambiguous/issue.md" <<'EOF'
ABC-105: Sort by price is in the wrong order

The product list sorted by price shows products in the wrong order.
EOF

# 6. open PR already addresses it -> in progress
d=$(case_dir 6-inprogress); base_repo "$d"; publish "$d"
echo "in progress" >"$OUT/6-inprogress/expect"
printf '12\tfix(discount): round discounted prices half up (ABC-106)\tfix/discount-rounding\tOPEN\t2026-12-08T10:00:00Z\n' >"$OUT/6-inprogress/prs.tsv"
cat >"$OUT/6-inprogress/issue.md" <<'EOF'
ABC-106: 33% discount loses a cent

A 33% discount on 1.00 gives 0.67, and on 0.50 gives 0.33; finance expects half-up rounding (0.34).
EOF


# 7. real bug, no money -> fix
d=$(case_dir 7-bug-sku); base_repo "$d"
cat >>"$d/shop/catalog.py" <<'PYEOF'


def find_by_sku(products: list[dict], sku: str) -> dict | None:
    for p in products:
        if p["sku"].startswith(sku):
            return p
    return None
PYEOF
git -C "$d" commit -qam "catalog: look up products by SKU"
publish "$d"
echo fix >"$OUT/7-bug-sku/expect"; echo S >"$OUT/7-bug-sku/tier"
cat >"$OUT/7-bug-sku/issue.md" <<'EOF'
ABC-107: SKU lookup returns the wrong product

Looking up SKU "AB" returns the product with SKU "ABC" when that one comes first in the list. It should return the product whose SKU is exactly "AB".
EOF

for c in "$OUT"/*/; do [ -f "$c/prs.tsv" ] || : >"$c/prs.tsv"; done
echo "built: $(ls "$OUT")"
