# Architecture Decisions

This chapter records the architecturally significant decisions that
shape Prism. Each decision is documented as an Architecture Decision
Record (ADR) following the Nygard format: title, status, context,
decision, consequences. ADRs are appended in chronological order as
decisions are taken; an ADR is never deleted, only superseded by a later
ADR that links back to it.

## ADR-001 — Prism is the system; the three crates are its realization

**Status**: Accepted.

**Context**: The architecture being specified must be named, and its
realization in code must be identified. Two distinct concerns exist: the
abstract system (what is being specified) and its concrete realization
(what code conforms to the specification).

**Decision**: The system specified by this wiki is named Prism. Prism is
realized by exactly three Rust crates: `uor-foundation`,
`uor-foundation-sdk`, and `uor-foundation-verify`. Throughout this wiki,
the system is referred to as Prism; the crates are referred to by their
published crate names with no prose abbreviation.

**Consequences**: The wiki specifies Prism as a system; conformance is
determined against the wiki, not against any of the three crates'
current source. The three crates collectively realize Prism; they are
accountable to the wiki, not the reverse. Future Prism realizations in
other crate decompositions or other languages are admissible if and only
if they satisfy this wiki’s specification.

## ADR-002 — The boundary properties are normative

**Status**: Accepted.

**Context**: Prism has cross-boundary behavior involving the application
author, the application user, and the Rust toolchain. The set of
guarantees Prism makes at this boundary determines what conformance
means.

**Decision**: Six properties hold normatively at every Prism boundary,
enumerated in section 2 (Architecture Constraints) as TC-01 through
TC-06: (TC-01) zero-cost runtime, (TC-02) sealing of certified types,
(TC-03) singularity of the principal data path, (TC-04) UORassembly
bilateral compile-time enforcement, (TC-05) replayability without
deciders or hashing, and (TC-06) no application-author infrastructure.
Section 3 (Cross-boundary Properties) collapses TC-02 and TC-03 into a
single Sealing property when listing the architectural commitments per
boundary, because path-singularity is what gives the seal architectural
meaning; this restatement does not weaken either constraint.

**Consequences**: A conforming implementation MUST satisfy all six.
Implementations that satisfy five of the six are not Prism
implementations; the wiki does not admit partial conformance.

## ADR-003 — Verification is local-by-construction

**Status**: Accepted.

**Context**: The application user, having received an output and a
`Trace` from the application author, must be able to verify the output.
Two architectures admit verification: server-mediated (the user calls a
centralized service that re-derives the certificate) and local (the user
runs verification code on their own hardware).

**Decision**: Verification is local. `uor-foundation-verify` is a Rust
crate the user (or a third party they trust) imports into their own
crate; the verifier executable runs on the user’s hardware. The verifier
MUST NOT invoke the author’s deciders and MUST NOT invoke any
cryptographic hash function — the content fingerprint is data carried by
the trace.

**Consequences**: There is no centralized verification authority. The
user’s verification depends on no service operated by the application
author or by any third party. Verification has the same shape as
execution: local, on the user’s device, at full hardware speed. A
trade-off is that the user must compile or obtain a verification
executable themselves; Prism is silent on how that executable reaches
the user, by symmetry with how it is silent on how the application’s
executable reaches them (ADR-004).

**Rejected alternative**: A hosted verification service operated by the
framework or by application authors. Rejected because it introduces a
centralized infrastructure dependency that violates the
no-author-infrastructure constraint (TC-06) and creates a single point
of failure for verification.

## ADR-004 — The distribution channel is external to Prism’s specification

**Status**: Accepted.

**Context**: The application author’s executable must reach the
application user. The mechanism by which it reaches them is a real
concern in the system context.

**Decision**: The distribution channel is external to Prism. Prism does
not specify, require, or interact with any distribution mechanism. The
author and user agree on a distribution channel of their choosing — a
release page, a package registry, a peer-to-peer network, a signed Git
repository, removable media, or any other mechanism. The channel does
not appear as an actor in the Level 1 system context (section 3); it is
acknowledged in prose but is not in the C4 diagram, because Prism has no
boundary flow with it.

**Consequences**: Prism is silent on distribution. Applications built on
Prism may select any distribution mechanism that suits their domain,
including decentralized mechanisms, without the architecture imposing a
centralized requirement. The cost is that distribution security,
integrity, and availability are concerns the application author solves
through whatever mechanism they select; Prism contributes nothing to
these concerns.

**Rejected alternative**: Specifying distribution as part of Prism
(e.g., requiring signed releases, specifying a registry format,
requiring a content-addressable distribution mechanism). Rejected
because distribution is orthogonal to the system properties Prism
specifies; including it would constrain applications without
architectural benefit.

## ADR-005 — Decompose Prism into three crates: foundation, SDK, verify

**Status**: Accepted.

**Context**: Prism has three architecturally distinct concerns: defining
the principal data path types and trait surface, enforcing the
UORassembly contract at compile time, and validating produced traces.
These concerns have distinct consumers: the foundation is consumed by
both the SDK and the verifier; the SDK is consumed by the application
author; the verifier is consumed by the application user. Combining them
into fewer crates would force consumers to depend on machinery they do
not use.

**Decision**: Prism is realized by exactly three Rust crates:
`uor-foundation`, `uor-foundation-sdk`, and `uor-foundation-verify`. The
foundation is the smallest crate that defines the principal data path;
the SDK is the crate that enforces UORassembly; the verifier is the
crate the application user imports for replay. Each consumer depends on
the minimal subset of Prism’s machinery it needs.

**Consequences**: The application user, who runs only verification,
depends on `uor-foundation-verify` and transitively on parts of
`uor-foundation`, but not on `uor-foundation-sdk` (which contains
compile-time-only enforcement machinery the user never invokes). The
application author depends on `uor-foundation-sdk` and transitively on
`uor-foundation`, but not on `uor-foundation-verify` (which they do not
invoke during execution). The split keeps each consumer’s compile-time
and runtime dependency graphs minimal.

**Rejected alternative**: A single `uor-foundation` crate with feature
flags for SDK and verify functionality. Rejected because feature-flagged
crates produce one Cargo dependency that both author and user must
depend on, with the user’s `verify` feature pulling in machinery the
author’s `sdk` feature provides at compile time only. Cargo’s feature
unification across the workspace makes this brittle; separate crates
make the boundaries explicit and the dependency direction unambiguous.

## ADR-006 — UORassembly is enforced bilaterally at compile time through the Rust type system

**Status**: Accepted.

**Context**: The UORassembly contract specifies type-level constraints
any Rust source compiling to a Prism executable must satisfy (constraint
TC-04). Two architectural choices determine how the contract is
enforced: where the enforcement happens (compile time vs runtime) and on
which sides of which boundaries (unilateral vs bilateral).

**Decision**: UORassembly is enforced exclusively at compile time,
exclusively through the Rust type system, and bilaterally — meaning it
holds across both the boundary between `uor-foundation` and
`uor-foundation-sdk` and the boundary between `uor-foundation-sdk` and
the application author’s crate. `uor-foundation-sdk` declares trait
bounds, sealed types, and type-level constraints; both `uor-foundation`
and the author’s crate MUST satisfy them. If either does not, `rustc`
rejects the source.

**Consequences**: There is no runtime UORassembly check. The produced
executable contains no validation code, no assertion machinery, no
type-tag inspection — these would all violate constraint TC-01’s
zero-cost runtime requirement. The bilateral enforcement prevents drift
on either side: the foundation cannot drift from what the SDK requires,
and the author’s code cannot drift from what the SDK exposes. The cost
is that the SDK’s bounds are part of its public API; changing them
changes what conforming foundations and conforming author crates look
like, and is therefore an architecturally significant decision that
requires its own ADR.

**Rejected alternative 1**: Runtime enforcement via assertions or
panics. Rejected because it violates TC-01.

**Rejected alternative 2**: Unilateral enforcement (SDK checks author’s
crate only, foundation is trusted). Rejected because it admits
foundation drift — a future foundation version could diverge from what
the SDK requires without being detected at compile time, breaking
conforming applications silently.

**Rejected alternative 3**: External tooling (a `cargo`-integrated
linter or static analyzer that runs UORassembly checks separately).
Rejected because it depends on tooling beyond the Rust toolchain itself;
compilation would succeed for non-conforming code, with violations
caught only by a separately-invoked tool. The Rust type system provides
the necessary expressive power to encode the contract directly; external
tooling adds dependencies without adding correctness.

## ADR-007 — Substitution axes are allocated across the three crates: foundation defines, SDK bounds, author selects

**Status**: Accepted.

**Context**: Prism has three substitution axes: `HostTypes` (host data
representations), `HostBounds` (capacity bounds), `Hasher`
(content-addressing function). Each axis must be substitutable by the
application author, must not introduce runtime variation, and must be
enforceable at compile time. Where each axis’s contract is defined,
where its bounds are declared, and where its implementation is selected
determines whether these properties hold.

**Decision**: Each substitution axis is allocated across the three
crates in a fixed three-position pattern:

- `uor-foundation` defines the trait that names the axis (`HostTypes`,
  `HostBounds`, `Hasher`). The trait specifies the contract any
  implementation MUST satisfy.

- `uor-foundation-sdk` declares the bound the trait MUST satisfy,
  expressed against the trait the foundation defined. The bound is what
  `uor-foundation` MUST conform to and what the application author’s
  selection MUST satisfy.

- The application author’s crate selects the implementation, by passing
  a concrete type (e.g., `DefaultHostTypes`, or a custom type the author
  provides) into the SDK’s bounded surface. The selection is the only
  point at which variation actually occurs.

**Consequences**: An implementation of any axis can be substituted only
by the author and only at the author’s compile time. The foundation
cannot vary on the author’s behalf; the SDK cannot vary on the author’s
behalf; both are fixed at the architecture’s level. The author’s
selection is bounded by the SDK’s declared bounds; a selection that does
not satisfy the bounds is a compile error in the author’s crate. This
makes substitution rigid in the right way: variation is structural (the
axis as a whole), not parametric (no per-application customization
beyond axis selection).

**Rejected alternative 1**: Define the axes in `uor-foundation-sdk`
rather than `uor-foundation`. Rejected because the foundation’s
principal data path types (`Datum`, `Validated`, `Grounded`) reference
these axes in their own type signatures; if the axes were in the SDK,
the foundation could not specify these types without depending on the
SDK, which would invert the dependency direction.

**Rejected alternative 2**: A single substitution axis (a "host" trait
combining all three concerns). Rejected because the three axes have
distinct contracts: `HostTypes` is about data representation,
`HostBounds` is about capacity, `Hasher` is about content addressing.
Combining them would force an author who needs to substitute one to also
re-implement the other two; keeping them separate keeps each
substitution point minimal.

## ADR-008 — Trace wire format is normative

**Status**: Accepted.

**Context**: The trace’s wire format is the byte-level representation
that crosses the boundary between the application author’s executable
and the application user. Cross-implementation interoperability for
replay verification depends on the format being stable.

**Decision**: The trace wire format is specified normatively in section
8 (Cross-cutting Concepts, Trace Wire Format). The format includes: the
`format_version` field (must equal `TRACE_REPLAY_FORMAT_VERSION`), the
sequence of `TraceEvent` values with length-prefixed payloads, the
`ContentFingerprint` carried by the trace, and the `hasher_identifier`.
The encoding is little-endian throughout, with length prefixes that
allow forward-compatible payload extension while preserving strict
variant validation.

**Consequences**: A non-Rust verifier implementation can be written
against the format specification without reading \`uor-foundation’s
source code. The format is part of the architecture, not an
implementation choice; changing it is a normative architectural change
that requires its own ADR. The length-prefix-on-events discipline allows
new event payload data to be added in future format versions without
breaking existing verifiers, while still rejecting events with
unrecognized variant discriminants.

**Rejected alternative**: Specifying only the contract the format
satisfies (replayability, no decider invocation, hasher-substrate
independence) and treating the byte-level specifics as implementation
discretion. Rejected because the contract alone does not give a non-Rust
verifier implementation the information needed to interoperate;
cross-implementation interop requires the byte-level format to be
normatively specified.

## ADR-009 — Certificate format is normative

**Status**: Accepted.

**Context**: The certificate format is the byte-level representation of
a `Certificate` value as it appears inside `Certified<C>`. Like the
trace wire format, cross-implementation interoperability depends on it.

**Decision**: The certificate wire format is specified normatively in
section 8 (Cross-cutting Concepts, Certificate Format). A `Certificate`
is a tuple of `kind: CertificateKind` and
`addresses: Sequence<ContentAddress>`. Each `ContentAddress` is
`(ContentFingerprint, hasher_identifier: u32)`. The wire encoding is
little-endian, length-prefixed, variant-discriminator-prefixed.

**Consequences**: The certificate format is fixed across
implementations. Two `Grounded<T>` values produced by the same author
with different hasher selections produce different `ContentAddress`
values, which prevents cross-hasher fingerprint collisions from being
treated as equality. The format is forward-compatible by the same
length-prefix discipline as the trace.

**Rejected alternative**: Embedding the hasher identifier inside the
`ContentFingerprint` rather than carrying it as a sibling field of
`ContentAddress`. Rejected because the fingerprint’s bit-width is
variable within `[FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES]`;
combining it with a fixed-width identifier in one byte sequence would
either fix the fingerprint width (losing one substitution axis) or
create an awkward variable-prefix encoding.

## ADR-010 — Hashing substrate contract specifies determinism, fixed width, and idempotence under truncation

**Status**: Accepted.

**Context**: `Hasher` is one of the three substitution axes. The
contract any conforming `Hasher` impl must satisfy determines what kinds
of hash functions can be substituted and what guarantees the
foundation’s content addressing carries.

**Decision**: A conforming `Hasher` impl MUST satisfy four properties
(specified in section 8): output is a fixed number of bytes within
`[FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES]`; output is
deterministic (no hidden state, no time, no randomness); the impl
carries a `u32` identifier distinct from every other recognized impl;
the impl is idempotent under truncation (truncating output to a prefix
preserves a useful collision-resistance property at that width).

**Consequences**: BLAKE3, SHA-256, BLAKE2b, FNV-1a, and similar
implementations can be `Hasher` impls if they satisfy these properties;
cryptographic hash functions trivially do. The truncation-idempotence
property allows the foundation to specify content fingerprints at the
substituted width without requiring the hasher to know the width in
advance, which simplifies the substitution.

**Rejected alternative**: Specifying a single recommended hash function
(e.g., requiring BLAKE3). Rejected because constraint TC-05 requires
substrate-agnostic hashing; recommending one function would not affect
substitution but would create the false impression that other functions
are second-class.

## ADR-011 — Sealing is enforced by Rust visibility rules alone

**Status**: Accepted.

**Context**: Constraint TC-02 requires that the seven sealed types
(`Validated`, `Grounded`, `Certified`, `Triad`, `Derivation`,
`FreeRank`, `Datum`) be unconstructable by code outside `uor-foundation`
except through the principal data path. The mechanism by which
"unconstructable" is enforced determines whether the seal is bypassable.

**Decision**: Sealing is enforced exclusively by Rust’s visibility
rules: each sealed type’s fields are `pub(crate)`; each sealed type’s
constructor functions are `pub(crate) fn`. There is no runtime sentinel,
no token type, no checksum, no other mechanism. The Rust compiler is the
entire enforcement mechanism (specified in section 8, Sealing
Discipline).

**Consequences**: The seal cannot be bypassed except by writing source
code inside `uor-foundation` itself (which is the foundation’s own
surface, not an external bypass). External crates including
`uor-foundation-sdk` and `uor-foundation-verify` cannot construct sealed
values directly; the foundation provides them through `pipeline::run`
and `certify_from_trace` only. This is the strongest enforcement
mechanism Rust offers; it requires no runtime cost (consistent with
TC-01).

**Rejected alternative 1**: Runtime sentinel values inside sealed
structs. Rejected because they introduce runtime cost (constraint TC-01
violation) and can be reconstructed by any code that knows the
sentinel’s expected value.

**Rejected alternative 2**: Token-type sealing (a constructor that
requires a token only the foundation can produce). Rejected because
tokens leak through `Result` and `Option` surfaces in subtle ways and
add a layer of indirection that does not strengthen the seal.
