---
name: rust-best-practices
description: 'Rules for writing and reviewing Rust: invariants in types (parse, don''t validate, newtypes, enums over flags, typestate), error design, ownership and Arc placement, concurrency and atomics, iterators and control flow, API shape, hot-path allocation, napi-rs bindings, and lints. Use when writing, changing or reviewing .rs files. lean-mode loads it for Rust changes.'
---

# Rust best practices

Apply the sections the change touches.

## Types carry the invariants

Sources: [Parse, don't validate](https://lexi-lambda.github.io/blog/2019/11/05/parse-don-t-validate/), [Effective ML revisited](https://blog.janestreet.com/effective-ml-revisited/), [API Guidelines: type safety](https://rust-lang.github.io/api-guidelines/type-safety.html), [Newtype](https://rust-unofficial.github.io/patterns/patterns/behavioural/newtype.html), [Typestate in Rust](https://cliffle.com/blog/rust-typestate/).

- Parse input into a type that can only hold valid values: private field, constructor through `TryFrom`/`FromStr` that returns `Result`. Return the parsed value, not a `bool`. Code that receives the type never checks it again.

```rust
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Port(u16);

#[derive(Debug)]
pub struct ZeroPort;

impl TryFrom<u16> for Port {
    type Error = ZeroPort;
    fn try_from(n: u16) -> Result<Self, Self::Error> {
        if n == 0 { Err(ZeroPort) } else { Ok(Self(n)) }
    }
}
```

- Give each concept its own newtype (`UserId` vs `TeamId`, `Rate` vs `Capacity`) so callers can't swap them. Merge newtypes that mean the same thing.
- Replace booleans or `Option`s that must agree with an enum whose variants carry their own data.

```rust
// bad: `connected` and `session` can disagree
pub struct ConnFlags { pub connected: bool, pub session: Option<String> }

// good
pub enum Conn { Disconnected, Connected { session: String } }
```

- Use typestate when calling a method in the wrong state is a bug the compiler should catch. Skip it when the state is only known at run time.

```rust
use std::marker::PhantomData;

pub struct Draft;
pub struct Published;

pub struct Post<State> { body: String, state: PhantomData<State> }

impl Post<Draft> {
    pub fn new(body: String) -> Self { Self { body, state: PhantomData } }
    pub fn publish(self) -> Post<Published> { Post { body: self.body, state: PhantomData } }
}

impl Post<Published> {
    pub fn body(&self) -> &str { &self.body }
}
```

- Model "no value" as `Option<T>`, never as a sentinel (`""`, `-1`) or a dummy (a channel nobody reads). `Option<Box<T>>`, `Option<&T>` and `Option<NonZeroU32>` cost no extra space.
- On a hot path, or where two copies of a function would drift apart, encode a choice known at compile time (direction, mode) as a const generic and branch on it with an exhaustive `match`. For a type parameter, dispatch through trait methods. Elsewhere a runtime enum argument is fine: every const value or type compiles another copy.
- Match exhaustively. No `_ =>` arm on an enum you own, so a new variant breaks every match that must handle it.
- Index a fixed set of enum variants with `[T; N]` behind an `Index<Variant>` impl, not a `HashMap`. Map variant to slot with an exhaustive `match`, so a new variant fails to compile until it gets a slot, or derive `ALL` and `COUNT` with strum (`VariantArray`, `EnumCount`). Add `#[repr]` only for FFI or a wire layout.

```rust
use std::ops::Index;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Channel { Email, Sms, Push }

impl Channel {
    pub const ALL: [Self; 3] = [Self::Email, Self::Sms, Self::Push];
    pub const COUNT: usize = Self::ALL.len();

    const fn slot(self) -> usize {
        match self {
            Self::Email => 0,
            Self::Sms => 1,
            Self::Push => 2,
        }
    }
}

pub struct PerChannel<T>([T; Channel::COUNT]);

impl<T> Index<Channel> for PerChannel<T> {
    type Output = T;
    fn index(&self, channel: Channel) -> &T { &self.0[channel.slot()] }
}

pub fn enabled(limits: &PerChannel<u32>) -> impl Iterator<Item = (Channel, u32)> {
    Channel::ALL.into_iter().map(|c| (c, limits[c])).filter(|(_, limit)| *limit != 0)
}
```

- Keep one canonical list of variants (an `ALL` const) and derive every other list from it.
- Don't re-check what the input type already guarantees.

## Errors

Sources: [Rust book: error handling](https://doc.rust-lang.org/book/ch09-00-error-handling.html), [API Guidelines: meaningful errors](https://rust-lang.github.io/api-guidelines/interoperability.html#error-types-are-meaningful-and-well-behaved-c-good-err), [thiserror](https://docs.rs/thiserror), [anyhow](https://docs.rs/anyhow).

- Where callers branch on the failure: an error enum (`thiserror`) with one variant per case they handle differently. In binaries and top-level glue: `anyhow::Result` with `.context(..)`.
- No `String` errors. No catch-all variant for cases you know.
- A parse step returns an error and the caller decides (skip, retry, reconnect). Don't add an "invalid" variant to the parsed type.
- Propagate with `?` and `#[from]`. No `unwrap` outside tests; `expect` only with the invariant in its message.

```rust
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ConfigError {
    #[error("missing key `{0}`")]
    Missing(&'static str),
    #[error("invalid port")]
    Port(#[from] std::num::ParseIntError),
}

pub fn read_port(raw: Option<&str>) -> Result<u16, ConfigError> {
    Ok(raw.ok_or(ConfigError::Missing("port"))?.parse()?)
}
```

- Stop at the first failure: `collect::<Result<Vec<_>, _>>()`, `try_join_all`.
- Errors keep the context the caller needs: which operation, and why (`QueueFull` vs `Disconnected`), not one opaque variant.
- Return a value lost on the error path inside the error, or make the loss explicit. A value taken out of a slot and dropped on failure makes a restart impossible.
- Use `assert!`, not `debug_assert!`, for a cheap invariant whose violation silently corrupts output.

## Ownership, borrowing, clones

Sources: [API Guidelines: flexibility](https://rust-lang.github.io/api-guidelines/flexibility.html), [Borrowed types as arguments](https://rust-unofficial.github.io/patterns/idioms/coercion-arguments.html), [Effective Rust](https://www.lurklurk.org/effective-rust/).

- Take `&str`, `&[T]`, `&Path`, not `&String`, `&Vec<T>`, `&PathBuf`. Take `impl IntoIterator<Item = T>` when you only iterate.
- Take `T` by value only when you store or consume it. Let the caller clone. Move a field out (`std::mem::take`, destructuring) instead of cloning it.
- `a.clone_from(&b)` reuses `a`'s allocation; `a = b.clone()` doesn't.
- Constructors return `Self`. Wrap in `Arc` as late as possible, where sharing starts (often the FFI binding).
- Don't `Arc` each field. Methods take `&self`; only the method that spawns takes `self: Arc<Self>`. Prefer `std::thread::scope` when threads end before the caller returns.

```rust
use std::sync::Arc;
use std::thread::{self, JoinHandle};

pub struct Batch { jobs: Vec<u64> }

impl Batch {
    pub fn new(jobs: Vec<u64>) -> Self { Self { jobs } }
    fn total(&self) -> u64 { self.jobs.iter().sum() }
    pub fn spawn_total(self: Arc<Self>) -> JoinHandle<u64> { thread::spawn(move || self.total()) }
}

pub fn sum_halves(data: &[u64]) -> u64 {
    let (left, right) = data.split_at(data.len() / 2);
    thread::scope(|s| {
        let left = s.spawn(|| left.iter().sum::<u64>());
        right.iter().sum::<u64>() + left.join().expect("summing never panics")
    })
}
```

- Keep state that changes together (a flag and its `Condvar`/`Notify`) in one struct behind one `Arc`.
- Share read-only collections as `Arc<[T]>` or `Arc<str>`: collect once, clone the `Arc` per consumer.
- With `&mut` access, skip synchronization: `Arc::get_mut`, `Mutex::get_mut`, `AtomicBool::get_mut`.
- State set once before start (callbacks, handlers): a plain field set through `&mut self`, or `Arc::get_mut` that fails once shared. Not a `Mutex` or `ArcSwap` that is never written again.

## Concurrency and atomics

Sources: [Rust Atomics and Locks](https://marabos.nl/atomics/), [`Ordering`](https://doc.rust-lang.org/std/sync/atomic/enum.Ordering.html), [arc-swap](https://docs.rs/arc-swap).

- Pick an ordering for what it must synchronize. A flag or counter that guards no other memory: `Relaxed`. Publishing data to another thread: `Release` store with `Acquire` load, or a `OnceLock`, `Mutex` or channel that does it for you. Never change orderings to fix a race; fix the state transition.

```rust
use std::sync::atomic::{AtomicBool, Ordering::Relaxed};

#[derive(Default)]
pub struct StopFlag(AtomicBool);

impl StopFlag {
    pub fn request(&self) { self.0.store(true, Relaxed); }
    pub fn is_requested(&self) -> bool { self.0.load(Relaxed) }
}
```

- `LazyLock`/`OnceLock` for one-time init and static singletons (regex, rate limiter).
- Rarely written, often read shared state: `ArcSwap`/`ArcSwapOption`. In a loop, read through an `arc_swap::cache::Cache` built before the loop. In an `rcu` closure, read only from its argument: it may run more than once.
- Channels are bounded. `try_send` for messages you can drop (the error returns the payload). Blocking or awaited `send` only for data that must not be lost. Name the capacity and decide what a full queue means.
- Values always taken together live in one `Option<(A, B)>`, taken once, not in two `Option`s.

## Control flow and iterators

Sources: [let-else](https://doc.rust-lang.org/rust-by-example/flow_control/let_else.html), [Rust 1.88: let chains](https://blog.rust-lang.org/2025/06/26/Rust-1.88.0/), [`Iterator`](https://doc.rust-lang.org/std/iter/trait.Iterator.html).

- Leave early with `let ... else` instead of nested `if let`/`match`. Allocate in the `else` branch only, where it's needed.

```rust
#[derive(Debug)]
pub enum LevelError { NoPrefix(String), Digits(std::num::ParseIntError) }

pub fn parse_level(line: &str) -> Result<u8, LevelError> {
    let Some(digits) = line.strip_prefix("level=") else {
        return Err(LevelError::NoPrefix(line.to_owned()));
    };
    digits.parse().map_err(LevelError::Digits)
}
```

- Flatten guard plus binding with let chains (edition 2024): `if ready && let Some(rx) = register(topic) { .. }`.
- Filter in the chain (`filter`, `filter_map`), not with `if ... continue` in the body. One pass, one chain.
- `zip` parallel sequences instead of indexing them by `usize`.
- Use the std method over a hand loop: `extend`, `retain`, `split_off`, `unzip`, `partition`, `position`, `sum`.
- Drive side effects with `for` or `for_each`, never with `map`, `take_while` or a throwaway `collect`.
- Walk a slice with slice patterns instead of index bookkeeping.

```rust
pub fn count_runs(mut items: &[u8]) -> usize {
    let mut runs = 0;
    while let [head, rest @ ..] = items {
        let same = rest.iter().take_while(|x| *x == head).count();
        items = &rest[same..];
        runs += 1;
    }
    runs
}
```

## API shape

Sources: [API Guidelines checklist](https://rust-lang.github.io/api-guidelines/checklist.html), [`std::convert`](https://doc.rust-lang.org/std/convert/index.html), [Edition 2024: RPIT lifetime capture](https://doc.rust-lang.org/edition-guide/rust-2024/rpit-lifetime-capture.html).

- Implement std traits instead of ad-hoc methods: `From`/`TryFrom`/`FromStr`, `Display`, `Default`, `Index`, `IntoIterator`. Derive `Debug`, `Clone`, `PartialEq`, `Eq`, `Hash` where they hold. Make small value types `Copy` and pass them by value.

```rust
use std::{fmt, str::FromStr};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Theme { Light, Dark }

#[derive(Debug)]
pub struct UnknownTheme;

impl FromStr for Theme {
    type Err = UnknownTheme;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        match s {
            "light" => Ok(Self::Light),
            "dark" => Ok(Self::Dark),
            _ => Err(UnknownTheme),
        }
    }
}

impl fmt::Display for Theme {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self { Self::Light => "light", Self::Dark => "dark" })
    }
}
```

- Pass one argument that carries the whole intent and derive the rest from it, not several arguments that can disagree.
- Constants that belong to a type are associated consts (`Channel::COUNT`, `Self::NAME`), read through the type. Name every magic number.
- Edition 2024: return-position `impl Trait` captures every in-scope lifetime. Drop `+ 'a`. To capture fewer, write `use<..>`.
- `pub(crate)` by default; `pub` only for other crates. `#[non_exhaustive]` on public types you expect to grow.
- Use a builder for many optional fields, not a constructor with several `Option` arguments.
- Keep generic parameter names and order the same across a crate. Put a helper in the module that uses it and a macro next to its call.

## Hot paths

Apply only where a profile or benchmark shows the code is hot. Sources: [The Rust Performance Book](https://nnethercote.github.io/perf-book/), [Heap allocations](https://nnethercote.github.io/perf-book/heap-allocations.html).

- Look up with a borrowed key before allocating; build the owned key only on a miss. Not `map.entry(key.to_owned())` on every call.
- Allocate shared ids once as `Arc<str>` and clone the `Arc` for map keys and tasks.

```rust
use std::collections::HashMap;
use std::sync::Arc;

pub fn subscribe(subs: &mut HashMap<Arc<str>, u32>, topic: &str) -> u32 {
    if let Some(count) = subs.get_mut(topic) {
        *count += 1;
        return *count;
    }
    subs.insert(Arc::from(topic), 1);
    1
}
```

- Reuse buffers: one `String`/`Vec` in a field or a `thread_local!` with a `const` empty initializer; `clear()` and `reserve` at use, sized for the largest expected input.

```rust
use std::cell::RefCell;
use std::fmt::Write;

thread_local! {
    static LINE: RefCell<String> = const { RefCell::new(String::new()) };
}

pub fn format_event(id: u64, took_ms: u64, emit: impl FnOnce(&str)) {
    LINE.with_borrow_mut(|line| {
        line.clear();
        line.reserve(64);
        let _ = write!(line, "event id={id} took_ms={took_ms}");
        emit(line);
    });
}
```

- Borrow when nothing changes (`Cow`, or return the input) instead of copying into a buffer.
- Cache derived values in the struct instead of recomputing per call. Use `&'static str` for fixed labels.
- Format output made only of numbers and fixed strings with `write!` into a reused buffer. Use the serializer as soon as any field comes from outside: it escapes, `write!` doesn't.

## napi-rs bindings

Sources: [napi-rs](https://napi.rs/docs/introduction/getting-started), [ThreadsafeFunction](https://napi.rs/docs/concepts/threadsafe-function).

- Return `napi::Result` from every fallible method so JS gets a thrown error.
- Keep the binding in step with the core: a core call that doesn't wait (`try_send`) gets a sync binding.
- Size every `ThreadsafeFunction` queue on purpose and decide what a full queue does: drop, block or retry.
- Convert each event to JS once (implement `ToNapiValue` on the typed event), not through JSON.
- Implement `Drop` on the binding to stop background work when JS collects it.
- Expose fixed string sets as `#[napi(string_enum)]`.

## Lints

Sources: [Clippy](https://doc.rust-lang.org/clippy/), [`#[expect]`](https://doc.rust-lang.org/reference/attributes/diagnostics.html#the-expect-attribute).

- `cargo clippy --all-targets -- -D warnings` passes.
- Fix a lint rather than silence it. When you must, `#[expect(lint, reason = "..")]` on the smallest item, never a crate-wide `#![allow]`.
- Inline format captures: `format!("{name}")`.
