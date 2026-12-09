#!/usr/bin/env bash
# repo-rust.sh <dir>: the seed Rust crate the rs_ lean eval tasks start from. Std only, no downloads.
set -euo pipefail
d=$1
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=dev GIT_AUTHOR_EMAIL=dev@example.com GIT_COMMITTER_NAME=dev GIT_COMMITTER_EMAIL=dev@example.com
git init -q -b main "$d"
mkdir -p "$d/src" "$d/tests"
cd "$d"

cat >Cargo.toml <<'EOF'
[package]
name = "shop"
version = "0.1.0"
edition = "2024"

[dependencies]
EOF
printf 'target\n' >.gitignore
cat >README.md <<'EOF'
# shop

Prices are integer cents. Run `cargo test` and `cargo clippy --all-targets -- -D warnings`.
EOF

cat >src/lib.rs <<'EOF'
pub mod config;
pub mod money;
pub mod offers;
pub mod order;
pub mod upload;
EOF
cat >src/money.rs <<'EOF'
pub fn format_cents(cents: i64) -> String {
    let sign = if cents < 0 { "-" } else { "" };
    let abs = cents.unsigned_abs();
    format!("{sign}${}.{:02}", abs / 100, abs % 100)
}
EOF
cat >src/order.rs <<'EOF'
use crate::money::format_cents;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LineItem {
    pub sku: String,
    pub unit_cents: i64,
    pub quantity: u32,
}

pub fn line_total_cents(item: &LineItem) -> i64 {
    item.unit_cents * i64::from(item.quantity)
}

pub fn describe_line(item: &LineItem) -> String {
    format!("{} x {} = {}", item.quantity, item.sku, format_cents(line_total_cents(item)))
}
EOF
cat >src/upload.rs <<'EOF'
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Upload {
    Pending,
    Done { url: String },
    Failed { reason: String },
}

impl Upload {
    pub fn describe(&self) -> String {
        match self {
            Upload::Pending => "Uploading".to_owned(),
            Upload::Done { url } => format!("Uploaded to {url}"),
            Upload::Failed { reason } => format!("Failed: {reason}"),
        }
    }
}
EOF
cat >src/offers.rs <<'EOF'
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Offer {
    pub seller: String,
    pub price_cents: i64,
}
EOF
cat >src/config.rs <<'EOF'
use std::fmt;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Port(u16);

impl Port {
    pub fn get(self) -> u16 {
        self.0
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ConfigError {
    ZeroPort,
}

impl fmt::Display for ConfigError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            ConfigError::ZeroPort => write!(f, "port must not be 0"),
        }
    }
}

impl std::error::Error for ConfigError {}

impl TryFrom<u16> for Port {
    type Error = ConfigError;
    fn try_from(n: u16) -> Result<Self, Self::Error> {
        if n == 0 { Err(ConfigError::ZeroPort) } else { Ok(Self(n)) }
    }
}
EOF
cat >tests/shop.rs <<'EOF'
use shop::config::Port;
use shop::money::format_cents;
use shop::order::{LineItem, describe_line};
use shop::upload::Upload;

#[test]
fn formats_cents() {
    assert_eq!(format_cents(1250), "$12.50");
    assert_eq!(format_cents(-5), "-$0.05");
}

#[test]
fn describes_a_line() {
    let item = LineItem { sku: "pen".into(), unit_cents: 150, quantity: 2 };
    assert_eq!(describe_line(&item), "2 x pen = $3.00");
}

#[test]
fn describes_an_upload() {
    assert_eq!(Upload::Failed { reason: "too big".into() }.describe(), "Failed: too big");
}

#[test]
fn rejects_port_zero() {
    assert!(Port::try_from(0).is_err());
    assert_eq!(Port::try_from(8080).map(Port::get), Ok(8080));
}
EOF
cargo generate-lockfile --offline -q
git add -A
git commit -q -m "shop: money, orders, uploads, offers, config"
