# Cross-cutting Concepts

This chapter specifies concepts that span multiple components and
constrain Prism’s behavior across boundaries. Each concept is normative;
an implementation that does not satisfy a concept’s specification does
not conform to Prism.

The concepts below are organized by the architectural concern they
address. Concepts referenced from constraints (section 2) or from
architecture decisions (section 9) are cross-referenced explicitly.

## Trace Wire Format

The trace wire format is the byte representation of a `Trace` value as
it crosses the boundary between the application author’s executable and
the application user. The format is normative: cross-implementation
interoperability for replay verification depends on the format being
fixed.

### Trace Structure

A `Trace` is a tuple of:

| Field               | Type                     | Constraint                                                                                                                                                                                                                                                                            |
|---------------------|--------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `format_version`    | `u32`                    | MUST equal `TRACE_REPLAY_FORMAT_VERSION`. The verifier rejects traces whose format version it does not recognize.                                                                                                                                                                     |
| `events`            | Sequence of `TraceEvent` | Length MUST NOT exceed the trace event-count ceiling carried by the application’s selected `HostBounds`. The events appear in the order in which the principal data path produced them.                                                                                               |
| `fingerprint`       | `ContentFingerprint`     | The content fingerprint of the `Grounded<T>` value the trace corresponds to. Computed once at mint time by the application author’s selected `Hasher`. The fingerprint is data carried by the trace; the verifier passes it through unchanged (constraint TC-05).                     |
| `hasher_identifier` | `u32`                    | The identifier of the `Hasher` selection the author used. The verifier MUST be configured with a `Hasher` whose identifier matches; otherwise the verifier returns `ReplayError::HasherMismatch`. The hasher implementation itself is not embedded in the trace; only its identifier. |

### TraceEvent Variants

Each `TraceEvent` is one of a fixed set of discriminated variants. The
variants correspond one-to-one with the staged transitions of the
principal data path (section 5, Level 3 Whitebox: pipeline). Each
variant carries the data necessary for the verifier to confirm the
corresponding transition was well-typed.

| Variant                  | Carries                                                            | Verifier check                                                                                                                                                                                                     |
|--------------------------|--------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `DatumAdmitted`          | `ContentFingerprint` of the admitted `Datum`                       | Confirm the fingerprint width is in the byte-width range carried by the application’s selected `HostBounds`.                                                                                                       |
| `CompileUnitConstructed` | `ConstrainedTypeShape` identifier; partial validation phase index  | Confirm the shape identifier is in the foundation’s known catalog of shapes.                                                                                                                                       |
| `Validated`              | `Phase` discriminant; `ConstraintRef` references that were checked | Confirm the phase is valid; confirm each `ConstraintRef` is in the foundation’s known catalog.                                                                                                                     |
| `PipelineRun`            | `PrimitiveOp` discriminants of the operations performed            | Confirm each discriminant is in the foundation’s known `PrimitiveOp` catalog.                                                                                                                                      |
| `CertificateEmitted`     | `CertificateKind` discriminant; `ContentAddress` references        | Confirm the kind is `GroundingCertificate` (or another known kind for certificate-of-certificate composition); confirm each `ContentAddress` references a fingerprint that appeared earlier in the event sequence. |

The verifier’s structural validation walks the event sequence in order,
applying each variant’s check. A trace is well-formed if all checks
pass. A trace is invalid if any check fails; the verifier returns
`ReplayError` with the variant indicating which check failed.

### Wire Encoding

The wire encoding of a `Trace` is a length-prefixed binary format:

| Offset       | Length   | Field                                                                                                         |
|--------------|----------|---------------------------------------------------------------------------------------------------------------|
| 0            | 4 bytes  | `format_version` as little-endian `u32`                                                                       |
| 4            | 4 bytes  | `events.len()` as little-endian `u32`                                                                         |
| 8            | Variable | Each `TraceEvent`, encoded as: 1 byte variant discriminant, 4-byte little-endian length prefix, payload bytes |
| After events | 4 bytes  | `fingerprint.len()` as little-endian `u32`                                                                    |
| Then         | Variable | `fingerprint` bytes                                                                                           |
| Then         | 4 bytes  | `hasher_identifier` as little-endian `u32`                                                                    |

The length prefix on each event allows the verifier to skip past
unrecognized payload extensions in future format versions, while still
rejecting events with unrecognized variant discriminants. This provides
forward compatibility for trace producers without sacrificing strict
validation in trace consumers.

The wire encoding is little-endian throughout. The encoding is specified
at the byte level here so that a non-Rust implementation of the verifier
(in any language) can produce a verifier that interoperates with traces
produced by `uor-foundation`.

## Certificate Format

The certificate format is the byte representation of a `Certificate`
value as it appears inside `Certified<C>`. The format is normative for
the same reason as the trace format.

### Certificate Structure

A `Certificate` is a tuple of:

| Field       | Type                         | Constraint                                                                                                                                                                                 |
|-------------|------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `kind`      | `CertificateKind`            | One of the discriminated variants in the foundation’s catalog (`GroundingCertificate`, plus variants for certificate-of-certificate composition).                                          |
| `addresses` | Sequence of `ContentAddress` | The content addresses the certificate vouches for. For `GroundingCertificate`, this is the singleton sequence containing the address of the `Grounded<T>` value the certificate certifies. |

Each `ContentAddress` is a tuple of
`(ContentFingerprint, hasher_identifier: u32)`. Combining the
fingerprint with the hasher identifier disambiguates content addresses
across hasher selections: two `Grounded<T>` values produced by the same
author with different hasher selections produce different
`ContentAddress` values, even if the values' fingerprints (in different
bit-widths) might collide as raw bytes.

### Wire Encoding

The certificate’s wire encoding mirrors the trace’s: little-endian,
length-prefixed, variant-discriminator-prefixed. The encoding is fully
determined by the structure above; no additional cross-implementation
interpretation is needed.

## Sealing Discipline

The seven sealed types are sealed by Rust’s visibility rules alone
(section 5, Level 3 Whiteboxes: `uor-foundation` enforcement and `prism`
seal regime and replay). The seven types split between two crates:

- The four UOR-domain types — `Datum`, `Triad`, `Derivation`, `FreeRank`
  — are sealed in `uor-foundation`. Each is a `pub struct` in
  `enforcement` whose fields are `pub(crate)` and whose constructors are
  `pub(crate) fn`. Within `uor-foundation`, the constructors are
  callable; from outside, they are not.

- The three Prism-mechanism types — `Validated`, `Grounded`, `Certified`
  — are sealed in `prism`. Each is a `pub struct` in `seal regime` whose
  fields are `pub(crate)` and whose constructors are `pub(crate) fn`.
  Within `prism`, the constructors are callable (specifically by
  `pipeline` and `replay`); from outside, they are not.

The discipline:

- For the four UOR-domain types: `uor-foundation` exposes a
  `mint primitives` component (a separate cross-crate-public surface)
  that internally calls `` enforcement’s `pub(crate) `` constructors.
  \`prism’s pipeline calls these mint primitives at the
  Datum/Triad/Derivation/FreeRank admission stages. The architectural
  commitment of ADR-016 reserves \`prism’s pipeline as the only
  sanctioned caller of the mint primitives; the commitment is normative
  but not Rust-enforced.

- For the three Prism-mechanism types:
  `` prism’s pipeline (for `Validated ``, `Grounded`, `Certified` along
  the principal data path) and
  `` prism’s replay (for `Certified<GroundingCertificate> `` during
  verification) are the only callers of the seal regime’s `pub(crate)`
  constructors. There is no external path.

- The single sanctioned paths through which an external consumer obtains
  a sealed value are: `pipeline::run` (in `prism`, for the application
  author), and `certify_from_trace` (in `prism`, re-exported by
  `prism-verify`, for the application user). Both return sealed values
  that the seal regime has constructed internally.

This discipline is enforced exclusively at the Rust visibility level for
both groups, with the cross-crate construction of the four UOR-domain
types mediated by \`uor-foundation’s mint primitives under the
architectural commitment in ADR-016. It is what constraint TC-02
specifies and what ADR-006, ADR-011, and ADR-016 commit to. There is no
other mechanism — no runtime check, no token type, no checksum.

## Hashing Substrate Contract

`Hasher` is one of the three substitution axes (section 2). The contract
any conforming `Hasher` impl MUST satisfy:

| Aspect                       | Specification                                                                                                                                                                                                                                                                                                                                                                     |
|------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Output width                 | The hasher’s output MUST be a fixed number of bytes within the byte-width range carried by the application’s selected `HostBounds`. The width is a constant of the hasher’s implementation; one hasher implementation always produces fingerprints of one fixed width. The `HostBounds` selection determines the architectural range; foundation does not fix the range globally. |
| Determinism                  | Repeated invocation on the same input MUST produce the same output bytes. The hasher MUST NOT depend on hidden state, time, randomness, or any input not explicitly provided.                                                                                                                                                                                                     |
| Identifier                   | The hasher MUST have a `u32` identifier, distinct from every other `Hasher` impl the wider ecosystem might recognize. This identifier appears in traces and content addresses; cross-implementation interoperability requires that two `Hasher` impls with the same identifier produce identical output bytes for identical inputs.                                               |
| Idempotence under truncation | The hasher’s full-width output MUST be such that truncation to any prefix of the output preserves a useful collision-resistance property at that width. (This permits the foundation to specify content fingerprints at the substituted width without requiring the hasher to know the width in advance.)                                                                         |

The foundation does not prescribe a hash function. The application
author selects an implementation suited to the domain. BLAKE3 is
recommended for production; SHA-256, BLAKE2b, FNV-1a, and other
implementations conform if they satisfy the contract above.

The verifier’s `Hasher` selection MUST match the author’s. The match is
established by the `hasher_identifier` carried in the trace; if the
verifier is configured with a `Hasher` whose identifier differs, the
verifier returns `ReplayError::HasherMismatch` without inspecting the
trace’s contents further.

## Error Model

Prism’s error model has two principles: typed errors over panics, and
structured impossibility witnesses over silent failures.

### Typed Errors

Every fallible operation in the public API of any of Prism’s three
crates returns a `Result<T, E>` where `E` is a typed error variant
specific to that operation. There are no `panic!` calls in any public
path. The clippy lints `clippy::unwrap_used`, `clippy::expect_used`,
`clippy::panic`, and `clippy::missing_errors_doc` are denied at crate
level in all three crates.

A typed error variant carries enough information for the caller to
identify the failure mode without inspecting the error message text.
Error message text is supplemental, not load-bearing.

### Impossibility Witnesses

When the principal data path cannot produce a `Grounded<T>` because the
input does not satisfy the constraints of the application author’s
`ConstrainedTypeShape`, the path returns a typed impossibility witness:
a structured value that identifies which constraint was violated and at
what position in the input. The impossibility witness is sealed
(constraint TC-02); it is not a free-form error type.

The impossibility witness is not a panic, not a `Result::Err` from a
generic error type, and not an exception. It is a sealed type whose
construction signals "the principal data path executed correctly and
determined that no `Grounded<T>` exists for this input under these
constraints." This is architecturally distinct from "an error occurred
during execution."

## `#![no_std]` Posture

All three crates — `uor-foundation`, `prism`, `prism-verify` — are
`#![no_std]` by default. The internal proc-macro sub-crate inside
`uor-foundation` (which hosts the shape macros) is compile-time only and
is not subject to `#![no_std]` (proc-macros run at compile time in the
toolchain’s host environment).

The `#![no_std]` posture is normative and supports constraint TC-01
(zero-cost runtime). It implies:

- No allocation in default-feature builds. Allocation is gated behind
  the `alloc` feature, which the application author opts into when their
  target supports it.

- No standard library dependencies. The crates depend only on `core`
  and, when the `alloc` feature is enabled, `alloc`. They do not depend
  on `std`.

- No floating-point operations except those `core` itself provides. The
  foundation’s mathematical operations are integer-domain unless the
  host explicitly substitutes a floating-point representation through
  `HostTypes`.

- No platform-specific syscalls. Targets like `thumbv7em-none-eabihf`
  (bare-metal embedded) MUST be buildable by the application author
  without modification of any of the three crates.

The `#![no_std]` posture does not constrain the application author. An
author who needs `std` in their crate enables it freely; the crates'
`#![no_std]` posture does not propagate to the author’s crate.

## Feature Flags

All three crates — `uor-foundation`, `prism`, and `prism-verify` — MUST
expose feature flags that are additive (enabling a feature does not
change the behavior of code that does not depend on the feature) and
MUST follow Cargo’s feature-unification rules.
`` prism’s feature flags MUST be consistent with `uor-foundation’s flags (additive across the dependency graph): if the author enables `alloc ``
on `prism`, the underlying `uor-foundation` features required to support
that selection MUST also be enabled.

| Feature         | Effect                                                                                                                                                                                                     |
|-----------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `alloc`         | Enables allocation. Code paths that produce dynamically-sized values (variable-length traces, dynamic certificate composition) become available. Without `alloc`, only fixed-capacity paths are available. |
| `std`           | Implies `alloc`. Enables standard library use, including formatted error output and OS interaction. Authors targeting hosted environments enable this.                                                     |
| `serde`         | Enables `serde` derive macros for the public types. Authors who serialize/deserialize traces or certificates with serde-compatible formats enable this.                                                    |
| `observability` | Enables additional observable trait surfaces beyond the core set. Authors who need extended introspection enable this.                                                                                     |

No feature MAY change the behavior of code paths used by other features
in ways that violate constraint TC-01 (zero-cost runtime) or TC-02
(sealing). A feature flag that introduces runtime dispatch, alters the
seal discipline, or changes the principal data path’s stages is not a
conforming feature flag.

## Observability

The foundation provides an observable trait surface in the
`bridge::observable` component (section 5, Level 2). Observables are
read-only views into the foundation’s internal state, exposed for
application authors and verification authors to introspect when their
domain requires it.

The observable surface is normatively read-only: an observable trait
method MUST NOT mutate any foundation state. Observable trait methods
are pure with respect to the foundation; their invocation does not
affect the principal data path, the sealed values, the trace, or the
certificate.

The observable surface is not a substitute for the principal data path.
An author who reaches for observables to construct values that the
principal data path would have constructed is bypassing UORassembly’s
compile-time enforcement, and the author’s code will fail to compile
because the observables do not return sealed-value-constructable
references.

## UORassembly Contract Definition

UORassembly is the set of type-level constraints any Rust source
compiling to a Prism executable MUST satisfy. The contract is enforced
by `prism` through the Rust type system (constraint TC-04, ADR-006).

The contract has the following clauses, each enforced as a Rust trait
bound or sealed-type constraint:

| Clause                                                                          | Bound / constraint                                                                                                                                                                                                                                                                                                                                |
|---------------------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Every input to the principal data path MUST be a `Datum`.                       | `pipeline::run` accepts only `Validated<CompileUnit, _>`. `Validated` is sealed; the only way to obtain one is by passing a `Datum` through `CompileUnitBuilder`. `Datum` is sealed; the only way to obtain one is through a `Grounding` impl.                                                                                                    |
| Every output of the principal data path MUST be a `Grounded<T>` plus a `Trace`. | `` pipeline::run’s return type is `(Grounded<T>, Trace) ``. Both are sealed.                                                                                                                                                                                                                                                                      |
| Every certificate emission MUST go through the principal data path.             | `Certified<C>` is sealed in `prism`. Its constructor is `pub(crate)` to `prism`; the only paths to obtain one are `pipeline::run` (returning a `Grounded<T>` from which a `Certified<GroundingCertificate>` can be derived) and `certify_from_trace` (returning a `Certified<GroundingCertificate>` from a trace; re-exported by `prism-verify`). |
| Substitution-axis selections MUST satisfy \`prism’s bounds.                     | `pipeline::run` is generic over `H: HostTypes + HostBounds + Hasher`; the application author’s selection must satisfy these bounds, which are declared by `prism`.                                                                                                                                                                                |
| `ConstrainedTypeShape` impls MUST be const-evaluable.                           | The shape proc-macros (which live in `` uor-foundation’s internal proc-macro sub-crate, reached through `prism’s vocabulary re-exports) emit `const fn validate_const() `` for each `ConstrainedTypeShape` impl; failure of the const-evaluation is a compile error. `prism` declares the bound that the const-fn satisfies.                      |

A Rust source file that violates any of these clauses fails to compile.
Compilation succeeds if and only if all clauses hold.

## Operation Declaration

Operations in Prism are declarative, not imperative. The application
author specifies **what** operation a given type or value satisfies;
`prism` ships the vocabulary in which the specification is written.
`prism` does NOT ship operations themselves. This separation is
normative.

The vocabulary `prism` provides for operation declaration includes:

- Combinators that compose `uor-foundation::PrimitiveOp` discriminants
  into operation expressions. Every operation declaration ultimately
  reduces to a composition of `PrimitiveOp` discriminants; the
  combinators are how the composition is built.

- Type-level constraints that the Rust toolchain enforces against
  operation declarations at compile time. An operation declaration that
  does not type-check at the bound `prism` declares is rejected by
  `rustc`.

- Witnessing scaffolds that emit type-witness values for operation
  declarations to compose with the principal data path’s seal regime.

The architectural commitment is that **every** operation reachable
inside a Prism executable is the composition of `PrimitiveOp`
discriminants from `` uor-foundation’s `primitives `` component. There
is no path through which an author can introduce a primitive operation
into Prism’s vocabulary; the primitive set is closed at the
`uor-foundation` layer (constraint TC-01, ADR-013). The author can
declare arbitrarily complex operations by composing primitives, but
cannot extend the primitive set itself.

Specific declaration syntax is left to
`` prism’s implementation, as long as the semantic commitment holds. Two implementations of `prism ``
may differ in their declaration syntax while both satisfying the
architectural commitment that all declared operations are compositions
of `uor-foundation::PrimitiveOp` discriminants.

## Closure Under uor-foundation

`prism` is closed under \`uor-foundation’s vocabulary. This is a
normative architectural property:

- Every type `prism` exposes is derived from
  `` uor-foundation’s type-declaration vocabulary. `prism `` introduces
  no primitive types of its own.

- Every operation declaration
  `` prism’s vocabulary admits composes `uor-foundation::PrimitiveOp ``
  discriminants. `prism` introduces no primitive operations of its own.

- The three Prism-mechanism sealed types (`Validated`, `Grounded`,
  `Certified`) are **seals over** \`uor-foundation’s types and the
  trace/certificate wire-format types, not new primitive types — they
  wrap and add invariants but do not introduce new domain content.

Closure has four consequences. First, an `uor-foundation` amendment that
adds a new primitive type or `PrimitiveOp` discriminant cascades through
`prism` (which may need to expose new vocabulary for the addition to be
reachable from authors). This is the primary maintenance coupling
between the two crates and is captured as TR-08 (section 11). Second, no
Prism implementation can extend the primitive set or the
type-declaration vocabulary except by amending `uor-foundation` first;
this is the architectural property that makes UORassembly’s clauses
checkable by examining `uor-foundation` alone. Third, closure makes UOR
addresses determinate. The IRI of every type `prism` ships is
content-deterministic in its constraint declaration — derived from
`` uor-foundation’s vocabulary, not from the Rust type name. Two applications using the same `prism ``
standard type produce values with the same UOR IRI. This is what makes
`` prism’s standard library a canonical UOR-address surface (ADR-017): the standard types are not just ergonomic Rust names, they are the canonical declarations applications and schema-import tools target so that traces and certificates address consistently across the ecosystem. Fourth, closure makes the standard library convenience rather than constraint. Authors are not limited to the types `prism ``
ships in its standard library; through
`` prism’s re-exports of `uor-foundation’s type-declaration vocabulary, authors declare their own types using the same `ConstrainedTypeShape ``,
`Grounding`, and shape-macro surface the standard library is built from.
Author-declared types are first-class Prism types: they receive
content-deterministic IRIs, traverse the same principal data path, are
subject to the same UORassembly enforcement, and are sealed with the
same discipline as standard library types. The standard library is
convenience for common shapes; the vocabulary is what gives authors
capability.

Closure is enforced by the structure of
`` prism’s components: the `vocabulary re-exports `` component is the
only path through which
`` prism’s other components reach `uor-foundation’s types; any new type `prism ``
adds to its standard library must compose existing re-exported
vocabulary. The closure property is normatively asserted (ADR-013) and a
Prism implementation in which `prism` introduces a primitive type or
`PrimitiveOp` discriminant of its own is not a Prism implementation.

## Cross-Crate Construction Surface

`uor-foundation` exposes a set of `pub` mint primitives — `mint_datum`,
`mint_triad`, `mint_derivation`, `mint_freerank`,
`mint_product_witness`, `mint_coproduct_witness`,
`mint_cartesian_witness` — that are the cross-crate construction surface
for the four UOR-domain sealed types. Each mint primitive takes
type-level-validated inputs and internally calls a `pub(crate)`
constructor of the corresponding sealed type within
`` uor-foundation’s `enforcement `` component.

The architectural commitment is that
`` prism’s pipeline is the only sanctioned caller of these mint primitives (ADR-016). The commitment is normative; it is not a Rust-language access restriction. Any code with `uor-foundation ``
in its dependency graph can syntactically call the mint primitives. The
commitment is what makes the call-site enforcement of TC-02
cross-crate-meaningful: a Prism implementation in which any code other
than \`prism’s pipeline calls a mint primitive is not a Prism
implementation.

Why a `pub` mint primitive rather than `pub(crate)` plus a friend-module
re-export? Rust has no friend-module mechanism that could grant `prism`
privileged access to `` uor-foundation’s `pub(crate) `` constructors.
The two crates are separate compilation units; `prism` cannot reach
`` uor-foundation’s `pub(crate) `` items by language construct. The mint
primitives are the language-level workaround: `pub` to satisfy Rust’s
visibility rules for cross-crate access; architecturally restricted by
the commitment.

This contrasts with the three Prism-mechanism sealed types (`Validated`,
`Grounded`, `Certified`), which are sealed in `prism` itself. For those,
the constructors are `pub(crate)` to `prism` and there is no cross-crate
construction surface —
`` prism’s pipeline and replay are the only callers because they are the only code in `prism ``
that needs to construct these types. No architectural commitment beyond
Rust’s visibility is required for that group; the cross-crate commitment
is needed only for the UOR-domain four.

## *\<Concept 1\>*

## *\<Concept 2\>*

## *\<Concept n\>*
