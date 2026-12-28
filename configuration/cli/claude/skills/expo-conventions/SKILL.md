---
name: expo-conventions
description: Create new Expo apps with checked setup commits, TypeScript, formatting, TDD tooling, Expo Doctor, and OTA updates; apply Emma's functional, immutable house style throughout development. Use before scaffolding any Expo app and whenever writing, refactoring, or reviewing React, React Native, Expo, or TypeScript code.
---

# React / React Native / Expo conventions

Apply these whenever writing, refactoring, or reviewing React / React
Native / Expo / TypeScript code. This is a living list — it grows as
more conventions are added; treat it as the source of truth for how
code in these projects should read.

## New Expo projects

Before scaffolding a new Expo app, read
[New project setup](references/new-project-setup.md). It defines the
ordered setup commits, current Expo tooling selection, first-commit
provenance, checks before every commit, separate development and release
apps installed on Nick's phone, and OTA behavior added last.
Continue applying this skill throughout the project's lifetime. Do not
rerun scaffolding or impose the setup commit sequence on existing apps.
New apps also receive a GitHub remote and a checked deployment workflow
following mobile Emma: a new release version builds and submits a native
binary; a compatible existing release version publishes an OTA update.
Read the setup reference's GitHub deployment section before configuring it.
Follow the shared guidance's end-to-end completion policy: apply setup
changes to the active project when relevant, run checks, commit and push
the scoped work, sync Orchard machines, and deliver any required new
development build's installation link by text.

## Preview changes while prompting

Apply this at the start of every Expo coding session, including sessions
started by Otto, and whenever native dependencies or configuration change.
Inspect the current development client's compatibility before relying on
Fast Refresh. Do not wait for Nick to discover a missing native module.

New projects start with two app variants that coexist on the phone:
the normal release app and a clearly labeled development client with a
different bundle identifier. Use the development app with Metro and
Fast Refresh to preview edits during a prompting session. Routine
development previews do not require publishing OTA updates. Rebuild
the development client when its native dependencies or configuration
change. Run the full check command, including Expo Doctor and native peer
dependency checks, then automatically start the required development build
as soon as the native configuration is ready. This happens during the
prompting session; it does not wait for the feature's final commit. Reuse
a completed or running build only when its native configuration, runtime,
and development app identity match. Keep Metro reachable while it builds
and text the completed installation link using the private notifier.
These development builds and notifications are authorized without asking
again. Never report a queued or failed build as installable.

Production/TestFlight follows a separate cadence: finish and verify the
feature, or reach a checkpoint Nick explicitly requests, then use the
authorized commit and push to trigger the checked release workflow. A new
release version produces and submits a binary; a compatible existing
version receives an OTA. Do not build or publish production artifacts for
intermediate prompting edits. Follow the setup reference for build
profiles, variant selection, installation, and phone connectivity.
For Otto-started sessions, the target project's finished development
build sends its installation link by text, and its release workflow sends
the TestFlight link when the new build is available. Follow
[Otto session guidance](../otto-session/SKILL.md) for private notification
configuration and delivery-state reporting.

## Emma is the style reference

Read the shared personal guidance in `~/.claude/CLAUDE.md` (and
`~/.claude/CLAUDE.MD` when present), especially naming and commit
messages. Keep those files and this skill as the sources of truth;
new projects reference them instead of copying their full contents.

For a style or structure decision these instructions leave open, use
the mobile Emma project as the reference. Nick deliberately made its
small design decisions by hand; use an analogous implementation before
inventing another convention. Look in `~/code/emma` first. Clone needed
reference projects onto the Framework when missing; Nick authorizes
those clones, including projects already available on the Dell. Use the
repository's actual remote and preserve existing checkouts. Read
`pachun/emma` on GitHub through an authenticated connection if needed.
`emma-desktop` is a different project, not a substitute. Read Emma's
applicable guidance and the relevant example, not the entire repository.

This includes naming, file organization, component and function shape,
test organization, and formatting. Match the pattern's intent without
copying unrelated product behavior, secrets, app identifiers, broad
test exclusions, or obsolete tool versions. Explicit user instructions
and the current house conventions take precedence over historical
Emma code. Current Expo compatibility requirements still apply.

When a materially better alternative to an Emma convention appears,
explain the specific benefit and tradeoff and get Nick's decision
before adopting it. Continue independent work while that decision is
pending. Do not silently substitute a preferred architecture or style.
If the needed Emma example is inaccessible, say what is missing instead
of claiming that a guessed pattern matches Emma.

## Tests and checks in Expo projects

Read [the BDD discipline](../bdd/SKILL.md) before writing tests or
production behavior, and consult its relevant worked examples in
[the testing notes](../bdd/notes.md). Emma is the reference for test
structure as well as implementation style. Start outside-in: arrange
the user's situation, perform their action, and assert the outcome
they can observe. Work hard to keep that perspective even when an
internal helper test would be easier. Mock external boundaries, not
the application behavior being proved. When a stable seam genuinely
needs a narrower test, explain why; do not default to implementation
call assertions or change product behavior to simplify a test.

Every new Expo project exposes one non-mutating `check` command. Run
checks sequentially, stopping on the first nonzero exit: formatting,
lint, typecheck, dependency compatibility, Expo Doctor, then tests with
coverage last. Adjust the earlier order based on observed speed;
tests remain last. Use the same command locally, in pre-commit hooks,
and in CI. Formatting fixes belong in a separate command. Existing
projects keep their entry point, with this fail-fast behavior whenever
their check workflow is being configured or changed.

Never add polling for OTA updates. Use lifecycle checks and actual
update events; inspect Emma's implementation before proposing a new
delivery mechanism.
Ask before downloading and restarting, including on launch/foreground.
Use warm, personal, unpressured wording with clear restart and defer
choices; see the setup reference for the full policy.

## Jest tests tell the story in plain `async`/`await`

A test reads like the production code it exercises: `async`, `await`,
and ordinary `try`/`catch`. Every line in it either sets up something
the assertion depends on or is the assertion. A line that could be
deleted with the test still failing and passing for the same reasons
does not belong.

- **A bare `jest.spyOn(thing, "method")` is the default.** Add an
  implementation only when the test needs the method to behave
  differently. Never `.mockResolvedValue(undefined)` or any other
  return value the test doesn't depend on.
- **`mockImplementation` over the value shorthands.** When the method
  must do something, write what it does:
  `.mockImplementation(async () => { throw new Error("…") })`, not
  `.mockRejectedValue(new Error("…"))`. The same goes for
  `mockResolvedValue` and `mockReturnValue`.
- **No `beforeEach(() => jest.clearAllMocks())`**, and no `mockClear`
  or `mockReset` added out of habit. Add one only when a test fails
  without it.
- **No `.resolves` or `.rejects`.** `await` the call and assert on what
  comes back.
- **Assert what the title says.** A test titled "does not report an
  error" must not assert `resolves.toBeUndefined()`; that passes for
  the right reason but tells the reader something else. To show that an
  async call does not throw, `await` it inside a `try` and fail in the
  `catch`:

  ```
  try {
    await openLink("https://example.com")
  } catch {
    throw new Error("openLink let the error through")
  }
  ```

  `expect(async () => { … }).not.toThrow()` cannot fail: `toThrow` only
  sees an error thrown before the function returns, and an async
  function returns its promise first.
- **Title the test by the outcome that matters**, in the words Nick
  would use ("does not report an error"), not by what the code does to
  get there ("carries on without an error").

When code deliberately does something that looks wrong, such as
ignoring an error, say why in the code: name the thing for the reason
(`ignoreTheFailureIosReportsAfterTheLinkOpened`) and let the `describe`
carry the circumstance.

## Functional & immutable

- **Function components only.** Never class components.
- **`const` only** — never `let` or `var`. Reaching for `let` is a
  smell: derive the value (`map` / `reduce` / `filter` / a helper)
  instead of accumulating into a mutable binding.
- **Never mutate.** Not props, state, function arguments, arrays,
  objects, or module-level state. Build new values (spread, `map`, …)
  rather than changing existing ones in place.
- **Functional-first.** Pure functions, expressions over statements,
  composition. Derive state from what you already have; don't
  store-and-sync duplicate state.

## Few return paths, affirmative case first, no guard clauses

Aim for one return path. A function that computes a value and returns
it once is the easiest to follow; derive the value above (a named
intermediate, a lookup, a ternary that fits on a line) and return it at
the bottom.

When more than one return is genuinely needed — a component choosing
between whole trees is the usual case — write it as a single
`if / else if / else` chain, with the positive, un-negated condition
first:

```
if (fontsLoaded) {
  return <App />
} else {
  return <Splash />
}
```

Never a guard clause, and never a trailing `return` sitting outside the
`if`:

```
if (!fontsLoaded) return <Splash />   // no: negated early exit
return <App />

if (fontsLoaded) {                    // no: the fallback dangles
  return <App />
}
return <Splash />
```

A dangling return makes the reader reconstruct which conditions had to
be false to reach it. In an `if / else` chain every outcome sits at the
same level, under the condition that produces it, so the branches read
as a list of cases. The reader also meets what the component *is*
before its degraded state, with no negation to mentally flip. Generic
advice says to flatten with early returns; this codebase doesn't.

## Components return ReactElements — `<></>` over `null`

A component that sometimes renders nothing returns an empty fragment,
not `null`. `return <></>` keeps every component uniformly
`ReactElement` (no `ReactElement | null` unions rippling into
signatures), and an empty fragment renders nothing just the same. So a
self-hiding component pairs this with the affirmative-first `if / else`:

```
if (isToFieldFocused) {
  return <View testID="Recipient Suggestions Bar">…</View>
} else {
  return <></>
}
```

Generic React guidance says `return null`; this codebase doesn't.

## No timers as control flow

- **`setTimeout` is not a synchronization primitive.** Reaching for a
  timer to wait out a render, a focus change, a layout pass, or any
  other framework-driven update is a smell — you're guessing at a
  delay instead of subscribing to the event that actually fires. There
  is almost always a real signal: an `onLayout`, an `onFocus`, an
  effect keyed on the value you're waiting for, a promise, a native
  callback. Find it. A timer that "works" only does so until the
  device is under load and the delay you guessed runs short — then
  it's a race, and it flashes or drops the update. If you genuinely
  can't find the signal, prefer not building the behavior at all over
  shipping a timer. (Real wall-clock timing — a debounce window, an
  animation duration, a poll interval — is fine; sequencing your own
  code against the framework's lifecycle is not.)

## `useEffect` is usually the wrong tool

- **Make something happen when the thing that causes it happens — not
  by watching state change from a lifecycle.** This is the same lesson
  as timers, one notch less strict: `setTimeout` has never once been
  the right answer, and `useEffect` rarely is. An effect that reads
  state every render and reacts "when X became true" is observing a
  value settle instead of running at the moment that decided it. The
  cause already has a home — the handler, the event, the promise that
  changed X. Put the work there. When a modal closes, restore focus
  *in the dismiss handler*, right before you tear the modal down; an
  effect keyed on `modalOpen` runs a beat late, after the framework
  has already picked its own focus fallback, and you watch it flash to
  the wrong element first.
- Syncing one piece of state to another, poking the imperative world
  after a render, running a callback "when some state flips" — those
  are the tells. The fix is almost always to move the logic into the
  event that flipped it. Genuinely effect-shaped work exists —
  subscribing to an external store, an imperative subscription that
  needs teardown on unmount, reconciling with something outside React
  — and there you do reach for it. But it's the exception. Default to
  event-driven; make every `useEffect` earn its place.

## `async`/`await` over `.then`

Write asynchronous code with `async`/`await`, not `.then`/`.catch`
chains. It reads top to bottom, errors are a plain `try`/`catch`, and
each awaited value gets a real name instead of living inside a
callback. Reach for `.then` only where `await` genuinely can't go.

## Optional chaining over a redundant `&&`

When an `&&` exists only to guard a property access or method call, use
optional chaining instead — `user?.name`, `subscription?.remove()`, not
`user && user.name` / `subscription && subscription.remove()`. TS makes
the guard redundant noise.

Comparisons are where it gets subtle — four shapes, and each drops one
of {typechecks, explicit, narrows `x`}:

- `x?.length > 0` — **type error**: `x?.length` is `number | undefined`
  and `>` won't take the `undefined`.
- `x?.length` / `!!x?.length` in a condition — narrows, but leans on
  implicit number→boolean (`0` is falsy). Don't; it's a footgun that's
  miserable when it bites.
- `(x?.length ?? 0) > 0` — explicit and typechecks, but does **not**
  narrow `x`.
- `x && x.length > 0` — explicit **and** narrows `x`.

So if the branch uses the value (renders a child with it, etc.), keep
`x && x.length > 0` — there the `&&` is doing real work (narrowing), not
guarding an access, so the "prefer optional chaining" rule doesn't
apply. When you only need a standalone boolean and don't touch `x`
after, reach for `(x?.length ?? 0) > 0` — never the implicit
`!!x?.length`. (`x?.length === 0` is fine for the empty check — equality
tolerates `undefined` where relational operators don't.)

## `??` for defaults; `||` only for empty values

Fall back with nullish coalescing — `account.nickname ?? "Friend"` —
when the missing case is `null` or `undefined`. `??` replaces only
those two; `||` also replaces `""`, `0`, and `false`, which silently
discards real values.

`??` does not replace an empty string. When an empty string is the case
that should fall back, `||` is the right operator:

```
title: nameOnAccount || startOfAddress
```

## `.at()` over bracket indexing

Read array elements with `.at(index)`, never `array[index]` —
`failures.at(0)`, `messages.at(-1)`, not `failures[0]`. `.at()` is
honest about possibly returning `undefined` (bracket indexing's type
lies unless `noUncheckedIndexedAccess` is on), reads uniformly for
negative indexes, and chains cleanly with `!` or `?.` at the call
site when the element is known to exist. Bracket syntax stays for
*writing* (building new arrays) and for tuple destructuring.

## Type design

- **Make impossible states impossible.** Model data so invalid
  combinations can't be represented. Prefer discriminated unions over
  loose collections of booleans and optionals; a field that only has
  meaning in one variant lives *inside* that variant. If a comment or
  a runtime check is guarding against a state, ask whether the type
  could rule it out instead.

## Comments & naming

- **No comments unless explicitly permitted.** Code should speak for
  itself. The one exception: a genuinely non-obvious decision the code
  itself can't express — for example a link to a GitHub issue
  explaining why a workaround exists. If you find yourself wanting to
  comment *what* the code does, rename or restructure until the code
  says it.
- **Names carry the weight comments don't.** Say it the way you'd say
  it out loud to a colleague; no `Data` / `Manager` / `Helper` /
  `Info` padding; name handlers for what they do, not what triggered
  them. (This mirrors the naming guidance in the global CLAUDE.md —
  load-bearing here because comments are off the table.)
- **Name the part the reader can't get from context.** When the call
  site already conveys a value's role, the name's job is to decode
  what's still opaque. `fieldValue.split(x)` already says x is the
  delimiter — so `addressDelimiter` restates the obvious while leaving
  the regex unreadable; `whitespaceOrCommaRegex` translates the
  `/[\s,]+/` syntax a human can't sight-read. And when both gaps are
  real, the global CLAUDE.md two-names practice covers both: define
  by content, alias by role, use the role —

  ```
  const whitespaceOrCommaRegex = /[\s,]+/
  const addressDelimiter = whitespaceOrCommaRegex
  ```

  (Nick's correction, 2026-08-22.)
- **A named concept keeps its name across boundaries.** The value read
  from the mmkv key "Recent Recipients" is `recentRecipients` — not
  `rememberedAddresses`, not `savedRecipients`. Renaming an established
  concept at a pull-out point (a storage read, an API response, a prop
  hand-off) creates two names for one thing and signals nobody thought
  critically about either. The two-names practice above is for one
  value carrying two *meanings* — never license to drift a single
  concept's name. (Nick's correction, 2026-08-22.)

## Scope — build only what's asked

Build the current step, not the next one. Don't add screens, flows,
components, or abstractions that haven't been agreed to — even when a
later need looks obvious. Float ideas in conversation and they'll be
considered, but don't commit speculative work to the codebase ahead
of a decision. Propose the next step; don't pre-build it.
