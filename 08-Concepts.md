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
| `events`            | Sequence of `TraceEvent` | Length MUST NOT exceed `TRACE_MAX_EVENTS`. The events appear in the order in which the principal data path produced them.                                                                                                                                                             |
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
| `DatumAdmitted`          | `ContentFingerprint` of the admitted `Datum`                       | Confirm the fingerprint width is in `[FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES]`.                                                                                                                              |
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

The seven sealed types (`Validated`, `Grounded`, `Certified`, `Triad`,
`Derivation`, `FreeRank`, `Datum`) are sealed by Rust’s visibility rules
alone (section 5, Level 3 Whitebox: enforcement). The discipline is:

- Each sealed type is defined as a `pub struct` in the `enforcement`
  component.

- Each sealed type’s fields are `pub(crate)`. They are nameable from
  inside `uor-foundation` but not from outside.

- Each sealed type has constructor functions of `pub(crate) fn`
  visibility. They are callable from inside `uor-foundation` but not
  from outside.

- The principal data path’s stages, also implemented in
  `uor-foundation`, are the only callers of these constructors. There is
  no public path through which external code can invoke them.

- The single sanctioned path through which an external consumer obtains
  a sealed value is `pipeline::run` (for the application author) or
  `certify_from_trace` (for the application user), both of which return
  sealed values that the foundation has constructed internally.

This discipline is enforced exclusively at the Rust visibility level. It
is what constraint TC-02 specifies and what ADR-006 commits to. There is
no other mechanism — no runtime check, no token type, no checksum.

## Hashing Substrate Contract

`Hasher` is one of the three substitution axes (section 2). The contract
any conforming `Hasher` impl MUST satisfy:

| Aspect                       | Specification                                                                                                                                                                                                                                                                                                                       |
|------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Output width                 | The hasher’s output MUST be a fixed number of bytes within the range `[FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES]`. The width is a constant of the hasher’s implementation; one hasher implementation always produces fingerprints of one fixed width.                                                                           |
| Determinism                  | Repeated invocation on the same input MUST produce the same output bytes. The hasher MUST NOT depend on hidden state, time, randomness, or any input not explicitly provided.                                                                                                                                                       |
| Identifier                   | The hasher MUST have a `u32` identifier, distinct from every other `Hasher` impl the wider ecosystem might recognize. This identifier appears in traces and content addresses; cross-implementation interoperability requires that two `Hasher` impls with the same identifier produce identical output bytes for identical inputs. |
| Idempotence under truncation | The hasher’s full-width output MUST be such that truncation to any prefix of the output preserves a useful collision-resistance property at that width. (This permits the foundation to specify content fingerprints at the substituted width without requiring the hasher to know the width in advance.)                           |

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

`uor-foundation` and `uor-foundation-verify` are `#![no_std]` by
default. `uor-foundation-sdk` is a proc-macro crate and is not subject
to `#![no_std]` (proc-macros run at compile time in the toolchain’s host
environment).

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
  without modification of `uor-foundation` or `uor-foundation-verify`.

The `#![no_std]` posture does not constrain the application author. An
author who needs `std` in their crate enables it freely; the
foundation’s `#![no_std]` posture does not propagate to the author’s
crate.

## Feature Flags

`uor-foundation` and `uor-foundation-verify` MUST expose feature flags
that are additive (enabling a feature does not change the behavior of
code that does not depend on the feature) and MUST follow Cargo’s
feature-unification rules.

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
by `uor-foundation-sdk` through the Rust type system (constraint TC-04,
ADR-006).

The contract has the following clauses, each enforced as a Rust trait
bound or sealed-type constraint:

| Clause                                                                          | Bound / constraint                                                                                                                                                                                                                                                                                               |
|---------------------------------------------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Every input to the principal data path MUST be a `Datum`.                       | `pipeline::run` accepts only `Validated<CompileUnit, _>`. `Validated` is sealed; the only way to obtain one is by passing a `Datum` through `CompileUnitBuilder`. `Datum` is sealed; the only way to obtain one is through a `Grounding` impl.                                                                   |
| Every output of the principal data path MUST be a `Grounded<T>` plus a `Trace`. | `` pipeline::run’s return type is `(Grounded<T>, Trace) ``. Both are sealed.                                                                                                                                                                                                                                     |
| Every certificate emission MUST go through the principal data path.             | `Certified<C>` is sealed. Its constructor is `pub(crate)` to `uor-foundation`; the only paths to obtain one are `pipeline::run` (returning a `Grounded<T>` from which a `Certified<GroundingCertificate>` can be derived) and `certify_from_trace` (returning a `Certified<GroundingCertificate>` from a trace). |
| Substitution-axis selections MUST satisfy the SDK’s bounds.                     | `pipeline::run` is generic over `H: HostTypes + HostBounds + Hasher`; the application author’s selection must satisfy these bounds, which are declared by the SDK.                                                                                                                                               |
| `ConstrainedTypeShape` impls MUST be const-evaluable.                           | The SDK’s macros emit `const fn validate_const()` for each `ConstrainedTypeShape` impl; failure of the const-evaluation is a compile error.                                                                                                                                                                      |

A Rust source file that violates any of these clauses fails to compile.
Compilation succeeds if and only if all clauses hold.

## *\<Concept 1\>*

## *\<Concept 2\>*

## *\<Concept n\>*
