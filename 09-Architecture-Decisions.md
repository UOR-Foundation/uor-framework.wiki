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
realized by exactly three Rust crates: `uor-foundation`, `prism`, and
`prism-verify`. Throughout this wiki, the system is referred to as
Prism; the crates are referred to by their published crate names with no
prose abbreviation.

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

**Decision**: Verification is local. `prism-verify` is a Rust crate the
user (or a third party they trust) imports into their own crate; the
verifier executable runs on the user’s hardware. The verifier MUST NOT
invoke the author’s deciders and MUST NOT invoke any cryptographic hash
function — the content fingerprint is data carried by the trace.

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

## ADR-005 — Decompose Prism into three crates

**Status**: Accepted.

**Context**: Prism has three architecturally distinct concerns. (a) UOR
vocabulary: the substrate, the type-declaration vocabulary, the four
UOR-domain sealed types, the wire-format type definitions, the mint
primitives. (b) Prism runtime: the pipeline, the three Prism-mechanism
sealed types, the operation-declaration vocabulary, the standard type
library. (c) Replay surface: a thin façade re-exporting the relevant
subset for verification consumers. The three concerns have distinct
consumers: the substrate is consumed by both the runtime and the replay
surface; the runtime is consumed by the application author; the replay
surface is consumed by the application user. Combining any two would
conflate substrate vocabulary with runtime mechanism, or runtime
mechanism with verification surface, and force users of any single
concern to depend on the others.

**Decision**: Prism is realized by exactly three Rust crates:
`uor-foundation`, `prism`, and `prism-verify`. `uor-foundation` is the
substrate; `prism` is the Prism runtime (pipeline + Prism-mechanism
seals + operation-declaration vocabulary + standard type library) closed
under `uor-foundation`'s vocabulary; `prism-verify` is the replay
surface — a thin façade re-exporting `prism`'s `certify_from_trace` and
`Certified`, and `uor-foundation`'s wire-format types. Each consumer
depends on the minimal subset of Prism’s machinery it needs.

**Consequences**: The application user, who runs only verification,
depends on `prism-verify` and transitively on `prism` (for
`certify_from_trace`) and `uor-foundation` (for wire-format types), but
not on the rest of `prism`'s pipeline runtime that the user never
invokes. The application author depends on `prism` (which re-exports
`uor-foundation`'s vocabulary so the author imports only one crate) and
transitively on `uor-foundation`, but not on `prism-verify` (which they
do not invoke during execution). The split keeps each consumer’s
compile-time and runtime dependency graphs minimal and makes the
boundary between substrate and runtime explicit.

**Rejected alternative**: A single `uor-foundation` crate with feature
flags for runtime and verify functionality. Rejected because
feature-flagged crates produce one Cargo dependency that both author and
user must depend on, with the user’s `verify` feature pulling in
pipeline machinery the user never invokes. Cargo’s feature unification
across the workspace makes this brittle; separate crates make the
boundaries explicit and the dependency direction unambiguous.

## ADR-006 — UORassembly is enforced bilaterally at compile time through the Rust type system

**Status**: Accepted.

**Context**: The UORassembly contract specifies type-level constraints
any Rust source compiling to a Prism executable must satisfy (constraint
TC-04). Two architectural choices determine how the contract is
enforced: where the enforcement happens (compile time vs runtime) and on
which sides of which boundaries (unilateral vs bilateral).

**Decision**: UORassembly is enforced exclusively at compile time,
exclusively through the Rust type system, and bilaterally — meaning it
holds across both the boundary between `uor-foundation` and `prism` and
the boundary between `prism` and the application author’s crate. `prism`
declares trait bounds, sealed types, and type-level constraints; both
`uor-foundation` and the author’s crate MUST satisfy them. If either
does not, `rustc` rejects the source.

**Consequences**: There is no runtime UORassembly check. The produced
executable contains no validation code, no assertion machinery, no
type-tag inspection — these would all violate constraint TC-01’s
zero-cost runtime requirement. The bilateral enforcement prevents drift
on either side: `uor-foundation` cannot drift from what `prism` requires
(foundation-side check), and the application author’s code cannot drift
from what `prism` exposes (author-side check). The cost is that
`prism`'s bounds are part of its public API; changing them changes what
conforming foundations and conforming author crates look like, and is
therefore an architecturally significant decision that requires its own
ADR.

**Rejected alternative 1**: Runtime enforcement via assertions or
panics. Rejected because it violates TC-01.

**Rejected alternative 2**: Unilateral enforcement (`prism` checks
author’s crate only, `uor-foundation` is trusted). Rejected because it
admits foundation drift — a future `uor-foundation` version could
diverge from what `prism` requires without being detected at compile
time, breaking conforming applications silently.

**Rejected alternative 3**: External tooling (a `cargo`-integrated
linter or static analyzer that runs UORassembly checks separately).
Rejected because it depends on tooling beyond the Rust toolchain itself;
compilation would succeed for non-conforming code, with violations
caught only by a separately-invoked tool. The Rust type system provides
the necessary expressive power to encode the contract directly; external
tooling adds dependencies without adding correctness.

## ADR-007 — Substitution axes are allocated across the three crates: foundation defines, prism bounds, author selects

**Status**: Accepted.

**Context**: Prism has three substitution axes: `HostTypes` (host data
representations), `HostBounds` (every capacity bound that varies along
the principal data path: fingerprint output width range, trace
event-count ceiling, the bit-width ceiling for algebraic levels, and any
further capacity carried by sealed values), `Hasher` (content-addressing
function). Each axis must be substitutable by the application author,
must not introduce runtime variation, and must be enforceable at compile
time. Where each axis’s contract is defined, where its bounds are
declared, and where its implementation is selected determines whether
these properties hold.

**Decision**: Each substitution axis is allocated across the three
crates in a fixed three-position pattern:

- `uor-foundation` defines the trait that names the axis (`HostTypes`,
  `HostBounds`, `Hasher`). The trait specifies the contract any
  implementation MUST satisfy.

- `prism` declares the bound the trait MUST satisfy, expressed against
  the trait the foundation defined. The bound is what `uor-foundation`
  MUST conform to and what the application author’s selection MUST
  satisfy.

- The application author’s crate selects the implementation, by passing
  a concrete type (e.g., `DefaultHostTypes`, or a custom type the author
  provides) into `prism`'s bounded surface. The selection is the only
  point at which variation actually occurs.

The third position generalizes per ADR-030: the original `Hasher` trait
becomes one axis among many declared via the `axis!` SDK macro, and the
substitution-axis triple’s third position becomes `A: AxisTuple` — a
tuple of axis trait selections each impl’d on `AxisExtension`. `Hasher`
itself is declared by the prism-crypto standard-library sub-crate (per
ADR-031) as `HashAxis`, with concrete impls (Sha256Hasher, Blake3Hasher,
etc.) provided by the same sub-crate. ADR-036 strengthens the
third-position bound from `A: AxisTuple` to `A: AxisTuple + Hasher` (the
canonical hash axis bound is carried through the tuple so resolver-bound
substrate operations parameterized by `H: Hasher` can consume the
model’s canonical hash axis type-associatedly via
`<A as Hasher>::initial()`). ADR-036 also introduces a **fourth**
model-declaration substrate parameter `R: ResolverTuple` (defaulting to
`NullResolverTuple`) that parallels AxisTuple structurally but carries
per-value content provision (resolver instances threaded as a value
reference) rather than per-domain operation kernels (axis methods
invoked type-associatedly). The architectural commitment is the
three-axis substitution structure plus the fourth substrate parameter;
the AxisTuple’s specific arity and member impls + the ResolverTuple’s
specific resolver selections are application-side choices at the model
declaration site.

**Consequences**: An implementation of any axis can be substituted only
by the author and only at the author’s compile time. The foundation
cannot vary on the author’s behalf; `prism` cannot vary on the author’s
behalf; both are fixed at the architecture’s level. The author’s
selection is bounded by `prism`'s declared bounds; a selection that does
not satisfy the bounds is a compile error in the author’s crate. This
makes substitution rigid in the right way: variation is structural (the
axis as a whole), not parametric (no per-application customization
beyond axis selection). The three-position pattern (foundation defines,
prism bounds, author selects) is structurally parallel to the
three-layer algebraic closure (substrate / prism / implementation;
ADR-024) but not identical: the three positions concern **who specifies
which axis-related artifact**, while the three closures concern **which
operator set is closed at which level**. Both patterns coexist; the
closures inherit the axis-position pattern’s parametric scaling, but the
closure boundaries are operator-set-defined rather than
axis-position-defined.

**Rejected alternative 1**: Define the axes in `prism` rather than
`uor-foundation`. Rejected because the dependency direction would
invert: `uor-foundation`'s UOR-domain types and wire-format types
reference these axes in their own type signatures; if the axes were in
`prism`, `uor-foundation` could not specify these types without
depending on `prism`, which would make `uor-foundation` no longer the
substrate. The substrate is what defines the axis traits; the runtime is
what binds them.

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
variant validation. The wire format is **defined** (as data definitions)
in `uor-foundation`'s `bridge` component; **produced** by `prism`'s
pipeline; **consumed** by `prism-verify`'s re-export of `prism`'s
`certify_from_trace`.

**Consequences**: A non-Rust verifier implementation can be written
against the format specification without reading `uor-foundation`'s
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
little-endian, length-prefixed, variant-discriminator-prefixed. Like the
trace wire format (ADR-008), the certificate wire format is **defined**
in `uor-foundation`'s `bridge` component; **produced** by `prism`'s
pipeline at the certificate-emission stage; **consumed** by
`prism-verify`'s re-export of `prism`'s `certify_from_trace`.

**Consequences**: The certificate format is fixed across
implementations. Two `Grounded<T>` values produced by the same author
with different hasher selections produce different `ContentAddress`
values, which prevents cross-hasher fingerprint collisions from being
treated as equality. The format is forward-compatible by the same
length-prefix discipline as the trace.

**Rejected alternative**: Embedding the hasher identifier inside the
`ContentFingerprint` rather than carrying it as a sibling field of
`ContentAddress`. Rejected because the fingerprint’s bit-width is
variable within the byte-width range carried by the application’s
selected `HostBounds`; combining it with a fixed-width identifier in one
byte sequence would either fix the fingerprint width (collapsing one
substitution axis) or create an awkward variable-prefix encoding.

## ADR-010 — Hashing substrate contract specifies determinism, fixed width, and idempotence under truncation

**Status**: Accepted.

**Context**: `Hasher` is one of the three substitution axes. The
contract any conforming `Hasher` impl must satisfy determines what kinds
of hash functions can be substituted and what guarantees the
foundation’s content addressing carries.

**Decision**: A conforming `Hasher` impl MUST satisfy four properties
(specified in section 8): output is a fixed number of bytes within the
byte-width range carried by the application’s selected `HostBounds`;
output is deterministic (no hidden state, no time, no randomness); the
impl carries a `u32` identifier distinct from every other recognized
impl; the impl is idempotent under truncation (truncating output to a
prefix preserves a useful collision-resistance property at that width).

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

## ADR-011 — Sealing is enforced by Rust visibility rules alone, split between two crates

**Status**: Accepted.

**Context**: Constraint TC-02 requires that the seven sealed types be
unconstructable by code outside their owning crate except through the
sanctioned paths. The mechanism by which "unconstructable" is enforced
determines whether the seal is bypassable. The seven types split across
two crates by their architectural role: the four UOR-domain types
(`Datum`, `Triad`, `Derivation`, `FreeRank`) live in `uor-foundation`
(substrate); the three Prism-mechanism types (`Validated`, `Grounded`,
`Certified`) live in `prism` (runtime).

**Decision**: Sealing is enforced exclusively by Rust’s visibility rules
in both crates, identically: each sealed type’s fields are `pub(crate)`;
each sealed type’s constructor functions are `pub(crate) fn`. There is
no runtime sentinel, no token type, no checksum, no other mechanism. The
Rust compiler is the entire enforcement mechanism in both crates
(specified in section 8, Sealing Discipline).

For the four UOR-domain types in `uor-foundation`: the `pub(crate)`
constructors are callable only from within `uor-foundation`. Cross-crate
construction goes through `uor-foundation`'s `mint primitives` component
(a separate cross-crate-public surface), which the architectural
commitment in ADR-016 reserves for `prism`'s pipeline as the sole
sanctioned caller.

For the three Prism-mechanism types in `prism`: the `pub(crate)`
constructors are callable only from within `prism`. The only callers are
`pipeline::run` (along the principal data path) and `certify_from_trace`
(during verification, in `prism`'s replay component, re-exported by
`prism-verify`). There is no cross-crate construction surface for this
group.

**Consequences**: The seal for each type cannot be bypassed except by
writing source code inside its owning crate. For the UOR-domain four,
the cross-crate construction surface (mint primitives) is `pub` for
Rust-language reasons; the architectural commitment in ADR-016 is what
makes the call-site enforcement of TC-02 cross-crate-meaningful. For the
Prism-mechanism three, no such commitment is needed because there is no
cross-crate construction at all. This is the strongest enforcement
mechanism Rust offers; it requires no runtime cost (consistent with
TC-01).

**Rejected alternative 1**: Runtime sentinel values inside sealed
structs. Rejected because they introduce runtime cost (constraint TC-01
violation) and can be reconstructed by any code that knows the
sentinel’s expected value.

**Rejected alternative 2**: Token-type sealing (a constructor that
requires a token only the owning crate can produce). Rejected because
tokens leak through `Result` and `Option` surfaces in subtle ways and
add a layer of indirection that does not strengthen the seal.

**Rejected alternative 3**: Sealing all seven types in the same crate.
Rejected because the four UOR-domain types belong to the substrate
(consumed by every Prism implementation regardless of which runtime is
producing values), and the three Prism-mechanism types belong to the
runtime (specific to `prism`'s pipeline implementation). Co-locating
them would force the substrate to carry the runtime’s seal regime,
inverting the dependency direction.

## ADR-012 — Pipeline runtime placement: pipeline lives in `prism`, not `uor-foundation`

**Status**: Accepted.

**Context**: The principal data path’s pipeline (`pipeline::run`) is the
function that consumes a `Validated<CompileUnit, Phase>` and produces a
`Grounded<T>` plus a `Trace`. Two architectural placements are
admissible: the pipeline lives in `uor-foundation` (the substrate that
defines the types it operates on) or the pipeline lives in `prism` (the
runtime that binds the substrate’s types into a working machine). The
choice determines which crate is the substrate (defining vocabulary
only) and which is the runtime (executing operations on the vocabulary).

**Decision**: The pipeline lives in `prism`. `uor-foundation` is purely
a substrate: it owns the type-declaration vocabulary, the four
UOR-domain sealed type definitions, the wire-format type definitions,
the kernel/primitives substrate, and the mint primitives. It does NOT
own a pipeline runtime. `prism` is the runtime: it owns the pipeline,
the three Prism-mechanism sealed types' seal regime, the replay
machinery, the operation-declaration vocabulary, and the standard type
library, all closed under `uor-foundation`'s vocabulary (ADR-013).

**Consequences**: An alternative Prism runtime could in principle be
implemented as a different crate (`prism-2`) that consumes the same
`uor-foundation` substrate and produces values of the same UOR-domain
sealed types via the same mint primitives. The substrate is reusable;
the runtime is the variable layer. `uor-foundation` is also smaller as a
result — it carries only what every conceivable Prism runtime would
need, not the runtime mechanism itself. Application authors and
verification consumers do not perceive this split: the author imports
`prism`, which re-exports `uor-foundation`'s vocabulary; the user
imports `prism-verify`, which re-exports `prism`'s `certify_from_trace`
and `Certified` plus `uor-foundation`'s wire-format types.

**Rejected alternative 1**: The pipeline lives in `uor-foundation`.
Rejected because it conflates substrate and runtime: the substrate’s job
is to define the vocabulary; the runtime’s job is to execute operations
on the vocabulary. Co-locating them in `uor-foundation` would prevent
the substrate from being reused by alternative Prism runtimes, and would
make `uor-foundation` carry runtime mechanism that consumers of the
substrate-only surface (e.g., a verification-only consumer) do not need.

**Rejected alternative 2**: The pipeline is split between
`uor-foundation` (the principal data path’s stages as inert types) and
`prism` (the orchestration). Rejected because it produces an awkward
boundary mid-pipeline; the pipeline is conceptually one function, and
splitting its implementation across two crates produces more brittle
boundaries than placing the entire pipeline in `prism`.

## ADR-013 — Closure of `prism` under `uor-foundation`

**Status**: Accepted.

**Context**: `prism` is the Prism runtime; it sits on top of
`uor-foundation` and produces sealed values consumable by the
application author. Two architectural choices determine `prism`'s
relationship to `uor-foundation`: closure (every type and operation
`prism` exposes is derived from `uor-foundation`'s vocabulary) versus
extension (`prism` may introduce primitive types or `PrimitiveOp`
discriminants of its own, independently of `uor-foundation`).

**Decision**: `prism` is closed under `uor-foundation`'s vocabulary.
Every type `prism` exposes is derived from `uor-foundation`'s
type-declaration vocabulary; every operation declaration `prism`'s
vocabulary admits composes `uor-foundation::PrimitiveOp` discriminants.
`prism` introduces no primitive types and no primitive operations of its
own. The three Prism-mechanism sealed types (`Validated`, `Grounded`,
`Certified`) are **seals over** `uor-foundation`'s types and the
trace/certificate wire-format types, not new primitive types — they wrap
and add invariants but do not introduce new domain content.

**Consequences**: A `prism` amendment that needs a new primitive type or
`PrimitiveOp` discriminant cannot proceed without first amending
`uor-foundation`. This is the primary maintenance coupling between the
two crates; it is captured as TR-08 (section 11). The benefit is that
UORassembly’s clauses are checkable by examining `uor-foundation` alone
— the substrate is the full primitive vocabulary, and `prism` cannot
smuggle in new primitives that would extend that vocabulary outside the
substrate. A second benefit is that alternative Prism runtimes (per
ADR-012) consuming `uor-foundation` are bounded by the same vocabulary;
the closure property is what makes substrate-shared, runtime-distinct
architectures coherent.

Substrate closure under foundation’s vocabulary (this ADR) is one of
three architectural closures specified by ADR-024: substrate closure
(this ADR + ADR-025’s operator-set commitment), prism closure (ADR-026’s
operator-set commitment), and implementation closure (ADR-024’s
verb-pattern commitment). The three closures compose: prism’s operator
set takes substrate-closed operands; implementation verb sets compose
prism operators applied to substrate primitives.

ADR-030 specifies the substrate-extension declaration mechanism (the
`axis!` SDK macro and the AxisTuple substitution-axis structure);
ADR-031 specifies that the `prism` crate is the standard library — a
façade re-exporting the architecture from `uor-foundation` plus the
standard-library Layer-3 sub-crates that contribute axis declarations
and verb declarations to the ecosystem. Together they extend ADR-013’s
substrate-closure framing to the universal-domain scope: any
application’s substrate-extension vocabulary (cryptographic primitives,
tensor operations, homomorphic computation, high-precision arithmetic,
etc.) is declared through the `axis!` mechanism and contributed by a
Layer-3 crate (standard-library or third-party); the closure discipline
applies per-axis at compile time. Axis declarations are not substrate
amendments — they extend the **substrate-extension lane**, not the
substrate itself.

Substrate amendments per TR-08 to date: ADR-032 extends
`ConstrainedTypeShape` with the `CYCLE_SIZE: u64` associated const
(consumed by `first_admit`'s measure-literal emission per ADR-026 G16);
ADR-033 adds `Term::ProjectField` (eleventh variant) for product-shape
field-access projection per ADR-029; the `PrimitiveOp` catalog has
extended through foundation 0.3.5 (adding `Le`/`Lt`/`Ge`/`Gt`/`Concat`);
ADR-022 D3 G3, ADR-026 G12, and ADR-029’s Term::Application fold-rule
reference the catalog as snapshot-specific. ADR-034 adds
`Term::FirstAdmit` (twelfth variant) for bounded search with structural
short-circuit and extends `Term::Recurse`'s fold-rule with
iteration-counter binding via the foundation-fixed
`RECURSE_IDX_NAME_INDEX`.

ADR-035 adds nine ψ-chain Term variants (`Nerve`, `ChainComplex`,
`HomologyGroups`, `Betti`, `CochainComplex`, `CohomologyGroups`,
`PostnikovTower`, `HomotopyGroups`, `KInvariants`) bringing the Term
enum from twelve variants to twenty-one. Eight of the nine are
resolver-bound (consult the model’s `R: ResolverTuple` per ADR-036 at
evaluation time); one (Betti) is resolver-free. ADR-035 commits the
**canonical k-invariants branch** (ψ_1 → ψ_7 → ψ_8 → ψ_9) as the
canonical composition for the verifiability commitment and the
**ψ-residuals discipline** on verb-body terms (no `Term::FirstAdmit`, no
`Term::AxisInvocation`, no byte-comparison or byte-concat PrimitiveOp
emissions).

ADR-036 adds a fourth substrate parameter `R: ResolverTuple` (defaulting
to `NullResolverTuple`) and the supporting surface: the `ResolverTuple`
trait, the `ResolverCategory` enum, the eight resolver traits (each with
a uniform `resolve` method — writer-style
`fn resolve(&self, input: &[u8], out: &mut [u8]) → Result<usize, ShapeViolation>`
as ADR-036 committed it, amended by ADR-060 to return a `TermValue`
directly), the eight `Has<Category>Resolver<H>` marker traits, the
`MAX_RESOLVER_TUPLE_ARITY` const, the foundation-internal
`RESOLVER_ABSENT_DISCRIMINATOR` byte, and the eight Null\* impls
satisfying `NullResolverTuple`.

Each new variant and surface is governed by TR-08; the closure
discipline applies — substrate constructs are emitted only by SDK macro
recognition (ψ-Term variants per G21-G29; resolver impls per
`resolver!`); ψ-residual emissions are rejected at proc-macro expansion.

ADR-037 reconciles the foundation-fixed capacity caps introduced through
this ADR’s substrate-amendment-via-foundation rule with ADR-018’s
commitment. Data-shape capacity caps are not substrate amendments in the
sense this ADR covers (primitive types and `PrimitiveOp` discriminants);
they are `HostBounds` associated constants per ADR-018. Type-system
tuple-impl-table caps (`MAX_AXIS_TUPLE_ARITY`,
`MAX_RESOLVER_TUPLE_ARITY`) stay foundation-vetted with explicit
Rust-language carve-out per ADR-037. The
substrate-amendment-via-foundation rule covers the catalog vocabulary;
the application-side data-shape capacity surface lives on `HostBounds`.

**Substrate-amendment audit trail (ADR-038 through ADR-060)**. Each
subsequent ADR is classified per this ADR’s rule. The wire-format
version constant bumps for every entry marked `Amends wire-format`;
entries that touch only architectural reading or type-system surface
preserve the wire format.

| ADR     | Substrate amendment?                                              | Summary                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
|---------|-------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| ADR-038 | Yes — amends wire-format                                          | Adds `observable:AxisProjectionObservable` as a new top-level Observable subclass.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ADR-039 | No                                                                | Verdict realization mapping for the canonical k-invariants branch; `Grounded<Output>` and `Err(PipelineFailure)` realize the ontology’s three-primitive inhabitance verdict structure without introducing new substrate primitives.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-040 | Yes — amends wire-format                                          | Commits a 7-individual `BoundShape` catalogue with `type:LexicographicLessEqBound` (byte-sequence comparison) and `type:LessEqBound` (integer-valued observables); each catalog primitive corresponds 1:1 to a foundation-published `ObservablePredicate` impl per ADR-049, with `LexicographicLessEqBound` realized by `LexicographicLessEqThreshold` under the `observable:ValueThresholdObservable` taxonomy subclass.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ADR-041 | No                                                                | Typed-coordinate resolver carriers — newtype views over the existing substrate’s byte buffers; no wire-format change.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ADR-042 | No                                                                | Typed verdict-envelope surfaces (accessor methods, dispatch helpers) over the existing substrate; no wire-format change.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ADR-043 | No                                                                | Iterative-resolution discipline canonicalizing the resolver-internal computational pattern (FreeRank protocol; convergence/exhaustion; impossibility-witness emission) over existing constructs (resolver traits per ADR-036, typed carriers per ADR-041, `ConstrainedTypeShape::CYCLE_SIZE` per ADR-032, `ConstraintRef::Bound` per ADR-040, `proof:InhabitanceImpossibilityWitness` per ADR-039).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-044 | No                                                                | Amends ADR-033’s `partition_product!` emission shape to the split-const form on a foundation-declared `PartitionProductFields` trait; the wire format is unchanged.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-045 | No                                                                | Adds the `Grounded::tag::<NewTag>()` consuming method for zero-cost application-domain Tag rebinding; the wire format is unchanged.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-046 | No                                                                | Records the discipline-scope boundary between ADR-035’s verb-body ψ-residuals discipline and ADR-043’s resolver-body iterative-resolution discipline; structural reading only.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    |
| ADR-047 | No                                                                | Commits the σ-Projection Hardening Principle (U1–U6) as axioms qualifying `Hasher` impls per ADR-030; constrains qualification without altering the trait surface.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ADR-048 | Yes — amends wire-format                                          | Adds the foundation-declared `TypedCommitment` trait, three built-in impls (`EmptyCommitment`, `SingletonCommitment<P>`, `AndCommitment<A, B>`), the `TargetCommitment = SingletonCommitment<LexicographicLessEqThreshold>` canonical search-cost commitment alias, and the fifth `C: TypedCommitment` model-declaration parameter on `PrismModel` extending the substrate parameter shape from `<H, B, A, R>` to `<H, B, A, R, C>`. Wire-format gains the `CommitmentEvaluated` trace event variant.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ADR-049 | Yes — amends wire-format                                          | Adds the foundation-declared typed UOR observable primitives (`Stratum<P>`, `WalshHadamardParity`, `UltrametricCloseTo<P>`, `AffineParity`, `LexicographicLessEqThreshold`), the `ObservablePredicate` trait, the `axis::cryptanalyze::<H: Hasher>(samples) → CryptanalysisReport` substrate test primitive, and the Observable IRIs for the five primitives under the existing ADR-038 taxonomy (Stratum + AffineParity under `StratumObservable`; WalshHadamardParity under a new `SpectralObservable` subclass; UltrametricCloseTo under `MetricObservable`; LexicographicLessEqThreshold under a new `ValueThresholdObservable` subclass realizing the `type:LexicographicLessEqBound` catalog primitive per ADR-040).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ADR-050 | Wire-format bumps                                                 | Width-parametric evaluation discipline for the ring-axis and hypercube-axis arithmetic fold-rules at the full Witt tower; no new variants or discriminants, but traces emitted prior carry width-truncated results that differ structurally from post-ADR-050 emissions.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          |
| ADR-051 | Yes — amends wire-format                                          | Widens `Term::Literal`'s value carrier from `u64` to `TermValue` (byte sequence sized to `level.witt_length() / 8`). Carrier shape amended by ADR-060 (source-polymorphic `TermValue<'a, INLINE_BYTES>`; the wide literal occupies the `Inline` variant).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ADR-052 | No                                                                | Amends the `axis!` SDK macro’s emission discipline to admit parametric impl types via a generic-form companion macro; the substrate’s `AxisExtension` trait and the catamorphism’s `Term::AxisInvocation` fold-rule are unchanged.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| ADR-053 | Yes — amends wire-format                                          | Extends the `PrimitiveOp` catalog with `Div`, `Mod`, `Pow` (catalog now 18 variants); foundation declares the three new discriminants, the per-variant fold-rules per ADR-050’s width-parametric discipline, the `b = 0` shape-violation IRIs for `Div`/`Mod`, the three new `GeometricCharacter` individuals (`Quotient`, `Remainder`, `IteratedScaling`). The Lean corpus extends with DV_1..DV_4 (Euclidean division identities) and PW_1..PW_3 (exponentiation identities).                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |
| ADR-054 | No                                                                | Commits the **Fold-Fusion Principle** as a normative architectural reading over existing constructs (ADR-019’s catamorphism universal property + ADR-024’s three-layer closure + ADR-029’s per-variant fold-rules + ADR-031’s standard-library Layer-3 sub-crates + ADR-053’s folding-transformation criterion). ADR-054 RA2 (the standard-library-only scope of the canonical axis impl body discipline) is superseded by ADR-055.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-055 | Yes — amends wire-format                                          | Universalizes the substrate-Term verb body discipline across every `AxisExtension` impl (standard-library AND application-author custom) via the foundation-declared `SubstrateTermBody` supertrait bound on `AxisExtension`. The catamorphism’s `Term::AxisInvocation` fold-rule per ADR-029 extends to recursively fold the axis impl’s `body_arena()` static Term slice rather than calling an opaque kernel function; the `axis!` SDK macro per ADR-030 + ADR-052 extends with a normative `body` clause; ADR-010’s arbitrary-Rust Hasher carve-out is amended accordingly. The on-wire shape of `Term::AxisInvocation` is preserved; the version constant bumps for the new trait declaration.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ADR-056 | No                                                                | Refines ADR-035’s ψ-residuals discipline scope to the **route body’s syntactic surface** (the `prism_model!`-declared `route` function’s closure body), explicitly excluding compound verb bodies declared via `verb!` per ADR-024, axis impl bodies per ADR-055, and resolver bodies per ADR-046 from the discipline’s vocabulary restriction. Unblocks substrate-Term decomposition of canonical compound operations (SHA padding, HMAC, Merkle, tensor saturation) that require `Concat` / `Le` / `Lt` / `Ge` / `Gt` / `Term::AxisInvocation` internally. Substrate vocabulary unchanged; wire format unchanged; proc-macro discipline-walk scope is the only architectural change. ADR-035 RA7 scope is correspondingly refined.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ADR-057 | Yes — amends wire-format                                          | Adds the foundation-declared `ConstraintRef::Recurse { shape_iri, descent_bound }` variant (and the `LeafConstraintRef::Recurse` parallel) for bounded recursive structural typing at the constraint-geometry level, the foundation `shape_iri_registry` module + `register_shape!` SDK macro for link-time shape-IRI registration, the ψ_1 NerveResolver evaluation extension that unrolls Recurse references against the registry up to the descent budget, the const-time path’s deferral of Recurse to runtime, the `partition_coproduct!` / `partition_product!` macro extension admitting `recurse(<bound>):<T>` operand markers, and the `CYCLE_SIZE = u64::MAX` saturation rule for shapes carrying Recurse constraints. The `ConstraintRef` wire-format type gains a Recurse variant tag carrying `(shape_iri, descent_bound)`; wire-format version constant bumps. Unblocks bounded recursive structural typing for JSON, XML, code-module ASTs, S-expressions, protocol-message families, filesystem-like hierarchies, and categorical constructions without per-application const-eval-cycle-break invention.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| ADR-058 | No                                                                | Commits κ-derivation as the framework’s compression operator under the structural reading: the eight-resolver ψ-pipeline composed with the ψ_9 σ-projection emits the unique minimum-information byte sequence distinguishing the input within its constraint geometry’s typed-distinction surface. Identity claim over existing constructs (ADR-019 + ADR-035 + ADR-043 + ADR-047). Introduces the three-tier closure-lossless taxonomy (T1 byte-identical, T2 κ-label-identical, T3 outcome-coarse-equivalent) as a typed equivalence vocabulary for application-level interoperability protocols. Cross-substrate compression universality is committed as a closure property; substrate-independence under compression is binary under TC-05. Conceptual-reading commitment; no new substrate trait declarations, no wire-format change.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| ADR-059 | No                                                                | Commits the Atlas image inside E₈ as the codomain of κ-derivation in operator-geometry coordinates, with the Hopf convergence tower (R / C / H / O at algebra dimensions {1, 2, 4, 8}) per `kernel::convergence` as the coarse stratification and the exceptional algebraic structures (G₂ via product, F₄ via quotient, E₆ via filtration, E₇ via augmentation, E₈ via direct embedding) as finer-grained codomain typing. Universal factorization through the Atlas as initial object in **ResGraph**; cross-substrate codomain universality is provable as a categorical theorem under the joint commitments of ADR-058 + ADR-059. Application-level typed-commitment surfaces per ADR-048 gain a codomain-typed vocabulary (Atlas-image proximity, exceptional-group orbit membership, convergence-tower level-and-residual signature) for canonical-form admission predicates. Conceptual-reading over the existing `kernel::convergence` substrate vocabulary; no new substrate trait declarations, no wire-format change.                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ADR-060 | No — wire format unchanged; public-API surface replaced wholesale | Supersedes ADR-037’s byte-width-cap family. Removes the 12 byte-width capacity constants from `HostBounds` (`TERM_VALUE_MAX_BYTES`, `AXIS_OUTPUT_BYTES_MAX`, `ROUTE_INPUT_BUFFER_BYTES`, `ROUTE_OUTPUT_BUFFER_BYTES`, and the 8 ψ-stage \*\_OUTPUT_BYTES_MAX ceilings) and removes `DefaultHostBounds` entirely (every application declares its own `impl HostBounds`). Replaces the fixed-buffer `TermValue` with a source-polymorphic `TermValue<'a, const INLINE_BYTES: usize>` enum (`Inline` / `Borrowed` / `Stream`); the Inline width is foundation-derived via `carrier_inline_bytes::<B>()` (the max over the application’s Witt-literal width, fingerprint width, and κ-label ASCII width — all mathematically/structurally grounded), Borrowed/Stream carriers have no byte-width ceiling, and `Stream(&'a dyn ChunkSource)` admits unbounded payloads. Per-ψ-stage carrier widths derive from foundation const fns (`nerve_carrier_bytes::<B>()` etc.) as structural-count × foundation-fixed per-element wire width. The 8 ψ-stage resolver traits return a `TermValue` directly rather than writing into a caller-supplied `&mut [u8]`; the streaming-σ-projection (chunk-folding at ψ_9) becomes a foundation-level surface. `HostBounds` drops from 26 to 14 associated constants (4 pre-ADR-018 + 10 retained migrated structural/Witt/catamorphism-trace constants). The κ-label, trace, and certificate wire formats are byte-identical (conformance vectors verify unchanged reference κ-labels); no `#[deprecated]` shim — the 0.5.0 surface is the only surface. The 14 retained constants and the type-system impl-table caps (`MAX_AXIS_TUPLE_ARITY` / `MAX_RESOLVER_TUPLE_ARITY`) per ADR-037 branch (2) are unaffected. |

**Rejected alternative 1**: `prism` may introduce new primitive types
and operations. Rejected because it makes the substrate’s vocabulary
insufficient to characterize Prism implementations; UORassembly clauses
would have to enumerate primitives across both crates, and alternative
runtimes would each carry their own primitive extensions, defeating the
substrate-as-shared-vocabulary property.

**Rejected alternative 2**: `prism` re-exports `uor-foundation`'s
vocabulary unchanged but its standard type library is allowed to
introduce new primitive types. Rejected because the standard type
library is, by definition, convenient pre-declared types built from
existing vocabulary; allowing it to introduce primitives would break the
convenience-vs-capability distinction (the standard library is
convenience; extension is capability that requires substrate amendment).

## ADR-014 — Operation declaration vs operation shipment

**Status**: Accepted.

**Context**: Application authors need to express domain-specific
operations: a particular shape’s validation rule, a particular
composition of primitives, a particular grounding logic. Two
architectural choices: `prism` ships operations (it provides a library
of pre-implemented operations the author selects from), or `prism` ships
only the vocabulary (the author declares operations as compositions of
`uor-foundation::PrimitiveOp` discriminants).

**Decision**: `prism` ships the vocabulary, not operations. Operations
are application-author declarations expressed in `prism`'s
operation-declaration vocabulary, ultimately reducing to compositions of
`uor-foundation::PrimitiveOp` discriminants. The author writes the
declaration; `prism` provides combinators, type-level constraints, and
witnessing scaffolds; the Rust toolchain enforces the composition’s
well-typedness.

**Consequences**: Two applications using the same primitive set may
declare entirely different operation surfaces, each well-typed against
`prism`'s vocabulary. The architecture is operation-extensible by
design: extension is the author’s act, not a `prism` release. `prism`
versions do not need to change to support new operations; they need to
change only when the vocabulary itself is extended (which requires
`uor-foundation` amendment per ADR-013). The cost is that authors who
want pre-built operations need to either compose them themselves or
import a third-party library that does so; the standard type library
(`standardTypeLibraryComp`) is the closest thing `prism` provides to
pre-built operations, and even it is built from existing vocabulary, not
from a different layer.

**Rejected alternative**: `prism` ships a library of pre-implemented
operations. Rejected because it would require `prism` to anticipate the
application domains its consumers work in, which is an open-ended
obligation; `prism`'s release cadence would couple to domain-specific
operation requests, defeating the substrate-stability property.

## ADR-015 — Repo split: `uor-foundation` in UOR-Framework, `prism` and `prism-verify` in Prism

**Status**: Accepted.

**Context**: The three crates that realize Prism need source
repositories. Two architectural choices: a single repository hosting all
three crates (monorepo), or a split where the substrate
(`uor-foundation`) lives in one repository and the runtime + replay
surface (`prism`, `prism-verify`) live in another.

**Decision**: `uor-foundation` is published from
`UOR-Foundation/UOR-Framework`. `prism` and `prism-verify` are published
from `UOR-Foundation/Prism`. The wiki (this repository) lives in
`UOR-Framework` alongside `uor-foundation`. All three crates are
published to crates.io; consumers see only crates.io and not the
repository split.

**Consequences**: The substrate (`uor-foundation`) and the runtime
(`prism` + `prism-verify`) have independent release cadences. A
`uor-foundation` amendment can be released without coordinating with the
`prism` repository; conversely, `prism` can iterate on the runtime
without a `uor-foundation` release. Cross-repo coordination is required
only when `prism` needs new substrate vocabulary (ADR-013); this
requires sequencing the `uor-foundation` release first, then a `prism`
repin, captured as TR-09 (section 11). Repository ownership and access
controls are separable: substrate maintainers and runtime maintainers
can be different teams without one team’s commits affecting the other’s
repository. Repo locality is invisible at build time: cargo resolves all
three from crates.io transparently.

**Rejected alternative 1**: Monorepo containing all three crates.
Rejected because it couples release cadences and produces single-team
ownership where two-team ownership is architecturally cleaner. The
substrate is a long-lived layer that should change rarely; the runtime
is a layer that may iterate more frequently.

**Rejected alternative 2**: Three separate repositories (one per crate).
Rejected because `prism` and `prism-verify` are tightly coupled (the
replay machinery is in `prism`; `prism-verify` is a thin façade
re-exporting it); separating them buys nothing and adds cross-repo
coordination overhead at every release.

## ADR-016 — Cross-crate seal mechanism: mint primitives for the four UOR-domain types

**Status**: Accepted.

**Context**: ADR-011 records that sealing is enforced by Rust’s
visibility rules (`pub(crate)` constructors). For sealed types within a
crate (the three Prism-mechanism types in `prism`), `pub(crate)` is
sufficient: the type’s owning crate is the only crate that can construct
values of the type. For sealed types where construction must cross a
crate boundary (the four UOR-domain types in `uor-foundation`, which
`prism`'s pipeline must construct), `pub(crate)` alone is insufficient:
`prism` cannot reach `uor-foundation`'s `pub(crate)` constructors
directly. Some mechanism is required to bridge this gap.

**Decision**: `uor-foundation` exposes a set of `pub` mint primitives —
`mint_datum`, `mint_triad`, `mint_derivation`, `mint_freerank`,
`mint_product_witness`, `mint_coproduct_witness`,
`mint_cartesian_witness` — that take type-level-validated inputs and
internally call the `pub(crate)` constructors of the four UOR-domain
sealed types. The architectural commitment is that `prism`'s pipeline is
the only sanctioned caller of these mint primitives. The commitment is
normative; it is not a Rust-language access restriction. A Prism
implementation in which any code other than `prism`'s pipeline calls a
mint primitive is not a Prism implementation.

The three Prism-mechanism sealed types (`Validated`, `Grounded`,
`Certified`) are NOT exposed via cross-crate construction. They are
sealed in `prism` itself; the constructors are `pub(crate)` to `prism`
and the only callers are `prism`'s pipeline (along the principal data
path) and `prism`'s replay (during verification, re-exported by
`prism-verify` as `certify_from_trace`).

**Consequences**: TC-02 holds across both crates uniformly. For the four
UOR-domain types, the seal is mediated by `uor-foundation`'s mint
primitives plus the architectural commitment in this ADR; for the three
Prism-mechanism types, the seal is mediated by `prism`'s `pub(crate)`
constructors directly. Conformance to the architectural commitment is
observable: code that calls a mint primitive from outside `prism`'s
pipeline is non-conforming. The primary risk is silent non-conformance:
a future contributor to `prism` could call a mint primitive from outside
the pipeline component; this would be a code-review concern, since the
language does not catch it. The mitigation is a code-level lint that can
be added to `prism`'s CI to detect mint-primitive calls outside the
pipeline component; the wiki does not normatively require this lint,
only the architectural commitment.

**Rejected alternative 1**: A friend-module mechanism (granting `prism`
privileged access to `uor-foundation`'s `pub(crate)` constructors).
Rejected because Rust has no friend-module mechanism. Implementing one
through unsafe transmutes or other tricks would be a runtime cost (TC-01
violation) and would remove the seal’s benefit by introducing a
maintenance hazard.

**Rejected alternative 2**: Move the four UOR-domain types into `prism`
so `pub(crate)` is sufficient. Rejected because the four UOR-domain
types belong to the substrate (every Prism implementation, including
alternative runtimes per ADR-012, would need them); moving them into
`prism` would couple the substrate’s vocabulary to the runtime’s
identity, breaking the substrate-as-shared-vocabulary property.

**Rejected alternative 3**: Token-type cross-crate seals (a constructor
that requires a token only the substrate would issue to a known
runtime). Rejected because tokens leak through generic `Result`/`Option`
surfaces (per ADR-011’s rejected alternative 2), and the architectural
commitment of this ADR is observable through code-level inspection
without the runtime cost or surface complication tokens introduce.

## ADR-017 — Canonical UOR-address surface for `prism` standard types

**Status**: Accepted.

**Context**: `prism`'s standard library exposes pre-declared types built
from `uor-foundation`'s vocabulary. Application authors and
schema-import tools target these types. For interoperability —
consistent traces, replayable certificates, schema-import tool stability
— values produced by different applications using the same standard type
must address identically in UOR.

**Decision**: Every type in `prism`'s standard library is a canonical
UOR-address mapping for its shape. Each standard type’s UOR IRI is
content-deterministic in its constraint declaration (which composes
`uor-foundation`'s vocabulary per ADR-013). Two applications using the
same `prism` standard type produce values with the same UOR IRI. The
standard library catalog — the specific named types `prism` ships — is
published in `prism`'s crate documentation, not in this wiki; the wiki
commits to canonicality of the mappings, not to a specific catalog.

**Consequences**: The standard library is a canonical addressing
surface. Schema-import tools that emit `prism::Bytes32` produce traces
and certificates that address consistently regardless of which
application runs them. Application authors who hand-declare a type with
the same constraints as a standard type produce the same UOR address
(closure makes IRIs derivative, not namespace-claimed). Authors are not
limited to the standard library: through `prism`'s re-exports of
`uor-foundation`'s type-declaration vocabulary (`ConstrainedTypeShape`,
`Grounding`, the shape proc-macros, the substitution-axis traits),
authors declare their own types and run them through the pipeline as
first-class Prism types. Author-declared types receive the same
content-deterministic IRIs, the same UORassembly enforcement, and the
same sealing properties as standard library types — the standard library
is convenience, not capability. The catalog evolves under `prism`'s
release discipline; addition of new standard types is additive within a
major version. The wiki specifies the architectural commitment;
release-management discipline is operational.

**Rejected alternative 1**: `prism` claims a dedicated IRI namespace
(e.g., `urn:uor:prism:…​`). Rejected because closure under
`uor-foundation` (ADR-013) makes IRIs content-deterministic from
constraints, not from a separate namespace; introducing a `prism`
namespace would either duplicate the closure-derived addressing or break
it.

**Rejected alternative 2**: Specify the standard library catalog in the
wiki. Rejected because the catalog is operational content — it grows as
application domains surface needs — and pinning it in the wiki would
force wiki revisions for every catalog addition. The wiki commits to
canonicality; the catalog lives in `prism`'s crate documentation.

## ADR-018 — `HostBounds` capacity completeness

**Status**: Accepted. **Refined by ADR-060 for byte widths.** ADR-018’s
commitment — no capacity bound that varies along the principal data path
lives outside `HostBounds` — is honored more strictly after ADR-060:
byte-width carrier sizes are no longer application-**declared**
`HostBounds` constants but foundation-**derived** from the application’s
structural and Witt/crypto primitives (the source-polymorphic
`TermValue` carrier’s inline width via `carrier_inline_bytes::<B>()`;
the per-ψ-stage carrier widths via foundation `const fn`). Bounded
carriers carry no application-policy byte-width ceiling, and unbounded
payloads flow through `TermValue::Stream` with no ceiling at all. The
structural counts and the catamorphism/trace bounds remain `HostBounds`
associated constants per ADR-037.

**Context**: ADR-007 allocates `HostBounds` as one of three substitution
axes and declares the axis’s contract is what `prism` requires. The
axis’s purpose is to admit per-application variation in capacity bounds
without runtime variation. For that purpose to be served, every capacity
bound that varies along the principal data path must flow through
`HostBounds`. A capacity bound that lives outside `HostBounds` (as a
free-standing constant or a closed enum of foundation-controlled
variants) collapses the substitution axis at that bound: the application
cannot vary the bound, regardless of which `HostBounds` it selects. The
architecture treats this as a defect, not a tradeoff.

**Decision**: `HostBounds` carries every capacity bound that varies
along the principal data path. The architectural surface admits no
capacity bound outside `HostBounds`. Specifically:

- Fingerprint output width range. The byte-width range any selected
  `Hasher` impl produces, the wire format encodes, and the verifier
  validates against, is carried by `HostBounds` as associated constants.
  No foundation-global constants establish the range.

- Trace event-count ceiling. The maximum number of `TraceEvent` values a
  `Trace` may carry is carried by `HostBounds`. No foundation-global
  constant establishes the ceiling.

- Algebraic level bit-width ceiling. The bit-width ceiling that bounds
  any algebraic level the principal data path computes against is
  carried by `HostBounds`. No foundation-global constant or closed enum
  of foundation-controlled level variants establishes the ceiling.

- Any further capacity carried by sealed values along the principal data
  path. New capacity classes added in the future are added to
  `HostBounds`; they do not appear as free-standing items in the
  foundation’s surface.

Every signature in `prism`'s and `uor-foundation`'s public API that
admits a value with a capacity-bounded width parameterizes that width
through the application’s selected `HostBounds`.
`[u8; H::FINGERPRINT_MAX_BYTES]` (or its equivalent) is the canonical
pattern; `[u8; FINGERPRINT_MAX_BYTES]` referring to a free-standing
constant is non-conforming.

**Consequences**: An application — for example, a content-addressing
consumer that requires specific bit-widths (256-bit fingerprints, a
specific algebraic level ceiling, a specific trace ceiling for its
operational regime) — selects those by providing a `HostBounds` impl
that declares them. The principal data path, the seal regime, the trace
wire format, the certificate wire format, and the replay surface are all
monomorphized against that selection at the application’s compile time.
The resulting executable is a structure-preserving compile-time
specialization of the abstract Prism architecture: every architectural
property (TC-01 through TC-06) holds, and every capacity is fitted to
the application’s needs without runtime variation.

The substrate’s role is to define the `HostBounds` trait surface and to
carry through the parameterization in every signature that touches a
capacity-bounded value. The substrate provides `DefaultHostBounds` as a
convenience for applications whose capacities match the default
selection; applications with different capacity needs provide their own
impl, which the bilateral compile-time UORassembly contract (TC-04)
verifies against `prism`'s declared bounds.

ADR-037 completes this commitment for data-shape capacities. Fourteen
free-standing `pub const usize` data-shape capacity caps across the
foundation’s pipeline and enforcement components
(`TERM_VALUE_MAX_BYTES`, `AXIS_OUTPUT_BYTES_CEILING`,
`FOLD_UNROLL_THRESHOLD`, `MAX_BETTI_DIMENSION`, `NERVE_CONSTRAINTS_CAP`,
`NERVE_SITES_CAP`, `JACOBIAN_MAX_SITES`, `RECURSION_TRACE_MAX_DEPTH`,
`MAX_OP_CHAIN_DEPTH`, `AFFINE_MAX_COEFFS`, `CONJUNCTION_MAX_TERMS`,
`ROUTE_INPUT_BUFFER_BYTES`, `ROUTE_OUTPUT_BUFFER_BYTES`,
`UNFOLD_MAX_ITERATIONS`) plus the eight ψ-stage resolver output
byte-buffer ceilings — all 14 + 8 migrate to `HostBounds` associated
constants per ADR-037. Foundation’s `DefaultHostBounds` impl extends to
carry the prior fixed values as defaults; applications selecting
`DefaultHostBounds` see no observable change. Two type-system
tuple-impl-table caps (`MAX_AXIS_TUPLE_ARITY`,
`MAX_RESOLVER_TUPLE_ARITY`) stay foundation-vetted with explicit
Rust-language carve-out from this ADR’s discipline: they are
foundation’s per-arity macro-emission limits, structurally bound to
Rust’s lack of variadic generics, not application-varying capacity
bounds. `MAX_RESOLVER_TUPLE_ARITY` is structurally bounded below by
`card(ResolverCategory)` (8 per ADR-035’s eight resolver-bound ψ-stages,
tracking any ADR-013/TR-08 substrate amendments that revise its
cardinality). The architectural surface restores compliance with this
ADR’s commitment for all data-shape capacities; the impl-table carve-out
is explicit and bounded.

**Rejected alternative 1**: Foundation-global capacity constants
declared once in `uor-foundation` and referenced by every signature.
Rejected because this collapses the `HostBounds` substitution axis at
those bounds: the application cannot vary the constant, the selected
`HostBounds` does not control it, and applications with capacity needs
outside the constant must either accept the foundation’s choice or fork
the substrate. ADR-007’s guarantee that variation is substitutable does
not hold under this alternative.

**Rejected alternative 2**: A closed enum of foundation-controlled
variants for bit-width selection (e.g., a discrete set of supported
levels). Rejected because the enum’s variant set is foundation-fixed:
applications with bit-width needs not in the enum cannot express their
capacity through any substitution axis. The substitution-axis discipline
names the application as the locus of variation; a closed enum places
the locus at the foundation.

**Rejected alternative 3**: Per-application capacity bounds carried
through a fourth substitution axis, leaving `HostBounds` to mean only
"the present narrow set of capacities." Rejected because there is no
principled distinction between "host bounds" and "other capacity
bounds"; a fourth axis would duplicate `HostBounds`'s role and create an
opaque allocation rule for which capacities go where. The principled
position is that `HostBounds` is the carrier of every capacity, and the
trait’s associated-constant surface enumerates them.

## ADR-019 — Foundation is a closed signature endofunctor; `Term` is its initial algebra; `pipeline::run` is the catamorphism

**Status**: Accepted.

**Context**: ADR-013 commits Prism to closure under `uor-foundation`'s
vocabulary: every type `prism` exposes derives from `uor-foundation`'s
type-declaration vocabulary; every operation declaration composes
`uor-foundation::PrimitiveOp` discriminants. TC-01 commits Prism to a
zero-cost runtime: no Prism runtime layer mediates the function call
into `pipeline::run`. The two have been stated as separate properties.
They are not separate; they are two halves of one categorical theorem,
and stating that theorem in its native vocabulary lets the rest of the
architecture compose against it without re-deriving the result at every
reference site.

**Decision**: `uor-foundation`'s vocabulary is the **signature
category** of Prism’s typed routes. The category’s objects are
`ConstrainedTypeShape` impls under the substitution-axis selections; its
morphisms are typed compositions of `PrimitiveOp` discriminants and
`Term::Application` constructions. The category supports a **signature
endofunctor** F whose signature is enriched: first-order algebraic
constructors (one per `PrimitiveOp` discriminant; one per first-order
`Term` variant — `Literal`, `Application`, `Lift`, `Project`), plus
binding (`Variable`), case analysis (`Match`), explicit fixed-point
(`Recurse`), explicit unfold (`Unfold`), and failure-promote (`Try`).
`Term` is F’s **initial algebra** in this enriched sense: any well-typed
term tree is an element of the free term language F generates from its
enriched signature, and any carrier supporting the same enriched
structure admits a unique structure-preserving map from `Term`.
Initiality entails that for any such carrier (any carrier with
operations matching the enriched signature), there is a **unique**
structure-preserving map from `Term` into that carrier — the
**catamorphism** into the carrier. `pipeline::run` is the catamorphism
into the runtime carrier (carrier parameterized by the substitution
axes; see **Consequences**); the replay surface is the dual
**anamorphism** the trace witnesses; the four UOR-domain sealed types
and the three Prism-mechanism sealed types are **fixed points** of the
typed pipeline endofunctor (distinct from F; see section 8, Fixed
Points). The categorical reading is normative: the architecture’s
behavior is determined by the structure F + initial algebra +
catamorphism, and any Prism implementation that admits a route,
sealed-type construction, or trace replay outside this structure is
non-conforming. The catamorphism’s per-variant evaluation semantics —
the fold-rules that turn Term-shaped input into carrier-shaped output by
induction on Term structure — are specified normatively in ADR-029.
ADR-019 establishes the categorical structure (initial algebra, unique
morphism into the carrier, parametricity in `(H, B, A)`); ADR-029
specifies the fold-rules that realize the catamorphism at the value
level. The two together fully specify `pipeline::run` as a real
catamorphism: ADR-019 provides the categorical commitment, ADR-029
provides the operational realization.

**Consequences**: The closure property (ADR-013) and the zero-cost
runtime (TC-01) are two halves of one theorem: closure is the
precondition that makes F’s signature complete; completeness lets the
catamorphism be discharged entirely at the application’s compile time
(TC-04, UORassembly), with no runtime indirection through opaque
imports; TC-01 follows. Stating the theorem in its native vocabulary
lets later commitments — `PrismModel` (ADR-020), the relationship
between trace and certificate, the seal regime’s coverage of fixed
points — compose against initiality, completeness, and uniqueness rather
than re-establishing them per reference. The vocabulary
`uor-foundation`'s public surface gains is editorial: signature
endofunctor, F-algebra, initial algebra, catamorphism, anamorphism,
fixed point. None of these names a new runtime concern; each names a
structure already present in the architecture.

The carrier `pipeline::run` evaluates against is parameterized by the
three substitution axes (`HostTypes`, `HostBounds`, `Hasher`; ADR-007,
ADR-018). Initiality and uniqueness of the catamorphism hold **within
each fixed choice of the three axes**: for a given
`(HostTypes, HostBounds, Hasher)` selection, there is exactly one
F-algebra homomorphism from `Term` to the corresponding carrier. Across
selections, the carriers differ as an indexed family, and the
architecture commits each application’s selection at the application’s
compile time (TC-04). The categorical statement of ADR-018’s capacity
completeness is that the indexing of carriers is total over `HostBounds`
— every capacity-bounded width that varies along the principal data path
is part of the index.

The substrate-vs-implementor split (ADR-007’s three-position pattern)
extends naturally: `uor-foundation` defines the signature endofunctor
and the initial algebra; `prism` declares the bound (the F-algebra
contract any application’s `Route` MUST satisfy, and the catamorphism
that compiles it); the application author selects the F-algebra by
writing the model. The categorical reading is the deeper expression of
the same pattern that allocates `HostTypes`/`HostBounds`/`Hasher` across
the three crates.

**Rejected alternative 1**: Continue stating closure (ADR-013) and
zero-cost runtime (TC-01) as separate, independently-derived properties.
Rejected because the architecture’s higher commitments (`PrismModel`'s
monomorphism-via-compilation in ADR-020; the trace’s role as the
anamorphism’s witness; the standard library’s status as canonical UOR
addresses in ADR-017) all rely on initiality of `Term` against a closed
signature. Re-deriving initiality at every reference site is editorially
costly and obscures the load-bearing structure; stating it once as
ADR-019 lets every later commitment cite it.

**Rejected alternative 2**: State the categorical structure but apply it
only to the term language, leaving the principal data path’s stage
transitions and the sealed types' construction discipline outside the
categorical reading. Rejected because the stage transitions are the
structure of the **typed pipeline endofunctor** (Datum → Triad →
Derivation → FreeRank → Grounded is its forward sequence; the seven
sealed types are its fixed points) — distinct from F the signature
endofunctor but structurally entangled with it: F structures the term
language the catamorphism consumes, and the catamorphism’s image is the
pipeline endofunctor’s fixed-point sequence. The sealed types'
construction discipline is exactly the categorical statement that the
fixed-point inhabitants are the catamorphism’s images. A partial
categorical reading would leave the strongest statements (TC-02 sealing,
TC-03 single-path) unmoored from the reading that gives them their
precise meaning.

**Rejected alternative 3**: Adopt the categorical reading but call it
something other than what it is (e.g., "data flow algebra," "type
pipeline structure"). Rejected because the structures **are** signature
endofunctor + initial algebra + catamorphism + anamorphism + fixed
point; renaming them would introduce a parallel vocabulary with no
compensating clarity, and would prevent the wiki from connecting to the
existing literature on free-monad-style program structures. The
mathematical names are normative.

## ADR-020 — `PrismModel` is the application author’s contract for declaring a route through the foundation hylomorphism

**Status**: Accepted.

**Context**: ADR-019 establishes that a Prism application’s compiled
form is the catamorphism induced by initiality of `Term` against
`prism`'s declared F-algebra carrier. The structure is correct, but a
developer reading the wiki for the first time and starting to build an
application has no surface that names "the model I am declaring."
Foundation owns the categorical machinery (ADR-019); `prism`'s job is to
surface it as the developer’s contract. Without that contract, the
structure exists but is not actionable: the developer assembles
`ConstrainedTypeShape` impls, picks substitution-axis selections, and
writes hand-rolled Rust to compose them, with no type system enforcing
that the composition is the unique homomorphism the architecture
demands. Real-world Prism applications observed in the field exhibit
exactly this failure mode: the operations are foundation-vocabulary; the
composition is hand-rolled outside the type system; the categorical
structure (catamorphism + anamorphism + trace as residue object) exists
in the documentation but not in the code.

**Decision**: `prism` exposes a public trait `PrismModel` codifying the
application author’s hylomorphism contract. The trait carries three
associated types — `Input`, `Output`, `Route` — and one method,
`forward(input: Input) → Result<Grounded<Output>, PipelineFailure>`
(signature aligned with `pipeline::run`'s contract). `Input` and
`Output` are `ConstrainedTypeShape` impls declared in foundation
vocabulary. `Route` is a type-level witness of the value-level term tree
that maps `Input` to `Output`. The witness is emitted by a `prism`-side
proc-macro `prism_model!` (per ADR-022 D3; emitted from
`uor-foundation-sdk` per ADR-015’s bundling) from the application
author’s syntactic Route declaration; the macro emits both the
type-level witness (which the application’s `Route` associated type
aliases) and the value-level `TermArena` slice `pipeline::run` consumes.
The witness’s nodes range over the full `Term` enum (the twenty-one
variants in `foundation::enforcement::Term`: nine from ADR-022 D3 —
`Literal`, `Variable`, `Application`, `Lift`, `Project`, `Match`,
`Recurse`, `Unfold`, `Try` — plus `AxisInvocation` added in ADR-029 as
`HasherProjection` and generalized per ADR-030, plus `ProjectField` per
ADR-033, plus `FirstAdmit` per ADR-034, plus the nine ψ-chain variants
per ADR-035: `Nerve`, `ChainComplex`, `HomologyGroups`, `Betti`,
`CochainComplex`, `CohomologyGroups`, `PostnikovTower`,
`HomotopyGroups`, `KInvariants`); the value-level slice is the arena
form `pipeline::run` traverses. The bound that any `Route` MUST satisfy
is **closure under foundation vocabulary**, expressed at the type level
by the `FoundationClosed` trait prism declares. The trait carries one
method, fn arena_slice() -\> &'static \[Term\], that returns the route’s
term-tree slice (the value-level state the macro emits alongside the
impl); pipeline::run_route reads
`<M::Route as FoundationClosed>::arena_slice()` to populate the
`CompileUnit`'s `root_term`. The route-emitting macro emits an impl of
`FoundationClosed` for the witness it generates if and only if every
node in the witnessed tree is a foundation-vocabulary item; a witness
for a tree that imports a function outside foundation vocabulary
receives no impl, and the application fails to compile with an
unsatisfied bound on `Route`. The check is performed at the
application’s compile time by UORassembly (TC-04, ADR-006). `forward` is
the catamorphism into `pipeline::run`'s runtime carrier; the application
author does not write `forward`'s body — `prism` derives it from the
model’s `Route` declaration via initiality of `Term` (ADR-019). The
trait codifies a hylomorphism-with-verifiable-round-trip structure
(catamorphism from `Input` to
`Result<Grounded<Output>, PipelineFailure>`, recoverable anamorphism
through the trace to `Certified<GroundingCertificate>`); it does not
realize a standard categorical-optic shape, and the trait’s name derives
from the implementation crate’s name, not from the categorical **Prism**
optic.

**Route’s level**: `Route` is exposed as an associated **type**, not a
value-level constant. The associated-type form admits a trait-bound
enforcement of closure under foundation vocabulary (the marker trait the
route-emitting macro produces), which pipeline::run's contract requires
at the application’s compile time. A value-level alternative (e.g.,
const ROUTE: &'static \[Term\]) is feasible but would require a separate
const fn validator or build script to enforce closure, since Rust’s
const-context evaluation does not admit trait-bound checks on values.
The "type carries the proof, value carries the data" split — the
type-level witness proves closure; the value-level arena carries the
term tree — is the canonical Rust idiom for compile-time-checked
structured data and is what this trait adopts.

The framing exposed at the developer’s reading surface is **Real-Time
Inference**: input features come in, types route them to output labels,
the pipeline is the route’s compiled form, runtime cost is the cost of
executing the route. The framing the architecture supports underneath —
the route is an F-algebra, the compilation is the unique homomorphism
induced by initiality, the runtime form is monomorphized native code —
lives in foundation’s chapter (section 8, Foundation as a Signature
Category). The two framings are the same statement at two levels of
abstraction; `PrismModel`'s public-API documentation states the
developer-facing one and cross-references the categorical one.

**Consequences**: An application author who implements `PrismModel` for
their application receives, by virtue of the trait’s compile-time
enforcement, the following without further action: closure of every
operation under foundation vocabulary (the Route bound checks it);
zero-cost runtime (the catamorphism is monomorphized at compile time per
TC-01 and ADR-019); seal coverage of the output (the catamorphism’s
image is `Grounded<Output>`, sealed via the `prism` seal regime per
TC-02 and ADR-011); a `Trace` **recoverable** from the
`Grounded<Output>` via `derivation().replay()` (the anamorphism’s
witness object, per ADR-019); and a `Certified<GroundingCertificate>`
reachable from the trace via `prism-verify` (the round-trip property,
per TC-05 and Scenario 2). The trait surfaces the categorical structure
as a Rust contract; the type system is what the developer writes
against, and the architectural commitments hold by the trait’s
enforcement.

The trait is parameterized by
`PrismModel<H: HostTypes, B: HostBounds, A: AxisTuple + Hasher, R: ResolverTuple = NullResolverTuple>`
per ADR-030 + ADR-036; the application author selects all four
parameters at the `impl` site, and each `impl` is one member of the
H-indexed family of carriers (ADR-019; ADR-022 D4). The
`FoundationClosed` marker uses the standard ecosystem seal idiom — a
\#\[doc(hidden)\] pub mod \_\_sdk_seal { pub trait Sealed {} } in
`prism` that the `prism_model!` proc-macro can name when emitting impls
(ADR-022 D1). The catamorphism’s call-site is
`prism::pipeline::run_route<H, B, A, Self, R>(input, &resolvers)`, which
the `forward` body invokes after the macro emits it; the lower-level
`pipeline::run` API remains for callers that construct the `CompileUnit`
themselves (ADR-022 D5).

The `Output` associated type is declared through the `output_shape!` SDK
macro for shape-rich outputs (per ADR-027), with `ConstrainedTypeInput`
retained as the foundation-sanctioned identity for models that declare
no transformation. The returned `Grounded<Output>` carries the route’s
evaluation result as a value payload accessible via `output_bytes()`
(per ADR-028); the metadata fingerprint and unit_address remain as
typed-iso path attestation. The route’s evaluation is the catamorphism’s
structural fold per ADR-029, with per-variant fold-rules across
twenty-one Term variants, including the nine ψ-chain variants whose
resolver-bound fold-rules consult the ResolverTuple per ADR-036.

Together, ADR-020 + ADR-022 + ADR-027 + ADR-028 + ADR-029 + ADR-030 +
ADR-033 + ADR-034 + ADR-035 + ADR-036 + ADR-041 + ADR-042 + ADR-043 +
ADR-044 + ADR-045 + ADR-046 + ADR-047 + ADR-048 + ADR-049 + ADR-050 +
ADR-051 + ADR-052 + ADR-053 + ADR-054 + ADR-055 + ADR-056 fully specify
the typed-iso surface end-to-end: the developer declares Input, Output,
Route, and optional `C: TypedCommitment` per ADR-048; the macro emits
the witness, the seal, and the impls per ADR-022 + ADR-027 + ADR-044;
the closure-body grammar G1–G29 is rejected per ADR-035’s ψ-residuals
discipline at proc-macro expansion (ADR-046 records the discipline-scope
boundary); the catamorphism evaluates the route to produce the output
value (consulting the ResolverTuple for resolver-bound ψ-Term variants);
resolver impls realize the typed-carrier transform per ADR-043’s
iterative-resolution discipline (FreeRank protocol,
convergence/exhaustion termination, impossibility-witness emission); the
κ-label is consulted by `C::evaluate` per ADR-048 for the
typed-bandwidth admission decision before the catamorphism’s success
envelope is sealed; the canonical hash axis selection per ADR-030
qualifies against the σ-Projection Hardening Principle (U1–U6) per
ADR-047, with empirical witness through `axis::cryptanalyze` per
ADR-049; UOR observables consumed by `SingletonCommitment<P>` predicates
are foundation-declared typed surfaces per ADR-049; the Grounded carries
both the path attestation and the value (with `tag::<NewTag>()`
re-tagging affordance per ADR-045); typed verdict-envelope accessors per
ADR-042 expose the inhabitance certificate / impossibility certificate
surfaces.

A "compiled prism application is a monomorphism via the catamorphism
induced by initiality of `Term`, with the trace as residue object
enabling the recoverable backward direction" reads, under this trait,
as: `forward` is the unique map induced by the initial F-algebra into
the target machine-code carrier (mono in the embedding category, by the
seal-regime + content-addressing argument in section 8, Compilation as
Monomorphism); the `Input → Result<Grounded<Output>, PipelineFailure>`
direction is the catamorphism; the recoverable
`Grounded<Output> → Trace → Certified<GroundingCertificate>` direction
is the anamorphism; the trace is the residue object linking the two. The
"two typed parameters" are `Input` and `Output`; the "monomorphism" is
`forward` after monomorphization; the verifiable round-trip is the
`PrismModel` declaration as a whole. This is a hylomorphism with
verifiable round-trip, not a categorical iso (the backward direction
certifies provenance rather than inverting the forward map; section 8,
Anamorphism).

**Rejected alternative 1**: Document the categorical structure without
surfacing a trait. Rejected because documentation alone does not enforce
closure: a developer can read the wiki, understand the hylomorphism
framing, and still write a hand-rolled Rust composition that escapes
foundation vocabulary. The bound on `Route` is the load-bearing
enforcement; without it, the architecture’s commitments hold by author
discipline rather than by type-system check. ADR-006 (bilateral
compile-time UORassembly) requires that the contract be enforceable
through Rust’s type system; `PrismModel`'s `Route` bound is the
type-level expression of that enforcement for the model declaration as a
whole.

**Rejected alternative 2**: Surface the trait under a different name
than `PrismModel` (e.g., `Prism`, `Model`, `Inference`, `Route`).
Rejected for `Prism` because `prism` is already the crate name —
overloading the bare name would conflate the implementation crate and
the trait. (The trait does not realize the categorical **Prism** optic;
the trait’s name derives from the implementation crate’s name; section
8, Anamorphism.) Rejected for `Model` alone because the term carries
machine-learning connotations (parameterized weights, training) that
conflict with the architecture’s compile-time-determined,
zero-cost-runtime commitments — a `PrismModel` has no learned
parameters; its behavior is type-determined. Rejected for `Inference`
because the trait names **what is declared** (the model) rather than
**what happens to declarations** (inference); inference is the runtime
behavior of a `forward` call. Rejected for `Route` because `Route` is
one of the trait’s associated types, not the trait itself; the trait
carries the hylomorphism, of which the route is one component.

**Rejected alternative 3**: Make `PrismModel` a type alias rather than a
trait. Rejected because a type alias cannot carry an associated-type
bound that enforces algebraic closure on `Route`; the closure check is
the load-bearing enforcement, and Rust’s type aliases do not support
trait-level bounds on their parameters in a way the application author’s
code is monomorphized against. The trait form admits the bound; the
alias form does not. (A type alias for the canonical instantiation
pattern — e.g., `type SimpleModel<I, O, R> = …​` over `PrismModel` — may
be added as ergonomic sugar later without superseding the trait.)

## ADR-021 — V&V framework alignment under the hylomorphism framing

**Status**: Accepted.

**Context**: ADR-019 + ADR-020 reframed Prism’s architectural
commitments in categorical vocabulary: the catamorphism `pipeline::run`
produces sealed `Grounded<T>` from foundation-vocabulary routes; the
anamorphism `prism-verify::certify_from_trace` produces
`Certified<GroundingCertificate>` by walking the trace; together they
form a hylomorphism with verifiable round-trip witnessed by the trace
(section 8, Foundation as a Signature Category; ADR-020). The
verification + validation framework Prism is conformed to needs to align
with this framing rather than treating V&V as a parallel concern.

The six-layer V&V framework Prism adopts — ASME V&V 40 (context of use,
intended-use rigor budget), NASA-STD-7009A (model M&S credibility),
Oberkampf-Roy (code verification), DO-330 (tool qualification),
OntoClean + OOPS! (ontology QA), IEEE 1012 (V&V plan structure with
integrity-level grading) — leaves four decisions open at framework
selection: (1) the Context of Use (CoU); (2) the external referent for
validation; (3) the V/IV&V independence model; (4) the IEEE 1012
integrity level (IL). The ADR-019/020 reframing sharpens each of the
four; this ADR records the resolutions.

**Decision**: The four V&V decisions resolve as follows under the
hylomorphism framing.

**Decision 1 — Context of Use**: The CoU is "UOR Framework as a
production substrate for compiled prism applications, with the
catamorphism + anamorphism pair providing internal round-trip
verification." The published UOR Foundation mathematics is in scope as
the **validation referent** (Decision 2), not as a separate CoU.
ADR-019’s normative statement — "any Prism implementation that admits a
route, sealed-type construction, or trace replay outside this structure
is non-conforming" — is a CoU statement in V&V 40 vocabulary: it
specifies what the framework is for (applications) and the conformance
bar (the structure).

**Decision 2 — External referent for validation**: Validation is
stratified, not substituted. The external referent is the published UOR
Foundation mathematics (ring on `Z/(2^n)Z`, Witt-tower theory): it
governs **spec faithfulness** — whether the wiki’s `src/` and the
implementation faithfully encode the mathematics, verified by
Oberkampf-Roy code-verification activities plus the Lean 4 corpus’s
zero-`sorry` proofs of mathematical identities. The internal referent is
the trace as anamorphism witness: it governs **implementation
reproducibility** — every `Grounded<T>` produced by the catamorphism
MUST replay through `prism-verify` to a
`Certified<GroundingCertificate>`. The trace-replay round-trip is
elevated to a first-class IEEE 1012 V&V activity, not a behavior test
fixture: the reading is normative — round-trip closure is an
architectural property the implementation MUST satisfy.

**Decision 3 — Independence (V vs IV&V)**: Independence is **structural
and built-in**. The hylomorphism’s two halves divide between two
distinct agents: `prism` is the V agent (the catamorphism produces
`Grounded` from foundation-vocabulary routes; correctness measured
against term-language semantics); `prism-verify` is the IV&V agent (the
anamorphism produces `Certified` by walking the trace, without
re-evaluating the application author’s deciders or invoking any
cryptographic hasher beyond identifier matching, per TC-05). The trace
is the artifact crossing the V/IV&V boundary. This is
independence-by-construction — the verifier cannot cheat by re-running
the catamorphism, because the anamorphism’s contract is to walk the
trace structurally. ADR-016’s "prism’s pipeline is the only sanctioned
caller of the mint primitives" + ADR-019’s normative split together
establish that the catamorphism and anamorphism are distinct surfaces;
IEEE 1012’s technical-independence dimension is satisfied structurally.
External IV&V (a third-party assurance organization re-implementing
`prism-verify` against the trace and checking the round-trip
independently) is **additional, not substitute** — the architecture’s
own split establishes the property.

**Decision 4 — Integrity Level**: A single global IL is inappropriate;
the V&V plan parameterizes deliverables by IL per consumer class. The
PRISM-substrate floor is **IL 3**. Justification: TC-01’s
compile-time-determined zero-cost-runtime commitment plus the
seal-regime + content-addressing embedding property (section 8,
Compilation as Monomorphism) lower the dynamic-validation burden
compared to systems that reach IL 3 through dynamic monitoring.
Consumer-class bands:

| Consumer class                 | Example                                                      | IL band |
|--------------------------------|--------------------------------------------------------------|---------|
| Entertainment / educational    | Toy demonstrators                                            | IL 1    |
| Cryptographic-search consumers | High-cardinality bounded first-admission search applications | IL 3    |
| Cryptographic-substrate        | Fully-homomorphic-encryption integrations                    | IL 3-4  |
| Safety-of-life                 | Not currently in scope                                       | IL 4    |

IL 3 deliverable set: V&V plan + concept-of-operations document (IEEE
1012 §5); requirements traceability matrix from `src/` to source;
code-verification artifacts (Oberkampf-Roy + the Lean 4 corpus); the
round-trip property as a normative behavior (Decision 2); tool
qualification for the codegen pipeline (DO-330). IL 4 adds: independent
assurance review, formal arguments per GSN Community Standard v3, and
explicit hazard analysis per the consumer’s safety-of-life requirements.

**Consequences**: V&V activities Prism’s wiki commits to executing are
now grounded in named architectural mechanisms rather than restated as
parallel quality concerns. The wiki’s existing V&V apparatus already
realizes much of the structure: the eight wiki validators (V1–V8) are
the structural-conformance activities; the Lean 4 corpus is the
formal-spec verification; `cargo test` + the conformance suite are the
code-verification + behavioral-test activities; `prism-verify` is the
structural IV&V agent; the trace is the witness object the V/IV&V
boundary uses. ADR-021 names these as the V&V framework’s instantiation
rather than introducing new mechanisms. Future V&V plan documents
(chapter 7, technical lifecycle Verification + Validation sections;
potentially a new `vv/` directory) author against ADR-021’s resolved
decisions rather than re-litigating them.

The IL parameterization means a single Prism deliverable is not "IL N"
globally; consumer-class-specific assurance arguments cite the relevant
IL band for their context. A cryptographic-search consumer’s V&V plan
cites IL 3; an FHE consumer’s V&V plan cites IL 3-4 with the
cryptographic-substrate justification; a hypothetical safety-of-life
consumer would have to add explicit hazard analysis and independent
assurance review per IL 4 themselves.

**Rejected alternative 1**: Treat the published UOR Foundation
mathematics as the sole CoU, with the production-substrate framing as a
downstream concern. Rejected because the architecture’s catamorphism +
anamorphism + sealed types are realized in the production substrate, not
in the foundational mathematics; conformance is checked at the substrate
level, and that’s what the CoU statement should name. The mathematics
remains the validation referent (Decision 2).

**Rejected alternative 2**: Single-referent validation against the
published mathematics, with the trace-replay round-trip captured only as
a behavior-test fixture in the conformance suite. Rejected because the
round-trip is an architectural property normatively committed by ADR-019
(initiality + uniqueness) and by TC-05 (replayability without
re-evaluating deciders); demoting it to a test fixture obscures that it
carries the architecture’s own internal V&V mechanism, distinct from
external validation against the mathematics.

**Rejected alternative 3**: Engage an external IV&V organization as the
sole independence mechanism, treating `prism-verify`'s replay surface as
an internal verification convenience. Rejected because the
catamorphism + anamorphism split **is** the V/IV&V split structurally —
the trace is the artifact crossing the boundary, and `prism-verify`'s
contract precludes it from re-running the catamorphism. External IV&V
remains valuable as an additional check (a third party re-implementing
`prism-verify` against the trace strengthens the architectural claim)
but is not the load-bearing independence mechanism.

**Rejected alternative 4**: Specify a single global IL for the
framework. Rejected because the framework spans consumer classes from
entertainment-grade demonstrators (IL 1) to safety-of-life systems (IL
4); a single IL would either over-burden low-criticality consumers with
unwarranted assurance overhead or under-specify high-criticality
consumers' rigor requirements. The per-consumer-class parameterization
is the principled position.

## ADR-022 — `PrismModel` implementation surface decisions

**Status**: Accepted.

**Context**: ADR-020 specifies the `PrismModel` contract — `Input`,
`Output`, `Route` associated types;
`forward(input) → Result<Grounded<Output>, PipelineFailure>` method;
`Route` carries a `FoundationClosed` marker bound checked at the
application’s compile time; the route-emitting proc-macro
(`prism_model!`) generates the type-level witness and the value-level
`TermArena` slice. Five implementation-surface concerns the ADR-020 text
either leaves to the implementation or contradicts the foundation source
require explicit architectural resolution before the implementation can
land. Two are contradictions (the foundation source as currently written
cannot satisfy ADR-020’s commitments); three are gaps (the architectural
decision is currently delegated to the implementation by silence).

**Decision**: Five resolutions, each binding on the foundation/prism
implementation.

**D1 — `FoundationClosed` seal mechanism**: The seal is implemented by
the standard ecosystem idiom for cross-crate-extensible-but-controlled
traits: a \#\[doc(hidden)\] pub mod \_\_sdk_seal { pub trait Sealed {} }
in `prism`, with `FoundationClosed` declaring `Sealed` as a supertrait.
The module is `pub` (so the proc-macro crate can name
prism::\_\_sdk_seal::Sealed in the impls it emits) but `#[doc(hidden)]`
(so it does not appear in rustdoc and is not part of the
publicly-discoverable API surface). The proc-macro crate emits impl
prism::\_\_sdk_seal::Sealed for \<RouteWitness\> alongside
`impl prism::FoundationClosed for <RouteWitness>`. External crates that
name \_\_sdk_seal::Sealed are technically permitted by Rust’s visibility
rules but architecturally non-conforming; the doc-hidden +
naming-convention pair is the ecosystem-standard signal of "for the SDK
only." A purely `pub(crate)` seal would prevent the SDK proc-macro from
emitting impls (which is the contradiction this resolution closes); a
fully-public seal would lose the architectural commitment that only the
SDK macro emits the impl.

**D2 — `TermArena` const construction**: Foundation adds a const
constructor to the `TermArena` public API:

``` rust
impl TermArena {
    pub const fn from_slice(slice: &'static [Term]) -> Self { /* ... */ }
}
```

The prism_model! macro emits a const ROUTE_TERMS_FOR\_\<MODEL\>:
&'static \[Term\] = &\[Term::…, …\] containing the term tree, and the
route witness’s FoundationClosed::arena_slice() (D6 below) returns it.
The catamorphism (pipeline::run_route, D5 below) consumes &'static
\[Term\] via arena_slice(). The `TermArena<CAP>::from_slice` const
constructor remains available for callers that explicitly want the
`TermArena` form (e.g., test harnesses that need the arena’s
`as_slice()` accessor or its capacity tracking); the macro’s own
emission uses the bare slice to avoid threading the arena’s `CAP`
const-generic through the `FoundationClosed` trait surface. On stable
Rust without generic_const_exprs, the slice form is the architectural
equivalent of the &'static TermArena\<CAP\> form: both expose the term
tree as a static, fully-const value the catamorphism reads at the
application’s compile time. The existing `&mut self` `push` API on
`TermArena` is preserved for runtime constructions; `from_slice` is
purely additive.

**D3 — Route declaration syntax**: The `prism_model!` macro accepts a
closure-bodied `route` function inside the model’s declaration:

``` rust
prism_model! {
    pub struct MyModel;
    impl PrismModel<MyHostTypes, MyHostBounds, MyAxisTuple> for MyModel {
        type Input  = MyInputShape;
        type Output = MyOutputShape;
        fn route(input: Self::Input) -> Self::Output {
            // closure body — Rust expression syntax, parsed by the
            // macro into a Term tree at expansion time.
            hash(concat(input.left, input.right))
        }
    }
}
```

The macro parses the `route` function’s body as a Rust expression tree;
every function call is resolved against the foundation-vocabulary names
the macro recognizes (the `PrimitiveOp` discriminants and the
`Term::Application` shapes). A call to a function the macro does not
recognize is a closure-violation; the macro emits a compile error
pointing at the offending call site rather than emitting an unsealed
impl. The closure body’s Rust syntax is the grammar enumerated below
(G1–G11). Each form names the accepted Rust syntax, the emitted `Term`
variant (or binding-table action), and any per-form restrictions. A Rust
construct outside G1–G11 is a closure violation: the macro emits a
compile error pointing at the offending span with text identifying the
rejected construct and the G1–G11 enumeration as the recognized set. The
closure body never executes as Rust at runtime; it is consumed at macro
time, mapped to the term-tree representation and the binding table, and
the macro emits the term tree (as the value the route witness’s
`arena_slice()` returns), the binding-table edits, and the
closure-checked `FoundationClosed` impl together.

Two reserved name-index sentinels appear in the grammar:
`name_index = 0` is reserved for the route’s `input` parameter (G2);
`name_index = u32::MAX` is reserved for the wildcard arm in `match` (G6)
and for the default-propagation handler in `try` (G9). All other
`name_index` values are assigned by the macro in declaration order to
`let`-introduced bindings and to the closure parameters of `recurse` and
`unfold` (G7, G8, G10).

**G1 — Integer literals**. Rust syntax: any integer literal parseable as
`u64`. Emitted:
`Term::Literal { value: <parsed>, level: WittLevel::W8 }`. The Witt
level is fixed at `W8` for the literal path; routes that require wider
literals use `lift::<W{n}>` (G4) to widen explicitly.

**G2 — The `input` parameter**. Rust syntax: the bare identifier `input`
(the route function’s sole parameter, by macro convention). Emitted:
`Term::Variable { name_index: 0 }`.

**G3 — `PrimitiveOp` operator forms**. Two Rust-syntactic surface forms
admit `PrimitiveOp` discriminants in closure bodies; both lower to
`Term::Application { operator: PrimitiveOp::<…>, args: TermList { start, len } }`
with `args` a contiguous block in the arena.

**G3a — identifier-call form**. A bare-identifier call to a lowercase
`PrimitiveOp` name. The PrimitiveOp catalog at any committed snapshot
enumerates the admissible identifiers; foundation’s canonical
`PrimitiveOp` enum at the snapshot is the authority. Foundation 0.3.6’s
catalog admits `add`, `sub`, `mul`, `xor`, `and`, `or` (binary
arithmetic and bitwise); `neg`, `bnot`, `succ`, `pred` (unary arithmetic
and bitwise); `le`, `lt`, `ge`, `gt` (binary byte-level comparison,
returning `Literal(1)` on true, `Literal(0)` on false); `concat` (binary
byte-sequence concatenation). The catalog extends through ADR-013’s
substrate-amendment-via-foundation rule (TR-08).

**G3b — binary-operator form**. A binary expression whose operator is
one of Rust’s recognized binary operators with a corresponding
`PrimitiveOp` discriminant: `+` (Add), `-` (Sub), `*` (Mul), `^` (Xor),
`&` (And), `|` (Or), `⇐` (Le), `<` (Lt), `>=` (Ge), `>` (Gt). Each
binary-operator surface form is architecturally equivalent to the
corresponding identifier-call form — both lower to identical
`Term::Application` emissions with identical `args` ordering — and the
application author selects the surface form that reads most naturally
for the operation. Unary `PrimitiveOp` discriminants (Neg, Bnot, Succ,
Pred) and byte-packing (Concat) admit only the identifier-call form per
G3a.

Arity mismatches in G3a (wrong number of arguments to the
identifier-call) and operator-mismatches in G3b (binary operator without
corresponding PrimitiveOp) are closure violations surfaced at proc-macro
expansion time pointing at the offending span.

**G4 — `Lift` (canonical injection)**. Rust syntax:
`lift::<W{n}>(operand_expr)` where `n ∈ {16, 24, 32}` names the target
Witt level. Emitted:
`Term::Lift { operand_index: <operand_term_idx>, target: WittLevel::W{n} }`.
The target level MUST be strictly greater than the operand’s level
(lossless injection); a downward `lift` is a closure violation. `lift`
is a reserved macro-vocabulary identifier — foundation does not export a
Rust function `lift`, and the macro consumes the form.

**G5 — `Project` (canonical surjection)**. Rust syntax:
`project::<W{n}>(operand_expr)` where `n ∈ {8, 16, 24}` names the target
Witt level. Emitted:
`Term::Project { operand_index: <operand_term_idx>, target: WittLevel::W{n} }`.
The target level MUST be strictly less than the operand’s level (lossy
surjection); an upward `project` is a closure violation. `project` is a
reserved macro-vocabulary identifier (parallel to `lift`).

**G6 — `match`**. Rust syntax: match \<scrutinee_expr\> { \<pat1\> =\>
\<arm_expr1\>, \<pat2\> =\> \<arm_expr2\>, …, \_ =\> \<default_expr\> }.
Emitted: Term::Match { scrutinee_index: \<scrutinee_term_idx\>, arms:
TermList { start, len } } where `arms` references a contiguous block of
`2 * num_arms` terms in the arena, alternating pattern terms and
arm-body terms. Accepted patterns: integer literal patterns (mapped to
Term::Literal { value, level: WittLevel::W8 }) and the wildcard \_
(mapped to Term::Variable { name_index: u32::MAX } as the wildcard
sentinel). Identifier patterns, tuple patterns, struct patterns, enum
patterns, reference patterns, and range patterns are closure violations.
The match MUST end with a wildcard arm (\_ =\> \<default_expr\>);
non-exhaustive matches are closure violations. The pattern-arm
alternation in the arms slice is the convention foundation’s
catamorphism reads to dispatch.

**G7 — `Recurse` (well-founded recursion)**. Rust syntax: the
macro-recognized form
`recurse(<measure_expr>, <base_expr>, |<self_ident>[, <idx_ident>]| <step_expr>)`
where `<measure_expr>` is the descent measure (a term evaluating to a
non-negative integer that decreases each step), `<base_expr>` is the
base case (taken when the measure reaches zero), and `<step_expr>` is
the recursive case with `<self_ident>` bound to the recursive-call
placeholder and (optionally) `<idx_ident>` bound to the current
iteration counter (the descending measure value at this step) per
ADR-034. Emitted:
`Term::Recurse { measure_index: <measure_term_idx>, base_index: <base_term_idx>, step_index: <step_term_idx> }`.
The SDK proc-macro lowers `<self_ident>` references inside the step body
directly to
`Term::Variable { name_index: RECURSE_PLACEHOLDER_NAME_INDEX }` and
(when present) lowers `<idx_ident>` references directly to
`Term::Variable { name_index: RECURSE_IDX_NAME_INDEX }` per ADR-034 —
both foundation-fixed name indices are the SDK’s canonical lowering
targets for these bindings, not fresh per-invocation indices.
Foundation’s catamorphism resolves these Variable references within the
enclosing `Term::Recurse`'s step subtree to the recursive call (binding
`RECURSE_PLACEHOLDER_NAME_INDEX` per ADR-029) and the current iteration
counter (binding `RECURSE_IDX_NAME_INDEX` per ADR-034) respectively.
`recurse` is a reserved macro-vocabulary identifier.

**G8 — `Unfold` (anamorphism)**. Rust syntax:
`unfold(<seed_expr>, |<state_ident>| <step_expr>)` where `<seed_expr>`
produces the initial state and `<step_expr>` is the per-step
transformation with `<state_ident>` bound to the current state. Emitted:
`Term::Unfold { seed_index: <seed_term_idx>, step_index: <step_term_idx> }`.
The `<state_ident>` parameter is assigned a fresh `name_index` (parallel
to G7’s `<self_ident>` mechanism). `unfold` is a reserved
macro-vocabulary identifier.

**G9 — `Try` (failure-promote)**. Rust syntax: the postfix `?` operator
on a sub-expression, `<expr>?`. Emitted:
`Term::Try { body_index: <expr_term_idx>, handler_index: u32::MAX }`
where `u32::MAX` is the default-propagation sentinel: foundation’s
catamorphism interprets `handler_index = u32::MAX` as "propagate the
failure unchanged through `PipelineFailure`." The `try { … }` block
syntax (unstable Rust) is not in scope; only the `?` postfix form. The
sentinel-based handler representation leaves the alternative encoding (a
real arena index in `handler_index`) syntactically reachable for
foundation’s carrier to interpret, so the encoding does not foreclose
richer handling architectures.

**G10 — `let` bindings**. Rust syntax:
`let <ident> = <value_expr>; <body_expr>` inside the closure body. The
macro assigns `<ident>` a fresh `name_index` (the next available;
indices 1, 2, … in declaration order, with index 0 reserved for `input`
per G2 and `u32::MAX` reserved per G6 / G9). Emitted: the
`<value_expr>`'s term tree is appended to the arena; a binding-table
entry is registered associating the new `name_index` with the value’s
term-tree root index; references to `<ident>` inside `<body_expr>` emit
`Term::Variable { name_index: <assigned> }`. The `let` itself does not
emit a Term variant; it modifies the binding-table mapping the macro
assembles. Shadowing (declaring two `let`s with the same identifier in
the same scope) is a closure violation. Sequential `let`s in a block are
accepted; the bindings stack with each `let`'s `<ident>` in scope
through the remainder of the block.

**G11 — Block expressions and parentheses (transparent grouping)**. Rust
syntax: `{ <stmts>; <tail_expr> }` and `(<expr>)`. The macro descends
into them without emitting a Term variant. Block expressions MUST end
with an expression statement (no trailing `;`); a trailing-`;` block is
a closure violation ("expected an expression, got a statement-terminated
block"). Parens are pure grouping with no semantic content.

Any Rust construct not enumerated in G1–G11 — including but not limited
to: closures, `if`/`else`, `loop`/`while`/`for`, `return`, references
and dereferences, method calls, field access, struct literals, array
literals, tuple literals, type ascription, casts, range expressions,
unsafe blocks, and any function call to an identifier not enumerated in
G3, G4, G5, G7, or G8 — is a closure violation. The error message text
identifies the rejected construct and the G1–G11 enumeration as the
recognized set.

The closure-body syntax was chosen over the alternatives — explicit
`Term::Application { … }` literal arena (verbose, alien to Rust
developers), builder-pattern (`route().then(…).then(…)`, ergonomic but
obscures the term-tree structure), and a custom DSL (cognitively
expensive, requires its own grammar) — because it is the maximally
Rust-native form: developers who can write Rust expressions can declare
routes; closure-violations are caught at compile time pointing at the
offending span; the macro’s input grammar is documented as the G1–G11
subset of Rust expression syntax above. Five reserved macro-vocabulary
identifiers (`lift`, `project`, `recurse`, `unfold`, plus the
route-function-name `route` itself) are the only departures from the
"any Rust function" pattern: foundation does not export Rust functions
with these names, and the macro consumes them as syntactic forms.

**D4 — Substitution-axis selection at the model declaration**: The
`PrismModel` trait is parameterized by the three substitution axes plus
the ResolverTuple substrate parameter per ADR-036, not by adding
associated types. The `A` position carries the canonical-hash-axis bound
(`A: AxisTuple + Hasher`) so axis methods like
`<A as Hasher>::initial()` are reachable type-associatedly; `R` defaults
to `NullResolverTuple` so models that emit no resolver-bound ψ-Term
variants per ADR-035 can omit the parameter at the impl site:

``` rust
pub trait PrismModel<H: HostTypes, B: HostBounds, A: AxisTuple + Hasher, R: ResolverTuple = NullResolverTuple>
where Self: __sdk_seal::Sealed {
    type Input:  ConstrainedTypeShape + IntoBindingValue;
    type Output: ConstrainedTypeShape + GroundedShape + IntoBindingValue;
    type Route:  FoundationClosed;
    fn forward(input: Self::Input) -> Result<Grounded<Self::Output>, PipelineFailure>;
}
```

``` rust
// `ConstrainedTypeShape` (declared elsewhere) carries `CYCLE_SIZE: u64`
// per ADR-032, used by the SDK proc-macro for `first_admit`'s domain
// cardinality emission per ADR-026 G16. Foundation defines fixed name
// indices `RECURSE_PLACEHOLDER_NAME_INDEX`, `RECURSE_IDX_NAME_INDEX`
// (per ADR-034), `UNFOLD_PLACEHOLDER_NAME_INDEX`, and
// `FIRST_ADMIT_IDX_NAME_INDEX` (per ADR-034) for binding the iteration
// and recursion placeholders the catamorphism's per-variant fold-rules
// resolve at evaluation time. The PrismModel trait has four substrate
// parameters per ADR-030 + ADR-036:
//   - `H: HostTypes` (host-platform witness type per ADR-022 D5),
//   - `B: HostBounds` (host-platform capacity bounds per ADR-022 D5),
//   - `A: AxisTuple + Hasher` (substitution-axis tuple with the
//     canonical hash axis bound per ADR-030),
//   - `R: ResolverTuple` (resolver tuple per ADR-036; defaults to
//     `NullResolverTuple` so models that emit no resolver-bound
//     ψ-Term variants per ADR-035 can omit the parameter).
// The catamorphism's evaluation environment threads `R` as a value
// reference and `A`/`H`/`B` as type parameters; ψ-Term variants per
// ADR-035 consult `R` at evaluation time for per-value content
// provision, and the canonical hash axis is invoked through
// `<A as Hasher>::initial()` per ADR-022 D5.
```

The model author selects the axes and the resolver tuple at the `impl`
site:
`impl PrismModel<DefaultHostTypes, MyHostBounds, (MyHashAxisImpl,), MyApplicationResolvers<MyHashAxisImpl>> for MyModel { … }`
— the third position is now an `AxisTuple` per ADR-030 (with single-axis
selections written as a 1-tuple, e.g., a single `HashAxis` impl from
prism-crypto for content-addressing routes; multi-axis tuples for
cross-domain models), and the fourth position is a `ResolverTuple` per
ADR-036 (declared via the `resolver!` SDK macro and carrying per-value
content for resolver-bound ψ-Term variants per ADR-035). The trait
itself stays at three associated types (Input, Output, Route),
preserving ADR-020’s contract surface. The parameter-as-trait-position
form expresses the H-indexed family (ADR-019, **Consequences**)
directly: each `impl` block names the family member. An application that
uses two distinct axis selections (or two distinct resolver selections)
has two `impl PrismModel<…> for MyModel` blocks (one per selection);
each is a distinct member of the indexed family and produces its own
monomorphized `forward`.

The axis-as-trait-parameter form was chosen over the alternatives:
adding three more associated types (would inflate the trait’s surface to
six associated types, harder to teach, conflates "what the model is"
with "where it runs"); macro parameters (would push axis selection out
of the type system into the macro grammar, breaking the
type-system-as-enforcement story); default-only convention (would
prevent applications from selecting non-default axes, contradicting
ADR-007’s substitution discipline).

**D5 — Catamorphism call-site**: Foundation exposes a higher-level entry
point that takes the route directly and constructs the `CompileUnit`
internally:

``` rust
pub fn run_route<H, B, A, M, R>(
    input: M::Input,
    resolvers: &R,
) -> Result<Grounded<M::Output>, PipelineFailure>
where
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    M: PrismModel<H, B, A, R>,
    R: ResolverTuple
        + HasNerveResolver<A>
        + HasChainComplexResolver<A>
        + HasHomologyGroupResolver<A>
        + HasCochainComplexResolver<A>
        + HasCohomologyGroupResolver<A>
        + HasPostnikovResolver<A>
        + HasHomotopyGroupResolver<A>
        + HasKInvariantResolver<A>,
    <M as PrismModel<H, B, A, R>>::Route: AsRef<&'static TermArena>,
```

The `prism_model!`-emitted `forward` body calls
`prism::pipeline::run_route::<H, B, A, Self, R>(input, &resolvers)` per
ADR-036. `run_route` constructs the `Validated<CompileUnit, FinalPhase>`
from the model’s Route (whose &'static \[Term\] arena slice is read via
\<M::Route as FoundationClosed\>::arena_slice(), per D6) plus the input
value (serialized to a transient `BindingEntry` via the
`IntoBindingValue` trait, per ADR-023), threads the `resolvers` value
reference through the catamorphism’s evaluation environment, and invokes
`pipeline::run` against it. The signature takes no `axes` value
parameter — axis methods are type-associated and invoked through
`<A as Hasher>::initial()` per D4’s `A: AxisTuple + Hasher` bound; only
the resolver tuple flows as a value reference. The lower-level
`pipeline::run<T, P, H>(unit: Validated<CompileUnit, P>)` API remains
for callers that want to construct the `CompileUnit` themselves (e.g.,
test harnesses, conformance suites, alternative SDK surfaces); the
higher-level `run_route` is what `PrismModel::forward` calls and what
the wiki commits to as the canonical model-execution surface.

The higher-level entry point was chosen over inline `CompileUnit`
construction in the macro (would require the macro to know foundation’s
`CompileUnit` internals, coupling the SDK macro to the substrate’s
private structure) and over exposing only `pipeline::run` (would force
every model author to construct `CompileUnit` themselves, surfacing a
stage-transition implementation detail at the application layer). The
higher-level surface keeps the architectural layer correct: the
substrate exposes `run_route`; the SDK’s macro emits `forward` body that
calls `run_route`; the application author writes `model.forward(input)`.

**D6 — `FoundationClosed` trait surface**: The trait’s full surface is:

``` rust
pub trait FoundationClosed: __sdk_seal::Sealed {
    fn arena_slice() -> &'static [Term];
}
```

`arena_slice()` returns the route witness’s term-tree slice — the
value-level term arena the `prism_model!` macro emits alongside the
impl. `pipeline::run_route` reads it via
`<M::Route as FoundationClosed>::arena_slice()` to populate the
`CompileUnit`'s `root_term` (D5). The foundation-sanctioned identity
route (`ConstrainedTypeInput`) implements the method returning `&[]` —
the empty term tree, no transformation. The route-emitting macro emits
an impl returning the parsed closure body’s term tree as a `const`
static slice (D3).

The method-on-trait form was chosen over alternatives: an associated
constant (const ARENA: &'static \[Term\]) would carry the same
information but `const`-trait-items have surface-area issues with Rust’s
const-evaluation ordering; a separate trait (`RouteTerms` carrying the
method, with `FoundationClosed` as a pure marker) would split the
closure-witness role across two traits without enabling any additional
checks; an associated type with a fixed-capacity `TermArena` would
require trait-level const generics (rejected per D2). The single trait
with one method is the surface that makes
`run_route::<…, M>(input, &axes, &resolvers)` resolve at the
application’s compile time without further infrastructure.

**Consequences**: Together the six resolutions specify enough of the
implementation surface that the foundation + `prism` + `prism_model!`
proc-macro can be built without further architectural decision. The
trait’s contract (ADR-020) plus the parameter parameterization (D4) plus
the call-site (D5) plus the syntax (D3) plus the seal (D1) plus the
const-construction primitive (D2) plus the `FoundationClosed` surface
(D6) collectively determine: what the trait surface is, how the author
declares a model, how the macro generates code, what the macro’s emitted
impls look like, what the catamorphism’s entry point is, how the closure
check is enforced at compile time, and how the catamorphism reads the
route’s term tree at runtime.

The `[H: HostTypes, B: HostBounds, A: AxisTuple, R: ResolverTuple]`
parameterization on the trait (per ADR-030’s generalization of ADR-007’s
third position plus ADR-036’s fourth model-declaration parameter) makes
the H-indexed family (ADR-019) a literal feature of the type signature:
every `impl PrismModel<…> for …` is one member of the family, and
applications can declare multiple impls for distinct selections. The
macro’s closure-bodied `route` function body is processed at expansion
time and the body never runs as Rust at runtime; the term tree the macro
emits is what `pipeline::run_route` evaluates via the catamorphism.
Foundation’s `TermArena::from_slice` const constructor enables the macro
to emit a fully-`const` route declaration, which is what ADR-020’s
"monomorphization is complete" commitment requires.

The \_\_sdk_seal::Sealed doc-hidden public module is the
ecosystem-standard form for the closure check: external crates can
technically write `impl Sealed for …` but doing so is a non-conforming
act flagged by the documentation and the naming convention. The
architecture commits the `prism_model!` proc-macro as the only
sanctioned emitter of these impls, in the same spirit as ADR-016’s
commitment that `prism`'s pipeline is the only sanctioned caller of the
mint primitives.

**Rejected alternative (D1)**: Use `pub(crate)` Sealed in
`prism::pipeline`. Rejected — the `prism_model!` proc-macro lives
outside `prism`'s `pipeline` module (typically in a sibling proc-macro
crate `prism-macros` or a `prism::macros` module published as a separate
compilation unit) and so cannot name a `pub(crate)` supertrait. The
doc-hidden public module preserves the architectural commitment without
violating Rust’s visibility rules.

**Rejected alternative (D3)**: Accept `Term::Application { … }`
literal-arena syntax. Rejected — verbose to write, alien to Rust
developers, and the closure-bodied form is what the architecture wants
developers to read as "this is just a function." Hundreds of nested
`Term::Application` constructors per model would replicate the failure
mode the closure-bodied form is meant to avoid: the architecture’s
intent gets lost behind hand-rolled term-tree literals that no one
reads.

**Rejected alternative (D4)**: Seven associated types on `PrismModel`
(`Input`, `Output`, `Route` plus `HostTypes`, `HostBounds`, `AxisTuple`,
`ResolverTuple`). Rejected — conflates two distinct concerns: what the
model declares (Input, Output, Route) vs what the family member is
parameterized by (H, B, A, R). The trait’s surface should name only the
former; the latter is a per-impl-block selection that lives in the
impl’s type parameters.

**Rejected alternative (D5)**: Inline `CompileUnit` construction in the
macro. Rejected — couples the macro to foundation’s `CompileUnit`
internals, breaking the substrate-vs-SDK boundary. Foundation’s
`pipeline::run_route` higher-level entry point keeps the macro’s emitted
code at the architectural layer the wiki commits to.

**Rejected alternative (D2)**: Have FoundationClosed expose the term
tree as &'static TermArena\<CAP\> (associated constant or method) rather
than as &'static \[Term\]. Rejected because Rust’s trait-level const
generics on the form needed to make CAP a per-impl quantity require
`generic_const_exprs` (unstable); fixing `CAP` at the trait level would
force every route in a workspace to share a capacity ceiling. The slice
form admits per-route term-count variation without trait-level const
generics and exposes the static, fully-`const` term tree the
catamorphism consumes. The slice form is the canonical surface; the
`TermArena::from_slice` constructor remains available for callers that
explicitly want the arena form (test harnesses needing the arena’s
`as_slice()` accessor or capacity tracking).

## ADR-023 — `M::Input` value flow into the `CompileUnit` binding table

**Status**: Accepted.

**Context**: ADR-022 D5 specifies that
`pipeline::run_route<H, B, A, M>(input: M::Input)` constructs the
`Validated<CompileUnit, FinalPhase>` "from the model’s `Route` …​ plus
the input." The Route part is realized by reading
`<M::Route as FoundationClosed>::arena_slice()` (D5 + D6). The input
part is unspecified: an `M::Input` value of arbitrary
`ConstrainedTypeShape` cannot flow into the `CompileUnit` binding table
(`foundation::enforcement::BindingsTable`) without a serialization
mechanism, because the BindingEntry::bytes field has type &'static
\[u8\] — content-addressed static bytes — and an M::Input value supplied
at runtime is not static. The `Term::Variable { name_index: 0 }`
references the macro emits for the route’s `input` parameter therefore
have no runtime resolution mechanism. ADR-022 was silent on this; the
absence is an architectural gap that blocks correct catamorphism
execution for any non-empty `Input`.

**Decision**: Foundation declares a trait, `IntoBindingValue`, that any
`ConstrainedTypeShape` used as a `PrismModel::Input` MUST implement. The
trait surface is:

``` rust
pub trait IntoBindingValue: ConstrainedTypeShape {
    /// Serialize this input value into the binding-table form.
    /// `out` is a fixed-capacity buffer the call-site provides;
    /// the implementation writes the canonical content-addressable
    /// byte sequence and returns the written length.
    fn into_binding_bytes(&self, out: &mut [u8]) -> Result<usize, ShapeViolation>;

    /// Maximum byte length any value of this shape can produce.
    /// Used by `pipeline::run_route` to size the on-stack buffer
    /// and reject inputs that would overflow.
    const MAX_BYTES: usize;
}
```

`pipeline::run_route` calls
`input.into_binding_bytes(&mut buf[..max_bytes])` with a stack buffer of
size `<B as HostBounds>::ROUTE_INPUT_BUFFER_BYTES` (migrated to
`HostBounds` per ADR-037; was foundation-fixed
`pipeline::ROUTE_INPUT_BUFFER_BYTES`), where
`max_bytes = <M::Input as IntoBindingValue>::MAX_BYTES`. Inputs
declaring a `MAX_BYTES` exceeding
`<B as HostBounds>::ROUTE_INPUT_BUFFER_BYTES` are rejected at runtime
with a `PipelineFailure::ShapeViolation` carrying the IRI
`https://uor.foundation/pipeline/RouteInputBufferShape/maxBytes`. The
serialized bytes are hashed through the selected `Hasher` (initial
state, `fold_bytes` over the written prefix, `finalize`) to produce a
`ContentAddress`; the first 8 bytes of the digest are interpreted
big-endian as a `u64` content fingerprint. The result populates a
transient
`Binding { name_index: 0, type_index: 0, value_index: 0, surface: <M::Input as ConstrainedTypeShape>::IRI, content_address }`
passed into `CompileUnitBuilder::bindings(&[transient_input])` before
`validate()`. The transient binding lives in the `CompileUnit`'s
bindings slice alongside any static bindings the route declares.

The foundation-fixed ceiling is the stable-Rust 1.83 equivalent of
nightly’s per-impl-sized form. On stable Rust, sizing the buffer as
\[u8; \<M::Input as IntoBindingValue\>::MAX_BYTES\] requires
`generic_const_exprs` (unstable); the foundation-fixed ceiling exposes
the same architectural surface (a static, `const`-known buffer-size
invariant the catamorphism depends on) without the unstable feature. The
architectural commitment is to the foundation-fixed ceiling form; the
specific numeric value is a foundation parameter, not architecture, and
raising the ceiling for applications with larger inputs is a
foundation-parameter change rather than an application-side override.

The foundation-sanctioned identity route (`ConstrainedTypeInput`)
implements `IntoBindingValue` returning zero bytes (`MAX_BYTES = 0`);
`into_binding_bytes` writes nothing and returns `Ok(0)`. The macro adds
the trait bound to `PrismModel`'s `Input` associated type when emitting
impls (so author-declared inputs carry the bound).

**Consequences**: Routes that reference the `input` parameter resolve
the `Term::Variable { name_index: 0 }` reference at runtime to the input
value’s content-addressable byte sequence, which the catamorphism then
reads through the standard binding-table lookup path
(`Grounded::get_binding` and friends). The author writes
`into_binding_bytes` once per `ConstrainedTypeShape` they use as an
`Input`; for shape-derived inputs (those produced by `product_shape!`,
`coproduct_shape!`, `cartesian_product_shape!`) the SDK macros emit the
`IntoBindingValue` impl alongside the `ConstrainedTypeShape` impl, so
the author writes nothing.

The trait is sealed via the same \_\_sdk_seal::Sealed supertrait as
`FoundationClosed` and `PrismModel`: only foundation and the SDK macros
emit impls, preserving the architectural commitment that closure-bound
values flow through sanctioned constructors only.

**Rejected alternative 1**: Serialize the input via a generic
`serde::Serialize` impl. Rejected — `serde` is a heavyweight dependency
for foundation; the canonical-byte-sequence requirement
(content-addressing demands a single canonical serialization) is
stricter than `serde`'s "any serializable form" contract; a
`serde`-driven path would invite the `bincode`/`postcard`/`json`-style
debate that foundation’s compile-time-zero-cost discipline rules out.
The dedicated trait surface is foundation-internal and has one canonical
implementation per shape.

**Rejected alternative 2**: Make `pipeline::run_route` accept binding
bytes directly (`run_route<…, M>(input_bytes: &[u8])`) rather than a
typed `M::Input`. Rejected — pushes the serialization burden onto every
caller, breaks the "developer writes `model.forward(input)`" surface
ADR-020 commits to, and makes type-system enforcement of input-shape
conformance impossible (the bytes are opaque to the type system).

**Rejected alternative 3**: Defer input-binding until a future ADR.
Rejected — the gap blocks correct catamorphism execution for non-empty
inputs; the architecture must specify the mechanism for the trait
surface to be complete. Currently only `ConstrainedTypeInput` (empty
shape) works, which is insufficient for any real application.

**Rejected alternative 4**: Have `pipeline::run_route` allocate the
buffer per-impl-sized via \[u8; \<M::Input as
IntoBindingValue\>::MAX_BYTES\], so each route’s buffer is exactly the
size its input declares. Rejected because Rust’s trait-level const
generics on the form needed to size a buffer with an associated constant
from a generic trait require `generic_const_exprs` (unstable); the
`HostBounds`-parametric ceiling (per ADR-037:
`<B as HostBounds>::ROUTE_INPUT_BUFFER_BYTES`) exposes the same
architectural surface (a static, `const`-known buffer-size invariant the
catamorphism depends on) on stable Rust. The runtime-rejection behavior
for inputs declaring
`MAX_BYTES > <B as HostBounds>::ROUTE_INPUT_BUFFER_BYTES` keeps the
type-system enforcement of input-shape conformance intact: an input
whose static `MAX_BYTES` exceeds the application-selected ceiling fails
at the same place a `generic_const_exprs`-form would fail at compile
time, just relocated to runtime under the stable-Rust form. The
`HostBounds`-parametric form is the canonical architectural commitment;
the per-impl-sized form is not a future migration target but the
rejected stable-Rust alternative.

## ADR-024 — Three-layer algebraic closure: substrate, prism, implementation

**Status**: Accepted.

**Context**: ADR-013 commits `prism` to closure under `uor-foundation`'s
vocabulary — every type `prism` exposes derives from foundation’s
type-declaration vocabulary, every operation composes `PrimitiveOp`
discriminants. The closure is one-dimensional in ADR-013’s text:
substrate vocabulary in, no extension. As the framework matures and
applications declare structured routes (ADR-020), a second closure
surface appears at the `prism` layer — the operator set application
authors compose to express routes — and a third at each implementation,
where domain-specific verbs (named compositions of prism operators
applied to substrate primitives, declared by a Layer-3 implementation
crate) compose prism operators into named, reusable units. The
architecture has three closures, not one; ADR-013’s text addresses only
the first. Without an explicit framing of the three-layer structure, the
relationship between operator-set commitments (ADR-025, ADR-026) and the
existing closure commitment (ADR-013) is unstated, and the
implementation layer’s closure pattern is not architecturally named.

**Decision**: The architecture commits to **three layers of algebraic
closure**, each with its own carrier, its own operator set, and its own
closure check. The three layers compose: each layer’s operators take
operands from the layer below.

Layer 1 — **Substrate closure**. Carrier: `uor-foundation`'s primitive
vocabulary (the `Term` enum’s variants, the `PrimitiveOp` discriminants,
the `ConstraintRef` variants, the `WittLevel` ceiling). Operators: the
algebra-level composers and endomorphisms that act on closures over the
constraint vocabulary (specified in ADR-025). Closure check: every
algebra reachable at substrate level decomposes under the substrate
operator set into irreducibles drawn from foundation’s primitive
vocabulary. ADR-013’s commitment is the type-and-operation half of
substrate closure; ADR-025 adds the operator-set half.

Layer 2 — **Prism closure**. Carrier: routes over substrate-closed
shapes — `ConstrainedTypeShape` impls bounded by `prism`'s declared
bounds, composed into `forward` bodies via the operator set. Operators:
the prism operator set (specified in ADR-026). Closure check: every
route reachable at prism level decomposes under the prism operator set
into substrate-closed primitives. The macro’s `FoundationClosed` impl
emission (ADR-020, ADR-022 D1) is the type-level expression of prism
closure for whole-route declarations.

Layer 3 — **Implementation closure**. Carrier: each implementation’s
verb set — named, reusable compositions of prism operators applied to
substrate primitives, declared by the implementation for use within its
own routes (each Layer-3 crate declares verbs whose names and semantics
are domain-specific to that crate’s substrate; the architecture commits
to the closure pattern, not to specific verb identifiers). Operators:
composition under prism operators only — the implementation introduces
no new operators, only new named compositions. Closure check: every verb
is a composition of prism operators applied to substrate primitives ∪
other verbs of the same implementation ∪ verbs of explicitly imported
implementations; the verb-reference graph through non-`recurse`
operators is acyclic.

**Verb declaration mechanism**: An implementation declares a verb via a
`verb!` SDK macro (parallel to `prism_model!`, `output_shape!`, etc.).
The macro takes a closure-bodied form analogous to `prism_model!`'s
route declaration:

``` rust
verb! {
    pub fn my_named_verb(input: ...) -> ... {
        // closure body composed of prism operators (G12–G19)
        // applied to substrate primitives (G1–G11) and other
        // verbs declared in this implementation
    }
}
```

The macro emits the verb’s term-tree fragment as a &'static \[Term\]
slice and a `pub fn` whose body the `prism_model!` macro can reference
by name during route-closure expansion. The verb-closure check
(acyclicity through non-`recurse` operators; closure under foundation
primitives ∪ own-implementation verbs ∪ imported verbs) is performed at
the application’s compile time by the `verb!` macro on each verb, plus a
final whole-implementation cycle check the `prism_model!` macro performs
over the verb-reference graph reachable from the model’s route. A cycle
in the verb-reference graph through non-`recurse` operators is a closure
violation, surfaced as a Rust compile error at the offending verb’s
`verb!` invocation site.

**Axis declaration mechanism**: An implementation declares a
substrate-extension axis via the `axis!` SDK macro per ADR-030,
paralleling `verb!`. The macro emits the axis trait declaration, the
sealed-trait marker, the kernel-identifier consts, and the dispatch glue
the catamorphism uses. The closure check at the `axis!` invocation
verifies the trait’s bounds satisfy `AxisExtension`'s contract (sealed,
deterministic, \#\![no_std\]-clean, output-bounded). Layer-3
implementations contribute both verbs (named compositions of operators)
and axes (substrate-extension vocabularies); both go through SDK macros,
both are sealed via \_\_sdk_seal::Sealed, both participate in the
closure check at the `prism_model!` invocation site.

**Cross-implementation verb imports**: An implementation that wants to
use verbs from another implementation declares them through a
`use_verbs!` macro at the importing crate’s root (parallel to Rust’s
`use` statement but specific to verb identifiers):

``` rust
use_verbs! {
    from other_implementation_crate {
        verb_name_a,
        verb_name_b,
    };
}
```

The macro emits trait-method-style re-exports for the named verbs, gated
on the imported crate’s seal regime (the imported crate’s `verb!` impls
are themselves sealed via the standard \_\_sdk_seal::Sealed pattern).
The importing implementation’s verb-closure check treats imported verbs
as opaque atoms satisfying the closure invariant; the imported
implementation’s own `verb!` macro performs that implementation’s
closure check. Imported verbs participate in the importing
implementation’s acyclicity check (the verb-reference graph including
imports must be acyclic outside `recurse`).

The three-layer structure is parametric in the substitution axes
(ADR-007). Substrate closure varies by `(HostTypes, HostBounds, Hasher)`
selection (which determines the primitive vocabulary’s instantiation at
the application’s compile time); prism closure varies in the same way
(the operator set’s lowering rules are parametric in the axes);
implementation closure varies as well (each implementation’s verbs
target a specific axis selection or range). No layer’s closure is fixed
at any specific axis selection; the closure procedures are theorems, the
snapshots at any selection are derivable.

**Consequences**: ADR-013’s substrate closure becomes one of three
closures, with ADR-024 as the spine. ADR-025 and ADR-026 specify the
substrate and prism operator sets respectively; together with ADR-013
they fully specify Layers 1 and 2. Layer 3 is implementation-defined per
the pattern above; each implementation’s wiki (or equivalent) records
its verb set. The three closures are independent (an implementation can
extend its verb set without touching prism; prism can extend its
operator set without touching substrate, subject to ADR-013’s
substrate-amendment requirement) and compatible (operators at one layer
compose objects from the layer below).

The architectural property the three-layer closure is load-bearing for:
parametric scaling. Nothing about the architecture is hardcoded at a
specific catalog enumeration, a specific Witt-level ceiling, a specific
verb count, or a specific `n` — every layer’s closure is enumerable at
any committed substitution-axis selection, and the relationships between
layers are theorems whose conformance is checked at each
implementation’s compile time.

**Rejected alternative 1**: Treat all three closures as a single flat
commitment under ADR-013. Rejected because ADR-013 is specifically about
substrate’s relationship to `uor-foundation`'s type-and-operation
vocabulary; extending it to cover the operator-set surface and the
implementation verb-pattern conflates three concerns with distinct
change cadences (substrate vocabulary changes through foundation
amendment per TR-08; prism operator set changes through prism release;
verb sets change with each implementation) and three distinct
conformance checks.

**Rejected alternative 2**: Merge the prism and implementation layers —
treat verbs as just another kind of prism operator. Rejected because
verbs are domain-specific (the verb set of one Layer-3 implementation is
not appropriate for an unrelated Layer-3 implementation — a
tensor-compute crate’s verbs do not transfer to an FHE crate, etc.)
while prism operators are domain-agnostic; conflating them would require
prism’s release to enumerate every domain’s verbs, defeating the
substrate-stability property and contradicting ADR-014’s "operation
declaration vs operation shipment" separation.

**Rejected alternative 3**: Push verb-set declaration entirely outside
the architecture, treating verbs as application-private compositions
with no architectural status. Rejected because the verb-closure pattern
(acyclicity through non-recurse operators; cross-implementation imports
through explicit declaration) is itself an architectural commitment — it
determines whether a verb-using implementation conforms to the
architecture’s parametricity guarantees. Implementations that introduce
new primitive operations under the guise of verbs (rather than
compositions of prism operators) violate ADR-013’s substrate-closure
commitment; the architecture must explicitly carry the verb-pattern
definition to make this check well-formed.

## ADR-025 — Substrate operator set: composers, endomorphisms, and the catalog as conformance test data

**Status**: Accepted.

**Context**: ADR-024 commits to substrate closure as one of three
layers. ADR-013 specifies substrate closure at the type-and-operation
level; what’s not specified is the **operator** set under which
substrate-level algebras compose. The catalog of algebras
(`catalog_extended_v2.json` and successors) and the transition tables
(`transition_table_product`, `transition_table_coproduct`,
`transition_table_unary_add`, etc.) at any committed snapshot enumerate
a finite closure of algebras under specific operators with specific
composition rules. The architecture currently treats the catalog and
transition tables as discovery artifacts; without an ADR commitment to
which operators are normative, conformant implementations could disagree
about whether a given algebra is reachable, what its decomposition kind
is, or what its composition with another algebra produces.

**Decision**: The substrate operator set has two components, applied to
closures over the constraint vocabulary (`Site`, `Carry`, `Affine1`,
`AffineK` and their successors at any HostBounds selection):

**Composer operators**: binary algebra-level operations that compose two
operand algebras into a composite algebra.

- `×` (partition_product). Composition rule PT_3: Betti numbers add at
  the nerve level (Künneth applies for the snapshot’s ConstraintRef
  alphabet; the rule extends with the alphabet); site counts add per
  ProductLayoutWidth (composite SC = SC(A) + SC(B)); CONSTRAINTS combine
  canonically per the constraint-pair canonicalization rule.

- `+` (partition_coproduct). Composition rule ST_10: Betti numbers add
  per the ST_10 corollary; site count is `max(SC(A), SC(B)) + 1` per
  CoproductLayoutWidth; CONSTRAINTS combine via variant ordering by
  content fingerprint.

**Endomorphism operators**: unary algebra-level operations parametric in
a width parameter (typically the Witt-level `n_bits`), forming an
**arithmetic-tower endomorphism family** indexed by `op ∈ Γ`, where
`Γ = {Add, Sub, Mul, Div, Mod, Pow}` is the ring-axis arithmetic
operator set on `Z/(2^n)Z` (per ADR-053’s substrate-catalog extension),
separate from the hypercube-axis operator set `{Xor, And, Or, Bnot}`;
the catalog distinction reflects the two metric axes per the
`MetricAxis` enum. Per ADR-050, every ring-axis and hypercube-axis
primitive evaluates at the full Witt tower (W8 through
`TERM_VALUE_MAX_BYTES`-bounded widths) with width =
`max(operand widths)` for binary ops.

- `after_op(src, n_bits)` for each `op ∈ Γ`: appends to `src`'s witness
  set the constraints emitted by one application of `op` with a fresh
  LWE operand at width `n_bits`. The emission rule has a **regime
  split**: a pre-triality rule applies for `n_bits < 4` (where the
  address space cannot host the full T=3 cycle); a post-triality rule
  applies for `n_bits ≥ 4` (where bits {0,1,2} close the triality cycle
  and the bit-1 anchor establishes). The regime-split structure, the
  constants T=3 (triality dimension) and O=8 (Hurwitz bound), and the
  derived constant `pent = O − T = 5` are theorem-grounded — they belong
  to the gauge-tower’s algebraic structure as normed-division-algebra
  extensions, not to a chosen encoding.

The disambiguator between `×` and structural coincidence is **PT_1**: an
algebra whose witness is structurally site-disjoint with no tag-pinner
and whose sum-of-component-sizes equals its observed site count is
`partition_product`-decomposable. An algebra that is Betti-additive
without satisfying PT_1’s site-disjointness —
`irreducible_kunneth_coincidence` in the catalog — is irreducible. PT_1
is the conformance test for `×` classification; without a normative
commitment to PT_1, two implementations could classify the same algebra
differently.

The catalog and transition tables at any committed snapshot enumerate
the closure of substrate-admissible irreducibles under the composer
operators (`×`, `+`) plus the application of endomorphism operators
(`after_op` for `op ∈ Γ`) at the snapshot’s parameter ranges. Any
committed snapshot (defined by the snapshot’s ConstraintRef alphabet
version, scope `n ∈ {n_min..n_max}`, and any other snapshot-level
parameters) is one row of an H-indexed family. Algebra IDs are 16-hex
content fingerprints; future snapshots at extended `n` or alphabets do
not invalidate older IDs because the IDs derive from algebra structure,
not from list position.

The catalog’s `decomposition_kind` enumeration follows the
operator-to-kind mapping:

- `×` generates `partition_product` (catalog kind populated at any
  snapshot at which composite algebras have been enumerated under the
  operator; the count is snapshot-specific).

- `+` generates `partition_coproduct` (catalog kind populated to
  whatever count of genuine coproducts the snapshot’s enumeration scope
  contains; under PT_1 disambiguation, entries that are Betti-additive
  without satisfying the site-disjointness criterion reclassify to
  `irreducible_kunneth_coincidence` and do not appear as coproducts).

- Each `after_op` for `op ∈ Γ` generates an arithmetic-tower
  endomorphism kind; the snapshot’s transition tables enumerate the
  resolutions per `op`, with the regime split (pre- and post-triality
  emission rules) verified at the snapshot’s enumeration scope. The
  architectural commitment is to the operator family
  `{after_op : op ∈ Γ}` and the regime split; specific snapshot
  enumeration coverage (which `op` values, which `n_bits` ranges) is
  snapshot-specific.

- Algebras that are not generated by any operator at the current
  snapshot are `irreducible`; algebras that are Betti-additive without
  satisfying PT_1 are `irreducible_kunneth_coincidence`.

The catalog’s `decomposition_kind` enumeration at any snapshot is a
subset of the operator-to-kind mapping populated by enumeration; the
architecture commits to the **mapping**, not to specific snapshot
enumerations. Future snapshots at extended `n` may populate additional
kinds.

**Composer operators vs endomorphism operators in catalog terms**:
Composer operators (`×`, `+`) generate decomposition kinds for the
catalog directly; the catalog records each composite’s
`decomposition_factors` field naming the operands. Endomorphism
operators (`after_op`) predict catalog membership rather than generating
new decomposition kinds: the result of `after_add(src, n_bits)` is
either a pre-existing catalog entry (the operator collapses to an
already-catalogued algebra, possibly itself for fixed points) or
`absent_structurally_distinct` (a novel algebra not in the current
snapshot — a candidate for future snapshot inclusion). The transition
table for an endomorphism records the prediction; the catalog records
the resulting algebras when they’re present. Both patterns are
conformance-checkable: composer-generated algebras'
`decomposition_factors` match the operator’s operands;
endomorphism-predicted algebras' resolution status agrees across
implementations at the snapshot’s enumeration scope.

**Consequences**: ADR-025 commits the architecture to a substrate-level
operator set `{×, +, after_op for op ∈ Γ}` plus the PT_1 disambiguator.
The catalog and transition tables at any committed snapshot are
**conformance test vectors** for the operator set’s predictions: a
conformant Layer-1 implementation reproduces every catalog entry’s
`algebra_id`, `betti`, `witness`, `decomposition_kind`, and
`decomposition_factors`; reproduces every transition-table row’s
`composite_*` fields and `resolution_status`; reproduces the PT_1
classifications for every `irreducible_kunneth_coincidence` vs
`partition_product` distinction. Conformance is layer-1-local: it
concerns substrate behavior at the snapshot, independent of prism’s
operator set or any implementation’s verb set.

The arithmetic-tower endomorphism family’s regime split makes the
**Categorical X regime split** (per the ADR-025 glossary entry)
architecturally normative at the substrate layer: T=3 and O=8 govern the
`n_bits=4` transition and the `n_bits=8` Hurwitz boundary respectively,
and any implementation’s `after_op` runtime MUST exhibit these
transitions. The constants are theorem-grounded; the architecture
inherits them from the algebraic structure of normed division algebras
and commits to them as substrate-level invariants.

Bitwise operations (`Xor`, `And`, `Or`, `Bnot`) are PrimitiveOps but are
not in `Γ`; consequently they do not generate substrate-level
endomorphism kinds under the arithmetic-tower theorem framework. They
are reachable as `Term::Application` operators at the term-language
level (and through G3 in the closure-body grammar) but do not contribute
to the catalog’s algebraic structure. If a future theorem covers bitwise
operations in an analogous endomorphism framework, ADR-025 amends to
extend `Γ`.

**Rejected alternative 1**: Treat the catalog and transition tables as
normative reference data with a fixed enumeration scope. Rejected — any
specific snapshot’s `n` range and ConstraintRef alphabet are points in
an H-indexed family, not architectural ceilings; baking them into the
architecture would make the framework non-parametric in the substitution
axes and require an ADR amendment for every snapshot extension.

**Rejected alternative 2**: Commit to `×` and `+` only, leaving
`after_op` outside the substrate operator set. Rejected — the
arithmetic-tower endomorphisms are first-class catalog operators in the
transition tables (`transition_table_unary_add` is normative test data);
without an ADR commitment, the regime-split structure (T=3 triality
threshold, O=8 Hurwitz bound) is implicit and conformance is undefined
for the endomorphism predictions.

**Rejected alternative 3**: Treat all 10 PrimitiveOps as inducing
substrate-level endomorphism operators in the same framework. Rejected —
the Categorical X regime split is grounded in the gauge tower’s
normed-division-algebra structure, which holds for `Γ = {+, −, ×, ÷, ^}`
but not for the bitwise operations. Forcing the framework onto bitwise
ops would either require a different theorem (which the architecture
doesn’t currently have) or introduce a fictional regime split absent
from the algebra. Restricting the family to `Γ` keeps the commitment
theorem-grounded.

## ADR-026 — Prism operator set: route-level composers and the model-DSL surface

**Status**: Accepted.

**Context**: ADR-024 commits to prism closure as the second of three
layers. ADR-026 specifies the operator set under which routes —
`forward` bodies in `PrismModel` impls — are composed at prism level.
The closure-body grammar (ADR-022 D3, G1–G11) specifies the
substrate-level forms an application author writes in a route’s closure
body. The route-level composers — operators that compose multiple
substrate forms into structured routes — are not specified by G1–G11
alone; without a prism-level operator set, application authors writing
structured computations (iteration over rounds, tree-shaped reductions,
search over fibers, parallel pairings of independent routes) either
hand-roll the structure outside the type system (verbs declared in
prose, computation hand-rolled in sibling Rust modules, Term tree
degenerate to a placeholder literal — the architecturally non-conformant
pattern) or stretch G1–G11’s primitive forms to express patterns the
grammar wasn’t designed for.

**Decision**: The prism operator set has **seven operators**. Each
operator is parametric in the substitution axes `(H, B, A)`, lowers
deterministically to a substrate-level term tree per a stated rule, and
exposes a Rust-syntactic form recognized by the `prism_model!` macro
through the closure-body grammar extension G12–G19 (specified in this
ADR’s **Consequences**). The seven operators are joined by an eighth
syntactic form, G19, which is not a prism operator but the
macro-recognized surface for the substitution-axis-realized verb form
(`Term::AxisInvocation`, per ADR-029, generalized per ADR-030). The
seven operators:

- `compose(f, g)` — sequential function composition. Operands: two
  routes `f: A → B`, `g: B → C`. Result: route `A → C` whose term tree
  is `g`'s tree with `f`'s tree substituted at `g`'s input variable
  position. The macro lowers via sub-tree substitution at expansion
  time.

- `parallel_compose(f, g)` — parallel composition at the morphism level.
  Operands: two routes `f: A → C`, `g: B → D`. Result: route
  `A × B → C × D` whose term tree is the partition-product of `f`'s and
  `g`'s trees, with input components routed independently to each
  operand. Distinct from `partition_product` below: `partition_product`
  operates on shapes (type constructor); `parallel_compose` operates on
  routes (morphism constructor). Both are needed because a closed
  operator set is closed under both directions of structural
  composition.

- `fold_n(n, init, |state, idx| step)` — bounded linear iteration.
  Operands: a compile-time-known iteration count `n` (a const literal, a
  substitution-axis-derived associated constant from `H`, `B`, or `A`,
  or a route-parameter), an initial state `init`, and a step closure
  binding `state` (the current accumulator) and `idx` (the iteration
  index, ranging `0..n`). Result: route from `init`'s type to the step’s
  accumulator type after `n` iterations. The macro lowers to either an
  unrolled `Term::Application` chain (when `n` is a const literal at or
  below `<B as HostBounds>::FOLD_UNROLL_THRESHOLD` per ADR-037, with
  `idx` substituted as a `Term::Literal` at expansion time per unroll
  position) or `Term::Recurse { measure_index, base_index, step_index }`
  (when `n` exceeds the threshold or is parametric, with `state`
  resolved via `RECURSE_PLACEHOLDER_NAME_INDEX` and `idx` resolved via
  `RECURSE_IDX_NAME_INDEX` per ADR-034’s iteration-counter binding
  extension to ADR-029’s `Term::Recurse` fold-rule).

- `tree_fold(reducer, leaves)` — pairwise tree reduction. Operands: a
  binary reducer route `reducer: A × A → A` and a list of leaves with
  finite, compile-time-known cardinality bounded by HostBounds. Result:
  route from the leaves' partition-product shape to the reducer’s output
  type, via successive halving levels. The macro lowers to `fold_n` over
  levels, depth `ceil(log2(leaves.len()))`, with each level applying the
  reducer pairwise to adjacent operands.

- `first_admit(domain, predicate)` — first-admission search over a
  parametric finite ring. Operands: a domain (a HostBounds-derivable
  finite ring — typically a `WittLevel`-indexed ring `W{n}` or a
  partition-product / partition-coproduct of such rings) and a predicate
  route over the domain. Result: a route from the domain’s identity to a
  coproduct-shaped value distinguishing "first admitting index found"
  (in canonical successor order over the ring) from "exhausted without
  admission" per ADR-034’s result-value convention. The macro lowers
  `first_admit` to
  `Term::FirstAdmit { domain_size_index, predicate_index }` per ADR-034
  (the twelfth Term variant; the lowering target shifted from a
  `Term::Recurse`-based structural declaration in ADR-026’s original
  commitment to a dedicated variant with structural short-circuit on
  first admission). Foundation’s catamorphism evaluates
  `Term::FirstAdmit` per ADR-029’s per-variant fold-rule (iterate `idx`
  ascending from 0 to `<domain>::CYCLE_SIZE` per ADR-032 sequentially
  with structural short-circuit on first admission, emitting a
  coproduct-shaped TermValue); the implementation-runtime override per
  the three-way responsibility split below remains available for
  **strategy** (sequential vs parallel coset traversal, cancellation
  policy, cost-budget enforcement) but is no longer load-bearing for
  structural correctness.

- `partition_product(A, B)` — Cartesian shape composition at the type
  level. Operands: two `ConstrainedTypeShape` impls `A` and `B`. Result:
  a `ConstrainedTypeShape` impl whose
  `SITE_COUNT = A::SITE_COUNT + B::SITE_COUNT`, whose `CONSTRAINTS` are
  the canonically-ordered concatenation of `A::CONSTRAINTS` and
  `B::CONSTRAINTS`, and whose IRI is content-deterministic per ADR-017.
  Same operator as ADR-025’s substrate-level `×` at the catalog-algebra
  level, observed at the type level. The macro emits the resulting
  `ConstrainedTypeShape` impl when the operator appears at the type
  level (in `type Input` or `type Output` positions).

- `partition_coproduct(A, B)` — alternation shape composition at the
  type level. Operands: two `ConstrainedTypeShape` impls `A` and `B`.
  Result: a `ConstrainedTypeShape` impl whose
  `SITE_COUNT = max(A::SITE_COUNT, B::SITE_COUNT) + 1`, whose
  `CONSTRAINTS` combine via variant ordering by content fingerprint per
  ST_10, and whose IRI is content-deterministic per ADR-017. Same
  operator as ADR-025’s substrate-level `+` at the catalog-algebra
  level, observed at the type level.

Each operator is parametric in `(H, B, A)`: no const literals are
architecturally privileged, no caps are hardcoded, no specific WittLevel
is required. The same operator-set ADR holds for an FHE-substrate
consumer (different `B`, different ring-level operations) as for a
cryptographic-search consumer (e.g., a W32-domain consumer with a
content-addressing axis selection) as for a tensor-compute consumer
(different `B`, tensor-axis selections) — the operator definitions don’t
change, only the substitution-axis selections do. The operator set’s
**closure** is the architectural commitment: any route reachable through
these seven operators applied to substrate-closed primitives is
prism-closed; any route requiring an operator outside the seven requires
an ADR amendment to extend the set.

**first_admit’s three-way runtime responsibility**: The
structural-inference operator `first_admit` requires evaluation of the
predicate at candidate values across the domain. Per ADR-034, structural
correctness is a foundation-level commitment (the catamorphism evaluates
`Term::FirstAdmit` end-to-end with sequential ascending iteration and
short-circuit on first admission); the implementation-runtime override
remains available for **strategy** selection. The three-way split:

- Substrate owns the **structural primitives** the declaration composes
  from: `Term::FirstAdmit` per ADR-034 (the dedicated variant);
  `Term::Application` over `PrimitiveOp` discriminants for the predicate
  body’s primitive operations; `ConstraintRef` variants for the
  halt-predicate constraints; the `WittLevel` ceiling parameter for the
  domain’s cardinality; `<Domain>::CYCLE_SIZE` per ADR-032 for
  proc-macro-time cardinality introspection. Foundation’s catamorphism
  evaluates `Term::FirstAdmit` per ADR-029’s per-variant fold-rule, so
  structural correctness (sequential ascending iteration with
  short-circuit on first admission, coproduct-shaped result) is a
  foundation-level commitment.

- Prism owns the **operator** `first_admit` as a typed declaration form
  (ADR-026 G16): it commits to "search a finite parametric domain in
  canonical successor order under the predicate, terminate on first
  admission, fail on exhaustion." The macro’s lowering emits
  `Term::FirstAdmit` per ADR-034; foundation evaluates the variant.

- Implementation owns the **runtime strategy** that evaluates the
  declaration: sequential (the foundation-default), parallel coset
  traversal, cancellation hooks on first admission, cost-budget
  enforcement. The implementation MAY override foundation’s default
  sequential evaluation for performance reasons (parallel traversal
  across coset partitions, GPU-accelerated batch evaluation, etc.); the
  override produces the same first-admitting index as foundation’s
  reference evaluation would (the architecture’s structural-determinism
  commitment), differing only in wall-clock and resource profile.

Foundation provides `pipeline::run`'s catamorphism as the default
sequential evaluator for `Term::FirstAdmit` (per ADR-029’s fold-rule).
Implementations that override for parallelism or specialized hardware do
so by intercepting the variant’s evaluation at the catamorphism’s entry;
the architectural commitment is that the structural-determinism property
holds across overrides — same (domain, predicate) pair → same
first-admitting index regardless of strategy.

The same three-way split applies to `fold_n` and `tree_fold`. For
`fold_n`, foundation’s catamorphism evaluates `Term::Recurse` (with
iteration-counter binding per ADR-034) end-to-end; the
implementation-runtime override is for strategy (e.g., loop unrolling
beyond the macro’s static threshold, vectorized state updates), not
load-bearing for structural correctness. For `tree_fold`, the macro
lowers to a `fold_n` decomposition (G15), inheriting `Term::Recurse`'s
evaluation semantics.

**Consequences**: The prism operator set commits the architecture to
seven operators. ADR-022 D3’s closure-body grammar (G1–G11) covers the
substrate-level forms; ADR-026 extends it with G12–G19 covering the
seven prism operators plus the substitution-axis-realized verb form as
additional Rust-syntactic forms. The G12–G19 forms are an additive
extension to the grammar — application authors writing closure bodies
use either substrate-level forms (G1–G11), prism-level forms (G12–G18),
the substitution-axis form (G19), or mixtures, and the macro’s recursive
descent recognizes all.

The G12–G19 grammar (specified at ADR-022 D3’s grammar table after G11):

- G12 — `compose`. Recognized as nested function-call expressions:
  `f(g(input))` lowers to `compose(f, g)` applied to `input`. The macro
  recognizes nesting depth bounded only by HostBounds. (No new
  identifier reserved; nesting is the canonical Rust syntax for
  compose.) **Disambiguation from G3**: G3a recognizes the lowercase
  `PrimitiveOp` identifiers from foundation’s canonical `PrimitiveOp`
  enum at any committed snapshot (post-ADR-053: `add`, `sub`, `mul`,
  `div`, `mod`, `pow`, `xor`, `and`, `or`, `neg`, `bnot`, `succ`,
  `pred`, `le`, `lt`, `ge`, `gt`, `concat` — 18 variants); G12
  recognizes any other identifier as a verb call (resolved against the
  implementation’s declared verb set per ADR-024’s `verb!` macro). The
  macro’s identifier-resolution order is: (1) reserved macro-vocabulary
  identifiers — G13–G19’s `parallel`, `fold_n`, `tree_fold`,
  `first_admit`, `partition_product`, `partition_coproduct`, `hash`,
  plus the named grammar forms whose identifiers are reserved per
  ADR-022 D3 (`recurse` for G7, `unfold` for G8, `lift` for G4,
  `project` for G5), plus the ψ-chain Term grammar forms per ADR-035
  (`nerve` for G21, `chain_complex` for G22, `homology_groups` for G23,
  `betti` for G24, `cochain_complex` for G25, `cohomology_groups` for
  G26, `postnikov_tower` for G27, `homotopy_groups` for G28,
  `k_invariants` for G29); (2) `PrimitiveOp` identifiers per G3a (from
  the canonical catalog at the snapshot); (3) axis-trait method
  identifiers from the model’s declared AxisTuple per ADR-030 (resolved
  against the trait methods declared by each axis in the tuple, with
  `(axis_index, kernel_id)` determined by tuple position and
  `KERNEL_<NAME>` const respectively); (4) verbs from the declaring
  implementation’s `verb!`-emitted set; (5) verbs imported via
  `use_verbs!` (per ADR-024). An identifier matching none of these is a
  closure violation. Binary-operator forms per G3b are recognized at
  expression syntax level before identifier resolution and don’t
  participate in the resolution order.

- G13 — `parallel_compose`. Recognized through the macro-vocabulary
  identifier `parallel`: `parallel(f, g)` produces the parallel-composed
  route. The macro emits the partition-product term-tree form.
  `parallel` is a reserved macro-vocabulary identifier (foundation does
  not export a Rust function `parallel`).

- G14 — `fold_n`. Recognized as a macro-vocabulary call:
  `fold_n(<count_expr>, <init_expr>, |state, idx| <step_body>)` where
  `<count_expr>` is a compile-time-known quantity (const literal,
  type-parameter constant, or substitution-axis-derived constant). The
  macro emits the unrolled chain or `Term::Recurse` per the lowering
  rule; the chosen form is determined by
  `<B as HostBounds>::FOLD_UNROLL_THRESHOLD` per ADR-037 — counts at or
  below the threshold unroll, counts above use `Term::Recurse`. `fold_n`
  is a reserved macro-vocabulary identifier.

- G15 — `tree_fold`. Recognized as
  `tree_fold(<reducer_expr>, <leaves_expr>)` where `<leaves_expr>` is a
  finite-cardinality static array, a partition-product shape, or a
  HostBounds-bounded expression of compile-time-known length (e.g., a
  `[T; N]` array, a `partition_product!`-emitted operand list, or a
  substitution-axis-derived const-length sequence). The macro emits the
  level-by-level `fold_n` decomposition. `tree_fold` is a reserved
  macro-vocabulary identifier.

- G16 — `first_admit`. Recognized as
  `first_admit(<domain_type>, |<idx_ident>| <predicate_body>)` where
  `<domain_type>` is a HostBounds-derivable finite ring expressed at the
  type level. `first_admit` is a reserved macro-vocabulary identifier.
  The macro lowers `first_admit` to
  `Term::FirstAdmit { domain_size_index, predicate_index }` per ADR-034.
  `domain_size_index` references a `Term::Literal` carrying the domain’s
  cardinality (the ring’s cycle size) per ADR-032’s \<DomainTy as
  ConstrainedTypeShape\>::CYCLE_SIZE introspection, at the smallest
  `WittLevel` that fits the cardinality per the wiki’s existing G1
  commitment to literals parseable as `u64`. `predicate_index`
  references the predicate body’s Term arena root; the SDK proc-macro
  lowers `<idx_ident>` references inside the predicate body directly to
  `Term::Variable { name_index: FIRST_ADMIT_IDX_NAME_INDEX }` per
  ADR-034 — the foundation-fixed name index is the canonical lowering
  target. Foundation’s catamorphism evaluates `Term::FirstAdmit` per its
  fold-rule (iterate `idx` ascending from 0 to `<domain>::CYCLE_SIZE`
  sequentially with structural short-circuit on first admission,
  emitting a coproduct-shaped TermValue per ADR-034’s result-value
  convention — the discriminator byte distinguishes "found" from
  "not-found" without conflating with any in-range `idx` value); the
  implementation-runtime override per the three-way responsibility split
  remains available for **strategy** (sequential vs parallel coset
  traversal, cancellation policy, cost-budget enforcement) but is no
  longer load-bearing for structural correctness.

- G17 — `partition_product` (type-level). Recognized in `type Input` and
  `type Output` positions (and recursively in their operands) as
  `partition_product!(<A>, <B>, …)` — variadic for ergonomic chaining of
  more than two operands. The macro emits the resulting
  `ConstrainedTypeShape` impl. `partition_product` is a reserved
  macro-vocabulary identifier. **Distinction from
  `cartesian_product_shape!`**: the existing `cartesian_product_shape!`
  macro emits a Cartesian-pair `ConstrainedTypeShape` whose
  `SITE_COUNT = A::SITE_COUNT + B::SITE_COUNT` and whose `CONSTRAINTS`
  are `A`'s and `B`'s independently (a `Left × Right`
  associated-type-pair structure for compositional pairing);
  `partition_product!` (G17) emits the same site count but with
  `CONSTRAINTS` combined per PT_3’s canonicalization rule (the
  algebraic-product structure ADR-025 commits to). The two macros target
  different compositional patterns: `cartesian_product_shape!` for
  type-level pair declarations where the components are observed
  independently; `partition_product!` for the catalog-algebra-conformant
  product where the composite’s CONSTRAINTS are the canonical join of
  the operands'.

- G18 — `partition_coproduct` (type-level). Recognized as
  `partition_coproduct!(<A>, <B>, …)`, parallel to G17. The macro emits
  the resulting `ConstrainedTypeShape` impl with
  `SITE_COUNT = max(operands' SC) + 1`. `partition_coproduct` is a
  reserved macro-vocabulary identifier.

- G19 — `Term::AxisInvocation` (substitution-axis-realized verb form,
  generalized per ADR-030). Recognized as axis-trait method call
  expressions where the called identifier resolves to a method on one of
  the model’s declared axis traits per ADR-030’s identifier-resolution
  order. The macro emits
  `Term::AxisInvocation { axis_index, kernel_id, inputs: TermList }`
  with `axis_index` resolved from the position in the model’s AxisTuple
  and `kernel_id` resolved from the called method’s KERNEL\_\<NAME\>
  const. The catamorphism evaluates it by dispatching through
  `A::dispatch(axis_index, kernel_id, &evaluated_inputs)` per ADR-030
  and ADR-029’s per-variant fold-rule.

  **ψ-residuals discipline restriction per ADR-035 + ADR-056**:
  `Term::AxisInvocation` is a **ψ-residual** — admission expressed as an
  axis-method dispatch on byte values rather than a structural ψ-chain
  witness. The ψ-residuals discipline forbids direct syntactic emission
  of `Term::AxisInvocation` from the **route body’s syntactic surface**
  (the `prism_model!`-declared `route` closure body) per ADR-056; the
  canonical hash axis is consumed at the route surface by resolvers (the
  ResolverTuple per ADR-036), not by direct route-body composition. The
  reserved `hash` identifier remains in the macro’s
  identifier-resolution order (the surface form is admitted at
  proc-macro parse time per the resolution-order specification), but any
  direct emission of `Term::AxisInvocation` from the route body fails at
  proc-macro expansion with a ψ-residuals-discipline closure-violation
  error citing the route’s name. `Term::AxisInvocation` remains in the
  substrate’s `Term` enum and is admissible in all three non-route-body
  verb categories per ADR-056: compound verb bodies declared via `verb!`
  per ADR-024 (their internal Term arenas fold-fuse into the route’s
  evaluation per ADR-054), axis impl bodies per ADR-055’s universal
  substrate-Term verb body discipline, and resolver bodies per ADR-046
  (resolver impls use axis dispatch internally as part of their
  `resolve` semantics). Conformance-corpus generators and
  foundation-internal trace replay may also exercise the variant
  directly. Application authors whose route logic naturally needs
  `hash(input)` express the equivalent through (a) a resolver-bound
  `Term::Nerve` (or other resolver-bound ψ-Term) whose resolver impl
  internally invokes the canonical hash axis, or (b) a compound verb
  declared via `verb!` per ADR-024 whose internal body uses `hash(…​)`
  directly — fold-fusion per ADR-054 inlines the verb body into the
  route’s evaluation. Models whose route bodies emit no axis-trait
  method call directly do not produce a top-level `Term::AxisInvocation`
  and route only through the `PrimitiveOp`-based fold-rules and the
  ψ-Term fold-rules at the route surface.

The seven operators are the closure of the prism operator set. Operators
not in the seven are out of prism’s closure; reaching them requires
either composing them from the seven (in which case they’re verbs at the
implementation layer per ADR-024) or amending ADR-026 to extend the set.
Specific candidates explicitly outside the seven and the reasoning for
each: `iterate_until` (runtime-bounded iteration with termination
predicate; derivable from `first_admit` with a state accumulator
threaded through `compose`, lowering through `Term::FirstAdmit` per
ADR-034 with the predicate body composing the termination condition over
the iteration-counter binding `FIRST_ADMIT_IDX_NAME_INDEX`);
`partial_evaluate` (β-reduction; derivable from `compose` with a
constant-route operand); `restrict` (filter the domain; derivable from
`compose` with a guarded-identity operand); `lift_to` and `project_to`
(Witt-level transitions; covered at the closure-body grammar level by G4
and G5 — they don’t introduce structural forms beyond a single Term
variant). Adding any of these to the prism operator set requires an ADR
amendment with the closure justification.

**Rejected alternative 1**: Six operators only — `parallel_compose`
derivable from `partition_product` plus `compose` and projection
morphisms. Rejected — projection morphisms are not currently in the
substrate primitive set, and the universal property of products requires
either explicit projections or a primitive `parallel_compose`. The
seven-operator set is the smaller architectural commitment under stable
Rust.

**Rejected alternative 2**: Lift Witt-level transitions (`lift_to`,
`project_to`) into the prism operator set. Rejected — these are 1-to-1
with `Term::Lift` and `Term::Project` and live at the closure-body
grammar level (G4, G5). Promoting them to operators would duplicate the
level boundary without adding expressivity; the grammar’s level
recognizes them at the syntactic surface, the substrate’s Term enum
recognizes them at the type level, and no prism-layer structural form is
built from them that isn’t already a single Term variant.

**Rejected alternative 3**: Make `first_admit` a substrate-layer
operator (i.e., have foundation own the operator surface itself, not
just structural primitives). Rejected — `first_admit`'s closure-body
surface form (`first_admit(<domain>, |<idx>| <predicate>)`) is a
prism-level operator declaration that composes substrate primitives (the
predicate body’s `Term` forms, the domain’s `<Domain>::CYCLE_SIZE` per
ADR-032) under the operator’s typed-iso contract. Promoting the operator
to substrate would conflate the prism layer’s role (operator declaration
on substrate-closed shapes) with the substrate’s role (primitive type +
operation vocabulary). The three-way responsibility split keeps the
operator prism-level (G16) and the structural correctness
foundation-level (`Term::FirstAdmit` per ADR-034 + the variant’s
fold-rule per ADR-029); the implementation-runtime override per the
split’s third position is for strategy (sequential, parallel,
GPU-accelerated, etc.), not for structural correctness — ADR-034
reframed the runtime-strategy question so foundation’s catamorphism
provides a default sequential evaluator while implementations may
override for performance.

## ADR-027 — Custom Output shape declaration: lifting `GroundedShape`'s seal through the SDK-macro path

**Status**: Accepted.

**Context**: ADR-020 commits
`PrismModel::forward(input) → Result<Grounded<Output>, PipelineFailure>`
as the application author’s typed-iso surface; ADR-022 D4 specifies the
trait body with `type Output: ConstrainedTypeShape + GroundedShape`. The
current foundation source seals `GroundedShape` to
`ConstrainedTypeInput` only — every model’s Output is the empty identity
shape. The typed-iso commitment is therefore vacuous at the Output side:
applications declare `forward(features) → labels`, but no labels can
flow through the typed-iso surface; the labels live outside the
foundation-sealed Grounded. The architecturally non-conformant pattern
this produces in implementations: `Output = ConstrainedTypeInput`, the
route is the identity term, and the actual output bytes flow on a
side-channel structure outside the Grounded — a mining application’s
mined-hash bytes carried on a separate `MiningOutcome::digest` field, an
FHE application’s ciphertext carried on a parallel return value, etc.
Without a sanctioned mechanism for declaring shape-rich Outputs, no
PrismModel’s typed-iso surface is observable end-to-end.

**Decision**: Foundation generalizes `GroundedShape` so any
`ConstrainedTypeShape` impl declared through a sanctioned construction
path qualifies as an Output. The sanctioned path is the `output_shape!`
SDK macro, parallel to `product_shape!` / `coproduct_shape!` /
`cartesian_product_shape!`. The macro emits, for an application-declared
output shape:

``` rust
output_shape! {
    pub struct OutputHash;
    impl ConstrainedTypeShape for OutputHash {
        const IRI: &'static str = "https://prism.btc/shape/OutputHash";
        const SITE_COUNT: usize = 32;
        const CONSTRAINTS: &'static [ConstraintRef] = &[];
    }
}
```

Macro expansion:

- `pub struct OutputHash;` — the application-named output shape struct
  (zero-sized type-level marker)

- `impl ConstrainedTypeShape for OutputHash` with the application’s
  declared `IRI`, `SITE_COUNT`, and `CONSTRAINTS`

- `impl __sdk_seal::Sealed for OutputHash` — the same sealed-trait
  pattern from ADR-022 D1

- `impl GroundedShape for OutputHash` — the carrier-side commitment that
  this shape can appear as `T` in `Grounded<T>`, gated on `Sealed`

- `impl IntoBindingValue for OutputHash` with `MAX_BYTES` equal to the
  canonical byte-sequence length the catamorphism’s evaluation produces
  for this shape (per ADR-029) — for a shape declared at byte-level
  granularity this equals `SITE_COUNT`; for shapes at higher Witt levels
  the macro derives the byte length from
  `SITE_COUNT × <H as HostTypes>::W{level}_BYTES` for the level the
  shape’s CONSTRAINTS commit to. The `IntoBindingValue` impl supports
  the compositional reading where the Output of one model is the Input
  of a downstream model (per ADR-022 D4’s bound).

The foundation-sanctioned identity output `ConstrainedTypeInput` retains
its existing direct impl (no macro emission); it remains the default for
models that declare no transformation. Application authors declaring
custom Output shapes invoke `output_shape!` and obtain the impls; the
resulting shape is `GroundedShape`-conformant by virtue of the macro’s
vetted emission, not by virtue of an open seal.

**Consequences**: The typed-iso surface becomes meaningful at the Output
side. PrismModel declarations carry both Input feature shapes and Output
label shapes at the type level. An application declares its custom
Output shape (e.g., a 32-byte `OutputHash` for a hashing application, a
`ClassificationLabel` for an inference application, a numeric
`OutputResidue` for an arithmetic-tower application) through
`output_shape!` and uses `Output = <ShapeName>` in the model
declaration. The Grounded is parameterized over the actual shape the
model produces; downstream consumers (verifiers, applications iterating
over `forward()` calls) read the Output bytes through the value-payload
mechanism (per ADR-028).

Models that declare `Output = ConstrainedTypeInput` (the identity
output) continue to work without change: the foundation-sanctioned
identity impl is preserved, and the typed-iso surface remains valid for
transformation-free declarations (e.g., a model that attests "this Input
was admitted under these substitution axes" without producing additional
output bytes). The `output_shape!` mechanism is additive; existing impls
require no migration.

The seal’s discipline is preserved: external crates that name
\_\_sdk_seal::Sealed directly are flagged as architecturally
non-conforming, just as for `FoundationClosed`, `PrismModel`, and
`IntoBindingValue`. Custom Output shapes flow through the SDK-macro
lane, which is foundation-vetted; the seal is **generalized** (the path
widens to any sanctioned-construction shape), not **lifted** (external
direct impls remain blocked).

**Rejected alternative 1**: Keep `GroundedShape` sealed to
`ConstrainedTypeInput`. Rejected — makes the framework’s typed-iso
surface degenerate; the catamorphism’s purpose (yielding outputs from
inputs) is unobservable through the typed-iso surface; applications that
need to carry labels resort to side channels (a separate output-bytes
field outside the Grounded) that escape the foundation-sealed primary
surface.

**Rejected alternative 2**: Lift the seal entirely; allow any
application crate to impl `GroundedShape` directly. Rejected — breaks
the closure-bound discipline ADR-013 commits to. External direct impls
could expose shapes whose `CONSTRAINTS` reference unimplementable
invariants, whose `SITE_COUNT` exceeds carrier-side bounds, or whose
construction skips the canonical-IRI requirement of ADR-017.

**Rejected alternative 3**: Add a per-Output-kind trait family (e.g.,
`HashOutput`, `NumericOutput`, `ByteOutput`). Rejected — generates an
open-ended trait family per Output category; the unified `output_shape!`
macro covers all shapes through a single mechanism. The
`ConstrainedTypeShape` trait already carries the structural commitments
(IRI, SITE_COUNT, CONSTRAINTS) all output kinds share; per-kind traits
add no expressivity.

**Rejected alternative 4**: Push Output-shape declaration to a
per-application escape hatch outside the SDK-macro mechanism. Rejected —
duplicates the SDK-macro pattern that already exists for Input shapes
(`product_shape!`, `coproduct_shape!`, `cartesian_product_shape!`); a
parallel mechanism for Outputs is the architecturally consistent choice
and reuses the macro infrastructure.

## ADR-028 — `Grounded<T>` carries the output-value payload, not just metadata

**Status**: Accepted. **Amended by ADR-060.** The output-value payload’s
carrier changes from a fixed-capacity on-stack slot bounded by
`ROUTE_OUTPUT_BUFFER_BYTES` to a source-polymorphic `TermValue`
(`Inline` for outputs within the derived inline width, `Borrowed` into
an upstream byte source, or `Stream` for unbounded outputs).
`ROUTE_OUTPUT_BUFFER_BYTES` is removed; there is no fixed output buffer
and no application-declared output byte-width ceiling. The architectural
commitment that `Grounded<T>` **carries the output value** (not just
metadata) is unchanged; only the carrier representation changes. Read
this ADR’s `ROUTE_OUTPUT_BUFFER_BYTES` / fixed-stack-slot content as
superseded by ADR-060’s carrier surface.

**Context**: ADR-020’s typed-iso surface returns `Grounded<Output>` from
`forward(input)`. ADR-019 names the catamorphism’s codomain as the
runtime carrier — `Result<Grounded<T>, PipelineFailure>` parameterized
over the application’s Output shape. The structural reading of "carrier"
is that the Grounded **carries** the catamorphism’s evaluation result:
input bytes flow in, the route’s structural fold produces output bytes,
the Grounded wraps the bytes for downstream consumers. Foundation
0.3.2’s `Grounded<T>` is structurally **not** a value carrier: its
fields hold the typed-iso path attestation (CompileUnit metadata
fingerprint, unit_address, triad, witt_level_bits, Tag phantom) but no
slot for the T-shaped bytes the route’s evaluation would produce. The
phantom-typed `T` parameter is unobservable at the value level — two
distinct inputs produce Groundeds with bit-identical fingerprints
because the fingerprint is over metadata, not over the output the route
would compute. The typed-iso surface is therefore vacuous at the value
side: `forward(features)` returns a witness of **path**, not labels.

**Decision**: Foundation extends `Grounded<T>` to carry an output-value
payload alongside the metadata fingerprint. The structural commitment:

- `Grounded<T, Tag>` carries an output-bytes slot of fixed capacity
  bounded by `<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` (migrated to
  `HostBounds` per ADR-037; parallel in form to
  `<B as HostBounds>::ROUTE_INPUT_BUFFER_BYTES`). The slot’s actual
  length per Grounded is the route’s evaluation output length, bounded
  above by the Output shape’s `<T as IntoBindingValue>::MAX_BYTES`,
  itself bounded above by `<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES`

- Public accessor: `pub fn output_bytes(&self) → &[u8]` returns the
  payload slice with length equal to the route’s evaluation output
  length

- Models declaring an Output shape whose `MAX_BYTES` exceeds
  `<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` are rejected at
  validation time with a `PipelineFailure::ShapeViolation` carrying the
  IRI `https://uor.foundation/pipeline/RouteOutputBufferShape/maxBytes`
  (parallel to the input-side rejection from ADR-023)

- The metadata `content_fingerprint` and `unit_address` remain as
  typed-iso path attestation; the value payload is **additional**, not a
  replacement

- The Output shape’s per-shape semantics (e.g., bytes interpreted as a
  32-byte digest, a u128 numeric value, an ASCII string) are determined
  by the shape’s `IRI` and the application’s deserialization on the
  receiving side; foundation carries the bytes, the application
  interprets them

The value payload is what `pipeline::run` populates as the
catamorphism’s evaluation result (per ADR-029). Foundation’s
`pipeline::run_route` (and its lower-level `pipeline::run`) evaluates
the Term tree with the input bindings, accumulates the output bytes into
a stack buffer of capacity
`<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` per ADR-037, and
constructs the Grounded with the bytes copied into the payload slot. The
metadata fingerprint is computed alongside (over CompileUnit metadata,
unchanged from current behavior) and serves as the path-attestation
witness.

**Consequences**: `forward(input)` returns a Grounded that carries both
the foundation-sealed typed-iso path attestation AND the output value.
Applications access the output via `grounded.output_bytes()`; the path
attestation remains accessible via `grounded.content_fingerprint()` and
`grounded.unit_address()` for verification and addressing. A model whose
Output shape is `OutputHash` (32 bytes) returns
`Grounded<OutputHash, Tag>` whose `output_bytes()` is the actual 32-byte
hash — computed by the catamorphism’s evaluation per ADR-029. The
path-attestation property — that two distinct inputs produce Groundeds
with bit-identical fingerprints because fingerprints are over
CompileUnit metadata — remains true and is the foundation-sealed
path-attestation guarantee. Output bytes will differ across distinct
inputs because they ARE the route’s evaluation result; the
path-attestation and the value are bound together in one
foundation-sealed structure.

The value payload’s fixed-capacity-on-stack representation is required
by foundation’s \#\![no_std\] posture (Section 8, no-std Posture
concept): no heap allocation in the carrier path. Applications whose
Output shapes exceed `<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` are
rejected at validation time, just as oversized inputs are per ADR-023;
per ADR-037, the ceiling is `HostBounds`-parametric — applications
declare their own `HostBounds` impl to raise the ceiling, or select
`DefaultHostBounds` which carries foundation’s prior fixed value as
default. `<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` is the
architectural commitment; both input and output buffer ceilings live on
`HostBounds` (per ADR-037 clause (1)) as stable-Rust associated
constants whose specific numeric values are application-selected.

**Rejected alternative 1**: Return a tuple `(Grounded<T>, OutputValue)`
from `forward()`. Rejected — splits the seal: the output value should be
inside the foundation-sealed Grounded so the path-attestation and the
value are bound together as one mint. A tuple makes the value separable
from the attestation, which breaks the architectural commitment that
"sealed values arise only along the principal data path" (Section 8,
Sealing Discipline).

**Rejected alternative 2**: Keep Grounded as metadata-only; flow output
values through a separate side channel (a parallel `OutputValue` type,
an out-parameter, a thread-local). Rejected — the typed-iso surface
ADR-020 specifies has `forward()` yielding `Grounded<Output>`; making
Grounded a metadata-only structure makes the typed parameter `Output`
vacuous (a phantom marker, not a value carrier). The architecturally
non-conformant pattern (a side-channel field outside the
foundation-sealed Grounded carrying the application’s actual output
bytes) is exactly what ADR-028 brings into the foundation-sealed primary
surface.

**Rejected alternative 3**: Make Grounded generic in a value-carrier
type (`Grounded<T, Value, Tag>`). Rejected — the bytes form is
universal: every `ConstrainedTypeShape`'s value can be expressed as a
fixed-capacity byte buffer. Generic value-carrier types proliferate
without expressive gain; the Output shape’s `IRI` already names the
shape’s semantic interpretation.

**Rejected alternative 4**: Use a heap-allocated payload (`Vec<u8>`,
`Box<[u8]>`, `Cow<[u8]>`). Rejected — foundation’s \#\![no_std\] posture
(Section 8) forbids heap allocation in the carrier path; fixed-capacity
stack buffers bounded by the `HostBounds`-parametric
`<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` ceiling (per ADR-037) are
the architecturally consistent choice. The same constraint that drove
`ROUTE_INPUT_BUFFER_BYTES` (per ADR-023’s reconciliation) drives
`ROUTE_OUTPUT_BUFFER_BYTES`; both live as `HostBounds` associated
constants per ADR-037.

## ADR-029 — Catamorphism evaluation semantics: `pipeline::run` actually evaluates the Term tree

**Status**: Accepted.

**Context**: ADR-019 names `pipeline::run` as the catamorphism induced
by `Term`'s initial-algebra structure: the unique morphism from `Term`
to the host carrier `Result<Grounded<T>, PipelineFailure>`. The
catamorphism’s defining property — turning Term-shaped input into
carrier-shaped output by induction on Term structure — requires
per-variant fold-rules that produce carrier values from variant
components and recursive results. Foundation 0.3.2’s `pipeline::run`
validates the CompileUnit and emits a Grounded with CompileUnit-metadata
fingerprints, but performs no Term-tree evaluation: the Term arena’s
contents do not influence the output’s value-level result, only its
path-attestation fingerprint. The catamorphism is named in ADR-019 but
not realized in the implementation; the architectural claim
"pipeline::run is the catamorphism" holds only at the
metadata-attestation level. For the input-to-output routing to be
observable end-to-end — for `forward(features)` to actually yield labels
per ADR-020 + ADR-027 + ADR-028 — foundation must implement the
catamorphism’s per-variant evaluation semantics.

**Decision**: `pipeline::run` evaluates the route’s Term tree as a
structural fold, with per-variant fold-rules specified normatively. The
fold’s result is the Output shape’s bytes, populated into the Grounded’s
value payload (per ADR-028).

The catamorphism’s evaluation environment threads five substrate
parameters per ADR-022 D5 + ADR-030 + ADR-036 + ADR-048: `H: HostTypes`
(host-platform witness type), `B: HostBounds` (host-platform capacity
bounds), `A: AxisTuple + Hasher` (substitution-axis tuple with the
canonical hash axis bound), `R: ResolverTuple` (resolver tuple
defaulting to `NullResolverTuple`), and `C: TypedCommitment`
(typed-bandwidth admission commitment defaulting to `EmptyCommitment`
per ADR-048). Per-variant fold-rules consult the substrate parameters as
their semantics require — combinatorial Term variants thread the type
parameters through their fold-rules without value-level state; the eight
resolver-bound ψ-Term variants per ADR-035 consult `R` at evaluation
time per ADR-036’s resolver-tuple mechanism; the resolver-free ψ-Term
variant (Betti) extracts directly from its operand’s byte serialization;
after ψ_9 emits the κ-label, `C::evaluate(kappa_label)` is consulted per
ADR-048 for the post-resolver typed-bandwidth admission decision. The
fold-rule pattern is uniform across all twenty-one variants — same
recursive evaluation, same TermValue carrier, same shape-violation
propagation through `Term::Try` per ADR-022 D3 G9. The verb body’s
ψ-residuals discipline per ADR-035 forbids `Term::FirstAdmit` and
`Term::AxisInvocation` emissions in verb-body terms (along with
byte-comparison and byte-concat PrimitiveOp emissions); these constructs
remain in the substrate’s Term vocabulary for non-verb-body contexts
(conformance-corpus generators, foundation-internal trace replay) but
are rejected at proc-macro expansion when emitted from verb bodies.

The per-variant rules:

- `Term::Literal { value, level }` — emit `value` as the result at Witt
  level `level`. The literal’s bytes (in canonical big-endian form for
  the Witt level) are the variant’s carrier value; recursion does not
  enter the fold.

- `Term::Variable { name_index }` — look up the binding identified by
  `name_index` in the CompileUnit’s bindings table. The binding’s bytes
  (per ADR-023’s `IntoBindingValue` serialization) are the variant’s
  carrier value. `name_index = 0` is the route input parameter (per
  ADR-022 D3 G2); `name_index ∈ [1, …​]` are `let`-introduced bindings
  (per ADR-022 D3 G10); the wildcard sentinel `name_index = u32::MAX` is
  reserved for `Term::Match` arms (G6) and `Term::Try`
  default-propagation (G9).

- `Term::Application { operator, args }` — evaluate each arg in `args`
  (recursive fold); apply `operator` (a `PrimitiveOp` discriminant) to
  the args' results per the operator’s algebraic rule per the canonical
  `PrimitiveOp` catalog at any committed snapshot. Foundation 0.3.6’s
  catalog: `Add` for arithmetic addition mod 2^level; `Sub` for
  subtraction; `Mul` for multiplication; `Xor` for bitwise xor;
  `And`/`Or` for bitwise conjunction/disjunction; `Neg` for
  two’s-complement negation; `Bnot` for bitwise complement; `Succ` for
  successor; `Pred` for predecessor; `Le`/`Lt`/`Ge`/`Gt` for byte-level
  lexicographic comparison emitting `Literal(1)` on true, `Literal(0)`
  on false (operands compared as big-endian unsigned byte sequences);
  `Concat` for byte-sequence concatenation, result length equals sum of
  operand lengths bounded by `<B as HostBounds>::TERM_VALUE_MAX_BYTES`
  per ADR-037. Emit the result at the operator’s output Witt level (or,
  for `Concat`, at the byte-sequence representation whose length is the
  operands' summed length, with the catamorphism’s TermValue capacity
  per ADR-028 carrying the bytes).

- `Term::Lift { operand_index, target }` — evaluate operand (recursive
  fold); apply the canonical injection from operand’s Witt level to
  `target` (zero-extend the operand’s bytes into a buffer of `target`
  width). The variant fails at evaluation if
  `target ≤ operand’s Witt level` (the closure-violation check from
  ADR-022 D3 G4 catches this at macro expansion; runtime evaluation
  enforces the same invariant).

- `Term::Project { operand_index, target }` — evaluate operand
  (recursive fold); apply the canonical surjection from operand’s Witt
  level to `target` (truncate the operand’s bytes to a buffer of
  `target` width). The variant fails at evaluation if
  `target ≥ operand’s Witt level` (paralleling Lift; G5 from ADR-022 D3
  catches this at macro expansion).

- `Term::Match { scrutinee_index, arms }` — evaluate scrutinee
  (recursive fold); match the scrutinee’s bytes against the arms'
  patterns (literal patterns by byte equality; the wildcard sentinel
  `Variable { name_index = u32::MAX }` matches unconditionally);
  evaluate the matching arm body (recursive fold) and emit. Match
  failure (no arm pattern matches and no wildcard arm provided) is a
  `PipelineFailure::ShapeViolation` per the closure-violation discipline
  at ADR-022 D3 G6; well-formed Term trees never exhibit match failure
  at evaluation time because the macro enforces wildcard arm
  exhaustiveness at expansion.

- `Term::Recurse { measure_index, base_index, step_index }` — evaluate
  `measure` (recursive fold); if the measure equals zero, evaluate
  `base` (recursive fold) and emit; otherwise, evaluate `step`
  (recursive fold) in extended scope where (a)
  `RECURSE_PLACEHOLDER_NAME_INDEX` binds to a `TermValue` carrying the
  result of evaluating the same `Term::Recurse` with `measure`
  decremented by 1, AND (b) `RECURSE_IDX_NAME_INDEX` binds to a
  `TermValue` carrying the current measure value (the iteration counter
  at this descent) per ADR-034. The fold terminates when the measure
  reaches zero; well-foundedness is structurally guaranteed by the
  descent measure’s monotonic decrease.

- `Term::Unfold { seed_index, step_index }` — evaluate seed (recursive
  fold) into the initial state; evaluate step (recursive fold) with the
  state placeholder bound to the seed’s result; emit the step’s result
  (the unfold’s coalgebra structure is one-step-per-evaluation;
  multi-step unfolds are expressed by composing `Term::Unfold` with
  `Term::Recurse` per the closure-body grammar’s compositional
  commitments).

- `Term::Try { body_index, handler_index }` — evaluate body (recursive
  fold). On success, emit the body’s result. On `PipelineFailure`, if
  `handler_index` is `u32::MAX` (the default-propagation sentinel from
  ADR-022 D3 G9), propagate the failure unchanged through the
  catamorphism’s outer Result; otherwise, evaluate handler (recursive
  fold) with the failure as a bound input and emit its result.

- `Term::AxisInvocation { axis_index, kernel_id, inputs }` — evaluate
  each input term recursively (recursive fold) to produce a slice of
  `TermValue` s; dispatch through \<A as
  AxisTuple\>::dispatch(axis_index, kernel_id, &evaluated_inputs) per
  ADR-030 to the right axis impl’s kernel; emit the kernel’s result as
  the variant’s evaluation output. The variant delegates evaluation to
  the application’s chosen axis impls within the AxisTuple (per
  ADR-030); see **Substitution-axis-realized verbs** below for the
  closure-pattern context. The variant is emitted by the `prism_model!`
  macro from the closure-body axis-trait method call form (per ADR-026
  G19).

- `Term::ProjectField { source_index, byte_offset, byte_length }` —
  evaluate the source term identified by `source_index` (recursive fold)
  producing a TermValue; emit the byte slice
  `[byte_offset .. byte_offset + byte_length]` from the source’s
  evaluation result as the variant’s carrier value.
  `byte_offset + byte_length` must be ≤ the source’s byte length; this
  is verified at proc-macro expansion time from the receiver shape’s
  structural metadata, so well-formed Term trees never exhibit
  out-of-bounds slicing at evaluation time. The variant is emitted by
  the `prism_model!` and `verb!` macros from the closure-body
  field-access form (per ADR-022 D3 G20 + ADR-033).

- `Term::FirstAdmit { domain_size_index, predicate_index }` — evaluate
  `domain_size_index` (recursive fold) producing a `TermValue` carrying
  a non-negative integer N at the smallest WittLevel that fits N per
  ADR-022 D3 G1’s u64-width commitment. For `idx` in `0..N` (ascending
  from 0, sequentially): evaluate `predicate_index` (recursive fold) in
  extended scope where `FIRST_ADMIT_IDX_NAME_INDEX` (a foundation-fixed
  name index per ADR-034) binds to a `TermValue` carrying `idx` at the
  same WittLevel as N’s; if the result is non-zero (per foundation’s
  existing zero/non-zero convention from ADR-029’s primitive-comparison
  fold-rules: any TermValue whose byte sequence is not all-zero is
  "true"), emit a `TermValue` carrying the coproduct value
  `(0x01, idx_bytes)` (the "found" discriminator followed by `idx`
  packed at the domain’s WittLevel byte width) and terminate the
  iteration. If no `idx` admits across the full range `[0, N)`, emit a
  `TermValue` carrying the coproduct value `(0x00, padding)` (the
  "not-found" discriminator followed by idx-width zero bytes; the
  padding bytes have no semantic meaning, structural padding only).
  Well-foundedness is structurally guaranteed by the bounded domain (`N`
  evaluations maximum). The variant is emitted by the `prism_model!` and
  `verb!` macros from the closure-body
  `first_admit(<domain>, |<idx>| <predicate>)` form per ADR-026 G16 +
  ADR-034.

- `Term::Nerve { value_index }` — evaluate `value_index` producing a
  per-value byte sequence `TermValue`; consult `R::nerve_resolver()` per
  ADR-036 returning a `&dyn NerveResolver<A>`; call
  `resolver.resolve(value_bytes, out_buffer)` producing a
  SimplicialComplex byte serialization per ψ_1’s identity
  `N(constraints) → SimplicialComplex`; emit a `TermValue` carrying the
  SimplicialComplex bytes. On `ShapeViolation` (`RESOLVER_ABSENT` for a
  `NullNerveResolver`, `CAPACITY_EXCEEDED`, etc.), propagate through
  `Term::Try` per ADR-022 D3 G9. Per ADR-035.

- `Term::ChainComplex { simplicial_index }` — evaluate
  `simplicial_index` producing a SimplicialComplex `TermValue`; consult
  `R::chain_complex_resolver()`; call
  `resolver.resolve(simplicial_bytes, out_buffer)` producing a
  ChainComplex byte serialization per ψ_2’s identity
  `C(K) → ChainComplex`; emit a `TermValue`. Per ADR-035.

- `Term::HomologyGroups { chain_index }` — evaluate `chain_index`
  producing a ChainComplex `TermValue`; consult
  `R::homology_group_resolver()`; call
  `resolver.resolve(chain_bytes, out_buffer)` producing a HomologyGroups
  byte serialization per ψ_3’s identity `H_k© = ker(∂k) / im(∂{k+1})`;
  emit a `TermValue`. Per ADR-035.

- `Term::Betti { homology_index }` — evaluate `homology_index` producing
  a HomologyGroups `TermValue`; extract the Betti-number array directly
  from the HomologyGroups byte serialization per ψ_4’s identity
  `β_k = rank(H_k)` (foundation-vetted extraction; no resolver
  consultation; no axis-as-hasher threading); emit a `TermValue`
  carrying the BettiNumbers byte serialization per the substrate’s
  BettiNumbers shape. Per ADR-035.

- `Term::CochainComplex { chain_index }` — evaluate `chain_index`
  producing a ChainComplex `TermValue`; consult
  `R::cochain_complex_resolver()`; call
  `resolver.resolve(chain_bytes, out_buffer)` producing a CochainComplex
  byte serialization per ψ_5’s identity `C^k = Hom(C_k, R)`; emit a
  `TermValue`. Per ADR-035.

- `Term::CohomologyGroups { cochain_index }` — evaluate `cochain_index`
  producing a CochainComplex `TermValue`; consult
  `R::cohomology_group_resolver()`; call
  `resolver.resolve(cochain_bytes, out_buffer)` producing a
  CohomologyGroups byte serialization per ψ_6’s identity
  `H^k© = ker(δ^k) / im(δ^{k-1})`; emit a `TermValue`. Per ADR-035.

- `Term::PostnikovTower { simplicial_index }` — evaluate
  `simplicial_index` producing a SimplicialComplex `TermValue`
  (typically a `Term::Nerve` emission); consult
  `R::postnikov_resolver()`; call
  `resolver.resolve(simplicial_bytes, out_buffer)` producing a
  PostnikovTower byte serialization per ψ_7’s identity
  `KanComplex(N©) → PostnikovTower` — the resolver performs
  Kan-completion per `homology:KanComplex`/`HornFiller` as part of its
  `resolve` semantics, then computes the truncation tower `π_{≤k}` for
  `k = 0..dim(N©)`; verb authors do not construct KanComplex values
  explicitly. Emit a `TermValue`. Per ADR-035.

- `Term::HomotopyGroups { postnikov_index }` — evaluate
  `postnikov_index` producing a PostnikovTower `TermValue`; consult
  `R::homotopy_group_resolver()`; call
  `resolver.resolve(postnikov_bytes, out_buffer)` producing a
  HomotopyGroups byte serialization per ψ_8’s identity extracting `π_k`
  from each truncation stage; emit a `TermValue`. Per ADR-035.

- `Term::KInvariants { homotopy_index }` — evaluate `homotopy_index`
  producing a HomotopyGroups `TermValue`; consult
  `R::k_invariant_resolver()`; call
  `resolver.resolve(homotopy_bytes, out_buffer)` producing a KInvariants
  byte serialization per ψ_9’s identity computing `κ_k` classifying the
  Postnikov-tower extensions — the canonical maximum-discriminating
  structural witness per the verifiability commitment per ADR-001 +
  ADR-019. The terminal ψ-stage of the canonical k-invariants branch per
  ADR-035; the verb body’s outermost emission in the canonical
  composition. Emit a `TermValue`. Per ADR-035.

The fold’s result type is the Output shape’s bytes — the catamorphism’s
terminal value. Foundation populates the bytes into the Grounded’s value
payload (per ADR-028) before returning.

**Catamorphism parameterization in (H, B, A, R, C)**: The fold-rules are
parametric in the five substrate parameters per ADR-022 D5 + ADR-030 +
ADR-036 + ADR-048. `PrimitiveOp`'s algebraic rules are determined by `H`
(HostTypes' value semantics); the Witt-level transitions (`Lift`,
`Project`) are bounded by `B::WITT_LEVEL_MAX_BITS`; binding-table
lookups consult the bindings populated through `IntoBindingValue` impls
(whose serialization is the application’s canonical hash axis via
ADR-023’s content-addressing); resolver-bound ψ-Term fold-rules per
ADR-035 consult `R`'s per-category accessors at evaluation time; the
post-resolver typed-bandwidth admission per ADR-048 consults
`C::evaluate(kappa_label)` after ψ_9 emits the κ-label. The
catamorphism’s identity as the **unique** morphism from `Term` to the
carrier is preserved within each fixed `(H, B, A, R, C)` selection;
different selections produce different output values from the same Term
tree because the carrier itself differs (the H-indexed family of
catamorphisms from ADR-019’s **Consequences**). The architectural
commitment is that within any fixed `(H, B, A, R, C)`, the catamorphism
is unique and deterministic — the structural-determinism property the
framework’s "structural inference" claim depends on.

**Substitution-axis-realized verbs** (substrate context, not verb-body
context per ADR-035): The
`Term::AxisInvocation { axis_index, kernel_id, inputs }` variant per
ADR-030 carries axis-trait-method dispatch through the AxisTuple. Its
fold-rule is "evaluate each input term recursively to produce a slice of
`TermValue` s; dispatch through \<A as AxisTuple\>::dispatch(axis_index,
kernel_id, &evaluated_inputs) to the right axis impl’s kernel; emit the
kernel’s result." Axes span domains: cryptographic projections
(prism-crypto’s `HashAxis` with kernels for SHA-256, BLAKE3, etc.),
tensor operations (prism-tensor’s `TensorAxis` with kernels for matmul,
conv2d, etc.), homomorphic operations (prism-fhe’s `FheAxis`),
high-precision arithmetic (prism-numerics’s `NumericAxis`), and any
application-declared axis via `axis!`. Per ADR-035’s ψ-residuals
discipline, `Term::AxisInvocation` is **forbidden in verb-body terms** —
the canonical hash axis is consumed type-associatedly at certificate
emission (via `<A as Hasher>::initial()`) and internally by resolver
impls invoked through resolver-bound ψ-Term fold-rules per ADR-036.
`Term::AxisInvocation` remains a substrate construct for non-verb-body
contexts: resolver bodies invoke axis dispatch internally as part of
their `resolve` semantics; conformance-corpus generators and
foundation-internal trace replay may exercise the variant directly. The
variant is part of the substrate’s `Term` enum (the tenth variant;
`Term::ProjectField` per ADR-033 is the eleventh; `Term::FirstAdmit` per
ADR-034 is the twelfth — also restricted by ADR-035 to non-verb-body
contexts; the nine ψ-Term variants per ADR-035 are the thirteenth
through twenty-first), and ADR-013’s substrate-amendment-via-foundation
rule covers each variant’s addition. The catamorphism is parametric in
`(H, B, A: AxisTuple + Hasher, R: ResolverTuple)` per ADR-019 +
ADR-030 + ADR-036.

**Consequences**: `pipeline::run` becomes the catamorphism in fact, not
just in name. Input bindings flow in; the Term tree’s structural fold
produces output bytes; the bytes populate the Grounded’s value payload
(per ADR-028). A model’s verb body emits a Term tree composed of the
ψ-residual-free Term variants (combinatorial PrimitiveOp-level forms
plus the nine ψ-chain variants per ADR-035), which the catamorphism
evaluates by recursive fold — resolver-bound ψ-Term fold-rules consult
the model’s `R: ResolverTuple` per ADR-036 for per-value content;
`Term::AxisInvocation` is forbidden in verb-body terms by ADR-035’s
ψ-residuals discipline (the canonical hash axis is consumed by resolvers
and by the certificate-emission stage, not by verb-body composition).
The catamorphism returns `Grounded<Output, Tag>` whose `output_bytes()`
is the actual value the route produces — for the canonical k-invariants
branch, a constant-width κ-label classifying the input’s homotopy type
up to weak equivalence. The framework’s structural-determinism property
— same input + same substrate parameters → same output, by structural
functional dependence — is foundation-realized at the evaluation level,
not just claimed in the architecture document.

ADR-019’s catamorphism framing is now backed by per-variant evaluation
semantics; the categorical claim that `pipeline::run` is the unique
morphism from `Term` is observable at the value level (two routes that
produce the same output for all inputs in a fixed (H, B, A) selection
ARE the same Term tree up to closure-body-grammar normalization, by the
catamorphism’s uniqueness).

**Rejected alternative 1**: Keep `pipeline::run` as metadata-only; the
catamorphism’s evaluation semantics live in a separate function
(`pipeline::evaluate`). Rejected — `pipeline::run` IS the catamorphism
by ADR-019; introducing a separate evaluator makes the architecture’s
categorical claims (initial algebra, catamorphism, anamorphism for
replay) inconsistent with the implementation. The catamorphism’s
identity as `pipeline::run` is load-bearing for ADR-019’s monomorphism
property (Section 8, Compilation as Monomorphism) — a separate evaluator
would expose two morphisms into the carrier, violating uniqueness.

**Rejected alternative 2**: Implement evaluation only for non-recursive
Term variants (Literal, Variable, Application, Lift, Project). Rejected
— `Term::Recurse`, `Term::Unfold`, `Term::Match`, `Term::Try`, and
`Term::AxisInvocation` are first-class Term variants per ADR-022 D3
G6/G7/G8/G9 and ADR-026 G19; partial evaluation makes the closure-body
grammar non-conformant and reduces the typed-iso surface to a fragment
that cannot express routes whose structural decomposition exceeds simple
primitive composition (multi-round folds, alternation matches,
failure-promotion, substitution-axis-realized verbs). Every variant in
the Term enum admits a fold-rule per the catamorphism’s defining
property; partial coverage breaks the uniqueness commitment.

**Rejected alternative 3**: Have the substitution-axis lane (axis impls)
carry verb evaluation entirely; keep the Term tree as the identity.
Rejected — this would make the route’s Term tree vacuous (the route
declares no transformation; the axes do everything; the Grounded attests
path metadata only). The Term tree is the load-bearing structural
declaration per ADR-019 and ADR-020; the catamorphism evaluates it;
substitution-axis delegation through `Term::AxisInvocation` (G19) is a
**first-class** mechanism for verbs whose structure exceeds substrate
primitives, not a substitute for evaluation. The Term-tree-as-identity
reading would require ADR-019’s catamorphism claim to be retracted —
there would be nothing for the catamorphism to fold over.

**Rejected alternative 4**: Specify evaluation semantics only at the
prose level, leaving the per-variant rules to implementation discretion.
Rejected — ADR-019’s **unique** catamorphism property requires the
evaluation semantics to be normative; if two implementations disagree on
a Term variant’s fold-rule, they produce different carriers and the
morphism is no longer unique. The per-variant rules above are normative
for any conformant `pipeline::run`.

## ADR-030 — The `axis!` SDK macro: universal substrate-extension declaration mechanism

**Status**: Accepted.

**Context**: ADR-007 specifies three substitution axes — `HostTypes`,
`HostBounds`, `Hasher` — as the carrier of application-side parameters
that propagate through the substrate’s catamorphism. The first two
govern the substrate’s interpretation: how values at each Witt level are
represented, and which capacity bounds are in force. The third,
`Hasher`, is the substrate-extension lane: it admits a typed vocabulary
of operations the substrate’s `PrimitiveOp` set doesn’t directly
express, with `Term::HasherProjection { input_index }` as the
macro-emitted form (ADR-026 G19) and \<A as
Hasher\>::initial().fold_bytes(...).finalize() as the per-variant
fold-rule (ADR-029).

The Hasher trait’s shape is constrained: stateful through an associated
`State` type, fold-rule is bytes-in-bytes-out, output is bounded by
`<B as HostBounds>::TERM_VALUE_MAX_BYTES` per ADR-037. This shape works
for cryptographic projections — every hash function fits the signature —
but doesn’t generalize. Operations the substrate doesn’t directly
express span far more than hashing: tensor operations (matmul, conv2d,
pooling) for ML inference; linear-algebra primitives (Gaussian
elimination, eigendecomposition); finite-field arithmetic for
ZK-friendly compute; homomorphic operations on ciphertexts for FHE;
specialized cryptographic primitives (pairings, commitments,
signatures); approximate-arithmetic operations under specific rounding
regimes. Each of these is structurally a substrate-extending vocabulary;
each requires a typed contract distinct from `Hasher`'s
bytes-in-bytes-out shape; each is application-domain-specific in a way
that makes hardcoding the trait family at the substrate level
antithetical to the framework’s parametric-in-axes commitment.

Without a meta-mechanism for declaring substrate-extension vocabularies,
the framework is constrained to one substrate-extension axis (Hasher)
and any new domain requires either substrate amendment (extending
`PrimitiveOp` per ADR-013/TR-08, which limits the framework to the
operator additions foundation chooses to bless) or smuggling axis-shaped
operations through the Hasher trait by reinterpreting it (which
conflicts with Hasher’s typed contract). Neither path supports the
framework’s universal-model-compiler scope: arbitrary domain crates
declaring arbitrary substrate-extension vocabularies, each closed under
the framework’s discipline, each composable with the others within a
single model.

**Decision**: Foundation provides the `axis!` SDK macro, paralleling the
`verb!` SDK macro from ADR-024. Domain crates declare axis trait
extensions through the macro; the macro emits the trait declaration, the
sealed-trait marker, the `AxisExtension` impl, the kernel-identifier
consts, and the dispatch glue the catamorphism uses. The architecture
commits to the meta-mechanism (the `axis!` macro’s emission pattern, the
closure check it performs at invocation, the `AxisExtension` trait
family’s bounds) rather than to specific axis traits.

**The macro’s emission shape**. For an application-declared axis trait:

``` rust
axis! {
    /// A linear-algebra axis providing matrix and tensor operations.
    pub trait LinearAlgebra: AxisExtension {
        type Element;
        const MAX_OUTPUT_BYTES: usize;

        fn matmul(a: &[u8], b: &[u8], dims: MatMulDims) -> [u8; Self::MAX_OUTPUT_BYTES];
        fn conv2d(input: &[u8], filter: &[u8], params: Conv2DParams) -> [u8; Self::MAX_OUTPUT_BYTES];
        // ... domain-specific kernel methods
    }
}
```

The macro emits, for each declared axis trait:

- The trait declaration with the application-specified methods, marked
  `pub` and bounded on `AxisExtension`

- An impl \_\_sdk_seal::Sealed for \<every conforming impl\> blanket
  gate, paralleling how `Hasher` is sealed today and how
  `FoundationClosed` and `PrismModel` are sealed via ADR-022 D1

- A blanket impl\<T: \<TraitName\>\> AxisExtension for T {} registering
  the trait as a sanctioned axis (with `AxisExtension`
  foundation-defined as a sealed marker trait whose impl is gated by the
  macro lane)

- A `pub const AXIS_ADDRESS: ContentAddress` for content-addressing the
  axis trait itself, derived from the trait’s name + method signatures +
  bounds via the foundation’s content-addressing per ADR-017

- A pub const KERNEL\_\<NAME\>: u32 per method, identifying each kernel
  deterministically within the axis (the kernel_id used in
  `Term::AxisInvocation`)

- A blanket impl\<T: \<TraitName\>\> AxisDispatch for T emitting a
  `dispatch_kernel(kernel_id: u32, inputs: &[TermValue]) → TermValue`
  method generated from the trait’s method set, with a const-evaluable
  match on `kernel_id` mapping to the right `T::method(…​)` call

**The Term enum’s commitment**. `Term::HasherProjection` generalizes to
`Term::AxisInvocation { axis_index: u32, kernel_id: u32, inputs: TermList }`.
The Term enum stays at ten variants under this ADR — `AxisInvocation`
replaces `HasherProjection` — with subsequent variants added by
ADR-033/034/035. `Hasher` becomes the first axis declared via the new
meta-mechanism (the prism-crypto standard-library sub-crate per ADR-031
declares it as `HashAxis`). Under ADR-035’s ψ-residuals discipline,
`Term::AxisInvocation` is forbidden in verb-body terms; the canonical
hash axis is consumed type-associatedly at the certificate-emission
stage (via `<A as Hasher>::initial()` per ADR-022 D5 + ADR-036) and
internally by resolver impls invoked through resolver-bound ψ-Term
fold-rules (ADR-036). `Term::AxisInvocation` remains in the substrate’s
Term enum for non-verb-body contexts (resolver bodies,
conformance-corpus generators, foundation-internal trace replay) but is
rejected at proc-macro expansion when emitted from a verb body’s
closure-grammar parse. The `hash(…​)` identifier remains a reserved
macro-vocabulary identifier per ADR-026 G12; its closure-body emission
lowers to `Term::AxisInvocation` (`kernel_id = HashAxis::KERNEL_HASH`),
which the ψ-residuals walk rejects when emitted from a verb body.

**The substitution-axis triple’s structure**. PrismModel’s signature
evolves from \<H: HostTypes, B: HostBounds, A: Hasher\> to \<H:
HostTypes, B: HostBounds, A: AxisTuple\>, where `AxisTuple` is a
foundation-defined trait impl’d for tuple types up to a foundation-fixed
maximum arity (`MAX_AXIS_TUPLE_ARITY`, paralleling other
foundation-fixed ceilings like `ROUTE_INPUT_BUFFER_BYTES`). The trait
carries the dispatch surface:

``` rust
pub trait AxisTuple: __sdk_seal::Sealed {
    fn dispatch(axis_index: u32, kernel_id: u32, inputs: &[TermValue]) -> TermValue;
}

impl<A1: AxisExtension> AxisTuple for (A1,) {
    fn dispatch(axis_index: u32, kernel_id: u32, inputs: &[TermValue]) -> TermValue {
        match axis_index {
            0 => A1::dispatch_kernel(kernel_id, inputs),
            _ => panic!(...),
        }
    }
}

impl<A1: AxisExtension, A2: AxisExtension> AxisTuple for (A1, A2) { /* ... */ }
// ... up to MAX_AXIS_TUPLE_ARITY
```

Foundation provides `AxisTuple` impls for tuples up to the
foundation-fixed max arity. A model that uses three axes selects
`A = (MyHasher, MyTensor, MyActivation)`; the macro emits
`Term::AxisInvocation` s with axis_index ∈ {0, 1, 2} per which axis each
operation invokes; the catamorphism dispatches through the tuple-typed
`A::dispatch(…​)` to the right impl’s method. Static dispatch through
monomorphization at the model’s compile time — no runtime dispatch
table, no trait-object boxing.

**The catamorphism’s per-variant fold-rule for AxisInvocation**.
Foundation’s evaluate_term_tree\<A: AxisTuple\> extends with the
per-variant rule for `Term::AxisInvocation`: evaluate each input term
recursively to produce a `TermValue` slice; dispatch through
`A::dispatch(axis_index, kernel_id, &evaluated_inputs)` to the right
axis impl’s kernel; emit the result as the variant’s evaluation output.
The fold-rule replaces the existing `Term::HasherProjection` fold-rule
(which is now subsumed by the AxisInvocation rule with HashAxis as the
axis selection).

**Closure check at `axis!` invocation**. The macro verifies that the
trait’s bounds satisfy `AxisExtension`'s contract: sealed via
\_\_sdk_seal::Sealed; deterministic per fixed axis impl (no global
state, no thread-local state); \#\![no_std\]-clean (no heap allocation
in kernel bodies); output-bounded (every kernel’s output fits within
`MAX_OUTPUT_BYTES` ≤ `<B as HostBounds>::AXIS_OUTPUT_BYTES_MAX` per
ADR-037); kernel count bounded (`MAX_KERNELS_PER_AXIS`, a
foundation-vetted type-system impl-table-style cap); method signatures
admissible (byte-slice inputs, byte-array output, no generic lifetimes
other than 'static, no associated types beyond foundation-sanctioned
ones). The trait is registered with a content-addressed `AXIS_ADDRESS`
derived from the trait’s structural fingerprint.

**Closure check at `prism_model!` invocation**. The model’s `A`
parameter is `(A1, A2, …​, An)` for some n ≤ MAX_AXIS_TUPLE_ARITY. Each
axis-trait-method invocation in the closure body resolves to a known
`(axis_index, kernel_id)` pair: `axis_index` is determined by the
position in the model’s AxisTuple; `kernel_id` is determined by which
method is invoked (the `axis!` macro emits a KERNEL\_\<NAME\> const for
each method). The closure-body grammar’s identifier-resolution order
extends with axis-trait method names per the canonical ordering
specified in ADR-026 G12: (1) reserved macro-vocabulary identifiers
(`parallel`, `fold_n`, `tree_fold`, `first_admit`, `partition_product`,
`partition_coproduct`, `hash`, plus the named grammar forms whose
identifiers are reserved per ADR-022 D3 — `recurse` for G7, `unfold` for
G8, `lift` for G4, `project` for G5, plus the ψ-chain Term grammar forms
per ADR-035 — `nerve` for G21, `chain_complex` for G22,
`homology_groups` for G23, `betti` for G24, `cochain_complex` for G25,
`cohomology_groups` for G26, `postnikov_tower` for G27,
`homotopy_groups` for G28, `k_invariants` for G29); (2) `PrimitiveOp`
identifiers per G3a from foundation’s canonical `PrimitiveOp` enum at
any committed snapshot per ADR-013/TR-08; (3) axis-trait method
identifiers from the model’s declared `AxisTuple` (this ADR’s addition
to the resolution order); (4) own-implementation verbs from
`verb!`-emitted set; (5) verbs from `use_verbs!` imports. Identifiers
matching none of these are closure violations. Binary-operator forms per
ADR-022 D3 G3b are recognized at expression syntax level before
identifier resolution and don’t participate in the resolution order.

**Cross-axis composition**. A model that uses operations from multiple
axes (e.g., LinearAlgebra::matmul + HashAxis::sha256) invokes both
through `Term::AxisInvocation` with different axis_indices. The
catamorphism evaluates each as a leaf in the term tree (with its inputs
evaluated first); the term tree’s flat structure carries the composition
without any axis impl needing to know about the others. Axis impls are
independently verifiable, no inter-axis dependencies, the term tree is
the only composition surface.

**Per-axis output buffering**. Each axis trait declares its
`MAX_OUTPUT_BYTES` const, bounded above by
`<B as HostBounds>::AXIS_OUTPUT_BYTES_MAX` per ADR-037 (migrated from
the prior foundation-fixed `AXIS_OUTPUT_BYTES_CEILING`; parallels
`<B as HostBounds>::ROUTE_OUTPUT_BUFFER_BYTES` from ADR-028
reconciliation). The catamorphism’s `TermValue` carries the output bytes
in a buffer sized to the AxisTuple’s max-output-bytes-across-all-axes.
Models declaring axes whose `MAX_OUTPUT_BYTES` exceeds the
application-selected ceiling are rejected at validation time with a
`PipelineFailure::ShapeViolation` carrying the IRI
`https://uor.foundation/pipeline/AxisOutputShape/maxBytes`.

**Consequences**: Foundation’s substrate-extension lane is universal.
Domain crates declare their axes through `axis!` and contribute them to
the ecosystem; applications compose axes from any number of domain
crates within a single model. The closure discipline applies per-axis at
compile time. The Term enum stays at ten variants under this ADR (the
original nine plus `AxisInvocation` replacing `HasherProjection`);
ADR-033 subsequently adds an eleventh variant `ProjectField` for
product-shape field access through TR-08’s substrate-amendment rule, and
ADR-034 adds a twelfth variant `FirstAdmit` for bounded search with
structural short-circuit. The catamorphism’s per-variant fold-rules
cover every substrate-extending operation through the single
`AxisInvocation` rule. Hasher migrates from special-case axis to one
axis among many — declared by the prism-crypto standard-library
sub-crate (per ADR-031) as the `HashAxis` trait, with concrete impls
(Sha256Hasher, Blake3Hasher, etc.) provided by the same sub-crate.

ADR-036 extends the model declaration’s parameter shape with a fourth
substrate parameter `R: ResolverTuple`, paralleling the AxisTuple
mechanism. Both parameters are tuple-of-bounded-types per the same
architectural pattern; the architectural separation is **per-domain
operation kernels** (AxisTuple — the substitution-axis mechanism for
application-domain extension; axis methods are type-associated; no
per-instance state) versus **per-value content provision**
(ResolverTuple — the resolver mechanism for resolver-bound substrate
operations per ADR-035; resolver `resolve` methods take `&self`;
resolver instances carry application-specific configuration). The
asymmetric threading through `run_route` reflects this separation: the
AxisTuple flows as a type parameter only (its methods are
type-associated; the canonical hash axis is invoked via
`<A as Hasher>::initial()`); the ResolverTuple flows as both a type
parameter and a value reference (`resolvers: &R`). ADR-035’s ψ-residuals
discipline forbids `Term::AxisInvocation` in verb-body terms — the
canonical hash axis is consumed by resolvers (the ResolverTuple per
ADR-036), not by verb-body composition; `Term::AxisInvocation` belongs
in resolver bodies, not in verb bodies.

The architecture admits the universal-model-compiler scope: tensor
compute (the prism-tensor standard-library sub-crate declares
`TensorAxis`, `ActivationAxis`); cryptographic compute (the prism-crypto
standard-library sub-crate declares `HashAxis`, `CurveAxis`,
`SignatureAxis`, `CommitmentAxis`); homomorphic encryption (the
prism-fhe standard-library sub-crate declares `FheAxis`); high-precision
arithmetic (the prism-numerics standard-library sub-crate declares
`NumericAxis` per arithmetic-domain). Architecture-specific compositions
(transformer blocks, convolutional networks, state-space models, etc.)
and format-import tools (graph-format-to-`prism_model!` translators for
ONNX, GGUF, TensorFlow GraphDef, PyTorch JIT, and others) are
third-party crates consuming the standard-library vocabularies — the
architecture admits them through the same Layer-3 closure pattern
without privileging specific formats or architectures. Each domain’s
vocabulary is a Layer-3 crate per ADR-024’s three-layer closure spine;
each vocabulary is closed under the framework’s discipline; the `axis!`
macro is the universal declaration mechanism.

**Capacity-bound reconciliation per ADR-037**. ADR-030 references two
foundation-fixed caps: `MAX_AXIS_TUPLE_ARITY` and
`AXIS_OUTPUT_BYTES_CEILING`. Per ADR-037, these are reconciled
differently:

- `AXIS_OUTPUT_BYTES_CEILING` is a data-shape cap (the per-axis kernel
  output byte-buffer ceiling). It migrated to
  `<B as HostBounds>::AXIS_OUTPUT_BYTES_MAX` per ADR-037’s clause (1).
  **Superseded by ADR-060**: this byte-width cap is removed — axis
  kernels emit a source-polymorphic `TermValue` (`Inline` of
  foundation-derived width, `Borrowed`, or `Stream`) with no separate
  output byte-width ceiling, and `DefaultHostBounds` is removed.

- `MAX_AXIS_TUPLE_ARITY` is a type-system impl-table cap (foundation’s
  `AxisTuple` blanket-impl macro emission limit). Per ADR-037’s clause
  (2), it stays foundation-vetted with explicit Rust-language carve-out:
  Rust’s lack of variadic generics requires per-arity impl emission at
  foundation’s build time, which cannot be parametric on downstream
  applications' `HostBounds` impls. The cap is foundation-vetted,
  motivated by current standard-library Layer-3 sub-crate AxisTuple
  usages plus headroom. Foundation revision adjusts the value when
  standard-library or application needs evolve.

**Rejected alternative 1**: Keep Hasher as a special-case axis with
`Term::HasherProjection` as its dedicated Term variant; add a separate
`Term::AxisInvocation` variant for non-Hasher axes. Rejected — this
creates two parallel mechanisms for the same architectural concern
(substrate extension), violating the "one path" discipline the framework
otherwise holds to. The Term enum extends to eleven variants, the
architectural commitment to ten is broken, and the conformance check has
to handle two patterns where one would suffice.

**Rejected alternative 2**: Commit the architecture to a fixed family of
axis traits (Hasher, LinearAlgebra, Activation, NumericPrecision, etc.)
with each axis getting its own Term variant. Rejected — every new domain
that needs a substrate-extension lane requires foundation amendment per
ADR-013/TR-08, which is structurally too heavy a process for the
framework’s universal-model-compiler scope. The `axis!` meta-mechanism
keeps foundation small while admitting open-ended domain extension.

**Rejected alternative 3**: Generalize the Hasher trait to bundle
multiple kernel methods, treating it as a single god-trait whose impls
cover whatever an application needs. Rejected — loses per-kernel type
safety (the Term variant carries opaque kernel_id rather than a typed
reference); makes the trait’s method set unbounded; conflates
conceptually-distinct axes (cryptographic projections, tensor
operations, FHE operations) into one trait that no impl can cleanly
satisfy.

**Rejected alternative 4**: Have axis impls compose with each other
directly (axis_a’s body calling axis_b’s methods). Rejected — admits
inter-axis dependencies that complicate the closure check (a cycle
through axis composition would require runtime detection paralleling the
`EVALUATE_TERM_TREE_DEPTH_LIMIT` mechanism that ADR-024 explicitly
rejected). Composition happens at the term-tree level: each axis impl
operates on byte slices and emits byte slices, with the term tree
carrying the composition through the catamorphism’s evaluation order.

## ADR-031 — `prism` is the standard library: a façade over `uor-foundation` plus standard-library Layer-3 sub-crates published from the Prism repository

**Status**: Accepted.

**Context**: ADR-024 commits to three layers of algebraic closure with
implementation closure as Layer 3 — each implementation declares verbs
(named compositions of prism operators applied to substrate primitives)
and, per ADR-030, axes (substrate-extension vocabularies declared via
`axis!`). Layer-3 crates are how domain knowledge enters the framework:
a cryptographic-substrate crate declares cryptographic axes and verbs,
an FHE-substrate crate declares FHE axes, a tensor-compute crate
declares tensor axes. The architecture admits Layer-3 crates uniformly —
same closure discipline, same SDK-macro surface, same
content-addressing.

ADR-015 commits to a repository allocation: `uor-foundation` lives in
the `UOR-Framework` repository alongside the wiki; `prism` and
`prism-verify` live in the `Prism` repository. That allocation places
the architecture’s normative specification (the wiki) and its Rust
implementation (`uor-foundation`) in the same repository, and places the
Prism runtime + replay surface in their own repository. ADR-015 names
the split but does not yet specify what `prism` is **relative to**
`uor-foundation` — whether it is an independent crate carrying its own
concepts, or a façade re-exporting `uor-foundation`'s vocabulary, or a
runtime layered atop `uor-foundation`.

Without a structural commitment about that relationship, two
ecosystem-organization gaps open. First, application authors cannot tell
whether to depend on `uor-foundation`, on `prism`, or on both, and what
is in scope for each. Second, the question of which Layer-3 crates are
foundation-maintained versus which are third-party is unanswered: every
application either declares its own axes (duplicating effort across
applications, breaking interoperability when two applications declare
structurally-different axes for the same conceptual operation) or pulls
from arbitrary third-party crates (with no guarantee of conformance, no
recommended-for-production status, no version coordination across the
ecosystem).

The pattern AGENTS.md §11 already commits to for `prism::std_types`
(foundation-maintained baseline-primitive types with explicit
inclusion/exclusion criteria) extends naturally: `prism` is the
**standard library**, hosted in the `Prism` repository, realized as a
façade crate plus Layer-3 sub-crates published alongside it. The façade
re-exports the prism architecture from `uor-foundation` together with
the built-in types and built-in axes the standard-library Layer-3
sub-crates declare. Third-party crates carry application-specific or
research-oriented extensions; the architecture treats standard-library
and third-party Layer-3 crates identically, with the distinction being
maintenance and conformance rather than structural.

**Decision**: The `prism` crate is the standard library. Per ADR-005,
`prism` carries the Prism runtime — the pipeline, the three
Prism-mechanism sealed types (`Validated`, `Grounded`, `Certified`), the
operation-declaration vocabulary, the standard type library, and the
replay component — all closed under `uor-foundation`'s substrate
vocabulary per ADR-013. Per this ADR, `prism` additionally serves as a
**standard-library façade** over `uor-foundation`: it re-exports the
substrate’s vocabulary from `uor-foundation` (`Term`, `PrismModel`, the
`AxisExtension`/`AxisTuple` machinery, the SDK proc-macro entry points
exposed via `uor-foundation-sdk` per ADR-022, the four UOR-domain sealed
types, the wire-format type definitions, the mint primitives, the
substitution-axis trait surface) and re-exports the built-in types and
built-in axes the standard-library Layer-3 sub-crates declare. The
architectural commitment is **closure under `uor-foundation`** (per
ADR-013): every type `prism` exposes derives from foundation’s
substrate; the runtime mechanics, the standard type library, and the
standard-library sub-crates' built-ins all close under it. `prism`
introduces no new substrate concepts — its additions are runtime
mechanism (per ADR-005), pre-declared types built from foundation’s
vocabulary (per ADR-013’s standard-library commitment), and curated
re-exports (per this ADR).

**The repository allocation**. The `UOR-Framework` repository hosts the
architecture: the wiki (this document, the normative specification) and
the `uor-foundation` Rust crates (the architecture’s Rust
implementation, including any internal sub-crates such as
`uor-foundation-sdk` and `uor-foundation-macros` per Cargo packaging
detail). The `Prism` repository hosts the standard library: the `prism`
façade crate, the standard-library Layer-3 sub-crates that contribute
the built-in types and axes `prism` re-exports, and `prism-verify` (the
replay-surface façade per ADR-005). Per ADR-007 the three substitution
axes' definitional surface lives in `uor-foundation` (foundation
defines, prism bounds, author selects); the standard-library Layer-3
sub-crates contribute **built-in selections** an application author may
choose via the AxisTuple mechanism (per ADR-030), but the
substitution-axis trait surface itself is in `uor-foundation`.

**The standard-library Layer-3 sub-crate category**. A Layer-3 crate is
a **standard-library sub-crate** if and only if it is published from the
`Prism` repository under foundation maintenance and satisfies the
inclusion criteria below. The category is operational, not
architectural: the closure discipline applies the same way to
standard-library and third-party Layer-3 crates; the `axis!` macro
performs the same closure check; content-addressing is invariant. What
standard-library inclusion changes is maintenance responsibility,
conformance-test ownership, recommended-for-production status, and the
canonical-reference role for the axes the sub-crate declares.

**Inclusion criteria**. A Layer-3 sub-crate qualifies for inclusion in
the standard library if and only if all of the following hold:

- **Application-neutral**. The sub-crate’s axes and verbs are reusable
  across multiple unrelated applications. A canonical `HashAxis` is
  reused across content-addressing, signature-verification, ZK proof
  systems, and any other application that consumes a content-address; a
  canonical compound-arithmetic verb is reused across any
  ring-arithmetic application. By contrast, a third-party crate’s
  application-specific verbs (verbs that target one specific application
  or one specific protocol) are not reusable in this sense and remain
  third-party rather than standard-library. The reusability criterion is
  substrate-faithful: under the UOR framework every operation decomposes
  to substrate `PrimitiveOp` compositions irrespective of any
  conventional library categorization, so "application-neutral" is the
  structural criterion; conventional groupings (numeric / cryptographic
  / tensor / FHE) are operational presentation conventions that help
  authors discover canonical references, not architectural partitions.

- **Built on foundation primitives + uor-prism std_types + lower
  standard-library sub-crates**. Each sub-crate’s axes and verbs
  decompose to operations from the substrate, the standard library’s
  baseline-primitive types, and the layered standard-library sub-crates
  structurally below it (per the dependency graph below). No
  standard-library sub-crate depends on third-party Layer-3 crates.

- **Content-addressed per ADR-017’s closure rule**. The sub-crate’s axes
  use `axis!`-emitted `AXIS_ADDRESS` content-addressing; the sub-crate’s
  verbs use `verb!`-emitted content-addressing; the sub-crate’s shapes
  use `output_shape!`/etc. content-addressing per ADR-017. The Rust
  crate name is for the developer; the content-address is for the
  ecosystem.

- **Conformance-tested against canonical reference vectors**. The
  sub-crate maintains a conformance test suite analogous to the
  substrate’s catalog and transition tables (per ADR-025). Each axis
  impl in the sub-crate is checked against canonical input-output pairs
  (e.g., a SHA-256 impl is checked against FIPS-180-4 test vectors). The
  conformance suite is published as test data the application’s CI can
  replay.

- **Compile-time stable**. All axis kernels resolve at compile time (per
  ADR-030’s static-dispatch commitment); no runtime allocation, no
  runtime trait dispatch.

- **\#\![no_std\]-clean**. Compiles without `alloc` or `std` on embedded
  targets, paralleling the `prism::std_types` policy from AGENTS.md
  §11.1.

**The standard-library sub-crate roster (operational organization).**
The standard library’s current operational decomposition into Layer-3
sub-crates is listed below. The decomposition is **operational, not
architectural**: the substrate evaluates against the canonical reference
set (canonical shapes, canonical axes, canonical verbs) regardless of
which sub-crate publishes which canonical reference, and the substrate’s
`PrimitiveOp` vocabulary admits no notion of "domain" or "category." The
sub-crate boundaries are a packaging convention that helps developers
discover canonical references and that aligns maintenance responsibility
with subject-matter expertise; the architectural commitments — the
closure discipline per ADR-024, the content-addressing rule per ADR-017,
the conformance discipline per this ADR, the substrate-Term-verb-body
discipline per ADR-054 — apply uniformly across the roster. Reorganizing
the roster (splitting, merging, or renaming sub-crates) is admissible
operational policy so long as the canonical-reference set and the
disciplines above are preserved.

- **prism-numerics** — the numerics-domain sub-crate. Per ADR-050 +
  ADR-053, substrate-native ring arithmetic on `Z/(2^n)Z` is closed
  under `PrimitiveOp::{Add, Sub, Mul, Div, Mod, Pow}` evaluated at the
  full Witt tower; substrate-native hypercube arithmetic on `F_2^n` is
  closed under `PrimitiveOp::{Xor, And, Or, Bnot}`. These operations are
  substrate primitives — verbs in prism-numerics never re-implement them
  at the axis-kernel layer. The numerics sub-crate’s role shifts from
  "declaring arithmetic axes" to **publishing shapes plus compound
  arithmetic verbs** (`modexp_p`, `polyeval`, `gcd`, `ext_euclidean`,
  `horner`, `newton_step`, `fma`, `field_add<P>`, `field_sub<P>`,
  `field_mul<P>`, `field_inv<P>`). Each compound verb is a single named
  transformation composing multiple substrate primitives (per ADR-024);
  operations realizable as a single folding-transformation (`Div`,
  `Mod`, `Pow`) are substrate primitives per ADR-053, not verbs. The
  `BigIntAxis`, `FixedPointAxis`, `RingAxis` declarations dissolve into
  the substrate’s `PrimitiveOp` catalog at the appropriate Witt-level
  instantiation; the `FieldAxis` lane is retained for prime
  parametricity (each `PrimeFieldNumeric<P>` instantiation is a distinct
  axis instance per ADR-007, since prime-field arithmetic mod-p requires
  composition over substrate primitives that is not a single
  folding-transformation). Shape declarations remain: `BigInt<MaxBits>`,
  `FixedPoint<I, F>`, `FieldElement<P>`, `Polynomial<MaxDegree, Coeff>`.
  The dissolution is enabled by ADR-052’s axis-generic SDK emission
  (parametric Layer-3 axes that survive — `MerkleRoot<H, LEAF_BYTES>`,
  `CpuI8MatmulSquare<DIM>`, `OneTimePadFhe<BLOCK_BYTES>`,
  `PrimeFieldNumeric<P>` — drop their hand-written `AxisExtension`
  boilerplate to the generic-form companion).

- **prism-crypto** — the cryptography-domain sub-crate. Carries
  `HashAxis` (canonical hash families: SHA-2, SHA-3, BLAKE3, Poseidon),
  `CurveAxis` (elliptic-curve operations: scalar mul, point add,
  pairing), `SignatureAxis` (signing/verification: Ed25519, ECDSA, BLS,
  Schnorr), `CommitmentAxis` (Pedersen, KZG, Merkle). Concrete impls per
  primitive: `Sha256Hasher`, `Sha512Hasher`, `Blake3Hasher`,
  `KeccakHasher`, `PoseidonHasher`, `Secp256k1`, `Ed25519Curve`,
  `Bls12_381`, `BN254`. Verbs: HMAC, HKDF, ECDSA-with-RFC6979,
  Merkle-tree construction (via tree_fold). Shape declarations:
  `Digest<32>`, `Digest<64>`, `Signature<64>`, `PublicKey<32>`,
  `MerkleProof<MaxDepth>`. The `Hasher` trait that ADR-007 originally
  named becomes one axis among many — declared by prism-crypto as
  `HashAxis` and consumed through the AxisTuple mechanism.

- **prism-tensor** — the tensor-compute sub-crate. Carries `TensorAxis`
  (matmul, conv2d, transposed-conv, pooling, normalization, reduction),
  `ActivationAxis` (element-wise nonlinearities). Multiple impls per
  axis: `CpuFp32Tensor`, `CpuI8Tensor`, `CpuFixedPointTensor` (the
  integer-arithmetic impls preserve bit-determinism per fixed (H, B, A);
  the floating-point impls do not, per ADR-030’s per-axis
  substitution-determinism note). Verbs for compositional tensor
  patterns whose decomposition is format-neutral: matrix-vector
  multiplication, batched matmul, softmax-with-cross-entropy,
  layer-normalization. Shape declarations: `Tensor<Element, Shape>`
  parameterized over element type and dimensional shape. The sub-crate
  carries domain-neutral tensor compute primitives; specific
  model-format imports (graph-format-to-`prism_model!` translation
  tools) and architecture-specific compositions (transformer blocks,
  convolutional networks, recurrent architectures, state-space models)
  live in separate third-party crates that consume prism-tensor’s
  vocabulary — not in the standard library itself.

- **prism-fhe** — the homomorphic-encryption sub-crate. Carries
  `FheAxis` (homomorphic add, mul, rotation, key switching,
  bootstrapping). Multiple impls per FHE scheme: `TfheBoolean`,
  `TfheInteger<N>`, `BgvLevelled<L>`, `CkksApproximate`. Verbs:
  PBS-based comparison, encrypted lookup tables, polynomial evaluation
  over ciphertexts. Shape declarations: `Ciphertext<Plaintext, Scheme>`
  content-addressed by the plaintext type’s IRI plus the scheme
  parameters.

**Conventional shape and axis naming**. The standard library uses
conventional programming-language and mathematical-library names for
shapes and axes where they aid discoverability — `BigInt<MaxBits>`,
`FixedPoint<I, F>`, `Tensor<Element, Shape>`, `Digest<N>`, `HashAxis`,
`FieldAxis`, `TensorAxis`. These names are aliases for substrate-level
constructions: `BigInt<MaxBits>` is conventionally named after the
arbitrary-precision integer pattern but operationally is a
`ConstrainedTypeShape` over `Z/(2^MaxBits)Z` at the corresponding Witt
width; `FixedPoint<I, F>` is conventionally named after the fixed-point
arithmetic pattern but operationally is a `ConstrainedTypeShape` over
`Z/(2^(I+F))Z` with an interpretation convention for the radix point;
`Digest<N>` is conventionally named after the cryptographic-hash output
but operationally is a `ConstrainedTypeShape` over an `N`-byte sequence
with no algebraic-law commitment. The naming convention preserves
familiarity for application authors familiar with conventional
libraries; the substrate treats the constructions through the
`ConstrainedTypeShape` contract regardless of name. Authors implementing
custom shapes are free to use substrate-faithful names (`RingValue<W>`,
`ByteSequence<N>`) or conventional names interchangeably; the
content-address (per ADR-017) depends on structural content, not on the
chosen identifier.

**Layered consumption pattern**. The standard-library sub-crates form a
layered dependency graph: each sub-crate depends only on what’s
structurally below it. prism-numerics depends on `uor-foundation` only.
prism-crypto depends on `uor-foundation` and (for some verbs)
`prism-numerics`. prism-tensor depends on `uor-foundation`,
`prism-numerics` (for fixed-point and quantized arithmetic), and (for
cryptographic tensor commitments where applicable) optionally
`prism-crypto`. prism-fhe is independent (depends on `uor-foundation`
only; the cryptographic primitives an FHE scheme uses are
scheme-internal, not consumed from prism-crypto). The `prism` façade
depends on `uor-foundation` and on every standard-library sub-crate,
re-exporting the curated subset that constitutes the standard library’s
public surface. Cross-cutting standard-library sub-crates may exist; the
architecture admits them under the same inclusion criteria.

**The `prism` façade’s re-export surface**. `prism` re-exports from
`uor-foundation` the architecture’s public types and macros (Term,
PrismModel, AxisExtension, AxisTuple, the SDK proc-macro entry points
exposed via `uor-foundation-sdk` per ADR-022, the four UOR-domain sealed
types, the wire-format definitions, the mint primitives, the
substitution-axis trait surface). `prism` re-exports from each
standard-library sub-crate the built-in axes, axis impls, verbs, and
shape declarations the sub-crate publishes. Application authors write
`use prism::*` (or finer-grained imports such as
`use prism::crypto::Sha256Hasher`); they do not need to depend on
`uor-foundation` or on individual sub-crates directly. The façade
indirection is what lets the standard library evolve its sub-crate
decomposition without breaking application code: the re-export surface
stays the same; sub-crate refactors are invisible to application
authors.

**Application crates** (third-party Layer-3 implementations) depend on
`prism` for the standard-library vocabulary they consume and for the SDK
macros (themselves re-exported through `prism`) used to declare their
own axes and verbs. A protocol-specific application crate (e.g., a crate
targeting one cryptographic protocol or one search domain) depends on
`prism` and consumes the relevant standard-library axes
(`prism::crypto`, `prism::numerics`, etc.) while contributing its own
protocol-specific verbs as named compositions. Architecture-specific
compute crates (transformer-architecture crates, convolutional-network
crates, state-space-model crates, etc.) depend on `prism` and contribute
their architecture-specific verbs (e.g., a transformer-block verb
composing the standard-library tensor-axis primitives). Format-import
tools (graph-format-to-`prism_model!` translators for arbitrary external
model formats) consume `prism::tensor` as a target vocabulary; the
architecture admits any number of such tools without committing to
specific formats. Cross-domain applications combining e.g. tensor
inference with cryptographic commitments depend on `prism` (consuming
`prism::tensor` + `prism::crypto` together through a single AxisTuple).

**Content-addressing across the ecosystem**. The closure rule (per
ADR-017) makes IRIs content-deterministic. Each sub-crate’s axes have
content-derived `AXIS_ADDRESS` values; two crates declaring
structurally-identical axes (same trait name in the structural sense,
same method signatures, same bounds) content-address identically. The
standard-library sub-crate’s role is to be the canonical reference: when
prism-crypto declares `HashAxis` with specific method signatures, that
declaration becomes the canonical reference for that axis’s
content-address. Other crates that declare structurally-identical axes
content-address to the same identity; structurally-different axes
content-address differently. Standard-library inclusion is about who
maintains the canonical reference, not about who owns the IRI namespace.

**Conformance vetting**. Each standard-library sub-crate maintains a
conformance test suite analogous to the substrate’s catalog and
transition tables (per ADR-025). The conformance suite contains
canonical input-output pairs per axis kernel, sourced from the relevant
standards: prism-crypto’s HashAxis tests against FIPS-180-4 (SHA-256),
FIPS-202 (SHA-3), RFC 7693 (BLAKE2/3), and the relevant published
vectors per primitive; prism-numerics tests against
multi-precision-arithmetic test corpora; prism-tensor tests against
published reference vectors for canonical tensor operations (matmul
correctness against BLAS reference outputs at integer precision; conv2d
correctness against published reference impls); prism-fhe tests against
the FHE scheme’s published correctness predicates. The conformance suite
is the structural-reference for the sub-crate’s impls; impls that fail
the conformance check are non-conformant.

**Canonical axis impl body discipline (per ADR-054 + ADR-055 universal
enforcement)**. Every canonical axis implementation the standard-library
Layer-3 sub-crates publish carries a **substrate-Term verb body**. The
axis surface (declaration via `axis!` per ADR-030) remains as the
typed-extension contract; the body is realized as a `verb!`-emitted Term
composition over substrate `PrimitiveOp` s and prism operators per
ADR-024. This applies uniformly: prism-crypto’s `HashAxis` canonical
impls (`Sha256Hasher`, `Sha512Hasher`, `Sha3_256Hasher`, `KeccakHasher`,
`Blake3Hasher`) realize their compression functions as substrate-Term
verbs composing W32 / W64
`PrimitiveOp::{Add, Xor, And, Or, Bnot, Div, Mul}` plus rotate;
prism-numerics' `FieldAxis` canonical impl
(`PrimeFieldNumericSecp256k1`) realizes its kernel methods as
substrate-Term verbs composing the substrate’s six ring primitives at
W256 plus mod-P reduction; prism-tensor’s `TensorAxis` /
`ActivationAxis` canonical impls realize matmul / activation kernels as
substrate-Term verbs composing W8 / W16 / W32 substrate primitives plus
sign-extension verbs; prism-fhe’s `FheAxis` canonical impl
(`OneTimePadFhe`) realizes encrypt/decrypt as substrate-Term `Xor`
composition. Per ADR-055’s universal substrate-Term verb body
discipline, the body discipline extends to **every** `AxisExtension`
impl (standard-library AND application-author custom) via the
foundation-declared `SubstrateTermBody` sealed supertrait bound on
`AxisExtension` — axis impls that fail to provide a `body_arena()`
decomposition fail to satisfy the supertrait bound and fail to compile.
The discipline is the architectural mechanism that makes the
catamorphism’s structural reach extend to the leaf level across every
axis surface for every axis impl; there is no opaque axis-kernel
boundary anywhere in any conforming implementation.

**Consequences**: The architecture commits to a specific repository
allocation (architecture in `UOR-Framework`; standard library in
`Prism`) and to `prism` as a façade re-exporting `uor-foundation`'s
architecture plus the standard-library sub-crates' built-in types and
built-in axes. The closure discipline applies uniformly across
standard-library and third-party Layer-3 crates. Application authors
writing models against `prism` consume foundation-vetted impls of the
axes their model uses; switching impls within an axis (e.g., from
Sha256Hasher to Blake3Hasher) is a substitution-axis selection that’s
structurally well-defined. The dependency graph from `uor-foundation`
through the standard-library sub-crates to applications is acyclic (per
ADR-024’s verb-graph acyclicity, extended to the sub-crate layering).

The standard-library ecosystem realizes prism’s universal-model-compiler
scope at the developer-facing surface: a developer writing a model
selects axes from the standard library (or from third-party crates
declaring their own axes), composes the model through the closure-body
grammar, and compiles to a foundation-sealed Grounded carrying the
typed-iso path attestation and the output value. The same
developer-facing surface compiles a content-addressing search (using
`prism::crypto`'s `HashAxis`), a keyed-MAC computation (using
`prism::crypto`'s HMAC verb composed over a `HashAxis` selection), a
tensor-compute inference (using `prism::tensor`'s `TensorAxis` composed
with the architecture-specific verbs an architecture-specific crate
provides), or an FHE-encrypted computation (using `prism::fhe`'s
`FheAxis` composed with `prism::tensor`'s `TensorAxis` under the FHE
scheme’s homomorphic operations).

ADR-036 introduces resolver baselines as a parallel category to the
standard-library axis baselines. Per this ADR’s "prism is the standard
library" framing, the standard library’s sub-crates may contribute
application-neutral resolver baselines (e.g., a
`ConstraintNerveResolver` for numerical constraints contributed
alongside numerical canonical references; resolvers that compose with
cryptographic Hashers contributed alongside cryptographic canonical
references). The closure discipline applies identically to
standard-library and third-party resolvers — both are
application-provided, both go through the `resolver!` macro per ADR-036,
both are seal-checked at proc-macro expansion. Standard-library resolver
baselines have no foundation-special status; they are sub-crates of
prism with operational distinctions (maintenance, conformance test
ownership, recommended-for-production status) but no architectural
distinction.

**Rejected alternative 1**: Foundation maintains all Layer-3 crates; no
third-party Layer-3 crates exist. Rejected — Layer-3 closure (per
ADR-024) admits any conformant verb declaration; restricting to
foundation-maintained crates would block the framework’s universality
and require foundation to own every domain’s verbs (impossible at
scale).

**Rejected alternative 2**: No standard-library sub-crates; all Layer-3
crates are third-party, and `prism` is just a re-export of
`uor-foundation`. Rejected — leaves the canonical-reference role for
axes uninstantiated; two third-party crates declaring SHA-256 axes with
subtly-different signatures would content-address differently and
fragment the ecosystem; applications would have no foundation-maintained
vocabulary to depend on for application-neutral domains.

**Rejected alternative 3**: `prism` is a single monolithic crate
carrying the standard-library vocabulary directly (rather than
re-exporting from sibling sub-crates). Rejected — couples the standard
library’s release cadence across all domains; adding a new domain’s
vocabulary requires editing `prism` itself rather than publishing a new
sibling sub-crate; \#\![no_std\]-cleanliness guarantees become
per-feature-flag rather than per-crate. The façade-plus-sub-crates
structure preserves modularity (each domain ships its own crate) while
keeping the application-facing import surface unified (`use prism::*`).

**Rejected alternative 4**: Standard-library sub-crates own IRI
namespaces (e.g., `https://prism-crypto.uor.foundation/axis/HashAxis`).
Rejected — violates ADR-017’s closure rule (IRIs are content-derived,
not namespace-claimed). Two standard-library sub-crates that declared
the same axis under different namespace-claims would content-address
differently, breaking the structural-identity guarantee. The
standard-library sub-crate’s role is canonical maintenance, not
namespace ownership.

**Rejected alternative 5**: Each standard-library sub-crate has its own
independent versioning and dependency graph (potentially circular).
Rejected — the layered dependency graph (numerics → crypto, tensor; fhe
independent) is structurally important: it preserves the closure
discipline at the ecosystem level (cycles through sub-crates would
mirror the cycles through verbs that ADR-024’s acyclicity check
rejects); it enables consistent versioning (a sub-crate’s release
coordinates with the layers below); it makes the ecosystem reasoning
tractable.

## ADR-032 — `CYCLE_SIZE` associated const on `ConstrainedTypeShape`: compile-time domain-cardinality introspection for `first_admit`

**Status**: Accepted.

**Context**: ADR-026 G16 specifies
`first_admit(<domain_type>, |idx| <predicate_body>)` as a prism-layer
operator that performs first-admission search over a parametric finite
ring. At ADR-032’s drafting the macro lowered `first_admit` to a
structural declaration:
`Term::Recurse { measure_index, base_index, step_index }` where the
measure is a `Term::Literal` carrying the domain’s cardinality (the
ring’s cycle size). (ADR-034 subsequently shifts the lowering target to
a dedicated `Term::FirstAdmit` variant with structural short-circuit on
first admission; the cardinality-introspection mechanism this ADR
introduces remains the source of the literal that ADR-034’s lowering
reads as `domain_size_index`.) For `WittLevel::W8`, the cardinality is
`2^8 = 256`; for `WittLevel::W32`, the cardinality is
`2^32 = 4294967296`; for product or coproduct domains, the cardinality
is derivable from the constituent shapes' cardinalities.

The SDK’s `prism_model!` and `verb!` proc-macros emit the lowered Term
arena at proc-macro expansion time. To emit the correct measure literal
for any declared domain, the proc-macro must determine the domain’s
cardinality at expansion time — but `ConstrainedTypeShape` (per
ADR-017 + ADR-022 D4) currently exposes only `IRI`, `SITE_COUNT`, and
`CONSTRAINTS` as associated constants. Cardinality is implicitly defined
by the shape’s `(SITE_COUNT, CONSTRAINTS)` pair (a Witt-level shape with
`SITE_COUNT = N` and empty CONSTRAINTS has cardinality `2^N`; a product
shape’s cardinality is the product of factors' cardinalities), but the
implicit derivation isn’t compile-time-introspectable from a generic
Rust trait method without a stored associated const.

Without a compile-time-introspectable cardinality surface, the SDK
proc-macro must either hardcode a placeholder (the current SDK 0.3.6
emits `Literal(256)` — the W8 ceiling — regardless of declared domain)
or defer cardinality resolution to runtime (which conflicts with the
framework’s "compile-time everything" commitment per Section 4 + ADR-022
D2 + ADR-024). The placeholder shape is acknowledged in the SDK source
(`codegen/src/sdk_macros.rs:2301-2307`): "the macro doesn’t introspect
\<DomainTy as ConstrainedTypeShape\> at proc-macro time, so we encode
256 as the ceiling and let implementations override per ADR-024." The
implementation-runtime override is sanctioned by ADR-026 G16’s three-way
responsibility split, but the architectural shape — the structural
declaration’s measure literal IS the domain’s cardinality — is
undermined when the macro can’t emit the correct value.

**Decision**: `ConstrainedTypeShape` extends with an associated const
`CYCLE_SIZE: u64` that every conforming impl declares. The associated
const’s value is the cardinality of the shape’s value-set: the number of
distinct byte-sequences the shape admits per its
`(SITE_COUNT, CONSTRAINTS)` declaration.

``` rust
pub trait ConstrainedTypeShape: __sdk_seal::Sealed {
    const IRI: &'static str;
    const SITE_COUNT: usize;
    const CONSTRAINTS: &'static [ConstraintRef];
    const CYCLE_SIZE: u64;
}
```

**Cardinality derivation per shape kind**:

- **Witt-level shape** (e.g., `W8`, `W16`, `W32`):
  `CYCLE_SIZE = 2^WITT_LEVEL_BITS`. For `W8`, `CYCLE_SIZE = 256`; for
  `W16`, `CYCLE_SIZE = 65536`; for `W32`, `CYCLE_SIZE = 4294967296`.
  Foundation primitive declarations (and `prism::std_types`'s primitive
  types per AGENTS.md §11) emit the correct const directly.

- **Product shape** (declared via `partition_product!` per ADR-026 G17):
  `CYCLE_SIZE = product of factors' CYCLE_SIZEs`, saturating at
  `u64::MAX` if the product overflows. The macro emits the
  multiplication at expansion time using a foundation-provided const-fn
  helper that performs the saturating-multiply.

- **Coproduct shape** (declared via `partition_coproduct!` per ADR-026
  G18): `CYCLE_SIZE = sum of variants' CYCLE_SIZEs + 1` for the
  discriminator, saturating at `u64::MAX`. The macro emits the
  saturating-sum at expansion time.

- **Custom output shape** (declared via `output_shape!` per ADR-027):
  the application declares `CYCLE_SIZE` explicitly as part of the macro
  invocation, with foundation validating that the declared value is
  consistent with the shape’s `(SITE_COUNT, CONSTRAINTS)` declaration.
  For shapes whose CONSTRAINTS strictly reduce the value-set (e.g.,
  comparison-bounded ranges), the application’s declared `CYCLE_SIZE` is
  the post-constraint cardinality.

- **Foundation-sanctioned identity shape** (`ConstrainedTypeInput`):
  `CYCLE_SIZE = 1` (the empty shape admits exactly one byte-sequence —
  the empty one).

**Type bound for the `u64` width**. The `CYCLE_SIZE` const is
`u64`-typed (saturating semantics for shapes whose true cardinality
exceeds `2^64`). For the universal-model-compiler scope, `u64` is
sufficient: cardinalities exceeding `2^64` require
structurally-different evaluation strategies (the catamorphism’s
`Term::Recurse` evaluator iterates `CYCLE_SIZE` times, which is
impractical above `~2^32` for any wall-clock-bounded execution, and the
implementation-runtime override per ADR-026 G16 carries non-exhaustive
search strategies for large domains). The architectural commitment is to
the introspectable surface; specific `u64` interpretation is a
foundation-parameter decision.

**SDK proc-macro consumption**. The `prism_model!` and `verb!` macros'
`first_admit` lowering reads \<DomainTy as
ConstrainedTypeShape\>::CYCLE_SIZE at proc-macro expansion time and
emits it as the `Term::Literal` measure value. The SDK 0.3.6 placeholder
(`Literal(256)` regardless of domain) is replaced with the introspected
value. The proc-macro emits
`Term::Literal { value: CYCLE_SIZE, level: <smallest WittLevel that fits> }`
— for `CYCLE_SIZE` values in `[0, 2^8)` at W8, in `[2^8, 2^16)` at W16,
in `[2^16, 2^32)` at W32, and otherwise at W64. ADR-022 D3 G1 already
commits Term::Literal to admit any integer literal parseable as `u64`,
so `CYCLE_SIZE: u64` values flow through Term::Literal without
saturation; foundation’s Term::Literal value-field width follows G1’s
existing commitment.

**Consequences**: The SDK proc-macro emits the correct
domain-cardinality literal for `first_admit` against any declared
domain. ADR-026 G16’s structural-declaration commitment is realized at
proc-macro time without the implementation-runtime override carrying the
cardinality. A model that declares
`first_admit(WittLevel::W32, |idx| …​)` over a 32-bit search domain
causes SDK to read `WittLevel::W32::CYCLE_SIZE = 4294967296` and emit a
Term arena whose `domain_size_index` (per ADR-034’s
`Term::FirstAdmit { domain_size_index, predicate_index }` lowering)
references a
`Term::Literal { value: 4294967296, level: WittLevel::W64 }`.
Foundation’s catamorphism `evaluate_term_tree` iterates `idx` ascending
across `[0, CYCLE_SIZE)` per ADR-029’s `Term::FirstAdmit` fold-rule with
structural short-circuit on first admission (per ADR-034); the
implementation-runtime override per ADR-026 G16’s three-way split
becomes optional for strategy (sequential, parallel coset traversal,
etc.) rather than load-bearing for structural correctness.

ADR-013’s substrate-amendment-via-foundation rule (TR-08) covers the
trait extension. Foundation extends `ConstrainedTypeShape` with the new
associated const; existing impls extend (the foundation primitives,
`prism::std_types`'s primitive types, the SDK shape macros' emissions);
applications consuming foundation update transparently because the const
is foundation-emitted via the macros that already produce their
`ConstrainedTypeShape` impls.

**Rejected alternative 1**: Have the proc-macro derive `CYCLE_SIZE` from
`(SITE_COUNT, CONSTRAINTS)` at expansion time without a stored
associated const. Rejected — `CONSTRAINTS` can include arbitrary
`ConstraintRef` variants whose cardinality impact is non-trivial to
evaluate at proc-macro time; the cleanest derivation is the
shape-declaration site (where the shape’s structure is known) emitting
`CYCLE_SIZE` directly. The stored-const form keeps proc-macro-time logic
minimal.

**Rejected alternative 2**: Keep the placeholder `Literal(256)` and rely
on the implementation-runtime override per ADR-026 G16 indefinitely.
Rejected — the architectural shape (the structural declaration’s measure
IS the cardinality) is undermined when the macro emits a placeholder.
ADR-026 G16’s three-way split sanctions implementation overrides for
**runtime strategy** (sequential vs parallel, cancellation policy,
cost-budget enforcement), not for **structural-correctness gaps** in the
macro’s emission. Closing the introspection gap is a separate concern
from the runtime override.

**Rejected alternative 3**: Introduce a parallel `DomainShape` trait
with `CYCLE_SIZE` as the only member, leaving `ConstrainedTypeShape`
unchanged. Rejected — bifurcates the trait family (every conforming type
would need to impl both); duplicates the sealed-trait mechanism; the
architectural concern is "what’s the shape’s cardinality" which is
structurally part of the shape’s content, not a separate contract.

**Rejected alternative 4**: Use a runtime-introspectable mechanism (a
foundation-provided fn taking `&dyn ConstrainedTypeShape` and returning
cardinality). Rejected — runtime introspection conflicts with the
"compile-time everything" commitment; the SDK proc-macro can’t consume
runtime-only surfaces; the Term arena emission must be const-evaluable
per ADR-024’s verb-inlining commitment.

## ADR-033 — Field-access projection (G20) for product-of-shapes inputs: `Term::ProjectField` and the closure-body destructor surface

**Status**: Accepted.

**Context**: ADR-022 D3’s closure-body grammar (G1-G11) specifies the
substrate-level forms for route bodies. ADR-026 extends with G12-G19
covering prism operators including `partition_product!` (G17) and
`partition_coproduct!` (G18) for type-level shape composition.

The grammar admits structured **types** at the route boundary — an
`Input` shape can be `partition_product!(A, B)` or
`partition_coproduct!(A, B)` per ADR-022 D4 — but doesn’t admit
structured **access** in the route body. A model declaring
`Input = partition_product!(Prefix, Nonce)` can reference `input` as a
whole (G2 lowers to `Term::Variable { name_index: 0 }`) but has no
syntactic form for "the prefix component of the input" or "the nonce
component of the input."

The closure-body grammar’s existing forms cover scalar inputs (a single
Witt-level value flowing through the route) and tuple-literal
**construction** (G11, building a tuple from existing terms). Neither
covers product-shape **destruction** (extracting components of a
structured input). For application authors writing routes whose Input
has multiple semantically-distinct components, the route body has no way
to access the components separately through the typed-iso surface; the
implementation runtime extracts components per the application’s
wire-format knowledge, with the typed-iso surface treating the input as
an opaque byte sequence.

A representative example is a verb that performs bounded first-admission
search over a 32-bit candidate domain whose predicate combines a
content-addressing axis with a product-shaped input. The verb body wants
to express:

``` rust
first_admit(WittLevel::W32, |candidate| {
    hash(concat(input.prefix, candidate)) <= input.threshold
})
```

with `input` being a product shape
`partition_product!(PrefixShape, ThresholdShape)`. Without G20’s
field-access projection, the closure-body grammar has no recognition for
`input.prefix` or `input.threshold` syntax; the verb’s body would have
to use `input` as an opaque byte-shape token in two
semantically-distinct positions:

``` rust
first_admit(uor_foundation::WittLevel::W32, |candidate| {
    hash(concat(input, candidate)) <= input
})
```

and the runtime layout (the Layer-3 crate’s `Input` shape carrying both
prefix and threshold in its `IntoBindingValue` byte serialization) would
carry the destructuring semantics outside the typed-iso surface.

**Decision**: ADR-022 D3’s closure-body grammar extends with G20:
field-access projection on product-of-shapes inputs. The grammar form
recognizes `<expr>.<name>` and `<expr>.<index>` in closure bodies when
`<expr>` has a statically-inferable shape that is a `partition_product`
(or a chain of such projections — `input.outer.inner`). The macro lowers
the form to a new Term variant
`Term::ProjectField { source_index, byte_offset, byte_length }` whose
fold-rule slices the field’s bytes from the source’s evaluation result.
The proc-macro computes `byte_offset` and `byte_length` at expansion
time from the receiver shape’s structural metadata; the catamorphism’s
runtime fold-rule is pure byte-slicing with no shape-metadata lookup.
The Term enum extends from ten variants to eleven per ADR-013’s
substrate-amendment-via-foundation rule.

**Grammar form G20**. The closure-body grammar admits:

``` rust
// Numeric field access (positional, parallel to Rust tuple destructuring):
input.0   // first component of input's product shape
input.1   // second component
// ... up to (factor_count - 1)

// Named field access (when the product shape is declared with named fields):
input.prefix   // named field "prefix"
input.target   // named field "target"

// Chained field access (for nested products):
input.outer.inner
```

The macro’s recognition rule: when the closure-body parser encounters a
`.field` access expression, it infers the receiver expression’s shape
(via the binding scope, the route’s declared Input shape, or the
inferred shape of an enclosing expression), verifies the shape is a
`partition_product`, looks up the field by name or index in the shape’s
structural metadata, computes the field’s byte offset and byte length,
and emits `Term::ProjectField` with `source_index` set to the receiver’s
Term arena index and `byte_offset` / `byte_length` set to the computed
values.

Named-field resolution requires the product shape to declare field
names. The `partition_product!` macro extends to admit a named-tuple
form:

``` rust
partition_product!(MyInputShape, prefix: PrefixShape, threshold: ThresholdShape);
```

emitting a `ConstrainedTypeShape` whose structural metadata includes the
field names. Positional-form
`partition_product!(MyInputShape, PrefixShape, ThresholdShape)` emits
anonymous fields accessible only by index (`input.0`, `input.1`).

**Named-field metadata mechanism**. The named-tuple `partition_product!`
macro emits, in addition to the standard `ConstrainedTypeShape` impl, a
`pub const FIELDS` of type &'static \[(&'static str, u32, u32)\] where
each tuple is `(field_name, byte_offset, byte_length)`. The proc-macro
reads this const at expansion time when resolving named-field access
(`input.<name>`) — looking up the name in the const and emitting the
corresponding `byte_offset` and `byte_length` in the
`Term::ProjectField` variant. Positional-field access (`input.<index>`)
uses byte-offset and byte-length values derivable from the shape’s
factor sequence: byte_offset for index `i` is the sum of \<FactorTy_j as
IntoBindingValue\>::MAX_BYTES for `j ∈ [0, i)`; byte_length is
\<FactorTy_i as IntoBindingValue\>::MAX_BYTES. Both forms produce
identical Term::ProjectField emissions when applied to the same field;
the surface form is the application author’s choice.

**Chained access lowering**. `input.outer.inner` lowers to a chain of
`Term::ProjectField` invocations: `input.outer` emits a `ProjectField`
whose `source_index` references the `Term::Variable { name_index: 0 }`
for the route input and whose `byte_offset` / `byte_length` are computed
from `input`'s shape; the second `.inner` emits another `ProjectField`
whose `source_index` references the prior `ProjectField`'s arena
position and whose `byte_offset` / `byte_length` are computed from the
receiver’s (Outer’s) shape per the same FIELDS-or-positional rules. Each
`.field` access in the chain emits exactly one `Term::ProjectField`; the
catamorphism evaluates them sequentially, with each fold-rule slicing
from the prior result.

**Term variant `Term::ProjectField`**. The eleventh Term variant:

``` rust
pub enum Term {
    // ... existing 10 variants per ADR-029
    ProjectField {
        source_index: u32,    // Term arena index of the source expression (Variable, Application, or another ProjectField)
        byte_offset: u32,     // proc-macro-computed byte offset within the source value's evaluation result
        byte_length: u32,     // proc-macro-computed byte length of the projected field
    },
}
```

**Per-variant fold-rule (extending ADR-029)**:

    Term::ProjectField { source_index, byte_offset, byte_length } —
      evaluate the source term identified by `source_index` (recursive
      fold) producing a TermValue; emit the byte slice
      [byte_offset .. byte_offset + byte_length] from the source's
      evaluation result as the variant's carrier value. byte_offset +
      byte_length must be ≤ the source's byte length; this is verified
      at proc-macro expansion time from the receiver shape's structural
      metadata, so well-formed Term trees never exhibit out-of-bounds
      slicing at evaluation time.

**Catamorphism’s TermValue capacity for projections**. The carrier
value’s byte length is the projected field’s byte count, which is
bounded by the source value’s byte length (a Term arena value, not
necessarily a binding — could be a route input via `Term::Variable`, a
let-binding’s RHS evaluation, or another `Term::ProjectField`). The
source value’s byte length is bounded by the TermValue capacity
foundation 0.3.4 raised to 4096 bytes (per ADR-028’s reconciliation);
the projected field’s bytes are necessarily ≤ the source’s byte length.
No new TermValue ceiling is required.

**Closure check at `prism_model!` / `verb!` invocation**. Field-access
projections are validated at proc-macro expansion time:

- The receiver expression’s shape must be statically inferable at
  proc-macro expansion time (via the binding scope, the route’s declared
  Input shape, or the inferred shape of an enclosing expression for
  chained access).

- The receiver’s inferred shape must be a `partition_product` (or a
  chain of products for nested access via a chained `.field`
  expression).

- The field name (for named access) must exist in the shape’s `FIELDS`
  const; the field index (for positional access) must be in
  `[0, factor_count)` where `factor_count` is the product shape’s factor
  count.

- Field-access on coproduct shapes is NOT admitted (coproduct
  destructuring goes through `Term::Match` per G6 — pattern matching on
  the discriminator); projection on a coproduct emits a
  closure-violation error.

**Consequences**: The closure-body grammar admits structured-input
destructuring without leaving the typed-iso surface. Routes whose Input
has multiple semantically-distinct components express the components'
use directly in prism vocabulary. The implementation runtime no longer
needs to carry wire-format knowledge for product-shape inputs — the
foundation catamorphism evaluates the field-access projections through
`Term::ProjectField`'s fold-rule.

Combined with ADR-032’s CYCLE_SIZE introspection (so the SDK emits the
appropriate domain-cardinality measure literal) and foundation 0.3.5+'s
recursive Term::Recurse evaluator (per ADR-029), the entire
bounded-search inference flows through `pipeline::run_route`'s
catamorphism. Layer-3 implementations that previously carried
out-of-band traversal helpers (e.g., a sequential or parallel
candidate-iteration runtime) can retire those helpers — the typed-iso
surface carries the inference end-to-end.

The eleven-variant Term enum (the original ten plus `ProjectField`;
ADR-034 subsequently adds `FirstAdmit` as the twelfth; ADR-035 adds the
nine ψ-chain variants as the thirteenth through twenty-first) keeps the
per-variant fold-rule pattern intact; ADR-029’s catamorphism uniqueness
property (per ADR-019) is preserved for all twenty-one variants. The
grammar’s identifier-resolution order extends with field-access
expressions: the receiver expression’s shape-inference check (per the
closure check above) happens before the existing G3-vs-G12
disambiguation per ADR-026.

ADR-013’s substrate-amendment-via-foundation rule (TR-08) covers the
Term enum’s eleven-variant extension. Foundation extends the enum, the
wire format (per the trace replay format) bumps the format-version
constant. Existing models declaring scalar inputs (no product shapes, no
field-access in route bodies) are unaffected — the new variant is
reachable only through the new grammar form.

**Rejected alternative 1**: Generalize `Term::Project` (currently for
Witt-level projection) to also handle byte-slice projection from product
shapes. Rejected — overloads two semantically-distinct projection
operations into one Term variant. The fold-rule would branch on the
operand’s shape kind (Witt-level scalar vs product), which conflates two
architectural concerns and complicates per-variant reasoning.

**Rejected alternative 2**: Express field-access projection through
`Term::Match` patterns with destructuring. Rejected — `Term::Match` (per
ADR-022 D3 G6) is for coproduct destructuring (matching on a
discriminator); product destructuring is structurally a different
operation (always-emits one component, vs match-emits one of N
variants). Conflating them complicates G6’s semantic shape and breaks
the existing match-arm exhaustiveness check.

**Rejected alternative 3**: Carry field-access through
`Term::Application` with a `PrimitiveOp::ProjectField` discriminant.
Rejected — projection isn’t a binary arithmetic operation; the `args`
slice convention for `Term::Application` doesn’t fit the
`(source_index, byte_offset, byte_length)` operand structure naturally
(Term::Application’s args are themselves Term arena indices to other
terms, whereas byte_offset and byte_length are scalar bytespans, not
term references); the fold-rule for primitives is shape-uniform whereas
projection’s fold-rule is byte-slicing on a dynamically-sized source
value.

**Rejected alternative 4**: Keep field-access outside the closure-body
grammar; require applications to declare each component as a separate
route input. Rejected — breaks the typed-iso surface’s
input-as-single-shape commitment per ADR-022 D4; structured types
(products and coproducts) lose their architectural role; cross-component
composition becomes externally-managed.

## ADR-034 — `Term::FirstAdmit` variant and iteration-counter binding for `Term::Recurse`: structural search with early termination, bounded fold with iteration-counter access

**Status**: Accepted.

**Context**: Two operators in ADR-026’s prism operator set — `fold_n`
(G14) and `first_admit` (G16) — admit closure parameters that the
structural declaration must bind in the step/predicate body’s scope.
`fold_n(n, init, |state, idx| step)` binds `state` (the running
accumulator) and `idx` (the iteration counter, ranging `0..n`).
`first_admit(<domain>, |idx| <predicate>)` binds `idx` (the candidate
value, ranging `0..<domain>::CYCLE_SIZE`).

ADR-022 D3 G7’s `Term::Recurse` grammar form binds only `<self_ident>`
(the recursive-call placeholder) in the step body’s scope. ADR-029’s
per-variant fold-rule for `Term::Recurse` extends scope only with the
recursive-call placeholder via a foundation-fixed
`RECURSE_PLACEHOLDER_NAME_INDEX`. The iteration counter — the descending
`measure` value at each recursive call — has no Variable name in the
step body’s scope. Models compiled through ADR-026 G14’s `fold_n`
lowering for counts above `<B as HostBounds>::FOLD_UNROLL_THRESHOLD` per
ADR-037 (the unrolled-chain case has `idx` substituted at expansion time
per unroll position; the `Term::Recurse` case does not) emit Term arenas
where the step body’s `idx` reference resolves to nothing.

ADR-026 G16’s `first_admit` lowering compounds the gap: `first_admit`
lowers to `Term::Recurse`, but `Term::Recurse`'s fold-rule is
**unconditional bounded recursion** — iterate `measure` times regardless
of step-body results. `first_admit`'s semantics are **bounded search
with early termination on admission** — return the first `idx` for which
the predicate evaluates true; return a not-found sentinel if no `idx`
admits. These are structurally distinct: bounded recursion is a fold,
search is a partial function. Conflating them at the Term variant level
forces foundation’s evaluator into iterating the entire domain even when
the predicate has admitted, which makes `first_admit` infeasible
end-to-end at any nontrivial cardinality (e.g., a `WittLevel::W32`
search domain at `2^32 = 4294967296` candidates would require iterating
the full domain regardless of when the predicate first admits, taking
many hours of wall-clock time per call under unconditional iteration).
ADR-026 G16’s three-way responsibility split sanctions
implementation-runtime overrides for strategy (sequential vs parallel,
cancellation policy), but the search-vs-fold distinction is structural
correctness, not strategy.

Without architectural commitments closing both gaps, foundation’s
catamorphism cannot evaluate `fold_n` (large counts) or `first_admit`
end-to-end. The implementation runtime is required to thread the
iteration counter and to short-circuit on admission. ADR-026 G16’s
three-way responsibility split currently absorbs both as
implementation-runtime work; for Layer-3 implementations' bounded-search
runtime helpers to retire (so the typed-iso surface carries the
inference end-to-end), the architecture must commit to the missing
semantics structurally.

**Decision**: The architecture commits to two complementary mechanisms.

**Name-index reservation**. ADR-034 reserves two foundation-fixed `u32`
name-index values via the same pattern ADR-022 D3 commits to for the
existing `name_index = 0` (G2 input parameter), `name_index = u32::MAX`
(G6 wildcard / G9 propagation handler), and foundation 0.3.5+'s
`RECURSE_PLACEHOLDER_NAME_INDEX = u32::MAX - 1` and
`UNFOLD_PLACEHOLDER_NAME_INDEX = u32::MAX - 2`. The new reservations are
`RECURSE_IDX_NAME_INDEX = u32::MAX - 3` (Mechanism 1) and
`FIRST_ADMIT_IDX_NAME_INDEX = u32::MAX - 4` (Mechanism 2). These are
foundation-only — applications cannot emit
`Term::Variable { name_index: …​ }` with these values through the
closure-body grammar (the macro assigns fresh indices in declaration
order starting from 1 per ADR-022 D3 G10, never approaching the
foundation-reserved high range). The reservation pattern preserves
wire-format compatibility with existing Term arenas: pre-ADR-034 arenas
never emit Variables with these name-indices because foundation never
assigned them, so the new bindings are reachable only through new
emissions of `Term::Recurse`'s extended scope-rule (Mechanism 1) or
`Term::FirstAdmit`'s scope-rule (Mechanism 2).

**Mechanism 1: Iteration-counter binding for `Term::Recurse`.**
Foundation defines a second foundation-fixed `RECURSE_IDX_NAME_INDEX`
(e.g., `u32::MAX - 3`, paralleling the existing
`RECURSE_PLACEHOLDER_NAME_INDEX = u32::MAX - 1` and
`UNFOLD_PLACEHOLDER_NAME_INDEX = u32::MAX - 2`). The `Term::Recurse`
data structure does not change; only the fold-rule’s scope-extension
extends. ADR-029’s per-variant fold-rule for `Term::Recurse` is updated
to: evaluate `measure` (recursive fold); if the measure equals zero,
evaluate `base` (recursive fold) and emit; otherwise, evaluate `step`
(recursive fold) in extended scope where (a)
`RECURSE_PLACEHOLDER_NAME_INDEX` binds to the result of evaluating the
same `Term::Recurse` with `measure` decremented by 1, AND (b)
`RECURSE_IDX_NAME_INDEX` binds to a `TermValue` carrying the current
measure value (the iteration counter at this descent). The fold
terminates when the measure reaches zero; well-foundedness is
structurally guaranteed by the descent measure’s monotonic decrease.

ADR-022 D3 G7’s grammar form extends to admit a two-parameter closure
shape:
`recurse(<measure_expr>, <base_expr>, |<self_ident>, <idx_ident>| <step_expr>)`.
The single-parameter form (existing) remains valid — `<idx_ident>` is
optional. The SDK proc-macro lowers `<idx_ident>` references inside the
step body directly to
`Term::Variable { name_index: RECURSE_IDX_NAME_INDEX }` — the
foundation-fixed name index is the canonical lowering target. The
closure parameter `<idx_ident>` is a Rust source-level identifier the
application author chooses (paralleling `<self_ident>` for the
recursive-call placeholder); the macro treats it as an alias for the
foundation-fixed name during the step body’s lowering. Foundation’s
catamorphism resolves
`Term::Variable { name_index: RECURSE_IDX_NAME_INDEX }` references
within the enclosing `Term::Recurse`'s step subtree to the current
iteration counter per the variant’s fold-rule.

**Mechanism 2: `Term::FirstAdmit` variant.** The `Term` enum extends
from eleven variants (after ADR-033’s `ProjectField`) to twelve with
`Term::FirstAdmit`:

``` rust
pub enum Term {
    // ... existing 11 variants per ADR-029 + ADR-030 + ADR-033
    FirstAdmit {
        domain_size_index: u32,    // Term arena index of the domain cardinality (typically Term::Literal { value: <Domain>::CYCLE_SIZE })
        predicate_index: u32,      // Term arena index of the predicate body (closure body whose result indicates admission)
    },
}
```

**Result-value convention**. `Term::FirstAdmit`'s evaluation result is a
foundation-defined coproduct value at TermValue level: a single
discriminator byte (0x00 for "not found", 0x01 for "found") followed by
the candidate `idx` packed at `<Domain>`'s WittLevel byte width. The
discriminator encodes the architectural answer to "did any `idx` admit?"
without conflating with any in-range `idx` value (the discriminator-byte
sentinel is structurally distinct from the `idx` payload). Models that
consume the result destructure through the existing `Term::Match` per
ADR-022 D3 G6 (the typed-iso surface admits coproduct destructuring
through G6’s pattern-match form). The architectural commitment is that
`Term::FirstAdmit`'s output shape is the coproduct shape
`partition_coproduct!(NotFound, Found(<Domain>))` per ADR-026 G18 —
foundation emits the coproduct-shape declaration alongside the variant’s
fold-rule.

**Per-variant fold-rule (extending ADR-029)**:

    Term::FirstAdmit { domain_size_index, predicate_index } —
      evaluate domain_size_index (recursive fold) producing a TermValue
      carrying a non-negative integer N at WittLevel sufficient to
      represent N (per ADR-022 D3 G1's u64-width commitment: the smallest
      WittLevel that fits N). For idx in 0..N (ascending from 0,
      sequentially): evaluate predicate_index (recursive fold) in extended
      scope where FIRST_ADMIT_IDX_NAME_INDEX (a foundation-fixed name
      index per ADR-034) binds to a TermValue carrying idx at the same
      WittLevel as N's; if the result is non-zero (interpreted via
      foundation's zero/non-zero convention per ADR-029's existing
      primitive-comparison fold-rule for Le/Lt/Ge/Gt: any TermValue
      whose byte sequence is not all-zero is "true"), emit a TermValue
      carrying the coproduct value `(0x01, idx_bytes)` (the "found"
      discriminator followed by idx packed at the domain's WittLevel
      byte width) and terminate the iteration. If no idx admits across
      the full range [0, N), emit a TermValue carrying the coproduct
      value `(0x00, padding)` (the "not-found" discriminator followed
      by idx-width zero bytes; the padding bytes have no semantic
      meaning, structural padding only).

The fold-rule is structurally short-circuiting: the catamorphism stops
iterating at the first `idx` for which the predicate admits.
Well-foundedness is structurally guaranteed by the bounded domain (`N`
evaluations maximum).

ADR-026 G16’s grammar form admits a single-parameter closure:
`first_admit(<domain_type>, |<idx_ident>| <predicate_body>)`. The SDK
proc-macro lowers `<idx_ident>` references inside `<predicate_body>`
directly to `Term::Variable { name_index: FIRST_ADMIT_IDX_NAME_INDEX }`
— the foundation-fixed name index is the SDK’s canonical lowering target
for this binding, not a fresh per-invocation index. The closure
parameter `<idx_ident>` is a Rust source-level identifier the
application author chooses (a name that reads naturally for the
search-domain semantic — `candidate`, `key`, `index`, etc.); the macro
treats it as an alias for the foundation-fixed name during the predicate
body’s lowering. Foundation’s catamorphism resolves
`Term::Variable { name_index: FIRST_ADMIT_IDX_NAME_INDEX }` references
within the enclosing `Term::FirstAdmit`'s predicate subtree to the
candidate `idx` per the variant’s fold-rule. Per the **Name-index
reservation** paragraph above, applications cannot emit Variables with
`FIRST_ADMIT_IDX_NAME_INDEX` outside of macro-recognized `first_admit`
forms — the closure-body grammar’s fresh-index assignment per ADR-022 D3
G10 starts from 1 and never approaches the foundation-reserved high
range.

ADR-026 G16’s structural-declaration commitment changes: the lowering
target shifts from `Term::Recurse` to `Term::FirstAdmit`. The macro
emits
`Term::FirstAdmit { domain_size_index: <Term::Literal carrying <Domain>::CYCLE_SIZE per ADR-032, at the smallest WittLevel that fits the cardinality per the wiki’s existing G1 commitment to literals parseable as u64>, predicate_index: <predicate body’s Term arena index> }`.
The implementation-runtime override per the three-way responsibility
split remains available for **strategy** (sequential vs parallel coset
traversal, cancellation policy on first admission, cost-budget
enforcement); it is no longer load-bearing for structural correctness.

**Cross-axis composition**. Models that use `first_admit` over a domain
whose `predicate_index` body invokes axis-trait methods (e.g., a
content-addressing search predicate that calls `HashAxis::sha256` per
ADR-031’s prism-crypto sub-crate) compose cleanly: the catamorphism’s
per-variant fold-rules cover `Term::AxisInvocation` per ADR-029 +
ADR-030, and `Term::FirstAdmit`'s fold-rule evaluates `predicate_index`
recursively, so axis-trait calls inside the predicate body resolve
through the AxisTuple dispatch surface as they would in any other
predicate position. The `domain_size_index` is bounded by ADR-032’s
per-shape-kind CYCLE_SIZE derivation table (Witt-level / product /
coproduct / output_shape! / identity) — the existing derivation paths
cover every shape the typed-iso surface admits as a search domain.

**TermValue capacity for FirstAdmit**. The carrier value’s byte length
is one byte (the discriminator) plus `<Domain>`'s WittLevel byte width
(the `idx` payload, packed at the domain’s level). For a
`WittLevel::W32` search domain, the result is 5 bytes: 1 discriminator
byte + 4 idx bytes. The value is bounded by the substrate’s existing
TermValue ceiling (4096 bytes per ADR-028’s reconciliation); no new
ceiling required.

**Closure check at `prism_model!` / `verb!` invocation**.
`Term::FirstAdmit` is emitted only by the macro’s recognition of ADR-026
G16’s `first_admit(<domain>, |<idx>| <pred>)` form. The macro verifies:
(a) `<domain>` resolves to a `ConstrainedTypeShape` impl with
`CYCLE_SIZE > 0` per ADR-032; (b) `<idx>` is a fresh identifier (not
shadowing an existing binding); (c) `<pred>` evaluates to a TermValue
whose byte sequence the catamorphism interprets via the standard
zero/non-zero convention (any all-zero byte sequence is "false"; any
other byte sequence is "true") — paralleling ADR-029’s existing
fold-rule for byte-level comparison primitives (Le/Lt/Ge/Gt) which emit
at the operand’s WittLevel and are interpreted by the same convention;
the predicate body composing comparison primitives, axis-trait method
calls, or other Term forms is admissible without WittLevel restriction.

**Consequences**: Foundation’s catamorphism evaluates `first_admit`
end-to-end with structural short-circuit; the implementation-runtime
override per ADR-026 G16’s three-way split becomes optional for strategy
rather than load-bearing for structural correctness. Layer-3
implementations whose previous bounded-search runtime helpers
(sequential or parallel candidate-iteration loops outside the typed-iso
surface) carried the search semantics can retire those helpers — a verb
body of the shape
`first_admit(WittLevel::W32, |candidate| { hash(concat(input.left, candidate)) ⇐ input.threshold })`
over
`Input = partition_product!(MyInputShape, left: LeftShape, threshold: ThresholdShape)`
flows through `pipeline::run_route`'s catamorphism, with foundation
iterating `candidate` ascending across the half-open range `[0, 2^32)`
and short-circuiting at the first admitting candidate. ADR-026 G16’s
three-way responsibility split’s implementation-runtime override remains
available for strategy (parallel coset traversal, cancellation policy,
cost-budget enforcement) but the typed-iso surface carries the
structural commitment.

Foundation’s catamorphism evaluates `fold_n` end-to-end for both
unrolled and `Term::Recurse`-lowered cases: the iteration-counter
binding extension to `Term::Recurse` lets the step body reference `idx`
for counts above `<B as HostBounds>::FOLD_UNROLL_THRESHOLD` per ADR-037.
Models declaring `fold_n` with parametric counts
(substitution-axis-derived associated constants) flow through the
catamorphism without unroll-vs-Recurse semantic divergence.

The Term enum extends from eleven variants to twelve. ADR-013’s
substrate-amendment-via-foundation rule (TR-08) covers the variant
addition. Foundation extends the enum, the wire format (per the trace
replay format) bumps the format-version constant, the catamorphism’s
per-variant fold-rules extend with the new variant.

**Rejected alternative 1**: Extend `Term::Recurse` to admit a
short-circuit predicate, generalizing it to "primitive recursion with
optional early termination" (one variant covering both `fold_n` and
`first_admit`). Rejected — conflates two semantically-distinct
operations into one Term variant. The fold-rule branches on whether the
short-circuit predicate is present, complicating per-variant reasoning.
Each Term variant should have one clear semantic; primitive recursion
(fold) and bounded search (find) are categorically distinct
(catamorphism vs partial function).

**Rejected alternative 2**: Keep `first_admit`'s lowering as
`Term::Recurse` and rely on the implementation-runtime override per
ADR-026 G16 indefinitely. Rejected — the typed-iso surface cannot carry
the inference end-to-end; foundation’s catamorphism iterates 2^32 times
unconditionally for `WittLevel::W32` (many hours of wall-clock per
call). The implementation-runtime override is sanctioned for strategy
selection, not for structural correctness gaps that make foundation’s
catamorphism infeasible. Layer-3 implementations' bounded-search runtime
helpers cannot retire under this alternative.

**Rejected alternative 3**: Add `Term::FoldIter` as a separate variant
for `fold_n` (with iteration-counter binding) AND `Term::FirstAdmit` for
search (with iteration-counter binding plus short-circuit), so
`Term::Recurse` stays single-purpose for raw primitive recursion.
Rejected — adds two variants to the Term enum where one variant addition
(`FirstAdmit`) plus a fold-rule extension (`Term::Recurse`'s scope)
suffices. The iteration-counter binding is a small generalization of
`Term::Recurse`'s existing scope-extension mechanism (the
dependent-types primitive-recursion eliminator binds both predecessor’s
result AND iteration counter — the canonical mathematical shape); making
it implicit via foundation-fixed name indices keeps `Term::Recurse`'s
data structure stable.

**Rejected alternative 4**: Replace `Term::Recurse` entirely with
`Term::FirstAdmit` and have `fold_n` lower through `Term::FirstAdmit`
with a predicate that always returns false (so search iterates the full
domain) plus an accumulator threaded through the predicate’s scope.
Rejected — semantically incorrect: `Term::FirstAdmit` returns a
coproduct value `(discriminator, idx)` per ADR-034’s result-value
convention; `fold_n` returns the accumulator after `n` iterations at the
accumulator’s declared shape. The result shapes differ structurally;
conflating them via predicate-tricks breaks the catamorphism’s
uniqueness property and conflicts with ADR-019’s initial-algebra
commitment.

**Rejected alternative 5**: Carry the iteration counter through an
explicit `Term::Application` with a `PrimitiveOp::IterIndex`
discriminant that the catamorphism interprets as "current iteration
counter at the enclosing Recurse/FirstAdmit." Rejected — `PrimitiveOp`
is the substrate’s first-order operation vocabulary; `IterIndex` is a
binding-resolution mechanism, not a primitive operation. Smuggling a
binding through `PrimitiveOp` violates the architectural separation
between Term variants (which carry binding semantics) and PrimitiveOp
discriminants (which carry first-order operations).

## ADR-035 — Canonical ψ-pipeline + ψ-chain Term variants + ψ-residuals discipline on verb body composition

**Status**: Accepted.

**Context**: The framework’s `op:InferenceOperation` is `ι = P ∘ Π ∘ G`
— the ψ-pipeline composed (per `spec/src/namespaces/op.rs`). The
ψ-pipeline (ψ_1..ψ_6) is the resolution arm: Ring → Constraints → Sites
→ Partition → Refinement, delivering a partition of the ring per
resolved type per the ontology’s `op:Pipeline` verification domain. The
ψ-chain (ψ_1..ψ_9, per `spec/src/namespaces/op.rs` and
`spec/src/namespaces/homology.rs`) is the structural-witness arm: nine
ontology-defined identity maps composing into a structural-correctness
pipeline that witnesses the partition’s homology-class identities. Both
arms compose `op:InferenceOperation`.

The closure-body grammar’s twelve combinatorial Term variants (Literal,
Variable, Application, Lift, Project, Match, Recurse, Unfold, Try,
AxisInvocation, ProjectField, FirstAdmit) admit the ψ-pipeline’s
resolution mechanics — combinatorial operations on byte-level operands
evaluate Term arenas to byte values. None of them is a ψ-map. The
closure-body grammar admits no syntactic form lowering to "construct the
constraint nerve," "perform Postnikov truncation," "extract homotopy
groups," "compute k-invariants," or any other ψ-pipeline operation. Verb
bodies cannot witness the structural-correctness arm of
`op:InferenceOperation` through prism vocabulary.

The framework’s verifiability commitment per ADR-001 + ADR-019 —
canonical computational equivalences as homology classes; uniqueness of
catamorphism evaluation; pipeline as a valuation map from Term arenas to
homology-class-witnessed values — requires the ψ-chain to be reachable
from verb bodies. Without ψ-Term variants, verb authors must encode
admission as a runtime predicate that `Term::FirstAdmit` enumerates over
a value domain, recovering the structural-witness relationship by
brute-force search rather than by structural witness. The closure-body
grammar’s structural-correctness shape (admission IS a property of the
value’s structural homology) is unstated in prism vocabulary.

**Conceptual model.** The compiled binary IS the canonical circuit. The
data representation is minimal — the substrate is coordinates (the ring
`R_n` per ADR-001; typed sites per `op:ConstrainedType`); the client
(the prism model) decomposes complexity through its hierarchical
modeling. The client is conceptually larger than the data representation
it operates on. A complete model fuses into a single reference: one
verb-body term-arena evaluation producing one label that classifies an
equivalence class of values sharing the same canonical structural
witness. That single operation manages infinite complexity — a
constant-width label naming an equivalence class whose cardinality is
bounded only by the value space the substrate admits.

**Decision**: The architecture commits three coupled amendments:

**(1) Nine ψ-chain Term variants.** The substrate’s `Term` enum extends
with nine new variants — one per ontology-defined ψ-map (ψ_1..ψ_9). The
Term enum extends from twelve variants (after ADR-034’s `FirstAdmit`) to
twenty-one. ψ-Term variants are uniform with combinatorial Term variants
— the catamorphism’s per-variant fold-rule pattern is the same; eight of
the nine consult the model declaration’s `R: ResolverTuple` per ADR-036
(Nerve, ChainComplex, HomologyGroups, CochainComplex, CohomologyGroups,
PostnikovTower, HomotopyGroups, KInvariants); one (Betti) is
resolver-free pure computation on already-resolved homology groups.

**(2) Canonical ψ-pipeline composition: the k-invariants branch.** The
architecture commits the **k-invariants branch** ψ_1 → ψ_7 → ψ_8 → ψ_9
as the canonical composition for the framework’s verifiability
commitment. The k-invariants κ_k are the universal classifying
invariants of the Postnikov tower per `homology:KInvariant`; they
classify Postnikov-tower extensions and thereby the homotopy type up to
weak equivalence — the maximum-discriminating structural invariant in
the ψ-chain. Two values are computationally equivalent per ADR-001 +
ADR-019 iff their k-invariants match.

Narrower invariants — ψ_4 BettiNumbers (rank only), ψ_3 HomologyGroups
(abelian-group structure), ψ_6 CohomologyGroups (UCT-equivalent to
homology), ψ_8 HomotopyGroups alone (non-abelian without classification
of extensions) — are strictly weaker. The canonical compiled form
produces the maximum-discriminating witness with the minimum number of
resolver-bound stages (four: ψ_1, ψ_7, ψ_8, ψ_9). All nine ψ-Term
variants remain in the substrate for narrower compositions; applications
whose admission relations are naturally expressible at narrower
invariants compose with the corresponding ψ-Term variants. Foundation’s
catamorphism is optimized against the canonical composition; the wire
format is calibrated against the κ-label width; the conformance corpus
enumerates verb-body shapes whose canonical composition is the
k-invariants branch.

Why the k-invariants branch is the optimal compiled form. The
κ-invariants compress the full Postnikov-tower classification into a
constant-width label — one operation managing the equivalence-class
assignment of values sharing the same homotopy type. The compiled
binary’s verifiability commitment is the strongest discriminating
witness; producing a weaker invariant from the same verb body wastes the
compilation budget on an extraction that does not carry the canonical
equivalence information. The architectural separation is preserved by
retaining all nine ψ-Term variants in the substrate (narrower
applications compose with them); the architectural commitment is that
the **canonical** composition — the one the verifiability commitment is
calibrated against — is ψ_1 → ψ_7 → ψ_8 → ψ_9.

**(3) ψ-residuals discipline on verb body composition.** The verb body’s
term composition is **pure-prism** — it composes ψ-Term variants and
combinatorial Term variants over the input’s structural decomposition.
The following Term forms are **ψ-residuals** — the vocabulary of
ψ-enumeration where admission is decomposed into a runtime predicate
over a value-bytes domain — and do not appear in verb-body term
composition:

- `Term::FirstAdmit` per ADR-034 — ψ-enumeration over a counter domain.

- `Term::AxisInvocation` per ADR-030 — axis-trait-method dispatch from
  verb-body terms (the canonical hash axis is consumed by resolvers, not
  by verb-body composition; `Term::AxisInvocation` belongs in resolver
  bodies as part of their internal computation, not in the verb body’s
  structural composition).

- `Term::Application { operator: PrimitiveOp::Le | PrimitiveOp::Lt | PrimitiveOp::Ge | PrimitiveOp::Gt, .. }`
  — byte-comparison residuals of search-based admission predicates.

- `Term::Application { operator: PrimitiveOp::Concat, .. }` —
  byte-concatenation residuals of byte-shape-aware admission.

The canonical compiled form is structural: admission is a property of
the value’s k-invariant signature, not a search predicate over byte
values. The verb body composes ψ-Term variants and the ψ-residual-free
combinatorial Term variants: `Term::Literal`, `Term::Variable`,
`Term::Application` with arithmetic-and-bitwise PrimitiveOps from the
wiki’s canonical catalog excluding the ψ-residual ops — i.e.,
`Add`/`Sub`/`Mul`/`Xor`/`And`/`Or`/`Neg`/`Bnot`/`Succ`/`Pred` per
ADR-029 + ADR-022 D3 G3a (the ψ-residual ops
`Le`/`Lt`/`Ge`/`Gt`/`Concat` are excluded), `Term::Match`,
`Term::Recurse`, `Term::Unfold`, `Term::Try`, `Term::Lift`,
`Term::Project`, `Term::ProjectField`. The ψ-residuals discipline is
enforced at proc-macro expansion: the SDK’s `verb!` and `prism_model!`
macros walk the closure body’s term arena and reject ψ-residual
emissions with a closure-violation error citing the ψ-residual category
and the verb’s name.

**The nine ψ-chain Term variants** (paralleling ψ_1..ψ_9 per
`spec/src/namespaces/op.rs` and `spec/src/namespaces/homology.rs`):

``` rust
pub enum Term {
    // ... existing 12 variants per ADR-029 + ADR-030 + ADR-033 + ADR-034

    /// ψ_1: Constraints → SimplicialComplex (nerve construction).
    /// Maps the per-value byte sequence to its nerve simplicial complex
    /// per ψ_1's identity `N(constraints) → SimplicialComplex`. The
    /// NerveResolver receives the per-value bytes and constructs the
    /// per-value constraint nerve; the resolver's resolve method encodes
    /// the application's "what constraints does this value induce?"
    /// semantics — for example, an admission-by-homology application's
    /// NerveResolver receives the value bytes and produces a constraint
    /// nerve whose β-structure encodes the application's admission
    /// criterion (e.g., a relational predicate over the bytes) as
    /// constraint-nerve topology.
    /// Lowers from `nerve(<value_expr>)` closure-body form (G21).
    /// Resolver-bound: consults the ResolverTuple's NerveResolver per ADR-036.
    Nerve {
        value_index: u32,
    },

    /// ψ_2: SimplicialComplex → ChainComplex (chain functor).
    /// Lowers from `chain_complex(<simplicial_expr>)` (G22).
    /// Resolver-bound: ChainComplexResolver per ADR-036.
    ChainComplex {
        simplicial_index: u32,
    },

    /// ψ_3: ChainComplex → HomologyGroups (homology functor): H_k(C) = ker(∂_k) / im(∂_{k+1}).
    /// Lowers from `homology_groups(<chain_expr>)` (G23).
    /// Resolver-bound: HomologyGroupResolver per ADR-036.
    HomologyGroups {
        chain_index: u32,
    },

    /// ψ_4: HomologyGroups → BettiNumbers (extraction functor): β_k(K).
    /// Pure computation on resolved homology groups; no resolver consultation.
    /// Lowers from `betti(<homology_expr>)` (G24).
    Betti {
        homology_index: u32,
    },

    /// ψ_5: ChainComplex → CochainComplex (dualization functor): C^k = Hom(C_k, R).
    /// Lowers from `cochain_complex(<chain_expr>)` (G25).
    /// Resolver-bound: CochainComplexResolver per ADR-036.
    CochainComplex {
        chain_index: u32,
    },

    /// ψ_6: CochainComplex → CohomologyGroups (cohomology functor): H^k(C) = ker(δ^k) / im(δ^{k-1}).
    /// Lowers from `cohomology_groups(<cochain_expr>)` (G26).
    /// Resolver-bound: CohomologyGroupResolver per ADR-036.
    CohomologyGroups {
        cochain_index: u32,
    },

    /// ψ_7: SimplicialComplex → PostnikovTower (Kan-completion + Postnikov truncation):
    /// π_{≤k} for k = 0..dim(N(C)). The PostnikovResolver performs the Kan-completion
    /// (per the homology namespace's KanComplex / HornFiller surface) as part of its
    /// resolve semantics; the application provides a SimplicialComplex receiver
    /// (typically a `Term::Nerve` emission), not a KanComplex. The ontology's ψ_7
    /// identity (KanComplex → PostnikovTower) is preserved at the resolver-internal
    /// level; the closure-body grammar surfaces the input/output of the composition
    /// (SimplicialComplex → PostnikovTower) so verb authors do not need to construct
    /// KanComplex values explicitly.
    /// Lowers from `postnikov_tower(<simplicial_expr>)` (G27).
    /// Resolver-bound: PostnikovResolver per ADR-036.
    PostnikovTower {
        simplicial_index: u32,
    },

    /// ψ_8: PostnikovTower → HomotopyGroups (homotopy extraction): π_k from each truncation stage.
    /// Lowers from `homotopy_groups(<postnikov_expr>)` (G28).
    /// Resolver-bound: HomotopyGroupResolver per ADR-036.
    HomotopyGroups {
        postnikov_index: u32,
    },

    /// ψ_9: HomotopyGroups → KInvariants (k-invariant computation): κ_k classifying the Postnikov tower.
    /// Lowers from `k_invariants(<homotopy_expr>)` (G29).
    /// Resolver-bound: KInvariantResolver per ADR-036.
    KInvariants {
        homotopy_index: u32,
    },
}
```

**Per-variant fold-rules (extending ADR-029)**. Each ψ-Term variant’s
fold-rule follows the established per-variant pattern: evaluate operands
recursively, perform the variant’s content operation (foundation API
delegation, ResolverTuple consultation, or pure computation), emit a
TermValue carrying the result. The eight resolver-bound variants (Nerve,
ChainComplex, HomologyGroups, CochainComplex, CohomologyGroups,
PostnikovTower, HomotopyGroups, KInvariants) consult the model
declaration’s `R: ResolverTuple` per ADR-036 to retrieve the
application-provided resolver instance for the corresponding ontology
category; the catamorphism’s evaluation environment carries the
ResolverTuple alongside the AxisTuple. Resolver consultation is
parameterized by the model’s H-axis per ADR-022 D5: each resolver trait
is `Resolver<H>` (e.g., `NerveResolver<H>`, `ChainComplexResolver<H>`);
the catamorphism’s evaluation environment threads the H-axis alongside
the ResolverTuple, and the resolver-bound fold-rules invoke the
resolver’s `resolve` method on the ResolverTuple’s accessor for the
appropriate category. The one resolver-free variant (Betti) is pure
computation on already-resolved homology groups; no resolver
consultation, no H-axis threading needed for its fold-rule.

The fold-rule details for the nine variants are normatively specified in
ADR-029’s per-variant fold-rule list (extended by Block B per this ADR).

**Composition along the ψ-chain**. The catamorphism evaluates ψ-Term
arenas through normal recursive fold; nested emissions compose along the
chain. The canonical k-invariants branch lowers from the closure-body
form `k_invariants(homotopy_groups(postnikov_tower(nerve(input))))` to a
Term arena where `Term::KInvariants` references `Term::HomotopyGroups`
references `Term::PostnikovTower` references `Term::Nerve` references
the per-value input — the catamorphism evaluates inside-out per the
standard recursive fold pattern, with each ψ-Term variant’s fold-rule
consuming its inner emission’s byte serialization. The chain composes
uniformly with the ψ-residual-free combinatorial Term variants (ψ-Term
arenas can include `Term::Match`, `Term::Application` with
arithmetic-and-bitwise PrimitiveOps, `Term::ProjectField` over the byte
serializations as the application’s structural logic requires).

**Closure-body grammar forms G21..G29**. ADR-022 D3’s grammar extends
from G1..G20 to G1..G29 with nine new forms recognizing the ψ-Term
variants:

- **G21 — `nerve`**. Rust syntax: `nerve(<value_expr>)` where
  `<value_expr>` evaluates to a per-value byte sequence (typically
  `input` for a route input, or a `Term::ProjectField` emission
  extracting a specific field, or any other byte-shaped expression).
  Emitted: `Term::Nerve { value_index }`. The macro verifies
  `<value_expr>` resolves to a byte-shaped receiver (resolution-time
  check; non-byte-shaped receivers fail with closure-violation error).
  The NerveResolver consumes the per-value bytes and produces a
  constraint nerve whose β-structure encodes the application’s "what
  constraints does this value induce?" semantics — the constraint nerve
  is per-value (varies with the value’s bytes through the resolver), not
  value-independent. `nerve` is a reserved macro-vocabulary identifier.

- **G22 — `chain_complex`**. Rust syntax:
  `chain_complex(<simplicial_expr>)`. Emitted: `Term::ChainComplex`.
  Receiver-shape check: `<simplicial_expr>` must resolve to a
  simplicial-complex-shaped expression (typically a `nerve(…​)`
  invocation). `chain_complex` is a reserved macro-vocabulary
  identifier.

- **G23 — `homology_groups`**. Rust syntax:
  `homology_groups(<chain_expr>)`. Emitted: `Term::HomologyGroups`.
  Receiver-shape check: chain-complex-shaped. `homology_groups` is a
  reserved macro-vocabulary identifier.

- **G24 — `betti`**. Rust syntax: `betti(<homology_expr>)`. Emitted:
  `Term::Betti`. Receiver-shape check: homology-groups-shaped. The
  result is a `[u32; <B as HostBounds>::BETTI_DIMENSION_MAX]` byte
  sequence per ADR-037; subsequent `Term::ProjectField` emissions
  extract individual β-numbers via `byte_offset = 4 * k`,
  `byte_length = 4` for `k` in
  `[0, <B as HostBounds>::BETTI_DIMENSION_MAX)`. `betti` is a reserved
  macro-vocabulary identifier.

- **G25 — `cochain_complex`**. Rust syntax:
  `cochain_complex(<chain_expr>)`. Emitted: `Term::CochainComplex`.
  Receiver-shape check: chain-complex-shaped. `cochain_complex` is a
  reserved macro-vocabulary identifier.

- **G26 — `cohomology_groups`**. Rust syntax:
  `cohomology_groups(<cochain_expr>)`. Emitted:
  `Term::CohomologyGroups`. Receiver-shape check:
  cochain-complex-shaped. `cohomology_groups` is a reserved
  macro-vocabulary identifier.

- **G27 — `postnikov_tower`**. Rust syntax:
  `postnikov_tower(<simplicial_expr>)`. Emitted:
  `Term::PostnikovTower { simplicial_index }`. Receiver-shape check:
  simplicial-complex-shaped (typically a `Term::Nerve` emission). The
  PostnikovResolver performs Kan-completion (per the homology
  namespace’s `KanComplex` / `HornFiller` surface) as part of its
  `resolve` semantics, then computes the truncation tower per ψ_7’s
  identity; verb authors do not need to construct KanComplex values
  explicitly. `postnikov_tower` is a reserved macro-vocabulary
  identifier.

- **G28 — `homotopy_groups`**. Rust syntax:
  `homotopy_groups(<postnikov_expr>)`. Emitted: `Term::HomotopyGroups`.
  Receiver-shape check: Postnikov-tower-shaped. `homotopy_groups` is a
  reserved macro-vocabulary identifier.

- **G29 — `k_invariants`**. Rust syntax:
  `k_invariants(<homotopy_expr>)`. Emitted: `Term::KInvariants`.
  Receiver-shape check: homotopy-groups-shaped. `k_invariants` is a
  reserved macro-vocabulary identifier.

**Closure-body grammar’s identifier-resolution order extension**.
ADR-026 G12 disambiguation, TR-12, and ADR-030’s **Closure check at
`prism_model!` invocation** paragraph all enumerate the same five-step
identifier-resolution order. ADR-035 extends step (1)'s reserved
macro-vocabulary identifier set with nine new identifiers: `nerve`,
`chain_complex`, `homology_groups`, `betti`, `cochain_complex`,
`cohomology_groups`, `postnikov_tower`, `homotopy_groups`,
`k_invariants`. The full reserved-identifier set after ADR-035 is twenty
identifiers — the eleven existing (`parallel`, `fold_n`, `tree_fold`,
`first_admit`, `partition_product`, `partition_coproduct`, `hash`,
`recurse`, `unfold`, `lift`, `project`) plus the nine ψ-chain
identifiers above.

**Closure check at `verb!` / `prism_model!` invocation**. Each ψ-Term
variant is emitted only by the macro’s recognition of its corresponding
closure-body grammar form (G21..G29). The macro verifies, per the
per-variant grammar form’s resolution rules:

- Receiver-shape compatibility per the variant’s domain (G21 takes a
  byte-shaped per-value sequence; G22 takes simplicial-complex; G23/G25
  take chain-complex; G24 takes homology-groups; G26 takes
  cochain-complex; G27 takes simplicial-complex; G28 takes
  Postnikov-tower; G29 takes homotopy-groups). Resolution-time checks
  against the receiver expression’s statically-inferable shape;
  mismatches fail with closure-violation error.

- ψ-residuals discipline: the verb body’s term arena is walked at
  proc-macro expansion; any `Term::FirstAdmit`, `Term::AxisInvocation`,
  or `Term::Application` with `PrimitiveOp::Le`/`Lt`/`Ge`/`Gt`/`Concat`
  emissions fail with a closure-violation error citing the ψ-residual
  category and the verb’s name. The canonical hash axis is consumed by
  resolvers (ResolverTuple per ADR-036), not by verb-body terms.

- ResolverTuple presence per ADR-036: the enclosing `prism_model!`
  declaration’s `R: ResolverTuple` parameter satisfies the marker-trait
  bounds for each resolver-bound ψ-Term variant the verb body emits.
  `Term::Betti` is resolver-free and emits without ResolverTuple
  validation.

- Foundation capacity caps per the underlying homology surface:
  `Term::Betti` outputs are bounded by the substrate’s BettiNumbers byte
  serialization cap; resolver-bound ψ-Term outputs are bounded by the
  substrate’s per-category capacity table per the homology bridge’s
  Handle/Record/Resolved triplet pattern. Outputs exceeding the
  substrate’s TermValue ceiling (per ADR-028’s reconciliation) propagate
  `CAPACITY_EXCEEDED` shape-violations through `Term::Try`.

**Cross-axis composition**. ψ-Term emissions compose with the
ψ-residual-free combinatorial-Term emissions in the same Term arena
under one uniform fold pattern. ψ-Term emissions can be operands of
combinatorial-Term variants (e.g., `Term::ProjectField` extracting a
byte slice from a `Term::KInvariants` emission;
`Term::Application { operator: PrimitiveOp::Eq }` comparing two
`Term::KInvariants` emissions for k-invariant equality);
combinatorial-Term emissions can be operands of ψ-Term variants (the
per-value input to `Term::Nerve` is typically a `Term::Variable`
emission or a `Term::ProjectField` emission extracting a structural
component from the route input).

**Substrate-amendment-via-foundation rule**. ADR-013/TR-08 covers the
nine new variants and the ψ-residuals discipline. Foundation extends the
`Term` enum with the nine ψ-Term variants, the catamorphism’s
per-variant fold-rules cover them per the above semantics, the wire
format bumps the format-version constant for the substrate amendment,
the SDK’s `verb!` and `prism_model!` macros enforce the ψ-residuals
discipline at proc-macro expansion. Foundation also extends
`pipeline::run_route`'s evaluation environment with the ResolverTuple
per ADR-036 (the architectural co-commitment); this ADR depends on
ADR-036’s mechanism for the resolver-bound variants' fold-rules.

**Consequences**: Verb bodies express the framework’s full ψ-chain — the
structural-witness arm of `op:InferenceOperation` — directly through
prism vocabulary. The framework’s verifiability commitment per ADR-001 +
ADR-019 is realized at the closure-body grammar layer: the Term arena’s
evaluation produces homology-class-witnessed values; canonical
computational equivalences flow through the typed-iso surface; the
catamorphism evaluates the ψ-chain alongside the ψ-pipeline through one
uniform fold pattern.

The canonical compiled form is the k-invariants branch ψ_1 → ψ_7 → ψ_8 →
ψ_9 — four resolver-bound stages producing a constant-width κ-label that
classifies the value’s homotopy type up to weak equivalence. A complete
model fuses into a single reference: one verb-body term-arena evaluation
producing one label that classifies an equivalence class of values
sharing the same canonical structural witness. The data representation
is minimal (input bytes + κ-label); the client (the prism model with its
typed feature hierarchy, ψ-chain composition, resolvers, substrate) is
conceptually larger than the data it operates on.

The ψ-residuals discipline ensures the compiled binary is purely
structural — admission is a property of the value’s k-invariant
signature, not a search predicate. The brute-force `Term::FirstAdmit`
enumeration retires from verb bodies; `Term::FirstAdmit` remains in the
substrate for non-verb-body contexts (e.g., conformance-corpus
generators, foundation-internal trace replay) but is not part of the
verb-body term composition vocabulary.

ADR-039 commits the inhabitance verdict realization mapping for the
canonical k-invariants branch. For typed feature hierarchies whose
admission relations are inhabitance questions: a successful
`Grounded<Output>` IS a `cert:InhabitanceCertificate` envelope, carrying
the κ-label (the `Term::KInvariants` emission at ψ_9) as
homotopy-classification structural witness, a concrete `cert:witness`
ValueTuple derivable from `Term::Nerve`'s 0-simplices at ψ_1, and
`cert:searchTrace` realized as `Grounded::derivation().replay()`; an
`Err(PipelineFailure)` realizes a
`cert:InhabitanceImpossibilityCertificate` envelope, carrying
`proof:InhabitanceImpossibilityWitness` as proof payload with
`proof:contradictionProof` as the canonical-form encoding of the failure
trace. The κ-label and `cert:witness` are different witness
granularities (homotopy classification vs. concrete ValueTuple); the
canonical k-invariants branch produces both, at the ψ_9 and ψ_1 stages
respectively. The canonical k-invariants branch is therefore the
framework’s verdict-production mechanism for inhabitance questions, with
no separate substrate machinery required.

**Rejected alternative 1**: Generalize an existing Term variant (e.g.,
`Term::Application` with new `PrimitiveOp` discriminants like
`PrimitiveOp::NerveBetti`) to absorb the ψ-pipeline operations. Rejected
— `PrimitiveOp` is the substrate’s first-order operation vocabulary
(arithmetic / bitwise / comparison / packing on byte-shaped operands).
The ψ-pipeline operations operate on shape-typed receivers (the nerve’s
source is a constraint-set, not a byte-shaped operand) and produce
structurally-rich outputs (simplicial complexes, chain complexes,
homology groups, etc.). Smuggling them through `PrimitiveOp` violates
the architectural separation between Term variants (which carry binding
semantics and shape-typed evaluations) and PrimitiveOp discriminants
(which carry byte-shaped first-order operations).

**Rejected alternative 2**: Introduce a single `Term::PsiPipeline`
variant with a discriminator field naming the specific ψ-map. Rejected —
conflates nine semantically-distinct operations into one Term variant
with branching fold-rule. Each ψ-map has its own operand structure
(Nerve takes constraints; ChainComplex takes a simplicial complex; Betti
takes homology groups; KInvariants takes homotopy groups; etc.); a
unified variant would need a sum-type-shaped field structure, which
doesn’t fit the architecture’s per-variant fold-rule pattern (each
variant has fixed-arity operands and one fold-rule).

**Rejected alternative 3**: Express ψ-pipeline operations as axis-trait
methods (per ADR-030) — define a `HomologyAxis` trait with methods
`nerve`, `chain_complex`, etc., and have each `prism_model!` declaration
include a `HomologyAxis` in its AxisTuple. Rejected — ψ-pipeline
operations are foundation-vetted substrate machinery defined in the
ontology (`spec/src/namespaces/op.rs` +
`spec/src/namespaces/homology.rs`), not domain-specific axes. The
substitution-axis mechanism per ADR-030 is for **application-domain
extension** (axes carry domain-specific semantics like "which hash
function to use"); the ψ-pipeline IS substrate (the ontology-defined
structural-witness arm of `op:InferenceOperation`). Architecturally,
ψ-Term variants are first-class substrate constructs paralleling
combinatorial-Term variants. The ResolverTuple per ADR-036 is the
per-value content provision mechanism for ψ-pipeline operations;
resolvers are not axes (resolvers carry per-value content, axes carry
per-domain operation kernels).

**Rejected alternative 4**: Lower ψ-pipeline operations to combinations
of existing combinatorial-Term variants — encode the nerve construction
as `Term::Recurse` over the constraint-set graph traversal, the chain
complex as a `Term::Match`-tree over simplicial dimensions, etc.
Rejected — the ψ-pipeline mathematics is non-trivially complex (Smith
normal form for boundary operator rank, persistence-pair computation for
chain complexes, Kan-condition completion for simplicial complexes,
Postnikov-level k-invariant extraction); encoding in combinatorial-Term
variants would require Term arenas hundreds-to-thousands of nodes deep
per closure invocation, dominated by structural plumbing rather than
mathematical content. The architectural shape — ψ-pipeline operations as
primitive Term variants delegating to foundation’s existing surface
(with per-value content provided through the ResolverTuple per ADR-036)
— keeps the Term arena minimal and the fold-rule per variant
straightforward; the complexity lives in foundation’s existing API
rather than in unrolled Term arena structure.

**Rejected alternative 5**: Commit only a subset of the nine ψ-Term
variants. Rejected — the ontology defines all nine maps as a connected
chain; ADR-035 commits to the full chain so the architectural shape is
coherent. The canonical k-invariants branch uses four of the nine
(Nerve, PostnikovTower, HomotopyGroups, KInvariants); the other five
(ChainComplex, HomologyGroups, Betti, CochainComplex, CohomologyGroups)
serve narrower compositions. Partial coverage gates the framework’s
verifiability commitment on which ontology-defined operations a future
ADR happens to land; full coverage commits the architecture once.

**Rejected alternative 6**: Commit the homology branch (ψ_1 → ψ_2 → ψ_3
→ ψ_4 ending at Betti numbers) as the canonical composition. Rejected —
β_k extracts rank information only. Two values with the same Betti
profile but distinct homology-group structure are indistinguishable
under β-equality; two values with the same homology profile but distinct
homotopy-group structure are indistinguishable under H-equality. The
framework’s verifiability commitment per ADR-001 + ADR-019 is canonical
computational equivalences as homology classes; the strongest
discriminating witness in the ψ-chain is the k-invariants. The canonical
composition is the maximum-discriminating witness with the minimum
number of stages.

**Rejected alternative 7** (**scope refined by ADR-056**): Permit
ψ-residuals in verb-body composition. Rejected — ψ-residuals decompose
admission into a runtime predicate enumerated over a value-bytes domain,
recovering the structural-witness relationship by brute-force search
rather than by structural witness. The framework’s verifiability
commitment is canonical computational equivalences as homology classes;
the compiled binary must produce the structural witness directly, not
search for it. The ψ-residuals discipline forces the compiled binary
into the canonical form. ψ-residuals (`Term::FirstAdmit`,
`Term::AxisInvocation`, byte-comparison PrimitiveOps, byte-concat
PrimitiveOps) remain in the substrate for non-verb-body contexts
(conformance-corpus generators, foundation-internal trace replay) but
are not part of the verb-body term composition vocabulary. **Scope
refined by ADR-056**: implementer experience proved the "verb-body"
scope ambiguous across the wiki’s four verb-body categories (route
bodies, compound verb bodies, axis impl bodies, resolver bodies).
ADR-056 restricts the discipline to the **route body’s syntactic
surface** — the `prism_model!`-declared `route` function’s closure body.
Compound verbs declared via `verb!` per ADR-024 (which fold-fuse into
the route’s evaluation per ADR-054), axis impl bodies per ADR-055, and
resolver bodies per ADR-046 may all use the full substrate vocabulary
including ψ-residual constructs internally. The discipline’s purpose —
keeping admission structurally shaped at the typed-iso surface — is
preserved at the route-body layer where it matters; canonical compound
operations (SHA padding, HMAC, Merkle, tensor saturation) are now
substrate-Term-decomposable per ADR-055’s universal discipline.

**Discipline-scope boundary** (refined by ADR-056). The ψ-residuals
discipline applies to the **route body’s syntactic surface** per ADR-056
— the closure body the author writes directly in the
`prism_model!`-declared `route` function. Three categories of "verb
body" the wiki recognizes are **outside** the discipline’s scope: (1)
compound verbs declared via `verb!` per ADR-024 (their internal Term
arenas fold-fuse into the route’s evaluation per ADR-054 but are
syntactically distinct from the route’s direct emissions); (2) axis impl
bodies per ADR-055’s universal substrate-Term verb body discipline (the
`body` clause emitted by `axis!` per ADR-030 + ADR-052); (3) **resolver
bodies** per ADR-036 (arbitrary Rust function bodies implementing the
substrate’s typed-carrier structural transform; the iterative-resolution
discipline per ADR-043 specifies the resolver-internal computational
pattern). All three categories may use the full substrate vocabulary
including byte-comparison/concat PrimitiveOps and `Term::AxisInvocation`
internally. The disciplines reside at different layers without
contradiction — route-body composition is structural inference at the
typed-iso surface (ADR-035 + ADR-056); compound-verb and axis-impl-body
composition is fold-fusion-realized substrate work the catamorphism’s
evaluation transparently inlines (ADR-054 + ADR-055); resolver-body
realization is the substrate’s structural-transform mechanism the
catamorphism’s resolver-bound fold-rules dispatch to (ADR-043).

## ADR-036 — ResolverTuple substrate parameter: per-value content provision for resolver-bound substrate operations

**Status**: Accepted. **Resolver-trait surface amended by ADR-060.** The
eight ψ-stage resolver traits change from the writer-style
`fn resolve(&self, input: &[u8], out: &mut [u8]) → Result<usize, ShapeViolation>`
to returning a `TermValue` directly:
`fn resolve(&self, input: TermValue<'a, {carrier_inline_bytes::<B>()}>) → Result<TermValue<'a, {carrier_inline_bytes::<B>()}>, ShapeViolation>`.
The resolver constructs whichever carrier variant its output requires
(`Inline` / `Borrowed` / `Stream`) rather than writing into a
caller-supplied buffer and returning a byte count; the per-ψ-stage
output byte-width ceilings (\*\_OUTPUT_BYTES_MAX) are removed (carrier
widths derive from foundation `const fn`). The ResolverTuple mechanism,
the marker-trait accessors, and the per-value-content-provision
architecture are otherwise unchanged. Read this ADR’s writer-style
`resolve` signature as superseded by ADR-060.

**Context**: The ontology defines resolvers as Bridge-space constructs
(`spec/src/namespaces/resolver.rs`): "Resolvers implement the map Π :
T_n → Part(R_n), transforming a type declaration into a partition of the
ring. Resolution requests come from user-space; execution occurs in the
kernel." Foundation’s homology bridge implements the resolver pattern as
Handle/Record/Resolved triplets — the application provides a
`Resolver<H>` instance parameterized by the model’s canonical hash axis;
the resolver maps a content-addressed input byte sequence to a per-value
output byte sequence; the catamorphism consults the resolver at
evaluation time when per-value content is needed.

ADR-035 introduces nine ψ-Term variants whose fold-rules consult
resolvers at evaluation time — eight resolver-bound variants (Nerve,
ChainComplex, HomologyGroups, CochainComplex, CohomologyGroups,
PostnikovTower, HomotopyGroups, KInvariants) and one resolver-free
variant (Betti). The resolver-bound variants require the catamorphism’s
evaluation environment to carry resolver instances accessible during
fold-rule evaluation. The current evaluation environment per ADR-022
D5 + ADR-030 carries `H: HostTypes`, `B: HostBounds`,
`A: AxisTuple + Hasher` (the substrate parameters identifying the host
platform, the host capacity bounds, and the substitution-axis tuple with
the canonical hash axis bound); it has no provision for resolver
instances.

The architectural shape is established by precedent. ADR-030’s AxisTuple
mechanism committed the parallel pattern for axis-trait-method dispatch:
a tuple-of-bounded-types parameter on the model declaration; a
tuple-position determines an `axis_index` for dispatch; a
`KERNEL_<NAME>` const determines a `kernel_id` for method selection
within an axis; the catamorphism consults the AxisTuple at evaluation
time. The ResolverTuple mechanism parallels this pattern for
resolver-bound substrate operations: a tuple-of-bounded-types parameter
on the model declaration; a tuple-position determines a `resolver_index`
for dispatch; the catamorphism’s resolver-bound ψ-Term fold-rules
consult the ResolverTuple at evaluation time.

The architectural separation between AxisTuple and ResolverTuple:
AxisTuple carries **per-domain operation kernels** — axis methods are
type-associated (kernel selection via const IDs, hasher methods invoked
via `<A as Hasher>::initial()`); axis instances are conceptually
witnesses of the type-level structure with no per-instance state to
thread through value parameters. ResolverTuple carries **per-value
content provision** — resolver methods are instance-associated (the
resolver’s `resolve` method takes `&self`); resolver instances carry
application-specific configuration and per-call state, and a `&R`
reference threads through the catamorphism’s evaluation environment.

**Decision**: The architecture commits the ResolverTuple substrate
parameter as a fourth model-declaration parameter alongside
`H: HostTypes`, `B: HostBounds`, `A: AxisTuple + Hasher`. The model
declaration’s parameter shape extends from `<H, B, A>` to `<H, B, A, R>`
where `R: ResolverTuple` carries application-provided resolver instances
for the resolver-bound substrate operations. `R` defaults to
`NullResolverTuple` so model declarations that emit no resolver-bound
ψ-Term variants can omit the parameter; declarations that emit any
resolver-bound ψ-Term variant must declare the parameter explicitly (the
SDK proc-macro’s ψ-residuals walk per ADR-035 detects resolver-bound
emissions and rejects the declaration if `R` is the NullResolverTuple
default).

**The `PrismModel` trait shape**. Foundation extends the `PrismModel`
trait with the ResolverTuple parameter:

``` rust
pub trait PrismModel<H, B, A, R = NullResolverTuple>
where
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    R: ResolverTuple,
{
    type Input;
    type Output;
    type Route;

    fn forward(input: Self::Input) -> Result<Grounded<Self::Output>, PipelineFailure>;
}
```

The trait is sealed per ADR-022 D1 (SDK-seal mechanism); the
associated-type shape-typing bounds are foundation-vetted at trait
declaration (foundation chooses the specific bounds when reconciling —
the architectural commitment is that the model’s Input, Output, and
Route types are substrate-conformant per the established shape-typing
surface).

**The `ResolverTuple` trait**. Foundation declares a sealed
`ResolverTuple` trait paralleling `AxisTuple` per ADR-030:

``` rust
/// Sealed trait for tuple-of-resolvers parameters on the model declaration.
/// Applications declare ResolverTuple impls through the SDK's `resolver!` macro.
/// Sealed per ADR-022 D1.
pub trait ResolverTuple {
    /// Number of resolver positions in this tuple. Bounded by
    /// MAX_RESOLVER_TUPLE_ARITY.
    const ARITY: usize;

    /// Resolver category at each tuple position.
    const CATEGORIES: &'static [ResolverCategory];
}

pub enum ResolverCategory {
    /// ψ_1 — per-value bytes → SimplicialComplex.
    Nerve,
    /// ψ_2 — SimplicialComplex → ChainComplex.
    ChainComplex,
    /// ψ_3 — ChainComplex → HomologyGroups.
    HomologyGroup,
    /// ψ_5 — ChainComplex → CochainComplex.
    CochainComplex,
    /// ψ_6 — CochainComplex → CohomologyGroups.
    CohomologyGroup,
    /// ψ_7 — SimplicialComplex → PostnikovTower.
    Postnikov,
    /// ψ_8 — PostnikovTower → HomotopyGroups.
    HomotopyGroup,
    /// ψ_9 — HomotopyGroups → KInvariants.
    KInvariant,
    // Future categories per ADR-013/TR-08 substrate amendments.
}

/// Foundation-internal byte-level discriminator emitted by every
/// Null<Category>Resolver impl. The catamorphism's resolver-bound
/// fold-rule receives the discriminator from the resolver's
/// shape-violation result and propagates it through Term::Try per
/// ADR-022 D3 G9 (the verb body's outer Term::Try handler recovers
/// the resolver-absent case). The specific byte value is
/// foundation-vetted at reconciliation; the architectural commitment
/// is that a single foundation-internal discriminator byte exists.
pub const RESOLVER_ABSENT_DISCRIMINATOR: u8;
```

**Resolver trait shape — uniform byte-buffer surface**. Each resolver
category has a corresponding sealed `Resolver` trait declared by
foundation. The eight resolver traits share a uniform writer-style
`resolve` method signature — byte-sequence input plus byte-buffer output
plus byte-count return — so the catamorphism’s evaluation environment
threads byte buffers between ψ-stages with no allocation and no
\*Record\<H\> typed-return surface:

``` rust
pub trait NerveResolver<H: Hasher> {
    /// ψ_1: per-value bytes → SimplicialComplex serialization.
    /// Returns the number of bytes written to `out`. Errors with a
    /// ShapeViolation on capacity-exceeded, resolver-absent
    /// (NullNerveResolver returns RESOLVER_ABSENT via the
    /// `https://uor.foundation/resolver/RESOLVER_ABSENT` shape IRI),
    /// or other resolution failure modes. Sealed per ADR-022 D1.
    fn resolve(
        &self,
        input: &[u8],
        out: &mut [u8],
    ) -> Result<usize, ShapeViolation>;
}

pub trait ChainComplexResolver<H: Hasher> {
    /// ψ_2: SimplicialComplex serialization → ChainComplex serialization.
    /// Sealed per ADR-022 D1.
    fn resolve(&self, input: &[u8], out: &mut [u8]) -> Result<usize, ShapeViolation>;
}

// ... and analogously for HomologyGroupResolver, CochainComplexResolver,
// CohomologyGroupResolver, PostnikovResolver, HomotopyGroupResolver,
// KInvariantResolver — eight resolver traits total. Each is parameterized
// by H: Hasher (the model's canonical hash axis per ADR-022 D5 + ADR-030,
// the A: AxisTuple + Hasher substrate parameter); resolver impls compute
// content-addressed fingerprints using the model's hash axis.
// Each declares the same writer-style resolve method shape.
```

The uniform byte-buffer surface is the architectural commitment for
resolver-bound substrate operations. ResolverCategory variants
distinguish the eight ψ-stages at the type-trait level (each resolver
trait is a distinct sealed type); the `resolve` method’s signature is
uniform across all eight so the catamorphism’s evaluation environment
can thread byte buffers between ψ-stages without per-stage allocation.
Resolver impls that need per-call structural intermediates allocate them
internally; the byte-buffer surface is the resolver/catamorphism
interface.

Resolver impls are typically stateless. The resolver’s data is the
per-call input byte sequence; the resolver’s parameterization is the
model’s canonical hash axis (`H: Hasher`). Configuration that varies per
resolver invocation flows through the verb body’s input (the value the
verb body operates on); configuration that varies per model deployment
flows through the resolver impl’s construction. The canonical resolver
impl pattern is a stateless type that delegates the resolve body to a
stateless byte-transformation function; foundation chooses the specific
stateless-type idiom at reconciliation.

**Has\<Category\>Resolver\<H\> marker traits**. Foundation declares one
marker trait per `ResolverCategory` variant, each providing the typed
accessor for that category:

``` rust
pub trait HasNerveResolver<H: Hasher>: ResolverTuple {
    fn nerve_resolver(&self) -> &dyn NerveResolver<H>;
}

pub trait HasChainComplexResolver<H: Hasher>: ResolverTuple {
    fn chain_complex_resolver(&self) -> &dyn ChainComplexResolver<H>;
}

// ... and analogously for HasHomologyGroupResolver, HasCochainComplexResolver,
// HasCohomologyGroupResolver, HasPostnikovResolver, HasHomotopyGroupResolver,
// HasKInvariantResolver — eight marker traits total.
```

**Null resolver baselines**. Foundation provides eight
`Null<Category>Resolver<H>` impls — one per resolver category. Each
Null\* impl’s `resolve` method returns a `ShapeViolation` carrying the
`https://uor.foundation/resolver/RESOLVER_ABSENT` shape IRI and the
`RESOLVER_ABSENT_DISCRIMINATOR` byte. Foundation also provides a
`NullResolverTuple` impl satisfying every `Has<Category>Resolver<H>`
marker trait by returning the corresponding Null\* resolver from each
accessor. Verbs whose ψ-Term emissions consult resolver-bound categories
with the NullResolverTuple default fail at evaluation time with
`RESOLVER_ABSENT` propagated through `Term::Try` per ADR-022 D3 G9.

**The `resolver!` SDK macro**. Application authors declare ResolverTuple
impls through a new SDK macro paralleling `axis!` per ADR-030. The macro
recognizes a fixed field-name-to-category mapping — foundation defines
the eight canonical field names; applications must use these names; the
macro emits all eight `Has<Category>Resolver<H>` impls so the resulting
struct satisfies `run_route`'s where-clause unconditionally (declared
fields delegate to the user’s resolver; undeclared categories delegate
to `NullResolverTuple`'s Null\* impls):

``` rust
// Foundation-canonical field-name-to-category mapping:
//   field name          | ResolverCategory variant | resolver trait
//   --------------------+--------------------------+--------------------------
//   nerve               | Nerve                    | NerveResolver<H>
//   chain_complex       | ChainComplex             | ChainComplexResolver<H>
//   homology_groups     | HomologyGroup            | HomologyGroupResolver<H>
//   cochain_complex     | CochainComplex           | CochainComplexResolver<H>
//   cohomology_groups   | CohomologyGroup          | CohomologyGroupResolver<H>
//   postnikov           | Postnikov                | PostnikovResolver<H>
//   homotopy_groups     | HomotopyGroup            | HomotopyGroupResolver<H>
//   k_invariants        | KInvariant               | KInvariantResolver<H>

resolver! {
    pub struct MyApplicationResolvers<H: Hasher> {
        nerve:           MyNerveResolver<H>,
        postnikov:       MyPostnikovResolver<H>,
        homotopy_groups: MyHomotopyGroupResolver<H>,
        k_invariants:    MyKInvariantResolver<H>,
        // ... only the categories the application's verbs require;
        //     undeclared categories delegate to NullResolverTuple's
        //     Null* impls at runtime (RESOLVER_ABSENT recoverable via
        //     the catamorphism's Term::Try handler if the verb body
        //     wraps the ψ-Term emission).
    }
}
```

The macro emits: the struct definition with the declared fields; the
`ResolverTuple` impl with `ARITY` = declared-field count and
`CATEGORIES` = declared-field-category array; for each of the eight
resolver categories an impl block satisfying the corresponding
`Has<Category>Resolver<H>` marker trait — the accessor delegates to the
user’s declared field when present, and to `NullResolverTuple`'s Null\*
impl when the category is undeclared; the SDK seal satisfactions per
ADR-022 D1.

Field-name validation is at proc-macro expansion: unrecognized field
names fail with a closure-violation error citing the recognized
field-name set. The `resolver!` macro’s "emit all eight impls" pattern
is what makes the model declaration’s `prism_model!` invocation compose
with `run_route`'s where-clause: `run_route` requires all eight
`Has<Category>Resolver<A>` bounds unconditionally on the resolver tuple,
regardless of which ψ-Term variants the model’s verb body emits; the
runtime check for resolver-absence fires through the `RESOLVER_ABSENT`
shape-violation when the catamorphism’s fold-rule consults a category
whose accessor returns the Null\* resolver.

**Foundation pipeline integration — `run_route` signature**. Foundation
extends `pipeline::run_route` to thread the resolver tuple through the
catamorphism’s evaluation environment. The function signature carries
five type parameters and one value parameter beyond the input:

``` rust
pub fn run_route<H, B, A, M, R>(
    input: M::Input,
    resolvers: &R,
) -> Result<Grounded<M::Output>, PipelineFailure>
where
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    M: PrismModel<H, B, A, R>,
    R: ResolverTuple
        + HasNerveResolver<A>
        + HasChainComplexResolver<A>
        + HasHomologyGroupResolver<A>
        + HasCochainComplexResolver<A>
        + HasCohomologyGroupResolver<A>
        + HasPostnikovResolver<A>
        + HasHomotopyGroupResolver<A>
        + HasKInvariantResolver<A>,
    <M as PrismModel<H, B, A, R>>::Route: AsRef<&'static TermArena>,
{ /* ... */ }
```

The five type parameters carry: `H` (the host-platform witness type),
`B` (the host-platform capacity bounds), `A` (the substitution-axis
tuple with the canonical hash axis bound — the resolver-trait
parameterization), `M` (the prism model whose route the call invokes),
`R` (the application-provided resolver tuple). The signature takes no
`axes` value parameter: axis methods are type-associated and invoked
through `<A as Hasher>::initial()` per ADR-022 D5; only the resolver
tuple flows as a value parameter.

The where-clause requires all eight `Has<Category>Resolver<A>` bounds
unconditionally on the resolver tuple. The `resolver!` macro’s "emit all
eight impls" pattern satisfies this requirement; applications need not
enumerate the bounds. The architectural commitment is that `run_route`
is uniform across verb-body ψ-Term emission profiles — the same
signature handles verbs emitting one resolver-bound ψ-Term variant and
verbs emitting all eight, with the runtime check for resolver-absence
firing at the catamorphism’s fold-rule consultation point for undeclared
categories.

**Application-side resolver instantiation**. The application
instantiates its `ResolverTuple` impl and passes the instance to
`pipeline::run_route` (or to the model’s `forward` method, whose
canonical body forwards to `run_route` per ADR-022 D5). The resolver
tuple’s lifetime is the application’s responsibility; `run_route`
borrows `&R` and returns the route’s output. Resolver `resolve` methods
take `&self`; resolvers that need mutable internal state use interior
mutability per Rust’s standard pattern, with the application accepting
any thread-safety implications.

**Standard library resolver baselines**. The standard library (per
ADR-031’s "prism IS the standard library" framing) contributes
application-neutral-within-domain resolver baselines paralleling axis
baselines. Standard-library sub-crates publish resolver impls that
compose with common ψ-stages over common typed-feature-hierarchy shapes;
the closure discipline applies identically to standard-library and
third-party resolvers (both go through the `resolver!` macro and are
seal-checked at proc-macro expansion). Standard-library resolver
baselines have no foundation-special status; they are sub-crates of
prism with operational distinctions (maintenance, conformance test
ownership, recommended-for-production status) but no architectural
distinction.

**ResolverTuple arity cap**. ResolverTuple arity is bounded by
`MAX_RESOLVER_TUPLE_ARITY`, a foundation-vetted type-system impl-table
cap per ADR-037’s clause (2). The architectural lower bound is
`card(ResolverCategory)` — the cardinality of the resolver-category
enumeration (8 per `ResolverCategory`'s variants: `Nerve`,
`ChainComplex`, `HomologyGroup`, `CochainComplex`, `CohomologyGroup`,
`Postnikov`, `HomotopyGroup`, `KInvariant`) — plus headroom for any
ADR-013/TR-08 substrate amendments that revise `ResolverCategory`. The
architecture binds the lower bound to `card(ResolverCategory)`
structurally: if a substrate amendment revises the enumeration’s
cardinality (adding or removing a resolver-bound substrate operation),
foundation revision adjusts the emitted value accordingly. The cap is
foundation-vetted (Rust-language carve-out: per-arity impl emission
cannot be parametric on downstream applications' `HostBounds` impls);
the architectural commitment is to the structural derivation, not to the
specific number.

**Substrate-amendment-via-foundation rule**. ADR-013/TR-08 covers the
ResolverTuple substrate amendment. Foundation declares the
`ResolverTuple` trait, the `ResolverCategory` enum, the eight resolver
traits per ADR-035, the eight marker traits, the
`MAX_RESOLVER_TUPLE_ARITY` const, the `RESOLVER_ABSENT_DISCRIMINATOR`
const, the eight Null\* resolver impls, and the `NullResolverTuple`
impl. Foundation extends `pipeline::run_route` with the
five-type-parameter signature and the
eight-`Has<Category>Resolver<A>`-bound where-clause. Foundation’s wire
format bumps the format-version constant for the substrate amendment.
The SDK declares the `resolver!` macro with the
eight-canonical-field-name table.

**Consequences**: The closure-body grammar’s evaluation environment
carries application-provided resolver instances accessible from ψ-Term
variant fold-rules per ADR-035. Per-value structural admission
witnessing — the framework’s load-bearing capability — flows through the
typed-iso surface end-to-end. The application provides resolver impls
through the `resolver!` macro; the model declares the ResolverTuple
parameter; foundation’s catamorphism evaluates ψ-Term variants by
consulting the ResolverTuple at evaluation time.

The framework’s `op:InferenceOperation` (`ι = P ∘ Π ∘ G`, the ψ-pipeline
composed) is fully realized at the closure-body grammar layer: the
ψ-pipeline’s resolution arm flows through combinatorial Term variants
per the existing substrate; the ψ-chain’s structural-witness arm flows
through ψ-Term variants per ADR-035 with per-value content provided
through the ResolverTuple per ADR-036. The canonical compiled form
(k-invariants branch per ADR-035) consumes four resolvers
(`NerveResolver`, `PostnikovResolver`, `HomotopyGroupResolver`,
`KInvariantResolver`); applications that compose other ψ-Term branches
consume the corresponding additional resolvers from their `resolver!`
declaration.

**Rejected alternative 1**: Carry resolver instances through the
AxisTuple by introducing a dedicated `ResolverAxis` trait whose method
names match resolver categories. Rejected — conflates two
architecturally-distinct concerns. AxisTuple methods are type-associated
(no per-instance state to thread); ResolverTuple methods are
instance-associated (resolver `resolve` takes `&self`; resolvers carry
application-specific configuration). The architectural separation per
ADR-030 and ADR-036 is calibrated against this difference.

**Rejected alternative 2**: Use typed \*Record\<H\> return values for
the resolver `resolve` methods. Rejected — typed return values force
per-stage allocation in the catamorphism’s evaluation environment. The
resolver’s output surface is writer-style `&mut [u8]` (zero allocation);
typed discrimination of resolver inputs (the prior ψ-stage’s output) is
carried by zero-allocation `#[repr(transparent)]` newtype views per
ADR-041, not by typed returns.

**Rejected alternative 3**: Thread resolvers through
`pipeline::run_route` as ad-hoc parameters per resolver category.
Rejected — the function signature would extend with one parameter per
resolver category, growing unboundedly with each substrate amendment.
The tuple-of-bounded-types pattern per ADR-030 is specifically designed
to handle this — one parameter (`R: ResolverTuple`) carries an
arbitrary-arity collection of resolver instances.

**Rejected alternative 4**: Make resolvers globally accessible through a
thread-local or singleton mechanism. Rejected — global state breaks the
framework’s pure-functional commitment; `pipeline::run_route` is a
deterministic mapping from inputs to outputs, and global resolver state
would introduce hidden inputs.

**Rejected alternative 5**: Provide resolver implementations as part of
foundation rather than application-provided. Rejected — the ontology
classifies resolvers as Bridge-space constructs ("user-requested,
kernel-executed"); resolution is application-content-bound by ontology
design (the per-value content is application-specific). Foundation
provides the trait surface, the Handle/Record/Resolved triplet pattern,
and Null\* resolver baselines for resolver-absent contexts; applications
provide concrete resolver impls for their per-value content. The
standard library contributes application-neutral-within-domain baselines
per ADR-031, but these are still application-provided in the
architectural sense (the prism standard library is, per ADR-031, just a
set of sub-crates with no foundation-special status).

## ADR-037 — `HostBounds`-parametric capacity bounds: completing ADR-018’s commitment for data-shape capacities

**Status**: Accepted. **Superseded in part by ADR-060.** The byte-width
subset of branch (1) — the 12 byte-width capacity constants
(`TERM_VALUE_MAX_BYTES`, `AXIS_OUTPUT_BYTES_MAX`,
`ROUTE_INPUT_BUFFER_BYTES`, `ROUTE_OUTPUT_BUFFER_BYTES`, and the 8
ψ-stage \*\_OUTPUT_BYTES_MAX ceilings) — and `DefaultHostBounds` are
removed by ADR-060: downstream implementation proved the byte-width caps
a stable-Rust workaround (a pinned literal absent `generic_const_exprs`)
whose application-overridability was fictional (foundation internals
read the width through the hardcoded `DefaultHostBounds` path). ADR-060
replaces them with the source-polymorphic `TermValue` carrier (derived
inline width, uncapped Borrowed/Stream carriers) and per-ψ-stage carrier
widths derived by foundation `const fn`. The 10 retained migrated
constants (the structural counts `BETTI_DIMENSION_MAX`,
`NERVE_CONSTRAINTS_MAX`, `NERVE_SITES_MAX`, `JACOBIAN_SITES_MAX`,
`AFFINE_COEFFS_MAX`, `CONJUNCTION_TERMS_MAX` and the catamorphism/trace
bounds `FOLD_UNROLL_THRESHOLD`, `RECURSION_TRACE_DEPTH_MAX`,
`OP_CHAIN_DEPTH_MAX`, `UNFOLD_ITERATIONS_MAX`), the 4 pre-existing
constants, and branch (2)'s type-system impl-table caps remain in force.
The rest of this ADR is preserved as the historical record of the
migration commitment; read its byte-width-cap and `DefaultHostBounds`
content as superseded by ADR-060.

**Context**: ADR-018 commits the load-bearing principle that
`HostBounds` carries every capacity bound that varies along the
principal data path, and that the architectural surface admits no
capacity bound outside `HostBounds`. The decision treats
foundation-fixed caps "as a defect, not a tradeoff." The closing
sentence — "every signature in `prism`'s and `uor-foundation`'s public
API that admits a value with a capacity-bounded width parameterizes that
width through the application’s selected `HostBounds`" — is the
architectural surface commitment.

At the foundation’s current snapshot, `HostBounds` carries four
associated constants (`FINGERPRINT_MIN_BYTES`, `FINGERPRINT_MAX_BYTES`,
`TRACE_MAX_EVENTS`, `WITT_LEVEL_MAX_BITS`); fourteen further data-shape
capacity caps remain as free-standing `pub const usize` declarations
across the foundation’s pipeline and enforcement components —
`TERM_VALUE_MAX_BYTES`, `AXIS_OUTPUT_BYTES_CEILING`,
`FOLD_UNROLL_THRESHOLD`, `MAX_BETTI_DIMENSION`, `NERVE_CONSTRAINTS_CAP`,
`NERVE_SITES_CAP`, `JACOBIAN_MAX_SITES`, `RECURSION_TRACE_MAX_DEPTH`,
`MAX_OP_CHAIN_DEPTH`, `AFFINE_MAX_COEFFS`, `CONJUNCTION_MAX_TERMS`,
`ROUTE_INPUT_BUFFER_BYTES`, `ROUTE_OUTPUT_BUFFER_BYTES`,
`UNFOLD_MAX_ITERATIONS` — plus the eight ψ-stage resolver output
byte-buffer ceilings on the per-ψ-stage resolver traits per ADR-036.
Plus two type-system tuple-impl-table caps: `MAX_AXIS_TUPLE_ARITY` (per
ADR-030) and `MAX_RESOLVER_TUPLE_ARITY` (per ADR-036).

Each data-shape cap is a capacity bound that varies along the principal
data path: an application whose typed feature hierarchy is deeper, whose
ψ-stage resolver outputs are wider, whose Postnikov-tower truncation
requires more iterations, whose constraint conjunction admits more bound
predicates, or whose nerve construction’s constraint geometry is richer
than the foundation-vetted default cannot vary the cap by selecting
`HostBounds` — the cap is foundation-fixed and collapses the
substitution axis at that bound. This is exactly the defect ADR-018
commits the architecture against.

Type-system impl-table caps (`MAX_AXIS_TUPLE_ARITY`,
`MAX_RESOLVER_TUPLE_ARITY`) are structurally different. They bound the
arity of tuple types for which foundation’s blanket-impl macros emit
`AxisTuple` / `ResolverTuple` impls. Rust currently lacks variadic
generics; per-arity impl emission is required, and the emission set must
be committed at foundation’s build time (Rust macros emit at
foundation’s build, not at downstream applications' builds). These caps
are **foundation’s per-arity emission limits**, not application-varying
capacity bounds. ADR-018’s "every capacity bound that varies along the
principal data path" most naturally applies to data-shape capacity
surfaces; type-system impl-table emission limits are structurally
bounded by the Rust language and require their own architectural
commitment.

**Decision**: ADR-037 commits the two-branch architectural cleanup:

**(1) Data-shape capacity caps migrate to `HostBounds` associated
constants.** All 14 free-standing `pub const usize` capacity caps plus
the eight ψ-stage resolver output byte-buffer ceilings migrate.
`HostBounds` extends:

``` rust
pub trait HostBounds {
    // Existing associated constants (preserved verbatim):
    const FINGERPRINT_MIN_BYTES: usize;
    const FINGERPRINT_MAX_BYTES: usize;
    const TRACE_MAX_EVENTS: usize;
    const WITT_LEVEL_MAX_BITS: u32;

    // ADR-037 migrations from foundation-fixed pub const usize to
    // HostBounds associated constants:

    /// Catamorphism's per-variant TermValue byte-buffer capacity.
    /// Migrated from foundation-fixed TERM_VALUE_MAX_BYTES (ADR-029).
    const TERM_VALUE_MAX_BYTES: usize;

    /// Per-axis kernel output byte-buffer capacity.
    /// Migrated from foundation-fixed AXIS_OUTPUT_BYTES_CEILING (ADR-030).
    const AXIS_OUTPUT_BYTES_MAX: usize;

    /// `fold_n` unroll-vs-recurse threshold.
    /// Migrated from foundation-fixed FOLD_UNROLL_THRESHOLD (ADR-029).
    const FOLD_UNROLL_THRESHOLD: usize;

    /// BettiNumbers byte-serialization dimension cap.
    /// Migrated from foundation-fixed MAX_BETTI_DIMENSION (ADR-035).
    const BETTI_DIMENSION_MAX: usize;

    /// Nerve-stage constraint-set capacity.
    /// Migrated from foundation-fixed NERVE_CONSTRAINTS_CAP.
    const NERVE_CONSTRAINTS_MAX: usize;

    /// Nerve-stage site-set capacity.
    /// Migrated from foundation-fixed NERVE_SITES_CAP.
    const NERVE_SITES_MAX: usize;

    /// Jacobian-stage site-set capacity.
    /// Migrated from foundation-fixed JACOBIAN_MAX_SITES.
    const JACOBIAN_SITES_MAX: usize;

    /// Recursion trace depth ceiling.
    /// Migrated from foundation-fixed RECURSION_TRACE_MAX_DEPTH.
    const RECURSION_TRACE_DEPTH_MAX: usize;

    /// Op chain depth ceiling.
    /// Migrated from foundation-fixed MAX_OP_CHAIN_DEPTH.
    const OP_CHAIN_DEPTH_MAX: usize;

    /// `ConstraintRef::Affine` fixed-array coefficient count cap.
    /// Migrated from foundation-fixed AFFINE_MAX_COEFFS.
    const AFFINE_COEFFS_MAX: usize;

    /// `ConstraintRef::Conjunction.conjuncts` fixed-array term count cap.
    /// Migrated from foundation-fixed CONJUNCTION_MAX_TERMS.
    const CONJUNCTION_TERMS_MAX: usize;

    /// Route input buffer byte-size.
    /// Migrated from foundation-fixed ROUTE_INPUT_BUFFER_BYTES.
    const ROUTE_INPUT_BUFFER_BYTES: usize;

    /// Route output buffer byte-size.
    /// Migrated from foundation-fixed ROUTE_OUTPUT_BUFFER_BYTES.
    const ROUTE_OUTPUT_BUFFER_BYTES: usize;

    /// `Term::Unfold` iteration ceiling.
    /// Migrated from foundation-fixed UNFOLD_MAX_ITERATIONS.
    const UNFOLD_ITERATIONS_MAX: usize;

    // Eight ψ-stage resolver output byte-buffer ceilings (per ADR-036's
    // eight resolver-bound ψ-Term variants per ADR-035). Migrated from
    // foundation-internal byte-buffer ceilings on each resolver trait.
    const NERVE_OUTPUT_BYTES_MAX: usize;
    const CHAIN_COMPLEX_OUTPUT_BYTES_MAX: usize;
    const HOMOLOGY_GROUPS_OUTPUT_BYTES_MAX: usize;
    const COCHAIN_COMPLEX_OUTPUT_BYTES_MAX: usize;
    const COHOMOLOGY_GROUPS_OUTPUT_BYTES_MAX: usize;
    const POSTNIKOV_TOWER_OUTPUT_BYTES_MAX: usize;
    const HOMOTOPY_GROUPS_OUTPUT_BYTES_MAX: usize;
    const K_INVARIANTS_OUTPUT_BYTES_MAX: usize;

    // Future data-shape capacities added per ADR-018's "any further
    // capacity" clause migrate here; foundation does not add new
    // free-standing pub const usize capacity caps.
}
```

Foundation’s `DefaultHostBounds` impl extends to carry the foundation’s
prior fixed values as defaults across the 22 newly-migrated associated
constants (14 free-standing data-shape caps plus 8 ψ-stage resolver
output ceilings), bringing the total `HostBounds` surface to 26
associated constants when combined with the 4 pre-existing constants per
ADR-018 (`FINGERPRINT_MIN_BYTES`, `FINGERPRINT_MAX_BYTES`,
`TRACE_MAX_EVENTS`, `WITT_LEVEL_MAX_BITS`). Applications selecting
`DefaultHostBounds` see no observable change beyond type-parameter
threading. Applications whose typed feature hierarchies need different
ceilings declare their own `HostBounds` impl; foundation’s pipeline
signatures parameterize on `B: HostBounds` and consume
`<B as HostBounds>::CONST_NAME`.

The migration shapes the variant data structures parametrically.
`ConstraintRef::Conjunction.conjuncts` becomes
`[LeafConstraintRef; <B as HostBounds>::CONJUNCTION_TERMS_MAX]`;
`ConstraintRef::Affine`'s coefficient array becomes parameterized by
`<B as HostBounds>::AFFINE_COEFFS_MAX`; ψ-stage resolver impls write
into byte buffers sized by the corresponding
`<B as HostBounds>::*_OUTPUT_BYTES_MAX`; route input/output buffers,
recursion trace depth, op chain depth, Unfold iteration ceiling,
Jacobian site count, and Nerve constraint/site data shapes all
parameterize on `B: HostBounds`.

The discipline is testable architecturally: the conformance corpus
enumerates, for each capacity-bounded width in the substrate API
surface, the test "this signature parameterizes the bound through
`<B as HostBounds>`." Free-standing `pub const usize` capacity caps in
the foundation’s pipeline and enforcement components are non-conforming.

**(2) Type-system impl-table caps stay foundation-vetted with structural
justification.** `MAX_AXIS_TUPLE_ARITY` and `MAX_RESOLVER_TUPLE_ARITY`
are foundation’s macro-emission limits for `AxisTuple` / `ResolverTuple`
blanket-impl generation. Rust’s lack of variadic generics requires
per-arity emission at foundation’s build time; the emission set cannot
be parametric on downstream applications' `HostBounds` impls. The
architectural commitment per ADR-037:

- **`MAX_AXIS_TUPLE_ARITY`**. Foundation-vetted, currently emitted at a
  foundation-chosen arity. Motivated by current standard-library Layer-3
  sub-crate AxisTuple usages plus reasonable headroom. Foundation
  revision adjusts the value when standard-library or application needs
  evolve. Applications declaring AxisTuples of arity greater than the
  foundation-vetted ceiling are rejected at the type-system level (no
  `AxisTuple` impl exists for tuples beyond the emitted set).

- **`MAX_RESOLVER_TUPLE_ARITY`**. Foundation-vetted. **Structurally
  bounded below by `card(ResolverCategory)`** — the count of
  resolver-bound substrate operations per ADR-035 (8 per
  `ResolverCategory`'s variants: `Nerve`, `ChainComplex`,
  `HomologyGroup`, `CochainComplex`, `CohomologyGroup`, `Postnikov`,
  `HomotopyGroup`, `KInvariant`) plus headroom for any ADR-013/TR-08
  substrate amendments that revise the enumeration’s cardinality. The
  cap is structurally derived, not arbitrary; the prior ADR-036 framing
  of "= 16, twice the AxisTuple cap" retires — the lower bound is
  `card(ResolverCategory)`, not a coincidence with
  `MAX_AXIS_TUPLE_ARITY`. ADR-013/TR-08 substrate amendments that revise
  `ResolverCategory` automatically adjust the lower bound; foundation
  revision adjusts the emitted value accordingly.

**Rust-language carve-out from ADR-018**. Type-system impl-table
emission limits are not capacity bounds in the ADR-018 sense — they are
foundation’s per-arity impl emission machinery limits, structurally
bound to Rust’s compilation model. ADR-018’s commitment about no
capacity bound outside `HostBounds` applies to **application-varying**
capacity bounds (data-shape capacities); type-system impl-table emission
limits are foundation’s implementation scope, vetted by foundation
revision with structural justification (`card(ResolverCategory)` lower
bound; standard-library AxisTuple usage motivation). The carve-out is
explicit, bounded, and language-conditioned: it applies under Rust’s
current absence of variadic generics. If variadic generics stabilize in
Rust, the impl-table caps become amenable to the same
`HostBounds`-parametric treatment under this ADR’s discipline; the
migration follows the ADR-013/TR-08 substrate-amendment-via-foundation
rule.

The foundation-internal `RESOLVER_ABSENT_DISCRIMINATOR` byte constant
(per ADR-036) is **not** a capacity bound — it is a discriminator value
with no architectural variation across applications. It stays
foundation-fixed (ADR-018’s discipline does not apply).

**Consequences**: The data-shape capacity surface is
`HostBounds`-parametric end-to-end. Applications size their data flows
by their selected `HostBounds`. ADR-018’s commitment is restored across
the substrate’s API surface for all data-shape capacities. The
Conjunction variant’s fixed-size array, the Affine operand’s fixed-size
array, the route input/output buffer sizes, the eight ψ-stage resolver
output byte buffers, the Postnikov-tower / Jacobian / nerve data shapes,
the recursion trace depth, the op chain depth, the Unfold iteration
ceiling, and the catamorphism’s per-variant TermValue byte buffer all
parameterize on `B: HostBounds`.

Type-system impl-table caps are explicitly foundation-vetted with
structural justification: `MAX_AXIS_TUPLE_ARITY` motivated by current
usage; `MAX_RESOLVER_TUPLE_ARITY` ≥ `card(ResolverCategory)` with
headroom. The architecture admits the Rust-language carve-out and names
it explicitly rather than papering over it with a non-functional
macro-emission story.

The closed-catalog `ConstraintRef` variant set is unchanged; only the
fixed-array sizes within variants gain `HostBounds` parameterization.
The substrate’s API surface remains generic over `B: HostBounds`; the
application’s `HostBounds` impl’s associated constants drive variant
data shapes at the application’s compile time.

**Rejected alternative 1**: Keep all caps foundation-fixed and admit
class exceptions to ADR-018. Rejected — ADR-018 treats foundation-fixed
data-shape caps as a defect. The two-branch reconciliation honestly
distinguishes data-shape capacities (subject to ADR-018, all 14 + 8
migrate) from type-system impl-table emission limits (Rust-language
carve-out, structurally bounded).

**Rejected alternative 2**: Migrate type-system impl-table caps to
"HostBounds-driven macro emission" (foundation’s macro reads downstream
`HostBounds` impls). Rejected — Rust macros emit at foundation’s build
time, not at downstream applications' builds; the mechanism is
incoherent with Rust’s compilation model. The honest commitment is that
impl-table caps are foundation’s per-arity emission limits, vetted by
foundation revision.

**Rejected alternative 3**: Raise data-shape caps without migrating.
Rejected — the magic number remains, just at a larger value. ADR-018’s
commitment is **no** capacity bound outside `HostBounds`, not "capacity
bounds outside `HostBounds` are fine if they’re generous."

**Rejected alternative 4**: Express data-shape caps through a separate
`CapacityBounds` substitution axis (a fifth substrate parameter
alongside `HostTypes`, `HostBounds`, `AxisTuple`, `ResolverTuple`).
Rejected — `HostBounds` is already the substitution axis for capacity
bounds per ADR-018; introducing a parallel axis bifurcates the bound
surface and adds an unnecessary type parameter to every substrate API
signature.

**Rejected alternative 5**: Runtime-configurable caps via constructor
parameters on `PrismModel` / `pipeline::run_route`. Rejected — runtime
parameterization violates TC-01 (zero-cost runtime) and ADR-006
(type-system-as-enforcement). The caps must be compile-time-resolvable,
which is what `HostBounds` associated constants provide.

## ADR-038 — Closed-catalog extension: `observable:AxisProjectionObservable` + canonical-string-form `args_repr` encoding (substrate amendment under ADR-013/TR-08)

**Status**: Accepted.

**Context**: The substrate’s closed `ConstraintRef` catalog (per
ADR-013’s substrate-amendment-via-foundation rule) admits a
`Bound { observable_iri, bound_shape_iri, args_repr }` variant whose
payload identifies an `observable:Observable` instance, a
`type:BoundShape` instance, and the predicate’s bound-arguments per the
application’s typed feature hierarchy. The wire form at the foundation’s
current snapshot is:

``` rust
ConstraintRef::Bound {
    observable_iri: &'static str,
    bound_shape_iri: &'static str,
    args_repr: &'static str,        // canonical string form
}
```

The `args_repr` field is a canonical-string-form payload, mirroring the
convention used by the catalogued `BoundConstraint` kind individuals
(e.g., `residueConstraintKind` carries
`boundArguments: "modulus=256;residue=0"`; `hammingConstraintKind`
carries `boundArguments: "bound=0"`).

The ontology declares a closed Observable taxonomy with seven top-level
categories (`StratumObservable`, `MetricObservable`, `PathObservable`,
`ReductionObservable`, `CatastropheObservable`, `CurvatureObservable`,
`HolonomyObservable`) plus their specialized subclasses. All categories
derive from the framework’s internal algebraic/topological structure.
The closed `BoundShape` catalogue carries 6 individuals (`EqualBound`,
`LessEqBound`, `GreaterEqBound`, `RangeContainBound`,
`ResidueClassBound`, `AffineEqualBound`). `type:LessEqBound`'s predicate
form is `observable(datum) ⇐ bound`, used by integer-valued observables
(hamming, depth, carry, site-rank) under the existing catalog.

One structurally distinct admission-relation pattern lacks
closed-catalog representation: **axis-realized projections**. The
application’s admission relation references the byte-sequence output of
applying an axis kernel (a method on an `AxisExtension` trait per
ADR-030) to a typed site set. The observable’s value is the byte
sequence the kernel emits. Examples span content-addressing fingerprints
under a hash axis, tensor reductions under a tensor axis, homomorphic
evaluations under an FHE axis. None of the existing seven Observable
categories fit — those categories derive from the framework’s internal
algebraic/topological structure, not from external axis-kernel
realizations.

Without an Observable for this pattern, applications whose admission
relations naturally express as "the axis-projected observable of typed
sites X is bounded by Y" cannot declare their admission relation through
`ConstraintRef::Bound`. The relation gets encoded out-of-catalog —
through a verb body’s ψ-residuals (`Term::AxisInvocation` plus a
comparison `PrimitiveOp`) — defeating the typed-iso surface’s commitment
that admission relations are declared in the closed catalog. The
ψ-residuals discipline per ADR-035 forbids exactly this verb-body shape;
without the catalog extension, applications with this admission-relation
pattern have no architectural lowering target.

A coupled concern: byte-sequence-valued observables (e.g., the output of
a hash axis kernel) admit ordering predicates, but `type:LessEqBound`'s
current comment specializes to integer-valued observables. For
byte-sequence values, the predicate form is well-defined under a
canonical convention but the convention is not normatively documented in
the closed catalog.

**Decision**: ADR-038 commits two coupled amendments under
ADR-013/TR-08’s substrate-amendment-via-foundation rule:

**(1) `observable:AxisProjectionObservable` — new Observable subclass.**
A new top-level Observable subclass (parallel to the seven existing
categories) lands in the foundation’s observable namespace:

    Class {
        id: "https://uor.foundation/observable/AxisProjectionObservable",
        label: "AxisProjectionObservable",
        comment: "An Observable whose value is the byte sequence produced by
                  applying an axis kernel (a method on an AxisExtension trait
                  declared via the `axis!` macro per ADR-030) to a specified
                  set of typed sites. The specific axis identity, kernel
                  selector, and source site range are carried by the
                  BoundConstraint's args_repr canonical string form per the
                  ADR-038 encoding rules. Distinct from the seven
                  internally-derived Observable categories (Stratum, Metric,
                  Path, Reduction, Catastrophe, Curvature, Holonomy), which
                  derive from the framework's algebraic/topological
                  structure; AxisProjectionObservable carries values from
                  the substrate-extension surface per ADR-030.",
        subclass_of: &["https://uor.foundation/observable/Observable"],
        disjoint_with: &[],
    }

The class is a top-level Observable subclass, not a member of any of the
seven existing categories. Future substrate amendments may introduce
specialized subclasses (e.g., `HashProjectionObservable` under
`AxisProjectionObservable`, `TensorProjectionObservable`,
`FheProjectionObservable`) per the kernel families standard-library
Layer-3 sub-crates declare; ADR-038 commits the parent class.

**(2) Byte-sequence-valued observables use
`type:LexicographicLessEqBound` per ADR-040.**
`AxisProjectionObservable` and any future byte-sequence-valued
Observable use the distinct `LexicographicLessEqBound` `BoundShape`
primitive (ADR-040 extends the closed `BoundShape` catalogue to 7
individuals); `type:LessEqBound` is for integer-valued observables
(HammingMetric, DerivationDepthObservable, etc.). The catalog
declaration alone determines the comparison semantics — resolvers do not
dispatch on observable type.

**(3) `ConstraintRef::Bound.args_repr` canonical string-form encoding
for AxisProjectionObservable.** The existing args_repr: &'static str
wire commitment is preserved. ADR-038 commits the normative
canonical-form encoding rules for AxisProjectionObservable arguments:

    args_repr := axis_address=<hex>;kernel=<symbolic>;sites=<site-list>[;target=<target-spec>]

    Where:
      <hex>          := "0x" followed by uppercase hex characters (the axis trait's
                        AXIS_ADDRESS per ADR-030, content-derived from trait name
                        + method signatures + bounds via foundation's
                        content-addressing per ADR-017).
      <symbolic>     := the kernel selector — the foundation-emitted KERNEL_<NAME>
                        symbol corresponding to a method on the axis trait per
                        ADR-030.
      <site-list>    := "(" <decimal> "," <decimal> ")" [ "," "(" <decimal> "," <decimal> ")" ]*
                        (one or more (offset, length) pairs, in canonical
                        low-to-high order by offset; decimal-without-leading-zeros).
      <target-spec>  := "site:" <site-list> | "const:" <hex>
                        (target is either a site-range reference resolved at
                        evaluation time from the typed input's bytes, or a
                        constant byte sequence in hex declared inline).

Example for a content-fingerprint admission relation — generically, an
axis-projection observable bounded by a target byte sequence held in
another typed site range (admission relations of the form
`kernel(source_bytes) ⇐ target_bytes` fit this shape across domains:
content-addressing predicates, structural-fingerprint inequalities,
axis-realized integrity bounds):

    ConstraintRef::Bound {
        observable_iri: "https://uor.foundation/observable/AxisProjectionObservable",
        bound_shape_iri: "https://uor.foundation/type/LexicographicLessEqBound",
        args_repr: "axis_address=0xABCDEF1234...;kernel=KERNEL_FOLD_BYTES;sites=(0,N);target=site:(N,M)",
    }

`N` is the source site-range length; `M` is the target byte-sequence
length; both are application-declared concretely at the
typed-feature-hierarchy declaration site. The encoding is canonical: no
leading zeros in decimals, uppercase hex characters, key-order fixed to
`axis_address;kernel;sites;target`, no whitespace, semicolons as field
separators, commas as intra-field list separators. The encoding is
round-trip-identity with the foundation’s typed-Rust constructors (the
SDK emits the canonical form from typed inputs; foundation parses the
canonical form into typed dispatch).

**(4) Axis identification by content-address, not tuple position.**
AxisProjectionObservable references its axis by `axis_address` (the
`AXIS_ADDRESS` per ADR-030 — content-derived from the trait’s name +
method signatures + bounds), not by tuple position in the application’s
AxisTuple. Tuple positions are per-application (different applications
declare different AxisTuples with different orderings); `AXIS_ADDRESS`
is content-derived and application-invariant. This preserves the
closed-catalog discipline: AxisProjectionObservable individuals declared
in any application’s `ConstraintRef::Bound.args_repr` have
application-invariant identity through the `axis_address` coordinate.
Two applications using the same axis kernel against the same source
sites declare structurally-identical AxisProjectionObservable
references.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**.
Foundation declares the new Observable class
(`AxisProjectionObservable`) in the foundation’s observable namespace
and commits the canonical-form encoding rules in foundation’s docstrings
for `ConstraintRef::Bound.args_repr`. The wire-format version constant
bumps for the schema amendment.

**Consequences**: Typed feature hierarchies whose admission relations
express as "the axis-realized projection of typed sites is bounded by a
target" declare their admission relation through `ConstraintRef::Bound`
with `observable_iri = "…​/AxisProjectionObservable"`,
`bound_shape_iri = "…​/LexicographicLessEqBound"` per ADR-040 (or another
existing BoundShape, depending on the predicate), and `args_repr` per
the canonical-form encoding rules. The ψ-residuals discipline per
ADR-035 holds — axis-realized projections are consumed by the
application’s ψ_1 NerveResolver via the constraint declaration, not by
verb-body ψ-residual composition.

The application’s `NerveResolver<H>` impl per ADR-036 receives the
parsed constraint declaration and constructs the simplicial complex.
Internal computation in the resolver (resolving the `axis_address` to a
concrete axis kernel through the application’s `AxisTuple`, invoking the
kernel at the specified source sites, applying the byte-sequence
comparison against the target, materializing the simplicial complex’s
structural witness) is the resolver’s design responsibility — the closed
catalog declares the **structural shape** of the admission relation; the
resolver **realizes** it for the application’s typed feature hierarchy.

The closed-catalog discipline holds: foundation owns the Observable
taxonomy and the BoundShape catalogue; applications declare instances
through the canonical-form `args_repr`. New admission-relation patterns
that don’t fit existing Observables are subjects of further substrate
amendments under ADR-013/TR-08, not of out-of-catalog encoding.

**Rejected alternative 1**: Treat byte-sequence comparison as a
polymorphic extension of `type:LessEqBound` rather than as a distinct
`BoundShape` primitive. Rejected — the catalog declaration should
determine the comparison semantics in full; polymorphic primitives push
comparison dispatch into the resolver and weaken the catalog’s
expressiveness. The distinct `LexicographicLessEqBound` primitive per
ADR-040 keeps dispatch in the catalog.

**Rejected alternative 2**: Express axis-realized projections through
`Term::AxisInvocation` in the verb body. Rejected —
`Term::AxisInvocation` is a ψ-residual per ADR-035 when emitted from
verb-body terms. Closed-catalog declaration through
`ConstraintRef::Bound` is the architectural lowering target for
admission relations involving axis projections; verb-body composition is
reserved for the application’s structural ψ-chain operations.

**Rejected alternative 3**: Reference the axis by tuple position
(`axis_index: u8`) rather than by content-address. Rejected — tuple
positions are application-local; closed-catalog Observable instances
must have application-invariant identity. Content-address per ADR-030’s
`AXIS_ADDRESS` is the architectural commitment for application-invariant
axis identification.

**Rejected alternative 4**: Replace args_repr: &'static str with a
structured Rust enum (`BoundArgValue` variants) for
AxisProjectionObservable arguments. Rejected —
ConstraintRef::Bound.args_repr is &'static str per the foundation’s
existing wire commitment; the canonical-string-form is the wire
commitment and matches the existing catalogued BoundConstraint kinds.
Migrating to a structured enum is a substrate-shape change beyond
ADR-038’s scope and breaks the existing kinds' wire form.

**Rejected alternative 5**: Place `AxisProjectionObservable` as a
subclass of an existing Observable category (e.g., under
`MetricObservable` or `ReductionObservable`). Rejected — none of the
seven existing categories fit cleanly. The existing categories derive
from the framework’s internal algebraic/topological structure
(stratification, metrics, paths, reductions, catastrophes, curvature,
holonomy); `AxisProjectionObservable` carries values from the
**substrate-extension surface** per ADR-030, structurally distinct. The
top-level placement (parallel to the seven categories) reflects the
architectural distinction.

## ADR-039 — Inhabitance verdict realization through the canonical k-invariants branch + four-family resolver landscape mapping

**Status**: Accepted.

**Context**: The ontology declares the verdict structure for inhabitance
— the question "does this `type:ConstrainedType` admit a satisfying
value tuple?" — through **three distinct primitives** in the
foundation’s `cert` and `proof` namespaces:

- `cert:InhabitanceCertificate` — "A ComputationCertificate verdict
  primitive that decides carrier non-emptiness on a
  `type:ConstrainedType`." The **positive-verdict certificate
  envelope**. Carries properties `cert:witness → schema:ValueTuple` (a
  specific value tuple in the carrier when `cert:verified` is true),
  `cert:searchTrace → trace:InhabitanceSearchTrace` (the audit trail of
  the inhabitance search that produced the certificate), and
  `cert:certifiedType → type:ConstrainedType` (the constrained type the
  certificate is about).

- `cert:InhabitanceImpossibilityCertificate` — "A certificate attesting
  that the inhabitance decider concluded the input is unsatisfiable —
  there is no value in the carrier that satisfies the declared
  constraint conjunction." The **negative-verdict certificate
  envelope**.

- `proof:InhabitanceImpossibilityWitness` — "A specialisation of
  `proof:ImpossibilityWitness` produced when the inhabitance search
  determines that the carrier of a ConstrainedType is empty." Carries
  property `proof:contradictionProof → xsd:string` ("The Lean 4
  by-contradiction derivation over the predicate vocabulary attesting
  that no value tuple satisfies the constraint system"). The **proof
  payload** inside the negative-verdict envelope.

Plus the resolution and trace primitives: `resolver:InhabitanceResolver`
("A Resolver whose dispatch is governed by
`predicate:InhabitanceDispatchTable`"); `trace:InhabitanceSearchTrace`
("A subclass of `trace:ComputationTrace` specialised to
inhabitance-search execution"); `predicate:InhabitanceDispatchTable` (a
three-rule dispatch table routing inhabitance questions to specific
deciders).

Many typed feature hierarchies' admission relations are structurally
inhabitance questions: the application asks "does this typed feature
hierarchy admit any value satisfying its `CONSTRAINTS`?" The canonical
k-invariants branch per ADR-035 (`Term::Nerve` → `Term::PostnikovTower`
→ `Term::HomotopyGroups` → `Term::KInvariants`) produces a κ-label
classifying the homotopy type of the constraint nerve up to weak
equivalence. The κ-label is the maximum-discriminating structural
witness in the ψ-chain. The architectural question: how does
`Grounded<Output>` (the catamorphism’s success envelope) and
`Err(PipelineFailure)` (the catamorphism’s failure) realize the
ontology’s three-primitive verdict structure, and what is the
relationship between the κ-label and the ontology’s `cert:witness`
ValueTuple?

A coupled disambiguation question concerns the term "resolver."
Foundation declares **four distinct resolver-trait families** sharing
the term:

1.  **Foundation’s pipeline ψ-stage resolvers (8 traits per ADR-036)** —
    `NerveResolver<H>`, `ChainComplexResolver<H>`,
    `HomologyGroupResolver<H>`, `CochainComplexResolver<H>`,
    `CohomologyGroupResolver<H>`, `PostnikovResolver<H>`,
    `HomotopyGroupResolver<H>`, `KInvariantResolver<H>`. Per-value
    byte-buffer content providers for the 8 resolver-bound ψ-Term
    variants per ADR-035. Sealed via `__sdk_seal::Sealed`; only the SDK
    `resolver!` macro emits impls.

2.  **Foundation’s bridge Observable-category resolvers** —
    `ObservableResolver<H>` (root) plus per-category subclasses
    (`StratumObservableResolver<H>`, `MetricObservableResolver<H>`,
    `PathObservableResolver<H>`, `ReductionObservableResolver<H>`,
    `CatastropheObservableResolver<H>`,
    `CurvatureObservableResolver<H>`, `HolonomyObservableResolver<H>`)
    plus per-specialization subclasses. Per-Observable-category content
    providers for the bridge surface. Open trait surface — applications
    provide impls directly.

3.  **Foundation’s user-surface morphism resolvers** —
    `TransformResolver<H>`, `IsometryResolver<H>`,
    `EmbeddingResolver<H>`, `ActionResolver<H>`,
    `CompositionResolver<H>`, etc. Per-morphism-class content providers.
    Open trait surface.

4.  **Ontology `resolver:Resolver` hierarchy** — `resolver:Resolver`
    supertype ("A strategy for resolving a type declaration into a
    partition of the ring") with subclasses spanning
    `resolver:DihedralFactorizationResolver`,
    `resolver:CanonicalFormResolver`, `resolver:EvaluationResolver`,
    `resolver:CompletenessResolver`, `resolver:WittLevelResolver`,
    `resolver:SessionResolver`, `resolver:TypeSynthesisResolver`,
    `resolver:IncrementalCompletenessResolver`,
    `resolver:MonodromyResolver`, `resolver:JacobianGuidedResolver`,
    `resolver:SuperpositionResolver`, `resolver:GroundingAwareResolver`,
    `resolver:MeasurementResolver`,
    `resolver:TowerCompletenessResolver`,
    `resolver:InhabitanceResolver`, `resolver:ResidualVerdictResolver`,
    `resolver:MultiplicationResolver`, `resolver:HomotopyResolver`,
    `resolver:ModuliResolver`, etc. Conceptual resolution-strategy
    specifications at the ontology layer. Not surfaced as foundation
    traits.

The four families share the term "resolver" but represent different
abstractions operating at different layers. Without an explicit wiki
commitment, applications navigating the substrate cannot disambiguate
which "resolver" surface their impls target or how the families relate.

**Decision**: ADR-039 commits two coupled amendments:

**(1) Inhabitance verdict realization through the canonical k-invariants
branch.** For typed feature hierarchies whose admission relations are
structurally inhabitance questions, the canonical k-invariants branch’s
output realizes the ontology’s three-primitive verdict structure:

- **Positive verdict.** A successful `Grounded<Output>` IS a
  `cert:InhabitanceCertificate` envelope. Three witness coordinates
  derive from the catamorphism’s ψ-chain output:

  - The κ-label (the `Term::KInvariants` emission at the ψ_9 stage per
    ADR-035) IS the **structural witness** of inhabitance at
    homotopy-classification granularity. The κ-label classifies the
    constraint nerve’s homotopy type up to weak equivalence — it is a
    representative of an equivalence class of satisfying value tuples
    sharing the same homotopy type.

  - The concrete `cert:witness` ValueTuple IS derivable at the ψ_1
    stage: a 0-simplex of `Term::Nerve`'s SimplicialComplex emission IS
    a concrete satisfying value tuple in the carrier. Applications
    consuming `Grounded<Output>` as `cert:InhabitanceCertificate`
    materialize the concrete ValueTuple from the ψ_1 stage’s 0-simplices
    through their NerveResolver impl’s exposed witness selector.

  - `cert:searchTrace` IS `Grounded::derivation().replay()` (the trace
    recoverable from the catamorphism’s output per ADR-019’s anamorphism
    dual). The trace populates the `trace:InhabitanceSearchTrace`'s
    `derivation:InhabitanceStep` sequence with the catamorphism’s
    per-variant fold-rule traversal across the canonical k-invariants
    branch.

- **Negative verdict.** A catamorphism failure `Err(PipelineFailure)`
  whose structural cause is "the constraint nerve has empty Kan
  completion (no value in the carrier satisfies the declared constraint
  conjunction)" realizes a `cert:InhabitanceImpossibilityCertificate`
  envelope. The structural-reason payload IS
  `proof:InhabitanceImpossibilityWitness`; the witness’s
  `proof:contradictionProof` is the canonical-form encoding of the
  catamorphism’s failure trace (the sequence of ψ-stage evaluations that
  determined the constraint set’s unsatisfiability), suitable for Lean 4
  by-contradiction reconstruction.

The κ-label and `cert:witness` are different witness granularities: the
κ-label classifies an equivalence class of satisfying value tuples up to
homotopy-type-equivalence; `cert:witness` is a specific representative
ValueTuple drawn from that equivalence class. Both are valid witnesses
of inhabitance; the canonical k-invariants branch produces both — the
κ-label as its terminal output (ψ_9), and concrete ValueTuple
representatives as 0-simplices of the constraint nerve (ψ_1).
Applications consuming the verdict envelope select the witness
granularity their use case requires.

The mapping is structural, not nominal. `Grounded<Output>` and
`Err(PipelineFailure)` are the catamorphism’s success/failure envelopes;
the ontology’s `cert:InhabitanceCertificate` /
`cert:InhabitanceImpossibilityCertificate` are the verdict-envelope
vocabulary; the κ-label, the SimplicialComplex’s 0-simplices, and the
catamorphism’s recoverable trace are the structural witnesses that flow
into the verdict envelopes' payload properties. The framework’s
verifiability commitment per ADR-001 + ADR-019 is preserved end-to-end
without new substrate machinery — the verdict envelope IS the
catamorphism’s success/failure envelope.

An application’s `NerveResolver<H>` impl per ADR-036 MAY consult the
ontology’s `predicate:InhabitanceDispatchTable` to route its internal
dispatch through the three rule arms (`TwoSatDecider`, `HornSatDecider`,
`ResidualVerdictResolver` per the three rules' declared targets). The
dispatch table is a resolution-strategy specification at the ontology
layer; the application’s NerveResolver impl’s choice of internal decider
is a design decision, not a substrate requirement.

**(2) Four-family resolver landscape mapping.** The four resolver-trait
families coexist as parallel resolution categories operating at
different layers, **not in a subclass/specialization relationship**.
Each family addresses a distinct architectural concern:

| Family                                       | Surface                                                                                                 | Role                                                                                    | Discipline                                                          |
|----------------------------------------------|---------------------------------------------------------------------------------------------------------|-----------------------------------------------------------------------------------------|---------------------------------------------------------------------|
| \(1\) Pipeline ψ-stage resolvers             | 8 traits per ADR-036 (`NerveResolver<H>`, …, `KInvariantResolver<H>`)                                   | Per-value byte-buffer content provision for resolver-bound ψ-Term variants per ADR-035. | Sealed via `__sdk_seal::Sealed`; SDK `resolver!` macro emits impls. |
| \(2\) Bridge Observable-category resolvers   | `ObservableResolver<H>` root plus per-category plus per-specialization                                  | Per-Observable-category content provision for the bridge surface.                       | Open trait surface; applications provide impls directly.            |
| \(3\) User-surface morphism resolvers        | `TransformResolver<H>`, `IsometryResolver<H>`, etc.                                                     | Per-morphism-class content provision for the user surface.                              | Open trait surface.                                                 |
| \(4\) Ontology `resolver:Resolver` hierarchy | 20+ class declarations (`resolver:DihedralFactorizationResolver`, `resolver:InhabitanceResolver`, etc.) | Conceptual resolution-strategy specifications.                                          | Closed-catalog ontology; not surfaced as foundation traits.         |

The four families share the term "resolver" because each performs
**resolution** — mapping abstract structural elements to concrete
operational outputs — at its respective layer. They do not stand in a
subclass relationship. Family (1) provides per-value content for the
canonical ψ-chain; family (2) provides per-Observable content for the
bridge surface; family (3) provides per-morphism content for the user
surface; family (4) names resolution-strategy concepts in the ontology
that impls in families (1)–(3) MAY consult internally.

The wiki commits explicit layer-naming in normative prose: when
discussing per-ψ-stage content provision, the wiki names the ADR-036
traits explicitly by family (1); when discussing per-Observable-category
content provision, the wiki names the bridge traits by family (2); etc.
The ontology’s `resolver:`-namespace IRIs are referenced explicitly when
discussing resolution strategies at the ontology layer. The four
surfaces are kept distinct in normative wiki prose. Conflation between
layers is the disambiguation hazard ADR-039 names.

**Consequences**: Applications whose admission relations are inhabitance
questions have a committed architectural mapping: the canonical
k-invariants branch IS the verdict mechanism; `Grounded<Output>` IS the
positive-verdict envelope; `Err(PipelineFailure)` IS the
negative-verdict envelope; the κ-label IS the structural
(homotopy-classification) witness; the SimplicialComplex’s 0-simplices
ARE concrete ValueTuple witnesses; the catamorphism’s recoverable trace
IS the audit trail. No new substrate machinery is introduced.

The four-family resolver landscape is a vocabulary commitment. The wiki
keeps the eight ADR-036 trait names (`NerveResolver<H>`, etc.) for
family (1). Families (2) and (3) are foundation’s open bridge and user
surfaces, addressed by other ADRs (ADR-022 D4 + downstream bridge ADRs).
Family (4) is the ontology’s closed-catalog resolution-strategy
vocabulary, consulted by impls in families (1)–(3) per application
design.

**Rejected alternative 1**: Surface `resolver:InhabitanceResolver` as a
9th substrate-level resolver trait + `Term::Inhabitance` variant +
grammar form G30. Rejected — duplicates the canonical k-invariants
branch’s verdict mechanism. The κ-label of the canonical k-invariants
branch IS the structural witness of inhabitance; the SimplicialComplex’s
0-simplices ARE concrete witness ValueTuples; the catamorphism’s trace
IS the audit trail. A separate substrate-level `InhabitanceResolver`
would split the verdict semantics across two substrate paths and force
applications to choose between them. The canonical k-invariants branch
is the architectural commitment for verdict production;
`resolver:InhabitanceResolver` is a resolution-strategy specification
the application’s NerveResolver MAY consult internally per
`predicate:InhabitanceDispatchTable`.

**Rejected alternative 2**: Map the κ-label directly to `cert:witness`
(treating the κ-label as the ValueTuple). Rejected — `cert:witness`
ranges over `schema:ValueTuple` (a concrete value tuple); the κ-label is
a homotopy classification (an equivalence class up to weak equivalence).
The two are different witness granularities and the architectural
commitment names both explicitly. The κ-label is the **structural**
witness; the 0-simplex from `Term::Nerve` is the **concrete** witness;
both flow into the `cert:InhabitanceCertificate` envelope’s payload.

**Rejected alternative 3**: Rename the wiki’s ADR-036 traits (e.g., to
`NerveProvider<H>`, `ChainComplexProvider<H>`, etc.) to eliminate the
term-collision with the ontology’s `resolver:Resolver` hierarchy.
Rejected — major API break for foundation and all applications. The
layer-naming disambiguation in clause (2) above is sufficient to clarify
the architecture without renaming. The four families' shared term
reflects the fact that all four perform **resolution**; the
disambiguation is by layer, not by name.

**Rejected alternative 4**: Surface the entire `resolver:`-namespace’s
hierarchy as a parallel substrate-level resolver-trait family (one
foundation trait per ontology subclass). Rejected — explodes the
substrate’s trait surface (20+ ontology subclasses each gaining a
foundation trait); collides with ADR-036’s per-ψ-stage decomposition and
ADR-022 D4’s bridge surface; serves no architectural purpose beyond
exhaustive mirroring. The ontology’s resolver hierarchy is a
closed-catalog vocabulary at the ontology layer; foundation’s traits are
substrate-level decompositions at the implementation layer; the two have
different roles and stay independent.

**Rejected alternative 5**: Restrict the verdict-realization mapping to
applications that opt in via a marker trait (e.g.,
`InhabitanceAdmissionRelation` on `PrismModel`). Rejected — the mapping
is universal: for any typed feature hierarchy whose admission relation
is structurally an inhabitance question (any application whose
`ConstraintRef::Bound` constraints define a satisfiability surface), the
canonical k-invariants branch’s output realizes the verdict structure.
The architecture does not require applications to opt in; the
realization is structural to the framework’s verifiability commitment
per ADR-001 + ADR-019.

## ADR-040 — `type:LexicographicLessEqBound` — 7th `BoundShape` individual for byte-sequence-valued observables (substrate amendment under ADR-013/TR-08)

**Status**: Accepted.

**Context**: `observable:AxisProjectionObservable` per ADR-038 admits
declarative encoding of axis-realized admission relations through
`ConstraintRef::Bound`. Byte-sequence-valued observables
(`AxisProjectionObservable` plus any future byte-sequence-valued
Observable) and integer-valued observables (HammingMetric,
DerivationDepthObservable, etc.) have **structurally different**
comparison semantics. The closed catalog declares the structural shape
of the admission relation; the application’s ψ_1 NerveResolver consumes
the constraint declaration to construct the simplicial complex. The
catalog primitive’s comparison semantics must be determinable from the
catalog declaration alone, so the resolver does not dispatch on
observable type. A single polymorphic primitive would push comparison
dispatch into the resolver and weaken the catalog’s expressiveness;
distinct primitives keep dispatch in the catalog.

**Decision**: ADR-040 commits one amendment under ADR-013/TR-08’s
substrate-amendment-via-foundation rule:

**`type:LexicographicLessEqBound` joins the closed `BoundShape`
catalogue.** Foundation declares the new individual in its `type`
namespace:

    Individual {
        id: "https://uor.foundation/type/LexicographicLessEqBound",
        label: "LexicographicLessEqBound",
        comment: "A BoundShape whose predicate form is observable(datum) <= bound,
                  with byte-sequence comparison under the canonical big-endian
                  unsigned ordering convention: for fixed-length sequences, this
                  is identical to lexicographic order; for variable-length
                  sequences, the convention is lexicographic with
                  shorter-prefixed-sequences-less-than-longer-sequences-with-matching-prefix.
                  Distinguished from type:LessEqBound, which is restricted to
                  integer-valued observables. Use LexicographicLessEqBound for
                  byte-sequence-valued observables (observable:AxisProjectionObservable
                  per ADR-038 plus any future byte-sequence-valued Observable);
                  use LessEqBound for integer-valued observables (HammingMetric,
                  DerivationDepthObservable, etc.). The two are structurally
                  distinct catalog primitives — the catalog declaration alone
                  determines the comparison semantics; the resolver does not
                  need to dispatch on observable type.",
        bound_kind: "https://uor.foundation/type/BoundShape",
    }

`type:LessEqBound` is restricted to integer-valued observables;
`type:LexicographicLessEqBound` is the byte-sequence-comparison
primitive. The closed `BoundShape` catalogue contains 7 individuals:
`EqualBound`, `LessEqBound`, `GreaterEqBound`, `RangeContainBound`,
`ResidueClassBound`, `AffineEqualBound`, `LexicographicLessEqBound`.

`ConstraintRef::Bound.args_repr` canonical-string-form encoding rules
for `AxisProjectionObservable` per ADR-038 are unchanged; the catalog’s
`bound_shape_iri` field on the `ConstraintRef::Bound` declaration
carries `…​/LexicographicLessEqBound` when the observable is
byte-sequence-valued and `…​/LessEqBound` when integer-valued.

If a future totally-ordered value type with comparison semantics
distinct from integer `⇐` and lexicographic byte-sequence ordering is
introduced through ADR-013/TR-08 substrate amendment, it lands as its
own distinct `BoundShape` catalog primitive, not as a semantic extension
of `LessEqBound` or `LexicographicLessEqBound`. The architectural
commitment: each totally-ordered value type whose comparison semantics
differ from those the catalog already realizes gets its own catalog
primitive at the ADR-013/TR-08 amendment boundary.

**Bound-shape-to-`ObservablePredicate`-impl correspondence**. Each
`BoundShape` individual in the closed catalog has a corresponding
foundation-published `ObservablePredicate` impl realizing the predicate
semantics the bound shape names. `type:LessEqBound` is realized by
foundation’s existing integer-typed `ObservablePredicate` impls (per the
variants ADR-049 commits whose predicate form is integer-valued
comparison). `type:LexicographicLessEqBound` is realized by
`LexicographicLessEqThreshold` — a new `ObservablePredicate` impl
committed alongside this ADR in the foundation `observable` module:

``` rust
/// Byte-sequence threshold observable per
/// `observable:ValueThresholdObservable` (ADR-040). Predicate form:
/// `(digest as big-endian unsigned integer) <= (target as
/// big-endian unsigned integer)`. The target byte sequence IS the
/// argument; the predicate's accept_prob under U1 is
/// `(target_int + 1) / 2^(8 * width)`.
pub struct LexicographicLessEqThreshold {
    pub target: &'static [u8],
}
```

`LexicographicLessEqThreshold` is the canonical search-cost commitment
realization: it consumes the target byte sequence as the bound’s
argument and evaluates the predicate by big-endian-unsigned comparison
of the digest against the target. Its `accept_prob` reading under U1 is
the target’s normalized integer value `(target_int + 1) / 2^(8·width)` —
the target byte sequence directly carries the acceptance probability
rather than the probability being derivable from a structural-property
type. This is the predicate form ADR-040 implicitly named when it
committed `LexicographicLessEqBound`; making the correspondence explicit
closes the catalog hole between the bound-shape primitive and its
operational realization.

The bound-shape-to-predicate-impl correspondence is the substrate’s
**dispatch table**: a `ConstraintRef::Bound` declaration with
`bound_shape_iri = "…/LexicographicLessEqBound"` and `args_repr`
encoding a byte-sequence target dispatches at evaluation to the
`LexicographicLessEqThreshold` predicate impl with the
canonical-string-form-decoded target byte sequence. The dispatch is
catalog-driven; the application’s ψ_1 NerveResolver consumes the
constraint declaration uniformly across bound-shape kinds, and the
catamorphism’s commitment-evaluation per ADR-048 dispatches to the
predicate impl the bound shape names.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**.
Foundation declares the new `BoundShape` individual
(`LexicographicLessEqBound`) in `spec/src/namespaces/type_.rs` and the
corresponding `LexicographicLessEqThreshold` `ObservablePredicate` impl
in the foundation `observable` module under a new
`observable:ValueThresholdObservable` taxonomy subclass per ADR-038’s
rule (parallel in role to the `observable:SpectralObservable` subclass
added by ADR-049 — both extend the closed Observable taxonomy with a new
top-level subclass derived from an architectural need not covered by the
original seven categories). Foundation revises `type:LessEqBound`'s
comment to restrict it to integer-valued observables (removing the
byte-sequence semantic-extension language per ADR-038 clause (2)). The
wire-format version constant bumps for the schema amendment. The closed
`BoundShape` catalogue is now 7 individuals.

**Consequences**: Typed feature hierarchies whose admission relations
express as "the axis-realized projection of typed sites is bounded by a
target byte sequence" declare their admission relation through
`ConstraintRef::Bound` with
`observable_iri = "…​/AxisProjectionObservable"` per ADR-038 and
`bound_shape_iri = "…​/LexicographicLessEqBound"` per this ADR. The
catalog declaration alone determines the comparison semantics; the
application’s ψ_1 NerveResolver consumes the constraint declaration and
constructs the simplicial complex over the byte-sequence comparison
directly — no observable-type dispatch in the resolver.

The architectural commitment is to catalog-level disambiguation: each
`BoundShape` primitive has unambiguous semantics that the resolver
realizes uniformly. Each totally-ordered value type whose comparison
semantics differ from integer `⇐` gets its own catalog primitive.

**Rejected alternative 1**: Use a single polymorphic-LessEqBound
primitive that requires resolvers to dispatch on observable type.
Rejected — the closed catalog should declare the structural shape of the
admission relation in full, including the comparison semantics; pushing
comparison dispatch into the resolver weakens the catalog’s
expressiveness and complicates resolver implementations. Distinct
primitives keep the catalog declaration self-contained.

**Rejected alternative 2**: Add a `comparison_kind` field to every
`ConstraintRef::Bound` variant carrying an explicit "integer" or
"byte-sequence" tag. Rejected — adds a parallel discriminator mechanism
that duplicates information already carried by the `bound_shape_iri`
field; the cleaner approach is to use distinct `BoundShape` primitives
so the IRI itself is the discriminator.

**Rejected alternative 3**: Replace `LessEqBound` with
`LexicographicLessEqBound` everywhere (treating byte-sequence comparison
as the primitive form and integer comparison as a special case).
Rejected — integer-valued observables are pervasive (HammingMetric,
DerivationDepthObservable, etc.); restating their existing comparison
rule in byte-sequence terms is an unnecessary change that complicates
the catalog’s read for the integer-valued case. Both primitives coexist.

**Rejected alternative 4**: Add `LexicographicLessEqBound` as a subclass
of `LessEqBound` (treating it as a specialization). Rejected —
`BoundShape` is a closed-catalog of individuals, not a class hierarchy.
Subclassing within the catalog would introduce a meta-level relationship
that the existing 6 individuals don’t have; flat catalog structure is
preserved.

**Rejected alternative 5**: Defer `LexicographicLessEqBound` to a future
amendment. Rejected — applications whose admission relations involve
axis-realized projections depend on catalog-level disambiguation of
byte-sequence comparison; deferring it defers the architecture’s
verifiability commitment for that class of applications.

## ADR-041 — Typed-coordinate resolver carriers: zero-allocation newtype wrappers preserving ψ-stage output typing

**Status**: Accepted. **Carrier byte-widths derived per ADR-060.** The
typed-coordinate carriers (`SimplicialComplexBytes`,
`ChainComplexBytes`, …, `KInvariantsBytes`) remain
`#[repr(transparent)]` newtype views preserving ψ-stage output typing;
ADR-060 changes only their **byte-width sizing** — each stage’s width
derives from a foundation `const fn` (`nerve_carrier_bytes::<B>()`, …)
computing structural-count × foundation-fixed per-element wire width,
rather than from a removed \*\_OUTPUT_BYTES_MAX `HostBounds` ceiling.
The carriers are constructed over the source-polymorphic
`` TermValue’s backing bytes (a resolver emitting `Borrowed ``/`Stream`
exposes its carrier through the same typed-view discipline). The
type-system discrimination of ψ-stage outputs is unchanged.

**Context**: ADR-036 committed the uniform writer-style byte-buffer
surface for the eight ψ-stage resolver traits:
`fn resolve(&self, input: &[u8], out: &mut [u8]) → Result<usize, ShapeViolation>`.
The byte-buffer surface was chosen over typed \*Record\<H\> returns to
avoid per-stage allocation in the catamorphism’s evaluation environment
(ADR-036 Rejected alternative 2). The architectural concern was: typed
returns would force allocation; byte buffers thread between ψ-stages
with zero allocation.

The byte-buffer surface is correct on the allocation dimension but
incomplete on the type-system dimension. As ψ-stage outputs flow between
resolvers — `Term::Nerve`'s output flows to `Term::PostnikovTower`'s
input; `Term::ChainComplex`'s output flows to `Term::HomologyGroups`'s
input — the type system has no way to distinguish `SimplicialComplex`
bytes from `ChainComplex` bytes from `HomologyGroups` bytes. All are
`&[u8]`. The catamorphism’s per-variant fold-rules can pass arbitrary
bytes from any prior stage as input to any subsequent stage; mismatches
would only surface as `ShapeViolation`s at evaluation time, not at
compile time.

Without typed carriers, ψ-stage outputs lose typing under a byte-flat
carrier; resolvers cannot distinguish their expected input shape from
arbitrary bytes; the type system cannot enforce that `NerveResolver`'s
output flows only to
`PostnikovResolver`/`` ChainComplexResolver’s input (and not to `KInvariantResolver ``'s
input by mistake). The application must trust the catamorphism to thread
the right bytes between the right stages — a runtime invariant the type
system should enforce statically.

A middle ground exists between byte-flat &\[u8\] and allocation-forcing
\*Record\<H\>: newtype wrappers around byte slices that carry no runtime
state beyond the slice itself, but distinguish ψ-stage outputs at the
type level. pub struct SimplicialComplexBytes\<'a\>(pub &'a \[u8\]) is
zero-cost at runtime (a &\[u8\] with a typed wrapper) and provides the
type-system discrimination ADR-036’s byte-flat surface lacks.

**Decision**: ADR-041 commits the typed-coordinate carrier mechanism for
ψ-stage resolvers:

**(1) Foundation declares one zero-allocation typed carrier per ψ-stage
output shape.** Each carrier is a `#[repr(transparent)]` newtype
wrapping a byte slice:

``` rust
/// ψ_1 output: byte serialization of a SimplicialComplex.
#[repr(transparent)]
pub struct SimplicialComplexBytes<'a>(pub &'a [u8]);

/// ψ_2 output: byte serialization of a ChainComplex.
#[repr(transparent)]
pub struct ChainComplexBytes<'a>(pub &'a [u8]);

/// ψ_3 output: byte serialization of HomologyGroups.
#[repr(transparent)]
pub struct HomologyGroupsBytes<'a>(pub &'a [u8]);

/// ψ_4 output: byte serialization of BettiNumbers.
#[repr(transparent)]
pub struct BettiNumbersBytes<'a>(pub &'a [u8]);

/// ψ_5 output: byte serialization of a CochainComplex.
#[repr(transparent)]
pub struct CochainComplexBytes<'a>(pub &'a [u8]);

/// ψ_6 output: byte serialization of CohomologyGroups.
#[repr(transparent)]
pub struct CohomologyGroupsBytes<'a>(pub &'a [u8]);

/// ψ_7 output: byte serialization of a PostnikovTower.
#[repr(transparent)]
pub struct PostnikovTowerBytes<'a>(pub &'a [u8]);

/// ψ_8 output: byte serialization of HomotopyGroups.
#[repr(transparent)]
pub struct HomotopyGroupsBytes<'a>(pub &'a [u8]);

/// ψ_9 output: byte serialization of KInvariants — the κ-label.
#[repr(transparent)]
pub struct KInvariantsBytes<'a>(pub &'a [u8]);
```

Each carrier is `#[repr(transparent)]` so the layout is identical to
`&[u8]`; the type wrapper is purely compile-time. Zero runtime cost;
zero allocation; full type-system discrimination.

**(2) The eight ψ-stage resolver traits' `resolve` method signatures
take the prior stage’s typed carrier as input and produce the current
stage’s typed-carrier byte representation as output.** The byte-buffer
writer surface is preserved for the output (zero-allocation byte
serialization); the input is typed:

``` rust
pub trait NerveResolver<H: Hasher> {
    /// ψ_1: value bytes → SimplicialComplex serialization.
    /// `input` is the per-value byte sequence (the typed-feature-hierarchy
    /// input bytes, not a prior ψ-stage's output, so its type is &[u8]).
    fn resolve(&self, input: &[u8], out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait ChainComplexResolver<H: Hasher> {
    /// ψ_2: SimplicialComplex → ChainComplex serialization.
    fn resolve(&self, input: SimplicialComplexBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait HomologyGroupResolver<H: Hasher> {
    /// ψ_3: ChainComplex → HomologyGroups serialization.
    fn resolve(&self, input: ChainComplexBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait CochainComplexResolver<H: Hasher> {
    /// ψ_5: ChainComplex → CochainComplex serialization.
    fn resolve(&self, input: ChainComplexBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait CohomologyGroupResolver<H: Hasher> {
    /// ψ_6: CochainComplex → CohomologyGroups serialization.
    fn resolve(&self, input: CochainComplexBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait PostnikovResolver<H: Hasher> {
    /// ψ_7: SimplicialComplex → PostnikovTower serialization (Kan-completion
    /// + truncation tower).
    fn resolve(&self, input: SimplicialComplexBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait HomotopyGroupResolver<H: Hasher> {
    /// ψ_8: PostnikovTower → HomotopyGroups serialization.
    fn resolve(&self, input: PostnikovTowerBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}

pub trait KInvariantResolver<H: Hasher> {
    /// ψ_9: HomotopyGroups → KInvariants (κ-label) serialization.
    fn resolve(&self, input: HomotopyGroupsBytes<'_>, out: &mut [u8])
        -> Result<usize, ShapeViolation>;
}
```

The `NerveResolver` input remains `&[u8]` because its source is the
per-value byte sequence from the typed feature hierarchy — not a prior
ψ-stage’s output. All other resolver inputs are the typed carrier for
the corresponding prior ψ-stage’s output. Term::Betti's fold-rule (per
ADR-035, resolver-free) reads HomologyGroupsBytes\<'\_\> directly from
the catamorphism’s ψ_3 emission and extracts the BettiNumbers byte
array; the resolver-free fold-rule shape adapts to the typed input
without requiring a BettiResolver trait.

**(3) The catamorphism threads typed carriers between ψ-stages.** The
catamorphism’s per-variant fold-rules per ADR-035 + ADR-029 evaluate
each ψ-Term variant by:

- Evaluating the operand subterm recursively, producing a byte sequence
  in the catamorphism’s scratch buffer (per
  `<B as HostBounds>::*_OUTPUT_BYTES_MAX` per ADR-037).

- Constructing the typed carrier from the byte sequence:
  `SimplicialComplexBytes(&scratch[..len])` (or the equivalent for other
  stages).

- Invoking the corresponding resolver’s `resolve` method with the typed
  carrier as input.

- The resolver writes its output bytes into the next ψ-stage’s scratch
  buffer; the catamorphism wraps that buffer in the appropriate typed
  carrier for the next stage.

The runtime cost is unchanged from ADR-036’s byte-flat surface: the
`#[repr(transparent)]` newtype constructor is a no-op at runtime; the
byte slice flows through the wrapper without copy or allocation. The
type system gains full discrimination of ψ-stage outputs at compile
time.

**(4) Cross-stage composition is type-checked at resolver-impl compile
time.** Application authors writing resolver impls receive typed inputs
they cannot mistake: a PostnikovResolver impl receives
SimplicialComplexBytes\<'\_\> (not ChainComplexBytes\<'\_\> and not
&\[u8\]); its `resolve` body operates on the typed carrier. The Rust
type system rejects mismatched composition at compile time — an attempt
to pass `ChainComplexBytes` to `PostnikovResolver::resolve` is a type
error, not a `ShapeViolation`.

The architectural commitment is to typed carriers between ψ-stages; the
byte-buffer output is preserved (zero allocation); the type system
catches cross-stage mismatches that would previously surface only at
evaluation time.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**.
Foundation declares the nine typed-carrier newtypes in the foundation
pipeline component. Foundation updates the eight ψ-stage resolver trait
signatures to take the prior-stage typed carrier as input. The
catamorphism’s per-variant fold-rules per ADR-035 + ADR-029 adapt to
construct and thread the typed carriers. The wire-format byte
serializations are unchanged (each carrier’s byte layout is the same as
before; only the type wrapper changes); the format-version constant is
unchanged for the type-system-only amendment.

**Consequences**: ψ-stage resolver impls receive typed inputs they
cannot confuse; cross-stage composition is type-checked at compile time;
the architectural commitment that "the catamorphism evaluates the
ψ-chain through one uniform byte-buffer surface" is preserved; ψ-stage
outputs preserve type-system discrimination from the catamorphism’s
evaluation environment to the resolver impl.

The typed-carrier mechanism is **not** a typed return value (typed
returns would force per-stage allocation, which ADR-036’s writer-style
output surface avoids). The carriers are typed **views** into the same
byte buffer the byte-flat surface already used. Zero allocation; full
typing. The writer-style `&mut [u8]` output surface is preserved; only
the input parameter type changes from `&[u8]` to the typed carrier.

**Rejected alternative 1**: Revert to fully typed \*Record\<H\> returns
(the ADR-036 rejected alternative 2 form). Rejected for the same reason
ADR-036 rejected it: typed returns force per-stage allocation in the
catamorphism’s evaluation environment, breaking the architectural
commitment to zero-allocation byte threading.

**Rejected alternative 2**: Use marker traits on the byte-slice type
(e.g., `unsafe trait SimplicialComplex {}`) rather than newtype
wrappers. Rejected — marker traits don’t carry the byte slice as a
struct field; the application would have to thread the slice separately,
defeating the convenience the newtype wrapper provides. Newtype wrappers
are the canonical Rust idiom for zero-cost typing.

**Rejected alternative 3**: Introduce an associated type on each
resolver trait (`type Input;`, `type Output;`) carrying the ψ-stage
shape. Rejected — associated types require resolver impls to bind them,
adding boilerplate without architectural benefit; the typed-carrier
approach is simpler and the byte-layout commitment is preserved at the
type-system level via `#[repr(transparent)]`.

**Rejected alternative 4**: Defer typed carriers to a future amendment,
accepting type-system erasure as a known limitation. Rejected —
type-system discrimination at compile time is materially stronger than
runtime `ShapeViolation` detection. Deferring the commitment leaves
applications unable to enforce ψ-stage composition correctness at
compile time.

**Rejected alternative 5**: Combine typed carriers with
`MaybeUninit`-based output buffers (writing into uninitialized memory).
Rejected — adds `unsafe` complexity to resolver impls; the existing
`&mut [u8]` output surface is safe Rust and the typed-input change is
purely additive at the type-system level.

## ADR-042 — Inhabitance verdict typed surface: `InhabitanceCertificate<T>` / `InhabitanceImpossibilityCertificate` as zero-allocation views over the catamorphism’s Result envelope

**Status**: Accepted.

**Context**: ADR-039 committed the inhabitance verdict realization
mapping: a successful `Grounded<Output>` IS a
`cert:InhabitanceCertificate` envelope (carrying the κ-label as
homotopy-classification structural witness at ψ_9; the concrete
`cert:witness` ValueTuple derivable from `Term::Nerve`'s 0-simplices at
ψ_1; `cert:searchTrace` as `Grounded::derivation().replay()`); an
`Err(PipelineFailure)` realizes a
`cert:InhabitanceImpossibilityCertificate` envelope (carrying
`proof:InhabitanceImpossibilityWitness` as proof payload).

ADR-039’s mapping is **structural** — `Grounded<Output>` IS the
certificate envelope in the sense that the certificate’s payload
coordinates derive from the Grounded’s witness surfaces. But ADR-039
stops short of a typed Rust surface. The application receives
`Result<Grounded<Output>, PipelineFailure>` from `pipeline::run_route`;
to consume the result as a `cert:InhabitanceCertificate` it must
implement the κ-label / witness / search-trace accessors itself for
every typed feature hierarchy.

Without a foundation-declared typed surface, applications consuming the
framework as a verdict producer must re-derive the verdict-envelope
mapping per-application — extracting the κ-label byte slice from the
`Grounded`'s output payload, locating the 0-simplices within the
`Term::Nerve` emission, exposing the trace through
`derivation().replay()` — and each application re-implements the verdict
envelope.

Two coupled needs frame the typed surface: a typed
`InhabitanceCertificate<T>` surface that wraps `Grounded<T>` and exposes
the verdict-envelope coordinates, and an inhabitance-resolver wiring
that lets applications consult `predicate:InhabitanceDispatchTable`
through a foundation-provided helper rather than re-implementing the
dispatch-table consultation inside every NerveResolver impl.

**Decision**: ADR-042 commits the typed-surface wiring for the
inhabitance verdict envelope:

**(1) `InhabitanceCertificate<T>` and
`InhabitanceImpossibilityCertificate` — newtype views over the
catamorphism’s Result envelope.** Foundation declares two
zero-allocation typed views:

``` rust
/// A typed view exposing the verdict-envelope coordinates of a successful
/// catamorphism evaluation per ADR-039. Constructed from `Grounded<T>` via
/// `Grounded::as_inhabitance_certificate(&self)`. Zero allocation;
/// `#[repr(transparent)]` over `&Grounded<T>`.
#[repr(transparent)]
pub struct InhabitanceCertificate<'a, T>(pub &'a Grounded<T>);

impl<'a, T: ConstrainedTypeShape + GroundedShape + IntoBindingValue>
    InhabitanceCertificate<'a, T>
{
    /// The κ-label — the homotopy-classification structural witness at ψ_9
    /// per the canonical k-invariants branch (ADR-035). A byte slice into
    /// the Grounded's output payload at the offset/length the canonical
    /// branch's terminal stage emission writes.
    pub fn kappa_label(&self) -> KInvariantsBytes<'_> {
        // Foundation implementation: locate the Term::KInvariants emission
        // in the Grounded's output payload via the route's Term arena
        // metadata; return a typed-carrier view into the bytes.
    }

    /// The concrete `cert:witness` ValueTuple per ADR-039 — derivable from
    /// `Term::Nerve`'s 0-simplices at ψ_1. Foundation returns a typed view
    /// into the SimplicialComplex 0-simplex byte range; the application
    /// interprets the ValueTuple per its typed-feature-hierarchy's shape.
    pub fn witness(&self) -> WitnessValueTuple<'_> {
        // Foundation implementation: locate Term::Nerve's emission;
        // return the 0-simplex byte range as a typed view.
    }

    /// The `cert:searchTrace` audit trail per ADR-039 — recoverable from the
    /// Grounded via `derivation().replay()` per ADR-019's anamorphism dual.
    pub fn search_trace(&self) -> Trace {
        self.0.derivation().replay()
    }

    /// The `cert:certifiedType` reference — the typed feature hierarchy
    /// the certificate is about.
    pub fn certified_type(&self) -> &'static str {
        <T as ConstrainedTypeShape>::IRI
    }

    /// Access the underlying Grounded.
    pub fn grounded(&self) -> &'a Grounded<T> {
        self.0
    }
}

/// A typed view exposing the `proof:InhabitanceImpossibilityWitness` payload
/// of a catamorphism failure whose structural cause is "the constraint nerve
/// has empty Kan completion" per ADR-039.
pub struct InhabitanceImpossibilityCertificate<'a> {
    failure: &'a PipelineFailure,
    contradiction_proof: &'a [u8],
}

impl<'a> InhabitanceImpossibilityCertificate<'a> {
    /// The `proof:contradictionProof` — the canonical-form encoding of the
    /// catamorphism's failure trace (the sequence of ψ-stage evaluations
    /// that determined the constraint set's unsatisfiability), suitable for
    /// Lean 4 by-contradiction reconstruction.
    pub fn contradiction_proof(&self) -> &[u8] {
        self.contradiction_proof
    }

    /// The underlying PipelineFailure for inspection of other ShapeViolation
    /// metadata.
    pub fn failure(&self) -> &'a PipelineFailure {
        self.failure
    }
}
```

The two typed surfaces are zero-allocation views; they do not own the
underlying data; they expose verdict-envelope coordinates the
catamorphism’s Result envelope already carries. The architectural
commitment per ADR-039 — "the verdict envelope IS the catamorphism’s
success/failure envelope" — is preserved; ADR-042 adds the typed
accessors.

WitnessValueTuple\<'a\> is a typed carrier paralleling ADR-041’s ψ-stage
carriers: \#\[repr(transparent)\] pub struct WitnessValueTuple\<'a\>(pub
&'a \[u8\]). Foundation also declares the conversion accessors on
`Grounded<T>` and `PipelineFailure`:

``` rust
impl<T: ConstrainedTypeShape + GroundedShape + IntoBindingValue> Grounded<T> {
    /// Type-system surface for ADR-039's verdict-realization mapping:
    /// for typed feature hierarchies whose admission relations are
    /// inhabitance questions, view this Grounded as the
    /// cert:InhabitanceCertificate envelope.
    pub fn as_inhabitance_certificate(&self) -> InhabitanceCertificate<'_, T> {
        InhabitanceCertificate(self)
    }
}

impl PipelineFailure {
    /// Type-system surface for ADR-039's negative-verdict realization:
    /// if this failure's structural cause is "the constraint nerve has
    /// empty Kan completion", view it as the
    /// cert:InhabitanceImpossibilityCertificate envelope.
    /// Returns None if the failure has a different structural cause
    /// (capacity-exceeded, shape-violation outside the Kan-completion path,
    /// etc.).
    pub fn as_inhabitance_impossibility_certificate(&self)
        -> Option<InhabitanceImpossibilityCertificate<'_>>
    { /* ... */ }
}
```

**(2) `inhabitance::dispatch_through_table` — foundation-provided helper
for `predicate:InhabitanceDispatchTable` consultation.** Per ADR-039
clause (1), an application-supplied `NerveResolver<H>` impl MAY consult
`predicate:InhabitanceDispatchTable` (per
`spec/src/namespaces/predicate.rs`) to route its internal dispatch
through the three rule arms (`TwoSatDecider`, `HornSatDecider`,
`ResidualVerdictResolver`). Foundation provides a helper that abstracts
the dispatch-table consultation:

``` rust
/// Routes an inhabitance-style admission relation through the ontology's
/// predicate:InhabitanceDispatchTable per ADR-039. Application NerveResolver
/// impls call this helper from inside their resolve method to dispatch on
/// the constraint-set shape; the helper returns either a SimplicialComplex
/// byte serialization (positive verdict path) or a ShapeViolation with the
/// canonical-form failure trace (negative verdict path).
pub fn dispatch_through_table<H: Hasher>(
    constraints: &[u8],
    value_bytes: &[u8],
    out: &mut [u8],
) -> Result<usize, ShapeViolation>;
```

The helper’s three rule arms parallel the ontology’s
`predicate:InhabitanceDispatchTable` dispatch rules. The application’s
NerveResolver impl invokes the helper inside its `resolve` body when the
constraint-set shape fits one of the three rule arms; for shapes outside
the dispatch table’s coverage, the application’s NerveResolver
implements the admission-relation logic directly. The helper is opt-in;
resolver impls that don’t consult `predicate:InhabitanceDispatchTable`
need not use it.

**(3) The typed surface is universal, not opt-in.** For **any** typed
feature hierarchy whose admission relations are inhabitance questions
(any application whose `ConstraintRef::Bound` constraints define a
satisfiability surface), the typed-surface accessors
`as_inhabitance_certificate` /
`as_inhabitance_impossibility_certificate` are available. Applications
whose admission relations are **not** inhabitance questions still
receive `Result<Grounded<T>, PipelineFailure>` from
`pipeline::run_route` without obligation to use the typed surface — the
accessors are additional methods, not replacements. The verdict-envelope
reading is the application’s choice.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**.
Foundation declares the InhabitanceCertificate\<'a, T\> and
InhabitanceImpossibilityCertificate\<'a\> typed-view structs, the
WitnessValueTuple\<'a\> carrier, the accessor methods on `Grounded<T>`
and `PipelineFailure`, and the `inhabitance::dispatch_through_table`
helper. The wire format is unchanged (the typed surface is a view layer
over the existing catamorphism’s Result envelope; no new wire-format
types).

**Consequences**: Applications consume the catamorphism’s Result
envelope as the ontology’s three-primitive verdict structure through the
foundation-provided typed surface. ADR-039’s structural mapping is
realized at the Rust type-system level:
Grounded::as_inhabitance_certificate(&self) -\>
InhabitanceCertificate\<'\_, T\> is the typed surface;
PipelineFailure::as_inhabitance_impossibility_certificate(&self) -\>
Option\<InhabitanceImpossibilityCertificate\<'\_\>\> is the typed
negative-verdict surface; `inhabitance::dispatch_through_table` is the
optional `predicate:InhabitanceDispatchTable` consultation helper.

The framework’s verifiability commitment per ADR-001 + ADR-019 is
realized end-to-end through typed surfaces: applications declare their
typed feature hierarchy’s admission relations through the closed catalog
(per ADR-038 + ADR-040); the canonical k-invariants branch evaluates
them (per ADR-035 + ADR-041); the typed verdict envelope exposes the
κ-label and concrete witness coordinates (per ADR-042). No
application-layer verdict re-derivation; no per-application accessor
reimplementation.

**Rejected alternative 1**: Make `InhabitanceCertificate<T>` a wholly
new sealed substrate type returned directly from the catamorphism
(alongside or replacing `Grounded<T>`). Rejected — this would split the
catamorphism’s success-envelope vocabulary (`Grounded<T>` for general
success, `InhabitanceCertificate<T>` for inhabitance-style success),
forcing applications to choose between them based on admission-relation
shape. The view-layer approach keeps `Grounded<T>` as the universal
success envelope and adds the typed view for inhabitance-style
consumption.

**Rejected alternative 2**: Require applications to declare an
`InhabitanceAdmissionRelation` marker trait on their `PrismModel` impl
to enable the typed accessors. Rejected — the typed accessors are
zero-cost views available universally; marker-trait gating adds
boilerplate without architectural benefit. Applications whose admission
relations are not inhabitance questions simply don’t call the typed
accessors.

**Rejected alternative 3**: Expose `InhabitanceCertificate<T>` as a
heap-allocated owned type rather than a borrowed view. Rejected — heap
allocation in the carrier path violates \#\![no_std\] posture; the view
layer is zero-allocation by construction (`#[repr(transparent)]` over
`&Grounded<T>`).

**Rejected alternative 4**: Surface `resolver:InhabitanceResolver` as a
parallel foundation trait (separate from `NerveResolver`) that
applications implement explicitly for inhabitance-style admission
relations. Rejected — ADR-039 Rejected alternative 1 already addressed
this: the canonical k-invariants branch IS the verdict mechanism;
introducing a parallel substrate-level resolver trait splits the verdict
semantics across two substrate paths. The
`inhabitance::dispatch_through_table` helper provides the
`predicate:InhabitanceDispatchTable` consultation without surfacing a
new resolver trait.

**Rejected alternative 5**: Defer the typed surface to a future
amendment, accepting per-application accessor reimplementation as a
known limitation. Rejected — the typed surface is a small additive
commitment; deferring it forces per-application reimplementation of
accessor logic foundation can provide once.

## ADR-043 — Iterative-resolution discipline: resolver-internal bounded-search convergence/exhaustion with impossibility-witness emission

**Status**: Accepted.

**Context**: ADR-035 commits the canonical ψ-pipeline
(`ψ_1 → ψ_7 → ψ_8 → ψ_9`) and the ψ-residuals discipline that forbids
σ-residuals (`Term::FirstAdmit`, `Term::AxisInvocation`, byte-comparison
`PrimitiveOp` s) in **verb bodies**. ADR-036 commits the eight resolver
traits whose impls realize each resolver-bound ψ-stage’s typed-carrier
transform. ADR-041 commits the typed-coordinate carriers
(`SimplicialComplexBytes`, …​, `KInvariantsBytes`) that thread between
ψ-stages. ADR-039 commits the verdict realization mapping
(`Grounded<Output>` ⇔ `cert:InhabitanceCertificate`;
`Err(PipelineFailure)` ⇔ `cert:InhabitanceImpossibilityCertificate`).
ADR-040 commits `type:LexicographicLessEqBound` as the
byte-sequence-comparison primitive in the closed `BoundShape` catalogue.

What is unspecified across these ADRs is the load-bearing computation
**inside** a resolver body when the typed-carrier transform requires
bounded-search inhabitance enumeration. Several resolver-bound ψ-stages
— most prominently `ψ_9 KInvariant` whose typed output is the
homotopy-classification κ-label — must materialize the admitting value
of a finite parametric domain against the constraint geometry’s
admission relation. The resolver receives the prior ψ-stage’s typed
carrier (containing the upstream geometry and unpinned-site locations),
iterates candidate values from the domain-parametric finite ring per
ADR-032, evaluates each candidate against the structural admission
relation, and emits the admitting carrier on convergence or the
impossibility witness on domain exhaustion. The wiki references this
pattern obliquely (the `FreeRank` sealed type per ADR-016; `first_admit`
per ADR-034 as a **closure-body** operator; the
`proof:InhabitanceImpossibilityWitness` payload per ADR-039) but does
not canonicalize the resolver-internal iteration discipline as an
architectural commitment. Implementations have therefore re-derived the
discipline informally — a fragility that risks divergent realizations
and obscures the boundary between closure-body restrictions and
resolver-body affordances.

The discipline is structurally distinct from the closure-body
`first_admit` operator. The closure-body `first_admit` is a **typed-iso
surface** construct (ADR-026 G16 + ADR-034) that the catamorphism’s
`Term::FirstAdmit` fold-rule evaluates per ADR-029, lowered by the SDK
macro from the route declaration’s closure body, restricted to
non-verb-body contexts per ADR-035’s ψ-residuals discipline. The
iterative-resolution discipline is a **resolver-internal** mechanism —
bounded iteration inside a resolver impl’s `resolve` method body — that
the catamorphism’s resolver-bound ψ-Term fold-rules per ADR-036 dispatch
to as a single opaque step from the typed-iso surface’s perspective. The
two operate at different layers: closure-body `first_admit` is the
application author’s typed-iso vocabulary; iterative-resolution is the
substrate’s structural-transform realization.

**Decision**: ADR-043 commits the iterative-resolution discipline as the
resolver-internal computational pattern for resolver-bound ψ-stages
whose typed-carrier transform requires bounded-search inhabitance
enumeration. The discipline:

**(1) FreeRank protocol.** The resolver consumes its typed-coordinate
carrier per ADR-041; the carrier encodes the upstream ψ-stage’s
structural geometry (the `SimplicialComplex` nerve at ψ_1’s emission;
the `HomotopyGroups` `π_0` count at ψ_8’s emission; etc.) and the
unpinned-site identifiers — the sites in the constraint geometry’s free
dimension that lack pinning by the upstream stages. `FreeRank` is the
count of unpinned sites in the resolver’s working state at any iteration
step. Per ADR-016, `FreeRank` is one of the four UOR-domain sealed types
in `uor-foundation::enforcement`; the resolver consumes it through the
typed carrier’s structural metadata, not as a value-level argument.

FreeRank decreases monotonically as the resolver pins sites by
successful predicate evaluations. Convergence is `FreeRank = 0` — every
site in the constraint geometry’s free dimension has been pinned, the
typed carrier’s structural-transform output is fully materialized, and
the resolver emits its typed-output bytes (per the resolver trait’s
writer-style signature per ADR-036).

**(2) Bounded-domain enumeration.** The resolver iterates candidate
values over a domain-parametric finite ring per ADR-032. The domain is
**any** `ConstrainedTypeShape` whose `CYCLE_SIZE: u64` per ADR-032 is
bounded — a Witt-level shape (`W{n}::CYCLE_SIZE = 2^n`), a
partition-product / partition-coproduct over Witt-level shapes, or an
application-declared shape with a bounded CYCLE_SIZE. The resolver
introspects the domain’s cardinality through the same
`<DomainTy as ConstrainedTypeShape>::CYCLE_SIZE` introspection the
closure-body `first_admit` lowering per ADR-032 uses, so the resolver
and the closure-body operator consume the same shape-cardinality surface
— at different layers, with structurally-identical introspection.

At each iteration, the resolver assembles a candidate working state by
composing the prior carrier’s pinned sites with the candidate value at
the unpinned-site positions; evaluates the structural admission relation
(per the constraint geometry’s `ConstraintRef::Bound` variant per
ADR-040 — for byte-sequence-comparison admission relations,
`type:LexicographicLessEqBound`); and continues if the relation
evaluates false, terminates if the relation evaluates true (Convergence)
or if the domain is exhausted (Exhaustion). The σ-projection through the
canonical hash axis (`<A as Hasher>::initial().fold_bytes(…​)` per
ADR-022 D5 + ADR-036) is computed inside the iteration when the
admission relation consults the canonical hash axis; the byte-comparison
against the constraint’s bound per ADR-040 is computed inside the
iteration when the admission relation reads
`type:LexicographicLessEqBound`. Both are resolver-body computations,
not verb-body emissions.

**(3) Termination — Convergence vs Exhaustion.** The resolver terminates
iteration on one of two outcomes:

- **Convergence**. The first candidate value for which the admission
  relation evaluates true. The resolver pins the candidate to the
  unpinned-site positions (`FreeRank` decreases to 0); the resolver
  emits the admitting carrier’s bytes through its writer-style
  `out: &mut [u8]` parameter per ADR-036; the return value is
  `Ok(byte_count)` carrying the number of bytes written.

- **Exhaustion**. The domain-parametric finite ring is enumerated to its
  full cardinality without convergence. No candidate value admits; the
  constraint geometry has empty Kan completion (per ADR-039’s
  negative-verdict reading: the carrier of the `ConstrainedType` is
  empty). The resolver returns `Err(ShapeViolation)` carrying the
  canonical
  `https://uor.foundation/proof/InhabitanceImpossibilityWitness` shape
  IRI per ADR-039; the `ShapeViolation` propagates through `Term::Try`
  per ADR-022 D3 G9, surfacing the catamorphism’s failure envelope as
  `Err(PipelineFailure)` whose
  `predicate:InhabitanceImpossibilityCertificate` typed surface per
  ADR-042 carries the `proof:InhabitanceImpossibilityWitness` payload
  with `proof:contradictionProof` as the canonical-form encoding of the
  exhaustion trace.

**(4) Host-boundary retry.** Convergence is the architectural success
outcome; Exhaustion is the architectural unsatisfiability outcome. On
Exhaustion, the catamorphism propagates `Err(PipelineFailure)` to the
application’s `PrismModel::forward(input)` caller; the host boundary
(the application’s caller-side outer loop) may vary the input
**outside** the iterative-resolution domain — by mutating a parameter
that produces a structurally-distinct `MiningTask`-equivalent input, for
which the resolver’s iteration explores a different region of the
domain-parametric finite ring — and re-invoke `forward(input)`. The
retry is host-external: the application chooses whether and how to vary
the input; the catamorphism is invoked afresh for each retry; each
invocation runs the resolver’s iteration over the full domain in the new
input’s context.

The retry mechanism is **not** part of the catamorphism’s structural
commitment. The catamorphism is one structural inference per invocation;
it terminates with Convergence (`Ok(Grounded<Output>)`) or Exhaustion
(`Err(PipelineFailure)`) per the resolver’s iteration outcome. Retry is
the application’s host-boundary affordance — the architectural
commitment ADR-001 calls "structural inference + application-side retry
on unsatisfiability" — not a catamorphism-internal loop.

**(5) Scope boundary with ψ-residuals discipline.** ADR-035’s
ψ-residuals discipline applies to **verb bodies** — the closure-body
expressions consumed by `verb!` and `prism_model!` route declarations,
emitted as Term arena slices via SDK macro expansion per ADR-026.
ADR-043’s iterative-resolution discipline applies to **resolver bodies**
— the `impl <ψ-stage>Resolver<H> for <Impl>` blocks per ADR-036 whose
`resolve` method bodies realize the typed-carrier structural transform.
The two disciplines reside at different layers without contradiction:

- **Verb body**. `Term::FirstAdmit`, `Term::AxisInvocation`,
  `PrimitiveOp::Le`/`Lt`/`Ge`/`Gt`/`Concat` are forbidden per ADR-035.
  The SDK macro’s ψ-residuals walk per ADR-035 rejects emissions at
  proc-macro expansion time. The verb body composes only ψ-Term variants
  (per ADR-035’s canonical `ψ_1 → ψ_7 → ψ_8 → ψ_9` branch and ADR-035’s
  resolver-free ψ_4 Betti); σ-residual constructs are admissible in
  non-verb-body contexts but rejected from typed-iso surface
  declarations.

- **Resolver body**. Bounded iteration over
  `<DomainTy as ConstrainedTypeShape>::CYCLE_SIZE` per ADR-032,
  σ-projection through the canonical hash axis per ADR-022 D5 + ADR-036,
  byte-comparison against `ConstraintRef::Bound` per ADR-040, structural
  admission-relation evaluation, FreeRank decrement,
  impossibility-witness emission per ADR-039 — all are admissible inside
  resolver bodies. The resolver body is the substrate’s mechanism for
  realizing the typed-carrier transform; it is not a closure-body
  expression.

The boundary is structural, not stylistic: closure bodies are the
application’s typed-iso vocabulary that SDK macros lower to Term arena
slices for the catamorphism to fold; resolver bodies are the substrate’s
mechanism for realizing the structural transform that the catamorphism’s
resolver-bound fold-rules dispatch to. The disciplines apply at
different layers; the ψ-residuals discipline does not constrain resolver
bodies, and the iterative-resolution discipline does not constrain
closure bodies.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**: ADR-043
is **not** a substrate amendment in the TR-08 sense. It canonicalizes a
discipline over existing substrate constructs (resolver traits per
ADR-036; typed carriers per ADR-041; `ConstrainedTypeShape::CYCLE_SIZE`
per ADR-032; `ConstraintRef::Bound` per ADR-040;
`proof:InhabitanceImpossibilityWitness` per ADR-039; the
canonical-hash-axis surface per ADR-022 D5 + ADR-036). Foundation
declares no new types, no new traits, no new const values; the wire
format is unchanged; the catamorphism’s evaluation contract is
unchanged. The discipline is a re-statement of how existing substrate
constructs compose inside resolver bodies, made explicit as an
architectural commitment so implementations realize it consistently.

**Consequences**: Resolver-bound ψ-stages whose typed-carrier transform
requires bounded-search inhabitance enumeration realize the transform
through the iterative-resolution discipline. The resolver iterates
candidate values over a domain-parametric finite ring; convergence emits
the admitting carrier; exhaustion emits the impossibility witness; the
host boundary retries with varied input on unsatisfiability. The
catamorphism is one structural inference per invocation, terminating on
Convergence or Exhaustion; the application’s host-boundary retry is
external to the catamorphism’s structural commitment.

The discipline’s scope boundary with ψ-residuals is explicit: verb
bodies are constrained per ADR-035; resolver bodies are unconstrained
beyond the typed-carrier writer-style signature per ADR-036. The
substrate’s structural-transform realization machinery is fully
expressive at the resolver-body layer; the typed-iso surface layer
remains closed to σ-residuals per ADR-035’s commitment to "structural
inference, not enumeration."

**Rejected alternative 1**: Surface the iterative-resolution discipline
as a typed-iso surface construct (a closure-body
`iterate_until_admission(domain, predicate)` operator paralleling
`first_admit`). Rejected — the iterative-resolution discipline is the
substrate’s structural-transform realization for resolver-bound
ψ-stages, not an application-author typed-iso vocabulary. The
closure-body `first_admit` per ADR-034 already covers application-level
bounded-search needs; introducing a parallel closure-body operator that
lowers to a different `Term` variant duplicates ADR-034’s machinery
without architectural benefit. The resolver-body discipline is
structurally distinct from the closure-body operator and operates at a
different layer.

**Rejected alternative 2**: Restrict resolver bodies to a
foundation-vetted vocabulary of computational primitives (a closed
catalog of admissible resolver-body operations). Rejected — resolver
bodies are the substrate’s mechanism for realizing arbitrary
typed-carrier transforms; the structural-transform vocabulary cannot be
pre-enumerated because it spans every application’s typed feature
hierarchy’s admission-relation form. Foundation’s substrate commits the
typed-carrier **interface** (the resolver trait’s writer-style signature
per ADR-036) and the **outcome contract** (Convergence ↔
`Ok(byte_count)`; Exhaustion ↔ `Err(ShapeViolation)` carrying the
impossibility-witness IRI); the resolver body’s **implementation** is
the application’s responsibility, bounded only by the trait’s interface
and outcome contract.

**Rejected alternative 3**: Commit the iterative-resolution discipline
as a foundation-provided default-impl on each resolver trait (a generic
resolver-body template that applications customize via type parameters).
Rejected — the structural-transform realization varies by typed feature
hierarchy; a foundation-provided default-impl would have to be
parametric on the application’s admission-relation form, the constraint
geometry’s pinning protocol, the canonical-hash-axis selection, and the
impossibility-witness emission path. The architectural commitment is to
the discipline’s structural form, not to a generic implementation;
foundation declares the discipline; applications realize it in their
resolver impls per their typed feature hierarchy.

**Rejected alternative 4**: Defer the discipline to the
implementation-runtime override per ADR-026 G16’s three-way
responsibility split. Rejected — ADR-026 G16’s override is for
**strategy** (parallel coset traversal, cancellation policy, cost-budget
enforcement) at the closure-body `first_admit` operator; the
iterative-resolution discipline is a **structural** commitment about how
resolver bodies realize the typed-carrier transform. The two are at
different layers — the override is closure-body-strategy; the discipline
is resolver-body-structure. Conflating them leaves the structural
commitment unmoored.

## ADR-044 — `PartitionProductFields` trait: split-const form for product-shape field metadata

**Status**: Accepted.

**Context**: ADR-033 commits `Term::ProjectField` for product-shape
field-access projection (G20) and specifies the `partition_product!` SDK
macro’s emission to include a `pub const FIELDS` of type &'static
\[(&'static str, u32, u32)\] carrying named-field metadata as
`(field_name, byte_offset, byte_length)` triples. The `prism_model!` and
`verb!` macros consume the const at expansion time to resolve
closure-body field-access expressions (`input.<name>` and
`input.<index>`) per ADR-033’s lowering rules.

Two practical concerns refine ADR-033’s emission shape:

- **Const evaluation cost**. The macro’s name-lookup at expansion time
  evaluates `FIELDS.iter().find(|(n, _, _)| n == &<name>)` to retrieve
  the matching `(byte_offset, byte_length)`. Threading the field name
  through the lookup adds string-comparison cost at proc-macro expansion
  proportional to the number of fields; for product shapes with high
  factor-counts, the cost compounds.

- **Hand-written product shape ergonomics**. Some product shapes do not
  fit the `partition_product!` macro’s bytewise-concatenation form.
  Wire-format composites whose layout is dictated by an external
  protocol (the application’s host-boundary wire format, not the macro’s
  canonical layout) declare a hand-written `ConstrainedTypeShape` impl
  with explicit byte-offset and byte-length per field, plus a
  hand-written `IntoBindingValue` impl computing the layout from the
  wire-format spec. The field-access surface for such hand-written
  shapes wants to participate in the closure-body field-access lowering
  (`input.<name>`) — but ADR-033’s emission shape locks the field
  metadata to macro-emitted form only.

Foundation 0.4.5 refines ADR-033’s emission shape into a
foundation-declared trait whose `FIELDS` and `FIELD_NAMES` consts are
**separate**:

``` rust
pub trait PartitionProductFields {
    /// (byte_offset, byte_length) pairs for each field, in declaration order.
    const FIELDS: &'static [(u32, u32)];

    /// Field names parallel to FIELDS, in declaration order.
    const FIELD_NAMES: &'static [&'static str];
}
```

The split-const form addresses both concerns: name-lookup uses
`FIELD_NAMES.iter().position(|n| n == &<name>)` (a single
string-comparison pass) and indexes `FIELDS[idx]` for the offset/length
(a single positional indexing); hand-written product shapes implement
the trait directly with two parallel arrays that are easier to write and
audit than a single array of triples.

**Decision**: Foundation declares the `PartitionProductFields` trait
with the split-const form above. The `partition_product!` macro per
ADR-033 emits this trait impl alongside the standard
`ConstrainedTypeShape` impl. Hand-written product shapes impl the trait
directly; the `prism_model!` and `verb!` macros consume the trait at
expansion time to resolve closure-body field-access.

**Trait shape requirements**. `FIELDS.len() == FIELD_NAMES.len()`; the
parallel arrays are indexed by position. The `partition_product!` macro
emits the trait impl with this invariant by construction; hand-written
impls are responsible for the invariant (a divergence would be a
closure-body field-access lookup failure at proc-macro expansion time).
The byte-offset and byte-length values are the same as ADR-033 commits
per factor sequence:
`byte_offset[i] = sum_{j<i} <FactorTy_j as IntoBindingValue>::MAX_BYTES`;
`byte_length[i] = <FactorTy_i as IntoBindingValue>::MAX_BYTES`. For
hand-written shapes whose factor sequence is dictated by an external
wire-format spec rather than the macro’s canonical layout, the
byte-offset / byte-length values follow the wire-format spec, not the
macro’s per-factor sequence.

**Proc-macro consumption**. The `prism_model!` and `verb!` macros'
closure-body field-access expansion per ADR-033 reads
`<ReceiverTy as PartitionProductFields>::FIELDS` and
`<ReceiverTy as PartitionProductFields>::FIELD_NAMES` at expansion time.
For `input.<name>` (named-field access), the macro emits:

``` rust
// Pseudocode for proc-macro expansion:
let idx = <ReceiverTy as PartitionProductFields>::FIELD_NAMES
    .iter()
    .position(|n| n == &"<name>")?;
let (byte_offset, byte_length) = <ReceiverTy as PartitionProductFields>::FIELDS[idx];
emit Term::ProjectField { source_index, byte_offset, byte_length };
```

For `input.<index>` (positional-field access), the macro emits the
`Term::ProjectField` variant directly from
`<ReceiverTy as PartitionProductFields>::FIELDS[<index>]`. Either form
lowers to the same `Term::ProjectField` per ADR-033; the trait shape is
the metadata surface, not a new substrate construct.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**: ADR-044
amends ADR-033’s emission shape for the `partition_product!` macro and
declares the `PartitionProductFields` trait as a foundation-declared
metadata surface. Foundation declares the trait; the macro’s emission
shifts from one const-of-triples to two parallel consts on the trait.
The wire format is unchanged (`Term::ProjectField`'s `byte_offset` and
`byte_length` fields are unaffected); the catamorphism’s
`Term::ProjectField` fold-rule per ADR-029 is unchanged; the macro’s
lowering rules per ADR-033 are unchanged. The
substrate-amendment-via-foundation rule covers the new trait
declaration; the wire-format version constant bumps per ADR-013 for the
substrate amendment.

**Consequences**: Product shapes whose layout fits the
`partition_product!` macro’s canonical bytewise-concatenation form emit
the `PartitionProductFields` trait impl automatically through the macro.
Product shapes whose layout follows an external wire-format spec
(composite shapes whose factor sequence is dictated by host-boundary
protocols) implement the trait by hand alongside a hand-written
`ConstrainedTypeShape` + `IntoBindingValue` impl. Both forms participate
in closure-body field-access lowering per ADR-033 without distinction;
the trait surface is uniform.

The split-const form reduces proc-macro expansion cost for
high-factor-count product shapes and improves ergonomics for
hand-written wire-format composites. The ADR-033 typed-iso surface
commitment is preserved end-to-end: applications declare product shapes;
closure-body field-access expressions lower to `Term::ProjectField`; the
catamorphism’s fold-rule evaluates the slice extraction.

**Rejected alternative 1**: Keep ADR-033’s single-array-of-triples form.
Rejected — the practical concerns above (proc-macro expansion cost;
hand-written ergonomics) compound at higher factor-counts and complicate
the foundation’s hand-written-composite usage. The split-const form is
structurally equivalent at the typed-iso surface (closure-body
field-access lowers to the same `Term::ProjectField`) while resolving
both concerns.

**Rejected alternative 2**: Make FIELDS a &'static \[u32\] carrying
alternating offset/length values (a flat array indexed by 2 \*
field_index). Rejected — the `(u32, u32)` tuple form is type-safe in
Rust (the tuple’s two positions are distinguished by type-level
position) where a flat-array form requires per-access `[i * 2]` /
`[i * 2 + 1]` indexing that’s error-prone to write by hand. The tuple
form is the canonical Rust idiom for paired metadata.

**Rejected alternative 3**: Surface the metadata as a foundation-emitted
struct PartitionProductFieldMetadata { name: &'static str, byte_offset:
u32, byte_length: u32 } array. Rejected — equivalent to the rejected
ADR-033 emission shape in expansion cost; the struct-array form trades
tuple-position semantics for named-field semantics but the structural
cost is the same. The split-const form decouples names from
offsets/lengths, which is the architectural concern.

**Rejected alternative 4**: Defer the trait declaration; expect
hand-written product shapes to re-emit the const directly. Rejected —
without a foundation-declared trait, the `prism_model!` and `verb!`
macros cannot consume the metadata uniformly across macro-emitted and
hand-written shapes. The trait declaration is the structural surface the
macros consume; deferring it leaves hand-written shapes outside the
closure-body field-access lowering.

## ADR-045 — `Grounded::tag::<NewTag>()`: zero-cost re-tagging affordance for application-domain Tag binding

**Status**: Accepted.

**Context**: ADR-028 commits `Grounded<T, Tag>` as the catamorphism’s
success-envelope sealed type carrying the route’s evaluation output
value (`output_bytes()`) plus the typed-iso path attestation
(`content_fingerprint()`, `unit_address()`, the `Triad<L>` projection
per the canonical k-invariants branch). The `Tag` parameter is a phantom
marker that distinguishes Groundeds across application-domain contexts:
an application declaring multiple `PrismModel` impls — one per typed
feature hierarchy — receives multiple `Grounded<Output, Tag>` types
parameterized by the application’s domain-distinct Tag markers.

At the catamorphism’s emission point (`pipeline::run_route`'s
`Ok(grounded)` arm), foundation produces a
`Grounded<Output, DefaultTag>` whose Tag parameter is foundation’s
default Tag witness. The application binds its own Tag marker through a
re-tagging step: `grounded.tag::<MyAppTag>()` produces a
`Grounded<Output, MyAppTag>` with the application’s marker bound. The
re-tagging step is structurally a typed projection over the sealed value
(no payload duplication, no allocation); the Tag parameter is a
zero-sized `PhantomData<Tag>` field in `Grounded<T, Tag>`, so rebinding
it is a no-op at runtime.

The affordance is load-bearing for applications that surface
domain-distinct `Grounded` types in their public API (e.g., the
application’s typed witness wrapper
`pub type MyWitness = Grounded<Output, MyAppTag>` consumed by downstream
verifiers, RPC adapters, or test harnesses). Without the re-tagging
affordance, applications would have to choose between (a) exposing
foundation’s `DefaultTag`-parameterized `Grounded` directly (losing the
application-domain marker’s type-system distinction), or (b) wrapping
`Grounded` in an application-side newtype (adding indirection that
doesn’t preserve the seal regime per ADR-011). Re-tagging preserves the
seal regime — the rebinding is a sealed method on `Grounded`; external
code cannot synthesize a `Grounded` with arbitrary Tag values — only
re-tag an existing `Grounded` the application received from `forward()`.

**Decision**: Foundation extends `Grounded<T, Tag>` with the
`tag::<NewTag>()` consuming method:

``` rust
impl<T, Tag> Grounded<T, Tag> {
    /// Re-tag this Grounded with NewTag.
    ///
    /// Consumes `self` and emits a `Grounded<T, NewTag>` with the
    /// requested NewTag binding. Zero-cost: the Tag parameter is a
    /// PhantomData<Tag> field; re-tagging is a structural rebinding
    /// with no payload duplication and no allocation.
    pub fn tag<NewTag>(self) -> Grounded<T, NewTag>
    where
        NewTag: Default,
    {
        // Foundation-internal: rebind PhantomData<Tag> to
        // PhantomData<NewTag> while preserving the seal regime.
        ...
    }
}
```

The method consumes `self` by value (the seal is preserved — the
`Grounded` value is not duplicated; the original `Grounded<T, Tag>` is
moved into the method and the returned `Grounded<T, NewTag>` is the same
sealed value with rebound Tag). The `NewTag: Default` bound is the only
constraint: the rebinding constructs the new `PhantomData<NewTag>` field
by `Default::default()`-equivalent zero-initialization (for marker
types, `PhantomData<NewTag>` is unit-valued regardless of `Default`).

**Sealed method surface per ADR-011 + ADR-028**. The `tag::<NewTag>()`
method is a sealed accessor on `Grounded` — declared by foundation,
callable from any context that holds a `Grounded` value, but only
constructible via the catamorphism’s emission path per ADR-011’s seal
regime. Re-tagging does not introduce a new construction path; it is a
typed projection over the existing sealed value. External code cannot
construct a `Grounded` from scratch with an arbitrary Tag; only re-tag a
`Grounded` the catamorphism emitted (or that a previous re-tagging
produced from a catamorphism emission). The seal-coverage chain (TC-02;
ADR-016) is preserved: every `Grounded` reachable in application code
descends from a catamorphism emission, regardless of how many times its
Tag parameter has been rebound.

**Application-domain Tag binding**. Applications declare domain-distinct
Tag markers as zero-sized struct types implementing `Default`:

``` rust
#[derive(Default, Debug, Clone, Copy)]
pub struct MyAppTag;

pub type MyWitness = Grounded<MyAppOutput, MyAppTag>;

pub fn run_app(input: MyAppInput) -> Result<MyWitness, PipelineFailure> {
    let grounded = <MyAppModel as PrismModel<...>>::forward(input)?;
    Ok(grounded.tag::<MyAppTag>())
}
```

The application’s public API surfaces `MyWitness` (with the
application’s domain-distinct Tag marker); downstream consumers consume
the application-domain Tag-parameterized type. The Tag marker is the
application’s responsibility — foundation provides the rebinding
mechanism, not the Tag declaration vocabulary.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**: ADR-045
adds the `tag::<NewTag>()` consuming method to the existing
`Grounded<T, Tag>` sealed type. Foundation declares the method; the wire
format is unchanged (`Grounded` carries the same `T` output value and
metadata fields per ADR-028; the Tag parameter is `PhantomData<Tag>`
with no wire-format representation); the catamorphism’s emission
contract is unchanged (the catamorphism emits
`Grounded<Output, DefaultTag>`; the application rebinds afterward). The
substrate-amendment-via-foundation rule covers the method addition; no
new types, no new traits, no new wire-format fields.

**Consequences**: Applications surface domain-distinct
`Grounded<Output, MyAppTag>` types in their public API without
sacrificing the foundation-sealed regime. The catamorphism emits
foundation-default-Tag Groundeds; applications rebind to their
domain-distinct Tag at the host-boundary; downstream consumers consume
the application-domain-typed witness. The re-tagging step is zero-cost
(Tag is `PhantomData`, rebinding is a no-op at runtime); the seal regime
is preserved (re-tagging is a sealed method, not a construction path);
the type-system distinction across application-domain Tags is sharp.

The affordance composes with ADR-028’s accessor surface: a
`Grounded<T, MyAppTag>` reached via `tag::<MyAppTag>()` exposes the same
`output_bytes()`, `content_fingerprint()`, `unit_address()`, and
`as_inhabitance_certificate()` accessors per ADR-028 + ADR-042. Tag
rebinding does not affect the metadata accessors — only the type-system
marker.

**Rejected alternative 1**: Surface application-domain Tag binding
through a separate foundation-declared trait `ApplicationTag` that
applications impl and the catamorphism dispatches through. Rejected —
adds a foundation-vetted trait surface for what is structurally a
type-system rebinding, not a runtime dispatch. The PhantomData rebinding
mechanism is the canonical Rust idiom for type-level marker propagation;
introducing a runtime dispatch trait adds machinery without
architectural benefit.

**Rejected alternative 2**: Wrap `Grounded<T, DefaultTag>` in an
application-side newtype
(`pub struct MyWitness(Grounded<T, DefaultTag>)`). Rejected — the
application-side newtype is outside foundation’s seal regime; consumers
of `MyWitness` cannot read the foundation-sealed accessors
(`output_bytes()`, `content_fingerprint()`, etc.) without explicit
re-exposure on the newtype. The re-tagging affordance preserves the seal
regime end-to-end without per-application newtype boilerplate.

**Rejected alternative 3**: Make the Tag parameter mutable on
`Grounded<T, Tag>` (e.g., a `&mut self` `set_tag` method). Rejected —
the `&mut self` form retains the original `Grounded<T, Tag>` value with
a rebound interior, but the Rust type system cannot rebind the
type-level Tag parameter through a mutable reference (the rebinding
requires moving the value to construct the new type-level binding). The
consuming-method form (`self → Grounded<T, NewTag>`) is the only
Rust-idiomatic shape for type-level rebinding.

**Rejected alternative 4**: Expose multiple typed entry points
(`forward_with_tag<Tag>(input) → Result<Grounded<Output, Tag>, PipelineFailure>`)
parameterized by Tag at the model declaration site. Rejected — the
`PrismModel` trait per ADR-020 has a fixed `forward(input)` signature
whose return type is foundation’s default-Tag `Grounded`; parameterizing
the Tag at the model declaration site would add a fifth substrate
parameter to the `PrismModel` trait surface (alongside `H`, `B`, `A`,
`R`), expanding the application-author surface for a concern (Tag
binding) that does not affect the catamorphism’s evaluation.
Post-catamorphism re-tagging is structurally cleaner than per-invocation
Tag parameterization.

## ADR-046 — Resolver-body discipline scope clarification (cross-reference to ADR-035 + ADR-043)

**Status**: Accepted.

**Context**: ADR-035 commits the ψ-residuals discipline that rejects
σ-residuals from **verb bodies** (the closure-body expressions consumed
by `verb!` and `prism_model!` route declarations). ADR-043 commits the
iterative-resolution discipline as the resolver-internal computational
pattern for resolver-bound ψ-stages. Implementations have observed that
the boundary between closure-body restrictions and resolver-body
affordances is sometimes read ambiguously — particularly around: whether
resolver bodies may invoke the canonical hash axis (yes, per ADR-022
D5 + ADR-036); whether resolver bodies may perform byte-comparison
against `ConstraintRef::Bound` (yes, per ADR-040); whether resolver
bodies may iterate over `<DomainTy as ConstrainedTypeShape>::CYCLE_SIZE`
(yes, per ADR-043). The ADR-035 + ADR-043 split makes the discipline
boundary structural, but a single explicit cross-reference helps
implementations read the boundary correctly without re-derivation.

**Decision**: ADR-046 records the discipline-scope boundary as an
explicit architectural commitment, **refined by ADR-056** to recognize
four distinct verb-body categories with their respective scope:

**(1) Route bodies** — the `route` closure body the `prism_model!` macro
emits as the application’s typed-iso surface per ADR-020:

- **Restricted vocabulary**. The ψ-residuals discipline per ADR-035 +
  ADR-056 rejects direct syntactic emissions of `Term::FirstAdmit` (per
  ADR-034), `Term::AxisInvocation` (per ADR-029/030), and
  byte-comparison/concat `PrimitiveOp` s (`Le`, `Lt`, `Ge`, `Gt`,
  `Concat`) from the route closure body. The SDK macro’s ψ-residuals
  walk rejects offending syntactic forms at proc-macro expansion time.

- **Admissible vocabulary**. The closure-body grammar G1–G29 per ADR-022
  D3 + ADR-026 + ADR-033 + ADR-034 + ADR-035 — minus the σ-residual
  constructs — plus verb-call sites to compound verbs declared via
  `verb!` per ADR-024 (the verb’s internal composition is opaque to the
  route body’s discipline walk).

**(2) Compound verb bodies** (declared via `verb!` per ADR-024) and
**(3) axis impl bodies** (declared via `axis!` per ADR-030 + ADR-052 +
ADR-055):

- **Unrestricted vocabulary per ADR-056**. Verb bodies and axis impl
  bodies admit the full substrate vocabulary: every `PrimitiveOp` in the
  post-ADR-053 18-variant catalog (including `Concat`, `Le`, `Lt`, `Ge`,
  `Gt`), every prism operator per ADR-026, `Term::FirstAdmit` per
  ADR-034, `Term::AxisInvocation` per ADR-030, and any other Term
  variant the substrate vocabulary admits.

- **Discipline source**. Substrate-vocabulary closure per ADR-013/TR-08;
  ADR-055’s `SubstrateTermBody` decomposability for axis impl bodies.

- **Fold-fusion through them**. The catamorphism’s per-variant
  fold-rules per ADR-029 inline verb-body and axis-impl-body Term arenas
  at evaluation time per ADR-054 + ADR-055; the byte-comparison /
  byte-concat operations these bodies use are fold-fused into the
  route’s structural evaluation, not exposed as typed-iso-surface
  admission predicates.

**(4) Resolver bodies** (the `impl <ψ-stage>Resolver<H> for <Impl>`
blocks per ADR-036 whose `resolve` method bodies realize the
typed-carrier structural transform):

- **Unrestricted vocabulary**. Resolver bodies are arbitrary Rust
  function bodies bounded only by the resolver trait’s writer-style
  signature per ADR-036
  (`fn resolve(&self, input: <TypedCarrier>, out: &mut [u8]) → Result<usize, ShapeViolation>`)
  and the typed-carrier interface per ADR-041 (`#[repr(transparent)]`
  newtype over `&[u8]`). The body may perform any computation the
  structural-transform realization requires.

- **Admissible patterns**. Bounded iteration over
  `<DomainTy as ConstrainedTypeShape>::CYCLE_SIZE` per ADR-032 + ADR-043
  (the iterative-resolution discipline); σ-projection through the
  canonical hash axis `<A as Hasher>::initial().fold_bytes(…​)` per
  ADR-022 D5 + ADR-036; byte-comparison against `ConstraintRef::Bound`
  per ADR-040 (including `type:LexicographicLessEqBound` for
  byte-sequence comparison); structural admission-relation evaluation;
  FreeRank decrement per ADR-043; impossibility-witness emission via
  `Err(ShapeViolation)` carrying the
  `https://uor.foundation/proof/InhabitanceImpossibilityWitness` shape
  IRI per ADR-039; the `inhabitance::dispatch_through_table` helper per
  ADR-042 for `predicate:InhabitanceDispatchTable` consultation.

The boundary is **structural**, not stylistic. Route bodies are the
application’s typed-iso surface the SDK macro walks for discipline
conformance; compound verbs and axis impl bodies are
substrate-vocabulary compositions the catamorphism’s fold-rules inline
at evaluation time; resolver bodies are the substrate’s mechanism for
realizing the structural transform that the catamorphism’s
resolver-bound fold-rules dispatch to. The four layers compose: the
catamorphism evaluates a route-body-emitted Term arena per ADR-029;
route-body Term references to verbs and axes fold-fuse the verb / axis
Term arenas at evaluation time per ADR-054 + ADR-055; resolver-bound
Term variants per ADR-036 dispatch to resolver impls; resolver impls
realize the typed-carrier transform per ADR-043. ψ-residuals are
forbidden at the route-body syntactic surface (layer 1); fold-fusion is
the canonical pattern at layers 2–3; iterative-resolution is the
canonical pattern at layer 4; all four are correct, at different layers,
without contradiction.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**: ADR-046
is **not** a substrate amendment. It records a cross-reference between
ADR-035 and ADR-043, making the discipline-scope boundary an explicit
architectural commitment instead of an implicit reading. Foundation
declares no new types, no new traits, no new vocabulary; the wire format
is unchanged.

**Consequences**: Implementations read the discipline-scope boundary
unambiguously: closure bodies are restricted per ADR-035; resolver
bodies are unrestricted per ADR-046’s admissible-patterns list. The
proc-macro’s ψ-residuals walk applies only to closure-body expressions;
resolver impls are not subject to the ψ-residuals walk; the boundary is
enforced structurally by the SDK macro recognizing closure-body
expressions only, not resolver impls.

The discipline-scope clarification preserves both prior commitments
without weakening either. The typed-iso surface remains closed to
σ-residuals per ADR-035’s "structural inference, not enumeration"
commitment; the substrate’s structural-transform realization machinery
remains fully expressive per ADR-043’s iterative-resolution discipline.

**Rejected alternative 1**: Re-state the discipline boundary inside
ADR-035 directly rather than as a separate ADR. Rejected — ADR-035 is
the ψ-residuals commitment; ADR-043 is the iterative-resolution
commitment; the boundary between them is a cross-cutting architectural
reading, not a property of either ADR in isolation. A separate ADR
records the boundary explicitly.

**Rejected alternative 2**: Move the discipline-scope reading to chapter
8 (Concepts) as documentation rather than an ADR. Rejected — the
boundary is a load-bearing architectural commitment about how two ADRs
compose, not a conceptual reading. Implementations relying on the
boundary depend on its ADR-level commitment; documentation in chapter 8
is non-normative.

## ADR-047 — σ-projection hardening principle: U1–U6 axioms on canonical-hash-axis impls

**Status**: Accepted.

**Context**: ADR-030 commits the canonical hash axis as the third
substitution position via the `Hasher` trait bound on `AxisTuple` per
ADR-036, with concrete impls provided by the prism-crypto
standard-library sub-crate per ADR-031. The trait carries the
substitution-axis-realized content-addressing function:
`<A as Hasher>::initial().fold_bytes(…​).finalize()`. The architectural
commitment is to the trait surface — any impl satisfying `Hasher`'s
contract (sealed, deterministic, fixed-width output, idempotent) is
admissible as a canonical hash axis selection at the model declaration
site.

What ADR-030 + ADR-031 do **not** state is what structural condition a
`Hasher` impl must satisfy **cryptographically** for the substrate’s
downstream commitments to hold. The catamorphism’s resolver-bound ψ_9
stage per ADR-035 emits a κ-label whose admission relation per ADR-040 +
ADR-046 evaluates a structural inhabitance condition over the
σ-projection’s output bytes. The framework’s verifiability commitment
per ADR-001 + ADR-019 reads as: structural inference, not enumeration.
But this reading is hollow if the σ-projection itself exposes
admission-correlated observable structure on its output — an application
could exploit such structure as a typed-iso surface shortcut, defeating
the architectural commitment to one structural inference per invocation.

The implementer-feedback loop surfaces a concrete need: applications
consuming a `Hasher` impl as the canonical hash axis need a formal
criterion for axis qualification. Without a substrate-level commitment
to the σ-projection’s structural properties, applications must re-derive
the cryptographic-axis-validity argument per application — a
substrate-level concern leaking into the application layer.

**Decision**: ADR-047 commits the **σ-Projection Hardening Principle**
as substrate axiom on `Hasher` impls. A `Hasher` impl qualifies as a
UOR-hardened canonical hash axis (admissible as a model declaration’s
third-position selection per ADR-030) iff it satisfies, under the
random-oracle baseline:

**(U1) Marginal-uniformity.** Every elementary UOR observable on the
σ-projection’s output is distributed as the random-oracle model
predicts. For the canonical 256-bit content-address space (the
σ-projection’s image under a 32-byte hash): the p-adic valuation
`ν_p(σ(x))` is Geometric((p − 1) / p) for every prime p; the
Walsh–Hadamard parity at any non-trivial frequency ω is Bernoulli(1/2).

**(U2) Joint-independence.** For any k-tuple of distinct inputs
(`x_1, …, x_k`) and any joint UOR observable, the joint distribution of
`(σ(x_1), …, σ(x_k))` factorizes as the product of marginals to
cryptographic precision.

**(U3) Admission-orthogonality.** For every UOR observable `f` and every
admission relation `R` of the form `σ(x) ≤ target` (or a structurally
analogous bound per ADR-040’s `BoundShape` catalogue), `f(σ(x))` and
`R(σ(x))` are statistically independent under random-oracle input.

**(U4) Avalanche.** For any fixed input difference Δ ≠ 0, the
distribution of `ν_p(σ(x) ⊕ σ(x ⊕ Δ))` matches the random-oracle
reference for every prime p. Input proximity in the input space does not
transfer to output proximity on the content-address manifold.

**(U5) Autocorrelation-flatness.** Under any structured input sequence
(sequential, arithmetic-progression, etc.), all per-observable
autocorrelations are 0 to within sampling error.

**(U6) Bandwidth-additivity.** For any application-declared admission
relation with PRF probability α, and any collection of K independent
1-bit typed predicates each with PRF probability 1/2, the joint
constraint `C_K(d) ≡ admits(d) ∧ p_1(d) ∧ … ∧ p_K(d)` satisfies
`P(C_K(σ(x))) = α · 2^-K · (1 ± ε)` for small ε. Equivalently, expected
search cost grows as `2^K × α^-1`. U6 is a corollary of U1 + U2: the
joint K-tuple of independent predicates distributes as
Uniform(`{0,1}^K`), so the conjunction’s satisfaction probability
factors as the product of marginals.

**Substrate commitment**. The Hardening Principle’s six axioms are the
substrate-level qualification criteria for canonical-hash-axis impls. A
`Hasher` impl that fails any axiom is not admissible as a UOR-hardened
canonical hash axis; foundation’s `DefaultHasher` and prism-crypto’s
published impls (SHA-256, BLAKE3, etc.) are required to pass the
battery. Implementer-side validation through the substrate-provided
cryptanalysis battery per ADR-049 witnesses the axioms empirically; the
Lean axiomatization per ADR-001’s verifiability commitment names them
formally.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**: ADR-047
commits the Hardening Principle as a property axiom on existing
substrate constructs (the `Hasher` trait per ADR-030, the
canonical-hash-axis selection mechanism per ADR-031). Foundation
declares no new types, no new traits, no new wire-format fields; the
wire format is unchanged. The principle constrains the **qualification**
of `Hasher` impls but does not alter the trait surface — implementations
that satisfy U1–U6 are admissible; implementations that fail are
non-conforming. Foundation’s reference impls (and the prism-crypto
sub-crate per ADR-031) are required to pass; downstream applications
selecting a `Hasher` impl from any source rely on the impl’s stated
U1–U6 conformance.

**Consequences**: The substrate’s canonical-hash-axis selection is
governed by a formal qualification criterion. Applications consume
`Hasher` impls knowing the structural properties their selected axis
must satisfy — admission-orthogonality (U3) is what makes the typed-iso
surface’s commitment to "one structural inference per invocation"
load-bearing (no cheaper-than-σ observable predicts admission);
bandwidth-additivity (U6) is what makes the substrate’s
`type:Conjunction` primitive serve as a typed bandwidth channel per
ADR-048 (each declared predicate is one bit of structural commitment).

The Hardening Principle generalizes across σ-projection axes. The same
battery (per ADR-049) re-applies when an application substitutes a
different axis impl (post-quantum hashes, domain-specific projections,
future cryptographic primitives); the substrate’s commitments hold
derivatively against any U1–U6-passing impl.

**Rejected alternative 1**: Leave Hasher impl qualification to
application-side discretion (no substrate axiom). Rejected — without a
substrate-level criterion, every application must re-derive the
cryptographic-axis-validity argument per axis selection. The Hardening
Principle pulls the criterion to the substrate layer where it belongs;
applications select an axis knowing its structural properties.

**Rejected alternative 2**: Commit only U1–U2 (marginal-uniformity +
joint-independence) and treat U3–U6 as derived corollaries. Rejected —
U3 (admission-orthogonality), U4 (avalanche), and U5
(autocorrelation-flatness) are independently testable and structurally
distinct; conflating them with U1–U2 obscures which property an
empirical failure violates. U6 is a corollary of U1+U2 but is the
load-bearing property for ADR-048’s typed-bandwidth surface and warrants
explicit naming.

**Rejected alternative 3**: Restrict the Hardening Principle to a single
canonical-hash-axis impl. Rejected — domain-neutral framing requires the
principle to span every UOR-hardened axis. ADR-031’s prism-crypto
sub-crate publishes multiple `Hasher` impls; the principle qualifies
each of them at the same axiom level.

**Rejected alternative 4**: Surface U6 as a separate ADR (decoupled from
U1–U5). Rejected — U6 derives mechanically from U1+U2 and reads
correctly as one of the six structural properties a UOR-hardened axis
exhibits. Splitting it across ADRs fragments the qualification
criterion; the six-property naming reads as one architectural commitment
about what makes an axis qualify.

## ADR-048 — `TypedCommitment` substrate surface + 5th model-declaration parameter `C: TypedCommitment` for zero-cost typed-bandwidth admission composition

**Status**: Accepted.

**Context**: ADR-035 commits the canonical ψ-pipeline producing a
κ-label at ψ_9; the catamorphism per ADR-029 + ADR-036 evaluates the
ψ-Term variants and emits `Result<Grounded<Output>, PipelineFailure>`
per ADR-020. The base admission relation (whether the κ-label satisfies
the application’s `ConstraintRef::Bound` constraints per ADR-040 +
ADR-046) is evaluated **inside** the catamorphism through the
resolver-bound ψ_9 stage. Applications whose admission relation factors
as a **conjunction** of independent typed predicates over the κ-label —
for example, the base admission relation `σ(x) ≤ target` (per ADR-040’s
`type:LexicographicLessEqBound`) AND K additional application-declared
predicates each consuming UOR observables per ADR-049 — currently have
two options:

\(1\) Encode every predicate into the typed feature hierarchy’s
`ConstraintRef` set, expanding the constraint geometry. This works but
bloats the resolver’s structural-validation surface for what is,
semantically, a conjunction of independent typed predicates.

\(2\) Apply the additional predicates **outside** the catamorphism, in
an application-side wrapper that calls `forward(input)` and then
evaluates the application-declared predicates on the returned
`Grounded<Output>`'s `output_bytes()`. This works but moves the
admission decision outside the typed-iso surface; the catamorphism’s
success-envelope `Grounded<Output>` is no longer the application’s final
admission verdict.

The implementer-feedback loop surfaces a concrete need: the architecture
should commit a **typed admission predicate conjunction surface** (a
typed-iso surface for composing K independent 1-bit predicates onto the
base admission relation, evaluated **inside** the catamorphism per the
framework’s verifiability commitment) that preserves zero-cost
monomorphization per TC-01 and ADR-019. The Hardening Principle’s
bandwidth-additivity property (U6 per ADR-047) makes this composition
cryptographically well-founded: each declared predicate is one bit of
structural commitment in the κ-label at proportional PRF cost. The
substrate’s `type:Conjunction` primitive in the closed `ConstraintRef`
catalog is the conceptual ancestor; ADR-048 commits its typed-surface
realization.

**Decision**: ADR-048 commits two coupled architectural amendments:

**(1) Foundation declares the `TypedCommitment` trait — the substrate’s
zero-cost typed-bandwidth admission surface.**

``` rust
pub trait TypedCommitment: Copy {
    /// Bandwidth in bits the commitment encodes per κ-label.
    /// Equal to `-log2(accept_prob())` by U6 per ADR-047.
    fn bandwidth_bits(&self) -> f64;

    /// PRF acceptance probability under the random-oracle baseline.
    /// Equal to the product of per-predicate acceptances; tight per
    /// the Hardening Principle's U1 + U2 axioms per ADR-047.
    fn accept_prob(&self) -> f64;

    /// Evaluate the commitment on the κ-label byte sequence.
    /// Returns true iff every underlying predicate accepts.
    /// Monomorphized per concrete `C: TypedCommitment` at compile time.
    fn evaluate(&self, kappa_label: &[u8]) -> bool;

    /// Number of typed predicates conjuncted in this commitment.
    fn predicate_count(&self) -> usize;
}
```

Foundation also declares three built-in implementors:

- `EmptyCommitment` — the no-commitment baseline. `bandwidth_bits = 0`,
  `accept_prob = 1`, `evaluate = true`, `predicate_count = 0`. Direct
  correspondence to the substrate’s `type:Conjunction` empty case.

- `SingletonCommitment<P: ObservablePredicate>` — a single typed
  predicate over a UOR observable per ADR-049.
  `bandwidth_bits = -log2(P::accept_prob())`,
  `accept_prob = P::accept_prob()`,
  `evaluate = P::evaluate(kappa_label)`, `predicate_count = 1`.

- `AndCommitment<A: TypedCommitment, B: TypedCommitment>` — typed
  conjunction at the type level.
  `bandwidth_bits = A::bandwidth_bits() + B::bandwidth_bits()`,
  `accept_prob = A::accept_prob() * B::accept_prob()`,
  `evaluate = A::evaluate(kl) && B::evaluate(kl)`,
  `predicate_count = A::predicate_count() + B::predicate_count()`.
  Static dispatch through monomorphization; the type parameter `<A, B>`
  carries the conjunction structure at compile time.

The trait is sealed via the standard `__sdk_seal::Sealed` pattern per
ADR-022 D1; external impls beyond the foundation-emitted baseline are
admissible (applications declare their own `TypedCommitment` impls for
application-specific predicate compositions) but go through the
SDK-emission lane parallel to `output_shape!` per ADR-027.

**Zero-cost contract.** Every `TypedCommitment` impl is `Copy` (no heap
allocation), monomorphized per concrete type at every call site (no
dynamic dispatch via `dyn` or `Box<dyn TypedCommitment>`), with
`evaluate` body’s loop bounds known at compile time (the compiler
unrolls the conjunction chain). The architectural commitment per TC-01 +
ADR-019 is preserved: the typed-bandwidth surface adds no runtime cost
over the bare admission relation; conjunction composition is type-level
structural state, not value-level dynamic state.

The `wellFormed`-by-construction discipline. Per the Hardening
Principle’s U2 (joint-independence per ADR-047), `TypedCommitment`
impls' `accept_prob` is the **tight** PRF acceptance probability **only
when** the underlying predicates' supports are pairwise disjoint (the
predicates are admission-orthogonal). The `AndCommitment<A, B>`
constructor’s correctness depends on this; foundation’s emission
discipline emits `AndCommitment` impls only when the
compile-time-checkable support-disjointness invariant holds.
Applications declaring `TypedCommitment` impls directly are responsible
for the invariant; the SDK proc-macro per the future `commitment!` lane
(parallel to `output_shape!` per ADR-027) emits the impl with the
discipline checked at expansion time.

**(2) PrismModel’s substrate parameters extend from `<H, B, A, R>` to
`<H, B, A, R, C>`, with `C: TypedCommitment` defaulting to
`EmptyCommitment`.**

``` rust
pub trait PrismModel<
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    R: ResolverTuple = NullResolverTuple,
    C: TypedCommitment = EmptyCommitment,
>
{
    type Input;
    type Output;
    type Route;

    fn forward(input: Self::Input) -> Result<Grounded<Self::Output>, PipelineFailure>;
}
```

The fifth substrate parameter `C` carries the application’s
typed-bandwidth admission commitment. The catamorphism’s ψ_9 dispatch
per ADR-035 + ADR-036 evaluates the base admission relation through the
resolver-bound `KInvariantResolver<H>` and then consults
`C::evaluate(kappa_label_bytes)` to determine whether the κ-label
satisfies the additional typed predicates. The success arm
`Ok(Grounded<Output>)` is reached iff both the resolver-emitted κ-label
is well-formed (FreeRank = 0 per ADR-043) AND
`C::evaluate(kappa_label) = true`. The failure arm
`Err(PipelineFailure)` is reached iff either the resolver’s iteration
exhausts the domain (Exhaustion per ADR-043, surfacing as
`proof:InhabitanceImpossibilityWitness` per ADR-039) OR the κ-label
fails `C::evaluate` (a typed-commitment violation, surfaced as a
`ShapeViolation` carrying the failing predicate’s IRI).

Models that declare `C = EmptyCommitment` (the default) preserve
ADR-035’s commitment to the bare base-admission semantics —
`EmptyCommitment::evaluate = true` unconditionally, so the
catamorphism’s success envelope is determined solely by the
resolver-bound ψ_9 stage. Models that declare a non-empty `C` opt into
the typed-bandwidth surface; the `prism_model!` macro per ADR-022 D3
extends to accept the optional `C` parameter at the model declaration
site.

**`TargetCommitment` — canonical search-cost commitment alias.**
Foundation publishes the type alias

``` rust
pub type TargetCommitment = SingletonCommitment<LexicographicLessEqThreshold>;
```

as the canonical realization of the search-cost commitment for admission
shapes that gate on a lexicographic threshold against a `&'static [u8]`
target (the foundation-published `ObservablePredicate` impl per ADR-049
realizing the `type:LexicographicLessEqBound` catalog primitive per
ADR-040). `TargetCommitment` is a singleton in `C`'s structural position
(one predicate, not a conjunction), so its `accept_prob` reads as the
per-attempt success probability for the resolver-emitted κ-label being
lexicographically `≤` the target, and its U6 bandwidth-bits reading is
`-log2(accept_prob)`. Applications instantiate `C = TargetCommitment` at
the model declaration site to opt into the search-cost-typed admission
surface; the catamorphism’s ψ_9 dispatch consults the threshold
predicate inline, and the wire format’s `CommitmentEvaluated` event
carries
`predicate_iris = &["https://uor.foundation/observable/LexicographicLessEqThreshold"]`.
The alias is canonical (foundation-published, not application-emitted)
so that downstream substrates compose against a single foundation-owned
IRI for the search-cost commitment shape; this matches ADR-049’s
reference-impl publishing discipline for the underlying
`ObservablePredicate`.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**.
Foundation declares the `TypedCommitment` trait, the three built-in
impls (`EmptyCommitment`, `SingletonCommitment<P>`,
`AndCommitment<A, B>`), the `TargetCommitment` type alias, and the
fifth-parameter extension to `PrismModel`. Foundation’s
`pipeline::run_route` extends from its prior five-type-parameter
signature (`<H, B, A, M, R>` per ADR-036) to a six-type-parameter
signature (`<H, B, A, M, R, C>`); the catamorphism’s ψ_9 dispatch
extends with the post-resolver `C::evaluate` consultation. The wire
format extends per ADR-013’s rule: the trace per ADR-008’s
`Trace Wire Format` § gains a CommitmentEvaluated { predicate_iris:
&'static \[&'static str\], result: bool } event variant carrying the
predicates evaluated and the conjunction result. Wire-format version
constant bumps per ADR-013/TR-08.

**Consequences**. The catamorphism’s success-envelope `Grounded<Output>`
is the application’s **complete** admission verdict, not a partial one
that requires host-side post-processing. Applications composing K
independent typed predicates onto the base admission relation pay zero
runtime cost at the typed-iso surface (the conjunction structure is
compile-time-known via `AndCommitment<A, B>`'s type parameters;
`C::evaluate` monomorphizes to inlined predicate evaluations the
compiler can unroll); the bandwidth scaling `2^K × α^-1` per Hardening
Principle U6 (ADR-047) holds end-to-end without out-of-band machinery.
The framework’s verifiability commitment per ADR-001 + ADR-019 reads as:
structural inference inside the catamorphism produces the complete typed
verdict — `Grounded<Output>` IS the typed-bandwidth-attested admission
certificate.

**Rejected alternative 1**: Treat typed-bandwidth admission as
application-internal (no substrate-level trait). Rejected — without a
substrate-level commitment, every application re-derives the zero-cost
monomorphization pattern from scratch, and the `accept_prob` /
`bandwidth_bits` invariants are unwritten architectural folklore. The
substrate-level trait makes the zero-cost contract explicit and the U6
bandwidth-additivity reading load-bearing across applications.

**Rejected alternative 2**: Use `Box<dyn TypedCommitment>` to admit
runtime-known commitment shapes. Rejected — `dyn` dispatch violates
TC-01’s zero-cost monomorphization commitment (the indirect call cannot
be inlined; the predicate-count is runtime-unknown so the conjunction
chain cannot be unrolled). The architectural commitment is to
compile-time-known typed structure; runtime polymorphism over commitment
shapes is structurally forbidden.

**Rejected alternative 3**: Carry the commitment as an application-side
wrapper around `PrismModel::forward()` (the "residual upstream move"
pattern). Rejected — moves the admission decision outside the typed-iso
surface; the catamorphism’s `Grounded<Output>` is no longer the
application’s final verdict. The architectural commitment per ADR-019 is
that the catamorphism IS the application’s typed-iso surface; partial
admission verdicts violate this commitment.

**Rejected alternative 4**: Make `C` a fourth-parameter extension to
`AxisTuple` rather than a fifth-position model-declaration parameter.
Rejected — `AxisTuple`'s third-position role is per-domain
substitution-axis selection per ADR-030; `TypedCommitment` is
per-application predicate composition over the catamorphism’s output,
structurally distinct. Conflating them obscures the architectural
separation between substitution axes (per-domain operation kernels) and
typed admission predicates (per-application output composition).

**Rejected alternative 5**: Encode the K predicates as additional
`ConstraintRef` entries in the typed feature hierarchy’s input shape.
Rejected — the K predicates are over the **output** (the κ-label), not
over the input’s typed feature hierarchy. The `ConstraintRef` set
declares the **input**'s constraint geometry per ADR-024 + ADR-040; the
output’s predicate composition lives at a structurally distinct layer.

**Reference implementation surface for foundation**. The architectural
commitments above determine the foundation crate’s module shape
end-to-end. Foundation places the trait + built-in impls in a new
`uor_foundation::commitment` module re-exported from the crate root. The
reference shape:

``` rust
// uor_foundation::commitment

use core::marker::PhantomData;
use crate::pipeline::__sdk_seal::Sealed;

/// Substrate's zero-cost typed-bandwidth admission surface (ADR-048).
/// Every impl is monomorphized per concrete C at every call site; no
/// `Vec`, no `dyn`, no allocation, no runtime-unknown loop bounds.
pub trait TypedCommitment: Sealed + Copy {
    fn bandwidth_bits(&self) -> f64;
    fn accept_prob(&self) -> f64;
    fn evaluate(&self, kappa_label: &[u8]) -> bool;
    fn predicate_count(&self) -> usize;

    #[inline]
    fn and<Other: TypedCommitment>(self, other: Other) -> AndCommitment<Self, Other> {
        AndCommitment { a: self, b: other }
    }
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
pub struct EmptyCommitment;

impl Sealed for EmptyCommitment {}
impl TypedCommitment for EmptyCommitment {
    #[inline] fn bandwidth_bits(&self) -> f64 { 0.0 }
    #[inline] fn accept_prob(&self) -> f64 { 1.0 }
    #[inline] fn evaluate(&self, _kl: &[u8]) -> bool { true }
    #[inline] fn predicate_count(&self) -> usize { 0 }
}

#[derive(Debug, Clone, Copy)]
pub struct SingletonCommitment<P: crate::observable::ObservablePredicate> {
    pub predicate: P,
}

impl<P: crate::observable::ObservablePredicate> Sealed for SingletonCommitment<P> {}
impl<P: crate::observable::ObservablePredicate> TypedCommitment for SingletonCommitment<P> {
    #[inline] fn bandwidth_bits(&self) -> f64 { -self.predicate.accept_prob().log2() }
    #[inline] fn accept_prob(&self) -> f64 { self.predicate.accept_prob() }
    #[inline] fn evaluate(&self, kl: &[u8]) -> bool { self.predicate.evaluate(kl) }
    #[inline] fn predicate_count(&self) -> usize { 1 }
}

#[derive(Debug, Clone, Copy)]
pub struct AndCommitment<A: TypedCommitment, B: TypedCommitment> {
    pub a: A,
    pub b: B,
}

impl<A: TypedCommitment, B: TypedCommitment> Sealed for AndCommitment<A, B> {}
impl<A: TypedCommitment, B: TypedCommitment> TypedCommitment for AndCommitment<A, B> {
    #[inline] fn bandwidth_bits(&self) -> f64 { self.a.bandwidth_bits() + self.b.bandwidth_bits() }
    #[inline] fn accept_prob(&self) -> f64 { self.a.accept_prob() * self.b.accept_prob() }
    #[inline] fn evaluate(&self, kl: &[u8]) -> bool { self.a.evaluate(kl) && self.b.evaluate(kl) }
    #[inline] fn predicate_count(&self) -> usize { self.a.predicate_count() + self.b.predicate_count() }
}
```

The `PrismModel` trait extension in `uor_foundation::pipeline`:

``` rust
// uor_foundation::pipeline (extension)

pub trait PrismModel<
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    R: ResolverTuple = NullResolverTuple,
    C: crate::commitment::TypedCommitment = crate::commitment::EmptyCommitment,
>: __sdk_seal::Sealed
{
    type Input;
    type Output;
    type Route: FoundationClosed;

    fn forward(input: Self::Input) -> Result<Grounded<Self::Output>, PipelineFailure>;
}

/// Foundation's catamorphism entry point per ADR-022 D5 + ADR-036.
/// Extended to accept the 5th substrate parameter; the commitment is
/// threaded as a value reference alongside the resolver tuple.
pub fn run_route<H, B, A, M, R, C>(
    input: M::Input,
    resolvers: &R,
    commitment: &C,
) -> Result<Grounded<M::Output>, PipelineFailure>
where
    H: HostTypes,
    B: HostBounds,
    A: AxisTuple + Hasher,
    M: PrismModel<H, B, A, R, C>,
    R: ResolverTuple,
    C: crate::commitment::TypedCommitment,
{
    // ... existing ψ-pipeline evaluation (unchanged through ψ_1..ψ_9
    // resolver-bound fold-rules) ...
    let kappa_label = /* ψ_9 KInvariantResolver emission, per ADR-035 + ADR-041 */;

    // Post-resolver TypedCommitment consultation per ADR-048:
    if !commitment.evaluate(&kappa_label) {
        // Emit CommitmentEvaluated trace event with result = false,
        // then return PipelineFailure carrying the typed-commitment
        // ShapeViolation per ADR-039.
        return Err(/* PipelineFailure::commitment_violation(...) */);
    }

    // Emit CommitmentEvaluated trace event with result = true.
    // Build Grounded<Output> per ADR-028; seal and return.
    Ok(/* Grounded::new(kappa_label, ...) */)
}
```

The `prism_model!` macro per ADR-022 D3 extends its model-declaration
parser to accept the optional fifth `C: TypedCommitment` clause:

``` rust
// uor_foundation_sdk macro grammar (extension)

prism_model! {
    pub struct MyModel;
    pub struct MyRoute;
    impl PrismModel<
        DefaultHostTypes,
        MyHostBounds,
        (HashAxis<MyHasher>,),
        MyResolverTuple<MyHasher>,
        MyCommitment,                  // <-- 5th position, optional
    > for MyModel {
        type Input = MyInput;
        type Output = MyOutput;
        type Route = MyRoute;
        fn route(input: Self::Input) -> Self::Output {
            k_invariants(homotopy_groups(postnikov_tower(nerve(input))))
        }
    }
}
```

Model declarations that omit the 5th position default to
`EmptyCommitment` (the macro emits the `<…​>` parameter list with the
default applied). The macro’s emitted `forward` body calls
`pipeline::run_route::<H, B, A, Self, R, C>(input, &resolvers, &commitment)`
per ADR-022 D5 with the commitment threaded through; how the value-level
`commitment` instance is constructed is the application’s choice
(typically a const-fn returning the desired
`AndCommitment<TargetCommitment, PayloadCommitment<K>>`-shaped
composition).

**Wire-format extension for the trace**. The `Trace` per ADR-008’s
`Trace Wire Format` § gains a `CommitmentEvaluated` event variant.
Variant discriminant byte: foundation-assigned (next free value after
the existing five variants per ADR-008’s catalog — `DatumAdmitted`,
`CompileUnitConstructed`, `Validated`, `PipelineRun`,
`CertificateEmitted`); `TRACE_REPLAY_FORMAT_VERSION` bumps to reflect
the variant addition. Payload:

``` rust
// uor_foundation::bridge::trace (variant addition)

pub enum TraceEvent {
    DatumAdmitted(...),
    CompileUnitConstructed(...),
    Validated(...),
    PipelineRun(...),
    CertificateEmitted(...),
    /// ADR-048: emitted after the post-resolver TypedCommitment
    /// consultation. The `result` field indicates whether
    /// `C::evaluate(kappa_label)` returned true; the `predicate_iris`
    /// list enumerates the `observable:Observable` IRIs the commitment
    /// evaluated, in the AndCommitment-derived left-associative order.
    CommitmentEvaluated {
        predicate_iris: &'static [&'static str],
        result: bool,
    },
}
```

Verifier check per ADR-008’s wire-format discipline: confirm each
`predicate_iri` is in the foundation’s known `observable:Observable`
catalog per ADR-038 + ADR-049’s amendment; confirm the `result` byte is
`0` or `1`.

**Status**: Accepted.

**Context**: ADR-038 commits the closed `observable:Observable` taxonomy
with seven top-level categories (StratumObservable, MetricObservable,
PathObservable, ReductionObservable, CatastropheObservable,
CurvatureObservable, HolonomyObservable) plus the
`AxisProjectionObservable` extension. ADR-047 commits the σ-Projection
Hardening Principle (U1–U6) as axioms on `Hasher` impls. ADR-048 commits
the `TypedCommitment` trait whose
`SingletonCommitment<P: ObservablePredicate>` implementor consumes a
typed observable’s value to evaluate a single-bit predicate on the
κ-label.

What is unspecified: the **typed Rust surface** for elementary UOR
observables — the foundation-declared types whose values are read from a
digest and serve as predicate operands in the typed-commitment surface
per ADR-048. Implementations consuming the canonical hash axis as a
content-addressing surface end up declaring application-internal
observable types (p-adic valuations, Walsh–Hadamard parities,
ultrametric distances) that **should** be substrate primitives per
ADR-013/TR-08 — they are the elementary readings of the σ-projection’s
output, useful across applications, not domain-specific.

Coupled concern: applications selecting a `Hasher` impl need a
substrate-provided mechanism to validate the impl against the Hardening
Principle’s six axioms (ADR-047 U1–U6). Without a substrate-level
cryptanalysis battery, every application re-derives the
empirical-validation harness from scratch; the substrate’s commitment to
U1–U6 conformance is unaudited.

**Decision**: ADR-049 commits two coupled substrate-level surfaces:

**(1) Foundation declares typed UOR observable primitives.** Five
primitive observable types land in `uor_foundation::observable::*`, each
implementing the foundation-declared `ObservablePredicate` trait whose
`evaluate` method reads the observable’s value from a digest and returns
the predicate’s boolean satisfaction:

``` rust
pub trait ObservablePredicate: Copy {
    /// PRF acceptance probability under the Hardening Principle's U1.
    fn accept_prob(&self) -> f64;

    /// Evaluate the predicate on a digest byte sequence.
    fn evaluate(&self, digest: &[u8]) -> bool;

    /// Foundation-vetted Observable IRI per ADR-038's closed catalog.
    fn observable_iri(&self) -> &'static str;
}

/// p-adic stratum observable per `observable:StratumObservable`.
/// `value(d) = ν_p(d)` — the p-adic valuation of `d` viewed as a
/// big-endian integer. Default impl checks `value(d) == k` against
/// the predicate's parameter `k`.
pub struct Stratum<const P: u32> {
    pub k: u32,
}

/// Walsh–Hadamard parity observable.
/// `value(d, ω) = popcount(d & ω) mod 2` — the WH parity at
/// frequency ω. Default impl checks `value(d) == expected`.
pub struct WalshHadamardParity {
    pub frequency: &'static [u8],
    pub expected: bool,
}

/// p-adic ultrametric distance observable per
/// `observable:MetricObservable`. `value(d, r) = ν_p(d XOR r)` —
/// the ultrametric distance from `d` to a reference `r`. Default
/// impl checks `value(d) >= k`.
pub struct UltrametricCloseTo<const P: u32> {
    pub reference: &'static [u8],
    pub k: u32,
}

/// Affine-pinned bit observable. `value(d, bit) = d[bit/8] >> (bit%8) & 1`.
/// Default impl checks `value(d) == expected`. Used by application-
/// declared payload commitments encoding K bits at K disjoint single-
/// bit positions.
pub struct AffineParity {
    pub bit_index: u32,
    pub expected: bool,
}

/// Lexicographic-threshold observable per `observable:ValueThresholdObservable`.
/// `value(d) = d` viewed as a big-endian byte sequence. Predicate:
/// `d ≤_lex target`, where comparison right-aligns the two sequences
/// (shorter operand left-padded with zero bytes). Realizes the
/// `type:LexicographicLessEqBound` catalog primitive per ADR-040.
pub struct LexicographicLessEqThreshold {
    pub target: &'static [u8],
}
```

Each observable is `Copy`, foundation-declared, ontology-bound to its
`observable:Observable` IRI per ADR-038, and consumable as a
`SingletonCommitment<P: ObservablePredicate>` operand per ADR-048.
Applications declare predicate compositions over these primitives
without redeclaring the observables themselves; the substrate provides
the typed observable surface; applications compose.

The five observables span the elementary UOR readings per the Hardening
Principle’s U1 marginal-uniformity battery: Stratum reads p-adic
valuations across primes; WalshHadamardParity reads spectral parities at
arbitrary frequencies; UltrametricCloseTo reads p-adic distances to
references; AffineParity reads single-bit values;
LexicographicLessEqThreshold reads big-endian integer thresholds against
a static target. Together they cover the BitSet, Modular, and
ValueThreshold admission regimes per the Hardening Principle’s
joint-independence (U2) calibration; LexicographicLessEqThreshold’s
`accept_prob` is the closed-form `(value(target) + 1) / 256^|target|`
per the integer-threshold interpretation, completing the
substrate-published set of `ObservablePredicate` impls one-for-one
against the closed `BoundShape` catalog of ADR-040.

**(2) Foundation provides the substrate-level cryptanalysis battery.**
`uor_foundation::axis::cryptanalyze::<H: Hasher>(samples: usize) → CryptanalysisReport`
runs eight structural tests against the candidate axis impl and emits a
structured report. The eight tests:

- **§A Triadic-coordinate uniformity** — Stratum + spectrum + parity
  uniformity, χ² goodness-of-fit at α = 0.001.

- **§B Ultrametric avalanche** — single-bit-flip avalanche distribution
  over `ν_p`.

- **§C Walsh–Hadamard spectrum** — parity uniformity at 32 non-trivial
  frequencies.

- **§D Stratum autocorrelation** — sequential-input z-test across lags
  1..10.

- **§E κ-derivation autocorrelation** — sequential-template-variation
  z-test.

- **§F p-adic stratification** — Stratum uniformity for p ∈ {3, 5, 7}.

- **§G Joint admission independence** — pairwise admission
  factorization.

- **§H Differential cryptanalysis** — Δ-pattern avalanche distributions
  across Hamming weights.

Plus two predicate-calibration tests:

- **§I U1 marginal calibration** — every `ObservablePredicate` variant
  accepts at its declared rational rate; χ² goodness-of-fit at α =
  0.001.

- **§J U2 joint-independence per disjoint-support pair** — pairs of
  `ObservablePredicate` instances with disjoint algebraic supports
  factor as `Pr[A]·Pr[B]`; χ² goodness-of-fit at α = 0.001 with a
  non-disjoint negative control witnessing non-vacuity.

The battery’s report enumerates each test’s observed statistic +
critical threshold + pass/fail. Foundation’s `DefaultHasher` and
prism-crypto’s published impls per ADR-031 are required to pass the
battery at `samples = 10^7`; failure on any test is a non-conformance
signal — the impl does not qualify as a UOR-hardened canonical hash axis
per ADR-047. The battery’s structural-test set is the empirical witness
for the Hardening Principle’s U1–U6 axioms.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**:
Foundation declares the `ObservablePredicate` trait, the five typed
observable primitives, the `cryptanalyze` function, and the
`CryptanalysisReport` struct. The Observable IRIs land in the
foundation’s closed ontology catalog per ADR-038 as specializations
under the existing taxonomy categories (Stratum + AffineParity under
`observable:StratumObservable`; WalshHadamardParity under a new
`observable:SpectralObservable` subclass parallel to the existing seven;
UltrametricCloseTo under `observable:MetricObservable`;
LexicographicLessEqThreshold under a new
`observable:ValueThresholdObservable` subclass parallel to the existing
seven, realizing the `type:LexicographicLessEqBound` catalog primitive
per ADR-040). Wire-format version constant bumps for the new Observable
subclasses per ADR-013/TR-08.

**Consequences**: Applications consuming the canonical hash axis read
elementary UOR observables through the foundation-declared typed
surface; the typed-commitment surface per ADR-048 composes over these
observables without per-application re-declaration. Substrate-level axis
qualification is empirically verifiable through `axis::cryptanalyze`;
foundation’s CI runs the battery against the published `Hasher` impls on
every release, surfacing any U1–U6 conformance regression as a
substrate-level failure rather than a downstream-application surprise.

The framework’s verifiability commitment per ADR-001 + ADR-019 extends
to the σ-projection axis itself: the canonical hash axis is not an
unaudited substitution; its structural properties (the Hardening
Principle’s U1–U6 per ADR-047) are auditable through the
substrate-provided battery, and the typed observable surface makes the
manifold’s structural readings first-class types applications consume
without ad-hoc helpers.

**Reference implementation surface for foundation**. Foundation places
the typed observables and the `ObservablePredicate` trait in a new
`uor_foundation::observable::predicate` module re-exported from the
crate root; the cryptanalysis battery lives in a new
`uor_foundation::axis` module. The reference shape:

``` rust
// uor_foundation::observable::predicate

use crate::pipeline::__sdk_seal::Sealed;

/// Substrate-level typed-observable predicate (ADR-049). Implementors
/// are foundation-declared typed observables that read a structural
/// property of a digest and evaluate a single-bit predicate against
/// the read value. Sealed; no external impls beyond foundation's
/// emission lane.
pub trait ObservablePredicate: Sealed + Copy {
    /// PRF acceptance probability under the Hardening Principle's U1
    /// (ADR-047). Used by `SingletonCommitment<P>` per ADR-048 for
    /// bandwidth and accept_prob propagation.
    fn accept_prob(&self) -> f64;

    /// Read the structural property from `digest` and return the
    /// predicate's boolean satisfaction.
    fn evaluate(&self, digest: &[u8]) -> bool;

    /// Foundation-vetted Observable IRI per ADR-038's closed catalog.
    fn observable_iri(&self) -> &'static str;
}

/// p-adic stratum observable per `observable:StratumObservable`.
/// `value(d) = ν_p(d)` — the p-adic valuation of `d` viewed as a
/// big-endian integer. Predicate: `value(d) == k`.
#[derive(Debug, Clone, Copy)]
pub struct Stratum<const P: u32> {
    pub k: u32,
}

impl<const P: u32> Sealed for Stratum<P> {}
impl<const P: u32> ObservablePredicate for Stratum<P> {
    fn accept_prob(&self) -> f64 {
        // P(ν_p(d) = k) = (p-1) / p^(k+1)
        let p = P as f64;
        (p - 1.0) / p.powi(self.k as i32 + 1)
    }

    fn evaluate(&self, digest: &[u8]) -> bool {
        // ν_p over the big-endian integer view of `digest`.
        p_adic_valuation_be(digest, P) == self.k
    }

    fn observable_iri(&self) -> &'static str {
        match P {
            2  => "https://uor.foundation/observable/Stratum/2",
            3  => "https://uor.foundation/observable/Stratum/3",
            5  => "https://uor.foundation/observable/Stratum/5",
            7  => "https://uor.foundation/observable/Stratum/7",
            _  => "https://uor.foundation/observable/Stratum/other",
        }
    }
}

/// Walsh–Hadamard parity observable per the new `observable:SpectralObservable`
/// subclass (ADR-049). `value(d, ω) = popcount(d & ω) mod 2`.
/// Predicate: `value(d) == expected`.
#[derive(Debug, Clone, Copy)]
pub struct WalshHadamardParity {
    pub frequency: &'static [u8],
    pub expected: bool,
}

impl Sealed for WalshHadamardParity {}
impl ObservablePredicate for WalshHadamardParity {
    fn accept_prob(&self) -> f64 { 0.5 }

    fn evaluate(&self, digest: &[u8]) -> bool {
        let mut popcount: u32 = 0;
        let n = digest.len().min(self.frequency.len());
        for i in 0..n {
            popcount += (digest[i] & self.frequency[i]).count_ones();
        }
        ((popcount & 1) == 1) == self.expected
    }

    fn observable_iri(&self) -> &'static str {
        "https://uor.foundation/observable/WalshHadamardParity"
    }
}

/// p-adic ultrametric-distance observable per `observable:MetricObservable`.
/// `value(d, r) = ν_p(d XOR r)`. Predicate: `value(d) >= k`.
#[derive(Debug, Clone, Copy)]
pub struct UltrametricCloseTo<const P: u32> {
    pub reference: &'static [u8],
    pub k: u32,
}

impl<const P: u32> Sealed for UltrametricCloseTo<P> {}
impl<const P: u32> ObservablePredicate for UltrametricCloseTo<P> {
    fn accept_prob(&self) -> f64 {
        // P(ν_p(d XOR r) >= k) = p^-k
        (P as f64).powi(-(self.k as i32))
    }

    fn evaluate(&self, digest: &[u8]) -> bool {
        let mut xored = [0u8; 32];
        let n = digest.len().min(self.reference.len()).min(32);
        for i in 0..n { xored[i] = digest[i] ^ self.reference[i]; }
        p_adic_valuation_be(&xored[..n], P) >= self.k
    }

    fn observable_iri(&self) -> &'static str {
        "https://uor.foundation/observable/UltrametricCloseTo"
    }
}

/// Single-bit affine observable per `observable:StratumObservable`.
/// `value(d, bit) = (d[bit/8] >> (bit%8)) & 1`. Predicate: `value(d) == expected`.
#[derive(Debug, Clone, Copy)]
pub struct AffineParity {
    pub bit_index: u32,
    pub expected: bool,
}

impl Sealed for AffineParity {}
impl ObservablePredicate for AffineParity {
    fn accept_prob(&self) -> f64 { 0.5 }

    fn evaluate(&self, digest: &[u8]) -> bool {
        let byte = self.bit_index / 8;
        let bit  = self.bit_index % 8;
        if (byte as usize) >= digest.len() { return false; }
        let v = (digest[byte as usize] >> bit) & 1 == 1;
        v == self.expected
    }

    fn observable_iri(&self) -> &'static str {
        "https://uor.foundation/observable/AffineParity"
    }
}

/// Lexicographic-threshold observable per `observable:ValueThresholdObservable`.
/// Realizes the `type:LexicographicLessEqBound` catalog primitive per ADR-040.
/// `evaluate(digest)` returns true iff `digest ≤_lex target` under right-aligned
/// big-endian byte comparison (shorter operand zero-padded on the left).
#[derive(Debug, Clone, Copy)]
pub struct LexicographicLessEqThreshold {
    pub target: &'static [u8],
}

impl Sealed for LexicographicLessEqThreshold {}
impl ObservablePredicate for LexicographicLessEqThreshold {
    fn accept_prob(&self) -> f64 {
        // Closed form: (value(target) + 1) / 256^|target|. Reads `target`
        // as a big-endian integer and divides by the codomain cardinality
        // for byte sequences of `target`'s width. The +1 accounts for the
        // ≤ (inclusive) predicate boundary at `value(target)`.
        let width = self.target.len();
        let mut t = 0.0_f64;
        let mut place = 256.0_f64.powi(width as i32 - 1);
        for &byte in self.target {
            t += f64::from(byte) * place;
            place /= 256.0;
        }
        (t + 1.0) / 256.0_f64.powi(width as i32)
    }

    fn evaluate(&self, digest: &[u8]) -> bool {
        // Right-aligned big-endian comparison: zero-pad the shorter
        // operand on the LEFT so that `0x00FF` and `0xFF` compare equal,
        // matching the integer interpretation of the byte sequences.
        let n = digest.len().max(self.target.len());
        for i in 0..n {
            let dpos = i + digest.len();
            let tpos = i + self.target.len();
            let d = if dpos < n { 0 } else { digest[dpos - n] };
            let t = if tpos < n { 0 } else { self.target[tpos - n] };
            if d != t { return d < t; }
        }
        true
    }

    fn observable_iri(&self) -> &'static str {
        "https://uor.foundation/observable/LexicographicLessEqThreshold"
    }
}

/// p-adic valuation of a big-endian byte sequence. Returns the lowest
/// `k` such that the integer `d` is not divisible by `p^(k+1)`, or
/// `d.len()*8` (effectively "infinity") if `d` is all zeros and `p == 2`.
/// For p > 2, returns the largest k such that p^k divides the integer.
#[inline]
fn p_adic_valuation_be(d: &[u8], p: u32) -> u32 {
    // Foundation-internal helper; full implementation reads `d` as a
    // big-endian integer and computes ν_p. For p == 2 this is the
    // index of the lowest set bit; for p > 2 this is the count of
    // factors of p in the integer representation.
    ...
}
```

The cryptanalysis battery:

``` rust
// uor_foundation::axis

/// Structured report emitted by the cryptanalysis battery per ADR-049.
/// Each test reports observed statistic, critical threshold at α = 0.001,
/// and pass/fail verdict. All eight structural + two predicate-calibration
/// tests are independent; the battery's overall pass requires every test
/// to pass at its declared α.
#[derive(Debug, Clone)]
pub struct CryptanalysisReport {
    pub samples: usize,
    pub alpha: f64,                          // significance level (e.g., 0.001)
    pub structural: StructuralReport,        // §A–§H
    pub predicate_calibration: CalibrationReport, // §I–§J
    pub pass: bool,                          // conjunction of all tests
}

#[derive(Debug, Clone)]
pub struct StructuralReport {
    pub triadic_uniformity: TestResult,             // §A
    pub ultrametric_avalanche: TestResult,          // §B
    pub walsh_hadamard_spectrum: TestResult,        // §C — 32 frequencies
    pub stratum_autocorrelation: TestResult,        // §D — lags 1..10
    pub k_derivation_autocorrelation: TestResult,   // §E
    pub padic_stratification: [TestResult; 3],      // §F — p ∈ {3, 5, 7}
    pub joint_admission_independence: TestResult,   // §G
    pub differential_cryptanalysis: [TestResult; 6],// §H — Δ Hamming weights
}

#[derive(Debug, Clone)]
pub struct CalibrationReport {
    pub u1_marginal: alloc::vec::Vec<TestResult>,   // §I — per ObservablePredicate variant
    pub u2_joint_independence: alloc::vec::Vec<TestResult>, // §J — disjoint-support pairs + non-disjoint NEG CTRL
}

#[derive(Debug, Clone)]
pub struct TestResult {
    pub name: &'static str,
    pub observed: f64,         // observed statistic
    pub critical: f64,         // critical value at the declared α
    pub df: u32,               // degrees of freedom (0 for z-tests)
    pub pass: bool,            // observed < critical
}

/// Run the UOR Cryptanalysis Battery against `H` at `samples` samples.
/// Foundation's CI runs at `samples = 10^7`; downstream applications
/// may run at smaller `samples` for development feedback but the
/// canonical conformance witness for ADR-047's U1–U6 is `samples ≥ 10^7`.
/// The battery is deterministic in `samples` (it uses a fixed input
/// stream — sequential 80-byte headers / 108-byte mining-task-shaped
/// payloads varying a 4-byte counter field).
pub fn cryptanalyze<H: crate::enforcement::Hasher>(samples: usize) -> CryptanalysisReport {
    // Run §A–§H structural tests and §I–§J predicate-calibration tests.
    // Each test computes its statistic from the sample stream and
    // compares against the critical value at α = 0.001 (foundation's
    // chosen significance level for the battery).
    ...
}
```

**Statistical thresholds**. The battery’s α = 0.001 thresholds derive
from chi-squared critical values at the test’s degrees of freedom: §A
stratum χ²(df=16) crit ≈ 39.25; §A spectrum χ²(df=1) crit ≈ 10.83; §B
avalanche χ²(df=16) crit ≈ 39.25; §C aggregate χ²(df=32) crit ≈ 62.5;
§D/§E autocorrelation max \|z\| crit ≈ 3.29; §F p-adic χ² crit ≈
34.5/27.9/26.1 at df=13/9/8 for p=3/5/7; §G admission-independence
χ²(df=1) crit ≈ 10.83; §H differential χ²(df=16) crit ≈ 39.25; §I/§J
predicate calibration χ²(df=1) crit ≈ 10.83 per variant/pair. The
thresholds are foundation-vetted with the canonical sample size
`samples = 10^7` calibrated against the expected sampling variance.

**Rejected alternative 1**: Leave the typed observable surface to
applications (no foundation declarations). Rejected — every application
using the canonical hash axis as a content-addressing surface ends up
declaring identical observable types; the substrate-level commitment to
ADR-038’s Observable taxonomy implies the substrate-level realization of
its typed instances. ADR-049 closes the gap between the ontology’s
taxonomy and the foundation’s Rust surface.

**Rejected alternative 2**: Surface the cryptanalysis battery as a
downstream-published test crate (not a foundation primitive). Rejected —
the battery is the empirical witness for the Hardening Principle
(ADR-047) which IS a substrate-level commitment. Externalizing the
battery breaks the substrate-level audit chain; foundation’s CI cannot
witness U1–U6 conformance if the battery lives elsewhere.

**Rejected alternative 3**: Generalize each Observable as a single
`Observable<T>` parametric trait rather than five concrete types.
Rejected — the five observables read structurally distinct properties of
the digest (p-adic valuation, spectral parity, ultrametric distance,
single-bit value, big-endian integer threshold); their value types and
accept-probability formulas differ structurally. A single parametric
trait collapses meaningful structural distinctions; the five-type
surface keeps each observable’s structural identity legible.

**Rejected alternative 4**: Land the typed observables in the
prism-crypto sub-crate (per ADR-031) rather than uor-foundation.
Rejected — the observables are content-addressing readings that ANY
canonical-hash-axis impl exposes, not crypto-specific. They belong in
foundation alongside the `Observable` taxonomy (ADR-038). prism-crypto’s
role per ADR-031 is to publish `Hasher` impls; foundation’s role is to
declare the substrate’s universal surfaces. The Hardening Principle
(ADR-047) qualifies impls **against** the foundation-declared observable
surface.

## ADR-050 — Width-parametric arithmetic fold-rules: substrate evaluation of the ring-axis and hypercube-axis PrimitiveOps at full Witt-tower widths

**Status**: Accepted.

**Context**: ADR-026 commits the closed `PrimitiveOp` catalog; the 15
discriminants in foundation 0.4.6’s `enums.rs` realize the
dihedral-group-D\_{2^n} action structure (`Neg`/`Bnot` as the two
reflection generators, `Succ`/`Pred` as rotations, `Add`/`Sub`/`Mul` as
ring-axis operations, `Xor`/`And`/`Or` as hypercube-axis operations,
`Le`/`Lt`/`Ge`/`Gt`/`Concat` as byte-level primitives). ADR-019 +
ADR-029 commit `pipeline::run` as the catamorphism: every
`Term::Application { operator, args }` evaluates through a
per-discriminant fold-rule.

What is unspecified: the **width semantics** of the fold-rules.
Foundation 0.4.6’s binary-arithmetic fold-rule at
`foundation/src/pipeline.rs:4539` evaluates operands by calling
`bytes_to_u64_be(lhs.bytes())` (which truncates input to the low 8 bytes
when the operand exceeds 64 bits), computes the `u64::wrapping_*`
operation, then encodes back via `to_be_bytes` and slices to
`min(operand_width, 8)`. The unary fold-rule at line 4444 follows the
same pattern. The result is that `PrimitiveOp::Add` at
`WittLevel::new(256)` silently truncates both operands to their low 8
bytes, computes a 64-bit sum, and returns an 8-byte result — without
raising a `ShapeViolation`.

This is a Correction-4-class soundness gap: the catamorphism’s success
envelope `Grounded<T>` attests to a 256-bit arithmetic operation that
was actually computed at 64-bit precision. The trace records
`(Application, Add, args)` with no width witness; the verifier per
ADR-019’s anamorphism replays an operation whose semantics are
width-dependent without a structural width commitment.

The gap is reachable today via any `Term::Application` over
`PrimitiveOp::{Add, Sub, Mul, Neg, Bnot, Succ, Pred}` whose operand
bytes exceed 8 in length. ADR-031’s prism-numerics sub-crate works
around the gap by routing arithmetic through `Term::AxisInvocation` to
hand-coded `AxisExtension::dispatch_kernel` bodies
(`BigIntModularNumeric<BYTES>::add` at
`crates/uor-prism-numerics/src/bigint.rs:94`), bypassing the
catamorphism’s PrimitiveOp fold-rule entirely. The architectural cost:
arithmetic operations on widths \> 64 bits are not, today,
transformations expressible in the substrate’s Term language — they are
opaque axis-kernel bodies, contrary to ADR-019’s "any well-typed term
tree is an element of the free term language F generates" commitment.

**Decision**: The fold-rules for the ring-axis and hypercube-axis
arithmetic `PrimitiveOp` s — `Neg`, `Bnot`, `Succ`, `Pred`, `Add`,
`Sub`, `Mul`, `Xor`, `And`, `Or` per this ADR, plus `Div`, `Mod`, `Pow`
per ADR-053 — evaluate at the **full Witt tower** (W8 through the
WittLevel ceiling the host bounds admit —
`<B as HostBounds>::WITT_LEVEL_MAX_BITS`, whose byte width
`carrier_inline_bytes::<B>()` admits per ADR-060; the pre-0.5.0
`TERM_VALUE_MAX_BYTES` framing of the effective maximum is superseded by
ADR-060). Width is inferred from operand byte-widths: for unary ops,
`result_width = operand_width`; for binary ops,
`result_width = max(lhs_width, rhs_width)` (the operand-aligned
convention preserves the ring-axis arithmetic as operations on
`Z/(2^(8·result_width))Z`). The fold-rules MUST NOT truncate operands;
operands wider than `result_width` are a
`ShapeViolation::CardinalityViolation` (rejected, not silently
truncated). Comparison primitives `Le`/`Lt`/`Ge`/`Gt` and `Concat` are
byte-level by definition and retain their existing byte-padded
comparison / byte-sequence semantics — they are not subject to
width-parametric arithmetic evaluation.

**Reference-impl byte-level semantics.** The fold-rules realize the
following operations at the operand width; `Div`, `Mod`, `Pow` semantics
are specified in ADR-053 under the same width-parametric discipline.

- `Add(a, b)`: byte-wise ripple-carry,
  `result[i] = (a[i] + b[i] + carry) & 0xff`; carry-out at the
  most-significant byte is discarded (mod `2^(8·width)`).

- `Sub(a, b)`: byte-wise ripple-borrow, dual to Add.

- `Mul(a, b)`: schoolbook product into a `2·width`-byte accumulator, low
  `width` bytes returned (mod `2^(8·width)`).

- `Neg(a)`: two’s complement — bitwise complement then ripple-carry add
  1.

- `Bnot(a)`: byte-wise `0xff ^ a[i]` (no carry; trivially
  width-parametric).

- `Succ(a)` / `Pred(a)`: `Add(a, 1)` / `Sub(a, 1)` at the operand’s
  width, where `1` is the width-`operand_width` literal.

- `Xor(a, b)` / `And(a, b)` / `Or(a, b)`: byte-wise (no carry; trivially
  width-parametric).

**Hot-path preservation.** The implementation is permitted (encouraged)
to retain a u64 fast path for `result_width ⇐ 8`; the cold path handles
widths from 9 up to the WittLevel ceiling’s byte width
(`WITT_LEVEL_MAX_BITS / 8` per ADR-060; pre-0.5.0 this was framed as
`TERM_VALUE_MAX_BYTES`). This is implementation strategy per the
three-way responsibility split (ADR-026): structural correctness is
foundation-owned; algorithm-strategy selection is implementation-owned.
The architectural commitment is structural: same byte-output for any
width within the admitted range.

**Per-axis byte-width witness.** The fold-rule’s result-width inference
is observable: a Term arena that requires
`PrimitiveOp::Add @ result_width = 32` must construct operands whose
`TermValue.bytes().len() == 32`. The Term constructors (per ADR-051)
guarantee operand width matches the declared WittLevel.

**Consequences**: The substrate’s arithmetic vocabulary becomes sound at
every Witt level the host bounds admit. ADR-031’s prism-numerics
modular-arithmetic axes (`BigIntAxis`, the `Gf2NumericAxisN` family, the
modular reduction in `RingAxis`) become substrate-realizable: an
application’s `prism_model!` can emit
`Term::Application { operator: PrimitiveOp::Add, args: [a, b] }` and the
catamorphism evaluates correctly at the operand width. ADR-035’s
ψ-residuals discipline (forbidding `Term::AxisInvocation` in verb
bodies) becomes practically usable for numerics: verbs composing
arithmetic stay closed under the seven prism operators applied to
substrate primitives, without escaping to axis dispatch.

The verifier (`prism-verify`, the anamorphism per ADR-019) gains
structural certainty at all widths: replay walks the Term tree, computes
each `PrimitiveOp` fold-rule at the recorded operand width, and confirms
the recorded output. No width-truncation surprise.

**Rejected alternative 1**: Keep the u64 ceiling; document that
`PrimitiveOp::Add` is sound only at W ⇐ 64 and require wider arithmetic
to route through axes. Rejected — silently truncating in a
normatively-evaluable Term variant violates ADR-019’s initial-algebra
commitment; the catamorphism either evaluates a Term variant correctly
at all admitted instantiations or rejects it; silent truncation is
neither.

**Rejected alternative 2**: Carry an explicit `n_bits: WittLevel` field
on `Term::Application`. Rejected — width is observable from the operand
byte-widths once those are carried correctly (per ADR-051); an explicit
field duplicates the witness and admits constructions where the field
disagrees with operand width, opening a new soundness surface. Result
width = `max(operand widths)` is the unambiguous convention.

**Rejected alternative 3**: Reject Term::Application at result_width \>
8 with a structural violation, forcing all wide arithmetic to axis
dispatch. Rejected — capitulates to the gap rather than closing it;
codifies the workaround as the architecture.

## ADR-051 — Wide-value carrier on `Term::Literal`: byte-sequence representation for wide Witt-level literals

**Status**: Accepted. **Carrier shape amended by ADR-060.** ADR-051
widened the `Term::Literal` value carrier from `u64` to a byte sequence
so wide Witt-level literals could be represented. ADR-060 retains that
motivation but replaces the single owned byte sequence with the
source-polymorphic `TermValue<'a, const INLINE_BYTES: usize>` carrier:
wide literals flow through the `Inline` variant (whose width derives
from `carrier_inline_bytes::<B>()`, which admits every literal at Witt
levels up to `WITT_LEVEL_MAX_BITS`), and the carrier additionally admits
`Borrowed`/`Stream` forms for structural and unbounded payloads. The
byte-length-equals-`level.witt_length() / 8` relationship for an inline
literal is unchanged.

**Context**: Foundation 0.4.6’s `Term::Literal` (per
`foundation/src/enforcement.rs:1797`) is declared:

``` rust
Literal {
    value: u64,
    level: WittLevel,
},
```

`WittLevel` admits arbitrary widths (`WittLevel::new(256)` is valid;
only W8/W16/W24/W32 are named constants). But `value: u64` carries at
most 8 bytes. So
`Term::Literal { value: 0xdeadbeef…​, level: WittLevel::new(256) }` is
structurally malformed — the literal claims a 256-bit width but only
carries 64 bits of payload, with the high 192 bits implicitly zero.

This forces wide-literal construction through `PrimitiveOp::Concat`
composition over narrow literals. A 256-bit constant in a Term arena
requires four `Term::Literal { value, level: W64 }` records
concatenated, with the application or codegen layer reconstructing the
byte sequence. The fold-rule for `Term::Literal` at `pipeline.rs:3504`
evaluates the narrow form by emitting `value.to_be_bytes()` truncated to
`level.witt_length()/8` bytes — which discards the upper bits for widths
\> 64.

After ADR-050 closes the fold-rule width gap for arithmetic, the literal
carrier becomes the remaining bottleneck for wide-value Term
construction.

**Decision**: `Term::Literal` widens its value carrier to a byte
sequence whose length matches the declared Witt level:

``` rust
Literal {
    value: TermValue,           // byte sequence, length = level.witt_length() / 8
    level: WittLevel,
},
```

`TermValue` is the wide carrier; per ADR-060 it is the
source-polymorphic `TermValue<'a, INLINE_BYTES>`, the wide literal
occupying the `Inline` variant whose width derives from
`carrier_inline_bytes::<B>()` (superseding the pre-0.5.0 fixed
`TERM_VALUE_MAX_BYTES` buffer). A literal’s byte-length MUST equal
`level.witt_length() / 8`; mismatched constructions are rejected at
Term-arena construction time with a `ShapeViolation`. The fold-rule
emits the carrier’s bytes directly.

**Narrow-form preservation.** Codegen and application authors retain a
narrow construction surface:
`uor_foundation_sdk::literal_u64(value: u64, level: WittLevel) → Term`
is the SDK-emitted helper that constructs a `Literal` whose `value` is
`value.to_be_bytes()` truncated/padded to match the declared level. Call
sites using u64 literals route through this helper.

**Wire-format.** Literal records carry the length-prefixed value byte
sequence plus the `WittLevel`. The wire-format version constant
identifies the carrier discipline per ADR-013/TR-08.

**Consequences**: Wide-value Term construction becomes uniform — a
256-bit constant is a single `Term::Literal` record, not four
`Term::Application` records over `Concat`. Trace compactness improves at
wide widths. The fold-rule for `Term::Literal` no longer needs
width-aware byte-encoding logic; it emits the carrier bytes directly.

ADR-050’s width inference (operand byte-width =
`max(lhs.bytes().len(), rhs.bytes().len())`) becomes structurally
well-founded: every Term variant emitting a `TermValue` carries width
information through its bytes, and `Term::Literal` is the base case.

**Rejected alternative 1**: Keep `value: u64`; canonicalize
`Concat`-of-narrow as the wide-literal pattern. Rejected — pushes
wide-value construction complexity from one substrate-amendment site
(Literal widening) to every consumer of wide literals (codegen,
application, trace replay), and bloats wire-format size proportionally
to the wide-value count.

**Rejected alternative 2**: Add a `LiteralWide` variant alongside
`Literal`. Rejected — proliferates Term variants for what is
conceptually one role (an immediate-value carrier); two variants for one
role complicates pattern matching at every consumer.

## ADR-052 — `axis!` SDK macro generic-form emission: companion macros admit parametric impl types

**Status**: Accepted.

**Context**: ADR-030 commits the `axis!` SDK macro as the universal
substrate-extension declaration mechanism. Per ADR-030’s emission
discipline, `axis! { trait Foo: AxisExtension { …​ fn bar(…​) → …​ } }`
emits the trait declaration plus a companion \#\[macro_export\] macro
`axis_extension_impl_for_foo!(<impl_type>)` that synthesizes the
`AxisExtension::dispatch_kernel` body matching against per-method
KERNEL\_\* constants.

The companion macro’s parameter is matched as `:ident` (per
rust-lang/rust#52234 forcing macro-emitted \#\[macro_export\] macros to
constrain their parameter forms). This prevents the companion from being
applied to generic types:
`axis_extension_impl_for_foo!(BigIntModularNumeric<BYTES>)` fails to
parse because `BigIntModularNumeric<BYTES>` is not an `:ident`.

ADR-031’s parametric Layer-3 axes
(`MerkleRoot<H: HashAxis, const LEAF_BYTES: usize>`,
`BigIntModularNumeric<const BYTES: usize>`,
`CpuI8MatmulSquare<const DIM: usize>`,
`OneTimePadFhe<const BLOCK_BYTES: usize>`) work around this constraint
by hand-writing the `AxisExtension` impl, replicating the companion
macro’s dispatch arms verbatim. The hand-written form lives in every
parametric axis impl across the standard-library sub-crates (~12 sites
in prism today). The architectural cost: ADR-030’s emission-discipline
guarantee (the companion’s dispatch logic stays in sync with the axis
trait’s method set automatically) is forfeited for parametric types; the
hand impls can drift silently from the macro’s emission convention.

**Decision**: The `axis!` macro additionally emits a generic-form
companion that admits parametric impl types. The companion’s parameter
accepts a `:ty` form (which admits both `:ident` and generic-typed
forms) constrained by a where-clause forwarded from the application’s
invocation. The hand-written `AxisExtension` impls in the
standard-library sub-crates dissolve to generic-form companion
invocations.

**Companion-name discipline.** The generic-form companion is named
consistently with the existing one:
`axis_extension_impl_for_<lowercased_axis_name>!`. Existing call sites
(`axis_extension_impl_for_field_axis!(PrimeFieldNumericSecp256k1)` per
prism-numerics' `field.rs`) continue to work; new call sites pass
parametric impl types directly.

**SDK seal preservation.** The generic-form companion still emits
through the SDK’s \_\_sdk_seal::Sealed discipline per ADR-022 D1;
sealing is structural, not surface. Application authors implementing
parametric axes go through the same emission lane.

**Consequences**: ADR-031’s parametric Layer-3 axes lose their
hand-written `AxisExtension` boilerplate. The dispatch-arm-drift risk
closes: the macro emits the dispatch body once, and parametric impls
inherit it through the generic companion.

This is independent of ADR-050’s arithmetic-fold-rule widening. Even
after prism-numerics' modular-arithmetic axes dissolve into substrate
`PrimitiveOp` s (per the prism-side restructuring), the parametric
cryptographic/tensor/FHE axes remain — they’re parametric over hasher /
dimension / block-width and need axis-generic SDK emission regardless.

**Rejected alternative 1**: Add a sibling macro
(`parametric_axis_extension!`) for generic types only. Rejected — admits
two emission paths for one role, complicating the SDK’s documented
surface; the generic form subsumes the non-generic form (`:ty` admits
`:ident`).

**Rejected alternative 2**: Require parametric Layer-3 axes to manually
re-invoke `axis!` per concrete instantiation. Rejected — undermines the
parametricity ADR-031 commits to; an application instantiating
`MerkleRoot<H, 32>` at three hasher types would need three `axis!`
invocations.

## ADR-053 — `PrimitiveOp` catalog extension: `Div`, `Mod`, `Pow` as substrate primitives realized through folding-transformation fold-rules

**Status**: Accepted.

**Context**: ADR-026 names the gauge-tower arithmetic operator set as
`Γ = {+, −, ×, ÷, ^}` (five elements). Foundation 0.4.6’s `PrimitiveOp`
enum commits three (`Add`, `Sub`, `Mul`) and omits `Div` and `Pow`. The
wiki prose and the enum disagree, and the omission has a recurring
justification (the omitted operations are "derivable" as
`Recurse`/`first_admit`-bodied verbs over the committed primitives).

This justification confuses derivability with the architectural
principle. Per ADR-019’s initial-algebra commitment, every operation an
application expresses on substrate values is realized as a Term variant.
Per ADR-029’s per-variant fold-rule discipline, the substrate’s
evaluation of each Term variant IS the operation’s realization. The
principle that distinguishes substrate primitives from verbs is not
**whether** the operation can be decomposed in some closure-body grammar
— `Add` itself could be decomposed via byte-level `Succ` iteration — but
whether the operation is a **folding-transformation fused into a single
Term variant** whose fold-rule realizes the fold at the substrate level,
vs. a **named composition of multiple Term variants** whose body the
catamorphism walks during evaluation.

`Add`, `Sub`, `Mul` qualify as folding-transformations: each is a
carry-based byte-level fold (per the carry-recurrence identity CA_2:
`c_[k+1](x,y) = or(and(x_k, y_k), and(xor(x_k, y_k), c_k))`); the
substrate’s fold-rule fuses the fold into a single `Term::Application`
evaluation. `Div`, `Mod`, and `Pow` qualify on the same grounds: each is
a fold whose body is structurally elementary (a carry-based bit-position
iteration), supported by identities in the Lean corpus (the
carry-recurrence family for ripple-carry; the Witt-correction WC\_
family for division by 2 as `arithmetic right shift`; pow-fold
structural correctness as `Recurse`-over-Mul with Lean-verified
totality). The Lean library’s role is exactly to establish the
structural identities these fold-rules must satisfy.

The arguments for treating `Div` and `Pow` as verbs are concrete but
addressable:

- **Div’s zero-divisor issue.** `Div(a, b)` in `Z/(2^n)Z` is partial
  only at `b = 0`. **Euclidean division** `divmod(a, b) → (q, r)` where
  `a = q·b + r, 0 ⇐ r < b` is **total** for `b > 0` and treats both
  operands as unsigned big-endian values in `Z/(2^n)Z`. This is the
  canonical semantics: total on its domain, well-defined structurally,
  with `b = 0` rejected as a `ShapeViolation` (the same total-on-domain
  discipline `PrimitiveOp::Le/Lt/Ge/Gt` satisfy). Multiplicative inverse
  (restricted to odd values) is a separate operation realized as a verb
  (`field_inv`).

- **Pow’s derivability.** Square-and-multiply is a fold whose body uses
  `Mul`. Yes — and ripple-carry add is a fold whose body uses `Succ`.
  Derivability is not the differentiator; folding-transformation fusion
  is.

**Decision**: The `PrimitiveOp` catalog extends with three substrate
primitives — `Div`, `Mod`, `Pow` — each realized as a
folding-transformation fold-rule per ADR-050’s width-parametric
evaluation. ADR-053 closes the wiki-enum disagreement by committing
`Γ = {Add, Sub, Mul, Div, Mod, Pow}` — the six ring-axis arithmetic
primitives on `Z/(2^n)Z`. The hypercube-axis operations
`{Xor, And, Or, Bnot}` remain the separate metric-dual family per the
`MetricAxis` enum.

**Per-variant semantics.**

- `Div(a, b) → q`. Euclidean quotient: the unique `q ∈ Z/(2^n)Z` such
  that `a = q·b + r` with `0 ⇐ r < b`, where both operands are read as
  unsigned big-endian integers at the common operand width. `b = 0`
  emits `ShapeViolation::ValueCheck` with constraint IRI
  `https://uor.foundation/op/Div/nonZeroDivisor`. Fold-rule realization:
  binary long division — `fold` over bit positions of `a` from MSB to
  LSB, maintaining `(remainder, quotient)` state, conditionally
  subtracting `b` when the working remainder reaches or exceeds `b` per
  the carry-recurrence identity. Geometric character: a new individual
  `op:Quotient` (the structural dual of `op:Scaling`), commitment to the
  `MetricAxis::Vertical` axis.

- `Mod(a, b) → r`. Euclidean remainder, dual to `Div`: returns the `r`
  companion of `divmod(a, b)`. Same `b = 0` discipline. Fold-rule shares
  structure with `Div`'s fold-rule — implementations may evaluate `Div`
  and `Mod` jointly and emit one of the components, or run independent
  fold passes; the architectural commitment is the byte-output
  equivalence `Add(Mul(Div(a, b), b), Mod(a, b)) == a` for `b > 0`.
  Geometric character: `op:Remainder`, also `MetricAxis::Vertical`.

- `Pow(base, exp) → base^exp mod 2^n`. Modular exponentiation at the
  operand width. Fold-rule realization: square-and-multiply — `fold`
  over bit positions of `exp`, maintaining an accumulator initialized to
  `1`, squaring at each step and conditionally multiplying by `base` per
  the current exp-bit. `Pow(0, 0) = 1` (the empty-fold convention per
  the substrate’s iteration model). Geometric character:
  `op:IteratedScaling`, `MetricAxis::Vertical`.

**Identity-catalogue commitments.** Each new primitive carries identity
individuals in the Lean corpus per the existing `op:Identity` pattern:

- DV_1: Euclidean division identity —
  `Add(Mul(Div(a, b), b), Mod(a, b)) == a` for `b > 0`. Universally
  valid at every Witt level. This is the structural identity the
  fold-rule’s correctness reduces to.

- DV_2: Remainder bound — `Lt(Mod(a, b), b) == 1` for `b > 0`.
  Universally valid.

- DV_3: Division by 1 — `Div(a, 1) == a` and `Mod(a, 1) == 0`.
  Universally valid.

- DV_4: Division by self — `Div(a, a) == 1` for `a > 0`;
  `Mod(a, a) == 0`. Universally valid.

- PW_1: Exponentiation identity at zero — `Pow(a, 0) == 1` universally;
  `Pow(0, b) == 0` for `b > 0`. Universally valid.

- PW_2: Recursive pow identity — `Pow(a, Succ(k)) == Mul(a, Pow(a, k))`.
  The structural identity the fold-rule’s square-and-multiply
  correctness reduces to. Universally valid.

- PW_3: Multiplicative split —
  `Pow(a, Add(j, k)) == Mul(Pow(a, j), Pow(a, k))`. Universally valid at
  sufficient Witt width for the additive operation.

The Witt-correction identity WC_12 (`δ(x) = (x − mul(x,x)) / 2`) is
directly expressible as `Div(Sub(x, Mul(x, x)), 2)` at the operand’s
Witt level; `Sub(x, Mul(x, x))` is even at every admitting Witt level,
so the Euclidean quotient is the exact value.

The identity individuals are emitted by the codegen pipeline alongside
the three `op:Operation` individuals (`op:div`, `op:mod`, `op:pow`) per
the spec/ namespace’s amendment-recording discipline.

**Catalog count**. The `PrimitiveOp` enum has 18 variants — the 15 prior
to this ADR plus `Div`, `Mod`, `Pow`. The `GeometricCharacter` enum
gains three new individuals: `Quotient` (Div), `Remainder` (Mod),
`IteratedScaling` (Pow). The amendment is recorded under ADR-013/TR-08
with the corresponding wire-format version constant.

**Consequences**: Wiki and substrate enum become consistent without
losing arithmetic expressivity. Every operation an application performs
on ring values stays a substrate-native folding-transformation, realized
through a single Term variant with a fused fold-rule — no
application-author decomposition into bit-level loops, no verb-walker
overhead for fundamental ring arithmetic. The catamorphism’s per-variant
fold-rule discipline extends uniformly: `Div(a, b)` evaluates
structurally the same way `Add(a, b)` does — single Term::Application,
single fold-rule, single byte-output. Compound operations (modexp, GCD,
extended Euclidean, polynomial evaluation, Newton’s iteration) remain
verbs per ADR-024 — they compose multiple substrate primitives because
they ARE multiple folding-transformations sequenced. The principle: one
folding-transformation = one Term variant.

ADR-019’s initial-algebra commitment strengthens: `Z/(2^n)Z` as a
substrate carrier admits the full ring-arithmetic vocabulary as
primitives, not as derived constructions. The Lean corpus’s identity
coverage of ring axioms (AA\_\*, AM\_\*, AR\_\*, MA\_\*) extends
naturally to the new primitives via DV\_\* and PW\_\* identities.

**Rejected alternative 1**: Keep `Div`/`Mod`/`Pow` as verbs in
`prism-numerics`. Rejected — the user-author surface `a / b` then lowers
to a verb-call Term::Application whose body the catamorphism walks via
`Recurse + Mul + Ge + Sub` (or `fold_n + Mul`) variant by variant. Per
the folding-transformation-fusion principle, this multiplies the
catamorphism’s per-evaluation Term-variant count without architectural
benefit; the fold can be fused into a single fold-rule at the substrate
level for the same byte-output.

**Rejected alternative 2**: Add `Div` with semantics restricted to
multiplicative inverse over invertibles. Rejected — partial-on-domain
primitive breaks the catalog’s totality convention; Euclidean division
is total over `b > 0`, well-defined structurally, and recovers the
multiplicative-inverse case as the special instance `Div(1, b)` when
`Mod(1, b) == 0` (i.e., when `b == 1` or the inverse exists).

**Rejected alternative 3**: Add only `DivMod(a, b) → (q, r)` as a single
coproduct-returning primitive. Rejected — every other binary
`PrimitiveOp` in the catalog returns a single TermValue; introducing a
coproduct-returning primitive complicates the catamorphism’s evaluation
surface and the `TermValue` carrier’s discipline. The architectural cost
of carrying `Div` and `Mod` separately (one extra fold-rule,
byte-output-equivalent to a joint impl up to a `Sub`) is lower than
admitting coproduct-shaped primitive results.

## ADR-054 — The Fold-Fusion Principle: every prism transformation is a folding operation; the catamorphism fuses composed folds by universal property

**Status**: Accepted.

**Context**: ADR-019 commits `pipeline::run` as the catamorphism — the
unique structure-preserving morphism from the initial algebra `Term`
over the foundation’s signature category into the runtime carrier
`R(H, B, A, R, C)`. ADR-029 commits the per-variant fold-rule
discipline: every `Term` variant has a deterministic byte-output
fold-rule the catamorphism applies inductively. ADR-053 commits the
substrate-Term arithmetic primitives as folding-transformations fused
into single Term variants per the byte-buffer fold-rule criterion.
ADR-024 commits the three-layer closure with verbs as Layer-3 named
compositions of prism operators applied to substrate primitives. ADR-031
commits the standard-library Layer-3 sub-crates (prism-numerics,
prism-crypto, prism-tensor, prism-fhe) carrying canonical axes and
verbs.

Across these commitments, an architectural property is implicit but
unstated: the per-variant fold-rule discipline plus the initial-algebra
universal property jointly guarantee that any composition of prism
operations — verb-bodied, prism-operator-composed, primitive-op-fused,
FirstAdmit-bodied (where ADR-035’s ψ-residuals discipline admits it),
axis-dispatched — collapses into a single structure-preserving morphism
into the runtime carrier. Per TC-01 this morphism monomorphizes to one
Rust routine per substitution-axis selection. The architecture realizes
**fold fusion** as its structural mechanism at every layer; it has not
been named.

Two consequential questions are also left unstated: what discipline
governs Layer-3 canonical axis impls' bodies, beyond the bare permission
of ADR-010’s arbitrary-Rust carve-out? And what role does the
substrate-Term realization of an operation play, beyond "the substrate
vocabulary admits it"?

**Decision**: The architecture commits the **Fold-Fusion Principle** as
a normative architectural statement spanning ADR-019, ADR-024, ADR-029,
and ADR-031.

**(1) Every prism transformation is a folding operation.** Every
operation reachable from a verb body, a `prism_model!` route body, a
resolver body, or a standard-library canonical axis-impl body is
expressible as a Term composition over the substrate’s `PrimitiveOp`
vocabulary plus the prism operator set (ADR-026) plus the closure-body
grammar’s higher-order variants per ADR-022 D3 + ADR-033 + ADR-034 +
ADR-035. The structural shape is a fold composition: each level of
composition is a fold whose body is a primitive or another fold.

**(2) The catamorphism fuses composed folds by universal property.** Per
ADR-019, the catamorphism is the unique structure-preserving morphism
from the initial algebra `Term` into the runtime carrier; uniqueness is
the fusion guarantee. Composed fold-rules — verb calls inlined into Term
subtrees at proc-macro expansion, prism operators lowering to specific
Term variants, per-variant fold-rules consumed inductively — compose
universally; the catamorphism IS the fusion of all per-variant
fold-rules into one structure-preserving map. No intermediate Term-tree
materialization is required during evaluation; no choice exists about
how to compose the per-variant fold-rules.

**(3) Three layers of fusion realize the principle concretely.** The
principle’s architectural realization stacks three fusion layers:

- **Macro-expansion fusion**. Verb-call sites lower to their Term
  subtrees at proc-macro expansion per ADR-024. Closure-body-grammar
  forms lower to specific Term variants per ADR-022 D3 + ADR-026 +
  ADR-033 + ADR-034 + ADR-035. After expansion, the verb-call walker is
  absent at run time; the Term arena is a fully-substituted composition
  over substrate variants and ψ-Term variants.

- **Catamorphism fusion**. Foundation’s `pipeline::run` evaluates the
  Term arena via the per-variant fold-rules per ADR-029. Per ADR-019,
  this is the unique morphism into the runtime carrier; the universal
  property guarantees the composed fold-rules fuse into one
  structure-preserving map. Substrate-primitive fold-rules operate on
  byte buffers directly (no intermediate `TermValue` records); verb
  bodies recurse into substrate-primitive fold-rules; the recursion is
  bounded by the Term arena’s structural depth.

- **Monomorphization fusion**. The catamorphism’s per-variant
  fold-rules + the application’s substitution-axis selection
  (`H, B, A, R, C`) monomorphize per the Rust type system. Per TC-01,
  the resulting Rust routine has no dynamic dispatch and no allocation;
  LLVM’s inlining collapses per-variant dispatch with fold-rule bodies
  into straight-line code. The application sees one Rust function per
  `PrismModel`-typed `forward` invocation.

**(4) Standard-library canonical axis impl body discipline.** Every
canonical axis implementation published in the standard-library Layer-3
sub-crates per ADR-031 carries a **substrate-Term verb body**. The axis
surface (declared via `axis!` per ADR-030) remains as the
typed-extension contract; the body is realized as a `verb!`-emitted Term
composition over substrate `PrimitiveOp` s and prism operators per
ADR-024. The discipline applies to prism-crypto’s `HashAxis` canonical
impls (`Sha256Hasher`, `Sha512Hasher`, `Sha3_256Hasher`, `KeccakHasher`,
`Blake3Hasher`), prism-numerics' `FieldAxis` canonical impls
(`PrimeFieldNumericSecp256k1` and analogues), prism-tensor’s
`TensorAxis` / `ActivationAxis` canonical impls (`CpuI8MatmulSquare`,
`CpuI8VectorActivation`, and analogues), and prism-fhe’s `FheAxis`
canonical impl (`OneTimePadFhe` and successor schemes when added).

The arbitrary-Rust body permission per ADR-010’s Hasher contract remains
for application-defined custom Hasher / axis impls; the standard library
does not exercise this carve-out — canonical impls follow the
substrate-Term-verb-body discipline by construction. This is the
architectural mechanism that makes the catamorphism’s structural reach
extend to the leaf level across the published canonical axis surface:
there is no opaque axis-kernel boundary inside the substrate’s
structural reach for standard-library canonical impls.

**Substrate-Term realization examples.** The principle’s reach across
operation-space is demonstrated by two structurally-distinct example
families in the standard library, which together cover the dichotomy
that defines operation-space:

- **prism-numerics — the algebraic example family.** Compound verbs
  (`modexp_p`, `polyeval`, `gcd`, `ext_euclidean`, `field_add<P>`,
  `field_sub<P>`, `field_mul<P>`, `field_inv<P>`, `fma`, `newton_step`,
  `horner`) compose substrate primitives `Add`, `Sub`, `Mul`, `Div`,
  `Mod`, `Pow` at Witt widths up to the host bounds' ceiling. The Lean
  corpus’s algebraic identity catalogue (AA\_\*, AM\_\*, AR\_\*, MA\_\*,
  DV\_\*, PW\_\*) backs the verb-level reasoning. Each verb body
  composes one or more `fold_n` / `first_admit_over_pairs` folds whose
  body is a primitive sequence over substrate-Term operands. The
  operations are **algebraically structured**: the verb-body correctness
  reduces to algebraic identities the substrate proves.

- **prism-crypto — the cryptographic example family.** The `HashAxis`
  canonical impls realize SHA-2, SHA-3, BLAKE3 as substrate-Term verbs
  composing W32 / W64 substrate primitives (`Add`, `Xor`, `And`, `Or`,
  `Bnot`, `Div`, `Mul`) plus rotate. The rotate operation may be
  realized as a verb composing `Or(Div(x, 2^k), Mul(x, 2^(width-k)))` at
  the operand’s Witt width, or — if measurement establishes a
  substrate-primitive emission story for the byte-buffer fold-rule — as
  a substrate primitive with an explicit byte-rotation fold-rule; both
  forms satisfy the principle. Each compression-round body is a fixed
  sequence of substrate primitives; the full compression folds 64 rounds
  (SHA-256), 80 rounds (SHA-512), or 24 rounds (Keccak); the hash itself
  folds over input blocks via `fold_n` plus pad-and-finalize via
  `Concat`. The operations are **iteration-structured**: the verb-body
  correctness reduces to byte-output equivalence with the canonical
  reference vectors, not to algebraic identities.

These two example families span the operation-space dichotomy: algebraic
(laws-structured) versus cryptographic (iteration-structured). The
principle’s coverage across the dichotomy demonstrates that the
fold-fusion structure is invariant under the body’s algebraic content —
what matters is the byte-buffer fold-rule decomposition into substrate
primitives, not whether the body satisfies non-trivial algebraic
identities. Any operation in operation-space falls under one structural
pattern or the other (or a composition), and both patterns reduce to
fold compositions under the principle.

**Closure under composition.** The Fold-Fusion Principle is closed under
composition: any expression in the prism vocabulary — a verb-call, a
prism_model body, a verb-of-verbs, a verb-composing-an-axis — compiles
to a fused fold by structural induction over the Term language. There is
no expression in the prism vocabulary that escapes the principle; the
closure is the architectural commitment.

**Consequences**: The architecture gains a unified structural commitment
connecting ADR-019 (catamorphism), ADR-024 (three-layer closure),
ADR-029 (per-variant fold-rules), ADR-031 (standard library), and
ADR-053 (folding-transformation criterion for substrate primitives).
Verb-body composition, prism-model composition, resolver-body
composition, and standard-library canonical axis-impl composition all
carry the same structural mechanism: each is a fold-rule composition
fused universally by the catamorphism into one Rust routine per
substitution-axis selection.

ADR-031’s standard-library Layer-3 sub-crates carry the updated body
discipline. This refines the standard library’s role from "publishing
the canonical typed-extension surface" to "publishing both the surface
and the canonical body realization in substrate-Term form." Application
authors consuming the standard library through the axis surface
(`Term::AxisInvocation`-keyed dispatch through `AxisTuple`) get
fold-fusion-reachable bodies by construction: the catamorphism walks the
canonical impl bodies structurally, with no opaque axis-kernel boundary
inside the substrate’s structural reach.

ADR-049’s cryptanalysis battery U1–U6 applies to the
substrate-Term-realized canonical impls byte-identically; the battery’s
empirical conclusions about axis-realized implementations transfer to
the substrate-Term forms by byte-output equivalence at the conformance
boundary.

Application architectures that consume the standard-library through the
axis surface continue to work unchanged at every observable surface —
the axis surface, the kind discrimination, the AxisTuple mechanism, the
`Term::AxisInvocation` lowering — all preserved. What changes is the
body’s structural visibility to the catamorphism, which is an internal
property of how axis dispatch is realized. The byte-output is identical
at every byte-observable surface.

Conformance commitment: each standard-library sub-crate’s conformance
test suite per ADR-031 includes byte-equivalence checks between the
substrate-Term verb body and the canonical reference vectors (FIPS-180-4
for SHA-2, FIPS-202 for SHA-3, the BLAKE3 spec for BLAKE3, the secp256k1
SEC 2 §2.4.1 vectors for the prime-field family, BLAS reference outputs
at integer precision for tensor, the FHE-scheme correctness predicates
for prism-fhe). The conformance evidence carries forward from any prior
pure-Rust impl of the same canonical operation; the substrate-Term form
is conformance-bound to the same reference vectors.

**Rejected alternative 1**: Commit fold fusion only as a documentation
property (ADR-019’s universal property **is** the fold fusion). Rejected
— leaves the standard-library canonical-impl-body discipline unstated,
so applications cannot rely on the catamorphism reaching through the
axis surface to the leaf level; the architecture’s "every transformation
is a fold" claim is implicit but not enforceable at the standard-library
boundary.

**Rejected alternative 2** (**superseded by ADR-055**): Require every
axis impl (including application-author custom impls) to use
substrate-Term verb bodies. Rejected — overreaches ADR-010’s deliberate
permission for arbitrary-Rust Hasher impls; application authors writing
custom axes for novel domains may not have a substrate-Term
decomposition of their kernel, and forcing one would block the
open-ended substrate-extension lane ADR-030 commits to. The discipline
applies to the standard library as canonical guidance, not as a
substrate-level enforcement. **Superseded by ADR-055**: implementer
experience proved that "novel-domain axes that cannot be expressed in
substrate Terms" are not actually prism axes — they are unverifiable
opaque kernels that defeat ADR-001 + ADR-019’s verifiability commitment,
and the catamorphism’s structural reach must extend to every axis
surface uniformly. ADR-055 universalizes the substrate-Term verb body
discipline via type-system enforcement (the `SubstrateTermBody`
supertrait bound on `AxisExtension`); ADR-010’s arbitrary-Rust carve-out
for Hasher impls is amended accordingly.

**Rejected alternative 3**: Eliminate the axis surface entirely for
canonical implementations; replace canonical hash / tensor / fhe axes
with bare verbs in prism-crypto / prism-tensor / prism-fhe. Rejected —
the axis surface is the typed-extension declaration mechanism per
ADR-030, providing the kind discrimination (HashAxis vs TensorAxis vs
FheAxis) that AxisTuple-keyed dispatch requires per ADR-007. Verbs alone
don’t carry that kind discrimination at the substrate level; the axis
surface is structurally load-bearing for the substitution-axis
mechanism. The principle keeps the axis surface intact and commits the
body discipline; both surfaces coexist as the typed-extension
declaration and the substrate-Term realization respectively.

## ADR-055 — Universal substrate-Term verb body discipline: the `SubstrateTermBody` supertrait makes fold-fusion structurally universal for every axis impl

**Status**: Accepted. **Supersedes**: ADR-054 Rejected alternative 2
(the standard-library-only scope of the canonical axis impl body
discipline). **Amends**: ADR-010 (the arbitrary-Rust Hasher carve-out).

**Context**: ADR-054 commits the Fold-Fusion Principle as the
architectural mechanism realizing the Conceptual Model’s C2 (zero
runtime movement) cost commitment. The principle’s standard-library
realization — the canonical axis impl body discipline — requires every
published canonical axis impl in the standard-library Layer-3 sub-crates
per ADR-031 to carry a substrate-Term verb body. ADR-054 Rejected
alternative 2 explicitly carved out application-author custom axes from
this discipline, citing ADR-010’s deliberate permission for
arbitrary-Rust Hasher impls and a concern that "novel-domain axes for
which substrate-Term decomposition is unknown would be blocked."

Implementer experience proved the carve-out load-bearing in the wrong
direction: it prevents prism from supporting fold fusion for
**arbitrary** operations that implement prism. An application-author
custom axis that opts into arbitrary-Rust body — say, a third-party
`CustomCompressionAxis` whose kernel calls into a vendor SIMD intrinsic
via FFI, or a domain-specific axis whose kernel is hand-tuned assembly —
produces a `Term::AxisInvocation` whose body the catamorphism cannot
reach. The catamorphism’s structural reach stops at the axis dispatch;
the kernel body is opaque to fold-fusion thereafter. Per ADR-054’s three
fusion layers, the second layer (catamorphism fusion) cannot fuse what
it cannot see; the third layer (monomorphization fusion) inlines through
the axis dispatch but cannot inline through an opaque kernel body.

The Conceptual Model’s C2 commitment is the byte-output-equivalent of
"every transformation reachable from `forward(input)` is a folding
operation that fuses universally" — but as long as ADR-054’s discipline
is opt-in, the commitment is provisional. Applications consuming any
non-conforming axis impl lose the structural-inference guarantee per
ADR-001 + ADR-019 at that axis’s surface; the framework’s verifiability
commitment is no longer end-to-end.

The previously-rejected alternative’s central concern — "novel-domain
axes may not have a substrate-Term decomposition of their kernel" —
turns out to be the wrong framing. Per ADR-019’s initial-algebra
commitment, **every** operation an application expresses on substrate
values is an element of the term language F generates over the
substrate’s `PrimitiveOp` vocabulary. An operation that genuinely cannot
be expressed in substrate Terms is not a prism operation — it is an
off-substrate computation that defeats the catamorphism’s structural
reach. Such computations are admissible at the host boundary (outside
the catamorphism, as host-side wrappers around `forward(input)`) but not
as axis impls inside the catamorphism’s reach.

The architectural choice: either accept that fusion is provisional (per
ADR-054 RA2’s original framing) and weaken C2 to "fusion holds for
standard-library impls; application-author custom impls opt out at their
own risk"; or commit fusion as a universal structural property by
extending the body discipline to every axis impl via type-system
enforcement. The second is the architectural commitment the framework’s
verifiability and zero-cost claims require.

**Decision**: ADR-055 commits the **universal substrate-Term verb body
discipline** — every `AxisExtension` impl per ADR-030 (standard-library
AND application-author custom) MUST carry a substrate-Term verb body.
The discipline is enforced through a foundation-declared sealed
supertrait bound on `AxisExtension`:

``` rust
// uor_foundation::pipeline (extension)

/// Substrate-Term verb body discipline per ADR-055. Every axis impl
/// must decompose its kernel body to a substrate-Term composition
/// the catamorphism can fuse through. Sealed; emission is via the
/// `axis!` SDK macro per ADR-030.
pub trait SubstrateTermBody: __sdk_seal::Sealed {
    /// The Term arena slice the axis kernel decomposes to.
    /// Read by the catamorphism's `Term::AxisInvocation` fold-rule
    /// per ADR-029 — the per-variant fold-rule walks this slice
    /// inductively rather than calling an opaque kernel function.
    fn body_arena() -> &'static [Term];
}

/// Updated `AxisExtension` declaration per ADR-030, amended by ADR-055
/// to require `SubstrateTermBody`. Application-author custom axes that
/// cannot decompose to substrate Terms fail to compile.
pub trait AxisExtension: __sdk_seal::Sealed + SubstrateTermBody {
    // ... existing ADR-030 surface ...
}
```

The `axis!` SDK macro per ADR-030 + ADR-052 emits the
`SubstrateTermBody` impl alongside the `AxisExtension` impl. The macro’s
input gains a normative `body` clause carrying the Term composition the
kernel decomposes to — emitted via the same `verb!`-style closure-body
grammar per ADR-022 D3 + ADR-026 + ADR-033 + ADR-034 + ADR-035. The
macro’s emission discipline:

``` rust
axis! {
    pub trait CustomHashAxis: AxisExtension {
        fn hash(input: &[u8]) -> Digest32;
        fn body = |input| {
            // Substrate-Term composition expressing the kernel.
            // Closure-body grammar per ADR-022 D3 / ADR-026 / ADR-035.
            // The macro lowers this to the Term arena that
            // SubstrateTermBody::body_arena() returns.
            ...
        };
    }
}
```

For impls of an existing axis trait, the impl site provides the body:

``` rust
impl CustomHashAxis for MyHasher {
    fn body() -> impl Fn(&[u8]) -> Digest32 {
        |input| { /* substrate-Term composition */ }
    }
}
```

The macro emits both `AxisExtension for MyHasher` and
`SubstrateTermBody for MyHasher` together; the latter’s `body_arena()`
returns the static slice the closure decomposes to.

**Catamorphism fold-rule extension per ADR-029**. The per-variant
fold-rule for `Term::AxisInvocation { axis_index, kernel_id, inputs }`
is amended: instead of "dispatch through
`<A as AxisTuple>::dispatch(axis_index, kernel_id, &evaluated_inputs)`
to the kernel function and emit its result," the fold-rule now reads the
axis’s `SubstrateTermBody::body_arena()` and **recursively folds** the
body’s Term arena with the evaluated inputs bound in scope. The
catamorphism’s structural reach extends through the axis surface to the
leaf level for every axis impl, not just standard-library canonical
impls. ADR-054’s three fusion layers (macro-expansion fusion,
catamorphism fusion, monomorphization fusion) all reach the leaf level
uniformly across the axis surface.

The previous "kernel function" dispatch path is preserved as an
**optional fast-path** for axes whose `SubstrateTermBody::body_arena()`
decomposes to a single primitive (e.g., a 1-Term arena pointing to a
single `PrimitiveOp::Add` would be byte-output-equivalent to calling the
kernel directly). Implementations may apply this optimization as
strategy selection per ADR-026’s three-way responsibility split; the
architectural commitment is to byte-output equivalence at every input,
not to a specific evaluation strategy.

**ADR-010 amendment**. ADR-010 originally permitted Hasher impls to have
arbitrary-Rust bodies. ADR-055 amends this: Hasher impls (now `HashAxis`
impls per ADR-031) are axis impls and MUST satisfy the universal
substrate-Term verb body discipline. The amendment is mechanical — the
`axis!` macro per ADR-052’s generic-form emission accepts a `body`
clause for `HashAxis` impls just as it does for any other axis.
Standard-library `Hasher` impls (`Sha256Hasher`, `Sha512Hasher`,
`Blake3Hasher`, etc.) already satisfy this per ADR-054’s canonical axis
impl body discipline; application-author custom Hashers (a custom domain
hash, a domain-specific keyed primitive, etc.) provide a `body` clause
too. The cryptographic verification surface per ADR-049’s σ-Projection
Hardening Principle (U1–U6) applies to the substrate-Term-realized body
byte-identically.

**Application-author custom-axis migration path**. Application authors
with pre-ADR-055 axes whose kernels are arbitrary-Rust bodies have two
options:

1.  **Decompose to substrate Terms**. If the kernel is expressible in
    the closure-body grammar (any combination of `PrimitiveOp` s per the
    post-ADR-053 18-variant catalog, prism operators per ADR-026,
    higher-order constructs per ADR-022 D3 + ADR-033 + ADR-034 +
    ADR-035), the author writes the decomposition as a `body` clause;
    the macro emits both impls. This is the universal path; per
    ADR-019’s initial-algebra commitment, every prism operation is
    substrate-Term decomposable.

2.  **Move out of the axis surface**. If the kernel is genuinely
    off-substrate (an FFI call, a vendor intrinsic, an opaque service
    invocation), the author moves it out of the `AxisExtension` lane and
    into a host-boundary wrapper around `forward(input)`. The
    off-substrate computation lives outside the catamorphism’s reach,
    where it always did; the framework’s verifiability commitment does
    not extend to it; the host-boundary contract is the application’s
    responsibility.

There is no third option per ADR-055’s universal discipline. An axis
impl is either substrate-Term-decomposable (option 1) or not an axis
impl (option 2). The carve-out ADR-054 RA2 admitted for "novel-domain
axes for which substrate-Term decomposition is unknown" reframes per
ADR-055: if substrate-Term decomposition is unknown, the operation is
not yet a prism operation — it is a research direction for extending the
framework’s primitive vocabulary or the closure-body grammar via
ADR-013/TR-08.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**. ADR-055
IS a substrate amendment under this ADR’s rule. Foundation declares the
`SubstrateTermBody` trait; the `AxisExtension` trait’s supertrait list
extends to include `SubstrateTermBody`; the catamorphism’s
`Term::AxisInvocation` fold-rule per ADR-029 extends to recursively fold
the body’s Term arena; the `axis!` SDK macro per ADR-030 + ADR-052
extends to emit both impls together with the new `body` clause. The wire
format is unchanged (`Term::AxisInvocation`'s on-wire shape is
preserved; the `body_arena()` slice is a static const, not wire-format
state); the version constant bumps per this ADR’s rule for the new
trait.

**Consequences**: Fold-fusion becomes structurally universal across
every axis impl. The Conceptual Model’s C2 (zero runtime movement)
commitment becomes byte-output-equivalent for every prism transformation
regardless of which axis the application selects. ADR-054’s three fusion
layers reach the leaf level uniformly; the catamorphism’s structural
reach has no opaque axis-kernel boundary anywhere in any conforming
implementation. Implementer crates supporting fold-fusion for arbitrary
operations (the prism repository realizing uor-foundation, plus any
application that uses prism) gain the architectural guarantee that their
compositions over arbitrary axis impls fuse universally.

The framework’s verifiability commitment per ADR-001 + ADR-019
strengthens: every prism operation is structurally inspectable by the
verifier (`prism-verify`'s anamorphism walks the Term arena including
axis bodies). Replay equivalence per TC-05 extends to axis-body
evaluation; the verifier reproduces the catamorphism’s full structural
fold through axis surfaces without invoking the axis kernel’s Rust body
separately. The trace per ADR-008 records `Term::AxisInvocation` events
that reference the static `body_arena()` slice; replay deterministically
reproduces the kernel’s byte output.

ADR-054’s standard-library canonical axis impl body discipline becomes a
special case of ADR-055’s universal discipline. ADR-031’s
standard-library inclusion criterion ("each canonical axis impl carries
a substrate-Term verb body") is no longer an additional discipline — it
is the same trait bound every axis impl satisfies. Standard-library and
third-party Layer-3 axes are architecturally identical with respect to
fold-fusion reach; the operational distinctions per ADR-031
(foundation-maintained, conformance-tested, recommended-for-production)
remain operational, not architectural.

The `axis!` SDK macro’s emission discipline gains a normative `body`
clause. ADR-052’s generic-form companion per ADR-052 carries the body
emission for parametric impls; ADR-030’s per-method `KERNEL_*` const
surface is preserved for axis-dispatch routing but the kernel’s **body**
is the substrate-Term decomposition, not arbitrary Rust.
Application-author tooling for axis declaration (the `axis!` invocation,
the `verb!`-style body grammar, the SDK’s diagnostic surface for
closure-body violations) is uniform across all axis impls.

**Rejected alternative 1**: Make `SubstrateTermBody` an optional
supertrait — axes that implement it gain fusion, axes that don’t fall
back to opaque-kernel dispatch. Rejected — preserves the carve-out
ADR-054 RA2 originally admitted, which is exactly what implementer
experience proved load-bearing. A non-mandatory bound gives applications
the same provisional-fusion guarantee they had before; the framework’s
verifiability and zero-cost claims remain end-to-end-failable at the
first non-conforming axis surface.

**Rejected alternative 2**: Enforce the discipline at the SDK macro
level only (the macro rejects axis declarations without a body clause)
rather than at the trait level. Rejected — the SDK macro is one path
through which axes are declared; applications might bypass the macro for
advanced use cases (custom proc-macro emission, hand-written impls per
ADR-030’s `axis!` macro’s normative-but-not-exclusive role). The
supertrait bound is the type-system enforcement that holds regardless of
how the impl was generated.

**Rejected alternative 3**: Replace `Term::AxisInvocation` entirely with
substrate-Term inlining at proc-macro expansion (every axis call site
lowers to its body’s Term subtree, no axis dispatch at runtime).
Rejected — the axis surface per ADR-030 + ADR-007 is the
substitution-axis mechanism the framework’s parametric-in-axes
commitment depends on; eliminating the `Term::AxisInvocation` lowering
would remove the substitution-axis selection point and force every model
declaration to inline its axis selections at proc-macro time, breaking
ADR-030’s open-ended substrate-extension lane. ADR-055 keeps the axis
surface intact AND extends fusion through it via the `SubstrateTermBody`
supertrait; both architectural commitments survive.

**Rejected alternative 4**: Provide ADR-055 as discipline-level guidance
only (per ADR-054’s standard-library-only framing extended verbally to
all axes) without type-system enforcement. Rejected — implementer
experience proved that discipline-level commitments are weaker than the
architectural property requires. ADR-054 RA2’s original framing was
discipline-level; the result is provisional-fusion. Type-system
enforcement via the supertrait bound is the architectural mechanism that
makes fusion universal — applications that try to declare an axis
without a body clause fail to compile, not at runtime.

## ADR-056 — ψ-residuals discipline scope refinement: the discipline applies to the route body’s syntactic surface, not to compound verbs or axis impl bodies

**Status**: Accepted. **Refines**: ADR-035 (ψ-residuals discipline on
verb-body composition). **Extends**: ADR-046 (verb-body / resolver-body
scope-boundary clarification).

**Context**: ADR-035 commits the **ψ-residuals discipline** as the
architectural mechanism that keeps prism’s typed-iso surface
structurally determined — admission is a property of the value’s
k-invariant signature per the canonical k-invariants branch, not a
runtime predicate enumerated over byte values. ADR-035 forbids
`Term::FirstAdmit`, `Term::AxisInvocation`, and byte-comparison/concat
`PrimitiveOp` emissions (`Le`, `Lt`, `Ge`, `Gt`, `Concat`) in "verb-body
terms," checked at proc-macro expansion by the SDK’s `verb!` and
`prism_model!` macros.

ADR-035’s wording "verb-body terms" is ambiguous across the wiki’s
verb-body categories that subsequent ADRs introduced. Verb bodies now
appear at four distinct architectural layers:

1.  **Route bodies** — the closure body the `prism_model!` macro emits
    as the application’s typed-iso surface (per ADR-020). The route body
    determines the application’s structural admission relation.

2.  **Compound verb bodies** — verbs declared via `verb!` per ADR-024
    that the route body calls. These are Layer-3 named compositions of
    operators; their Term arenas fold-fuse into the route’s evaluation
    at the catamorphism’s invocation per ADR-054, but are syntactically
    distinct from the route’s direct emissions.

3.  **Axis impl bodies** — the substrate-Term `body` clause every
    `AxisExtension` impl carries per ADR-055’s universal discipline. The
    catamorphism’s `Term::AxisInvocation` fold-rule per ADR-029
    recursively folds these per ADR-055.

4.  **Resolver bodies** — the `resolve` method bodies of
    `<ψ-stage>Resolver<H>` impls per ADR-036. Already documented as
    unrestricted per ADR-046.

Implementer-feedback loop per
<span id="feedback-implementer-loop"></span>: reading ADR-035’s
discipline as applying to **all four** categories blocks load-bearing
compound operations in the standard library’s canonical axis impls per
ADR-054 + ADR-055:

- **SHA padding** uses `PrimitiveOp::Concat` to assemble the padded
  input message (input \|\| `0x80` \|\| zero-bytes \|\| length-encoded
  suffix) and `PrimitiveOp::Le`/`Lt` to compute the padding length
  relative to the block-size threshold.

- **HMAC** uses `PrimitiveOp::Concat` to construct the inner and outer
  keyed inputs (key XOR ipad \|\| message; key XOR opad \|\|
  inner-hash).

- **Merkle tree construction** uses `PrimitiveOp::Concat` to combine
  left and right child hashes before re-hashing.

- **Tensor saturation** and analogous element-wise clamping operations
  use `PrimitiveOp::Le`/`Ge` to clamp values to saturation bounds.

- Many cryptographic, tensor, and FHE compound operations need similar
  `Concat`-based composition or comparison-based reduction.

Without scope refinement, ADR-055’s universal substrate-Term verb body
discipline (requiring every axis impl to provide a `body_arena()`
substrate-Term decomposition) is unattainable for these canonical impls
— the substrate-Term decomposition needs `Concat`/`Le`/`Lt`/`Ge`/`Gt`,
which ADR-035 rejects. The wiki internally contradicts itself: ADR-055
commits universal substrate-Term decomposition; ADR-035 (read broadly)
forbids the substrate primitives that decomposition requires.

The contradiction resolves by recognizing that ADR-035’s discipline was
about the typed-iso surface’s **structural shape**, not the substrate’s
**vocabulary**. The discipline keeps the route body’s admission
commitment structural — the route author commits to a ψ-chain
composition (per ADR-035’s canonical k-invariants branch), not to a
byte-search predicate. Compound operations the route composes (via verb
calls or axis dispatch) are substrate-vocabulary closures whose internal
byte-comparison or byte-concat is a structural-fold detail, fold-fused
into the route’s evaluation per ADR-054, not a typed-iso-surface
admission predicate.

**Decision**: ADR-056 refines ADR-035’s scope. The ψ-residuals
discipline applies to the **route body’s syntactic surface** — the
closure body the author writes directly in the `prism_model!`-declared
`route` function. The discipline does NOT apply to:

- **Compound verb bodies** declared via `verb!` per ADR-024. Verbs are
  Layer-3 named compositions of operators; their internal Term
  compositions are unrestricted within the substrate’s `PrimitiveOp`
  catalog per ADR-053 (the post-ADR-053 18-variant catalog including
  `Concat`, `Le`, `Lt`, `Ge`, `Gt`) plus the prism operator set per
  ADR-026 plus `Term::AxisInvocation` (a verb composing axes per
  ADR-030). The discipline is enforced at the verb-CALL site in the
  route body (the route cannot directly emit ψ-residual syntactic
  forms), not at the verb-BODY site.

- **Axis impl bodies** per ADR-055’s universal substrate-Term verb body
  discipline. The `body` clause in `axis!` macro invocations is
  unrestricted; axis impl bodies may use the full substrate vocabulary
  including `Concat`, `Le`, `Lt`, `Ge`, `Gt`, and `Term::AxisInvocation`
  (an axis body composing other axes). The catamorphism’s
  `Term::AxisInvocation` fold-rule recursively folds these per ADR-029 +
  ADR-055.

- **Resolver bodies** per ADR-046’s scope-boundary clarification.
  Already documented as unrestricted; ADR-056 reaffirms the boundary.

**Architectural distinction**. The discipline is about what the AUTHOR
WRITES in the route closure body — the typed-iso surface’s **syntactic
shape** — NOT about what the catamorphism EVALUATES at runtime. After
macro expansion + fold-fusion per ADR-054, the route’s evaluation
includes the inlined Term arenas of every verb and axis impl the route
reaches, and those arenas can contain `Concat`, `Le`, etc. — the route’s
typed-iso surface stays structural because the route’s syntactic
emission is a ψ-chain composition, not a byte-search predicate. The
fold-fusion mechanism per ADR-054 + ADR-055 fuses verb / axis bodies
into the route’s evaluation as one Rust routine per substitution-axis
selection per TC-01; the byte-comparison / byte-concat operations the
inlined bodies use are fold-fused into the structural evaluation, not
exposed as admission-determining predicates at the typed-iso surface.

**Discipline enforcement mechanism**. The SDK macros realize the
discipline through syntactic positioning:

- The `prism_model!` macro walks the **route closure body** (the `route`
  function declaration in the `impl PrismModel for <Model>` block) at
  proc-macro expansion. Direct syntactic emissions of `concat(…​)`, `<`,
  `⇐`, `>`, `>=`, `first_admit(…​)`, `hash(…​)`, or `<axis>::<method>(…​)`
  axis-invocation forms are rejected at this site per ADR-035’s
  commitment. Verb-call sites (e.g., `merkle_root(leaves)`) are
  admissible — the syntactic form is a verb name, not a ψ-residual
  operation, even if the verb internally uses ψ-residual substrate
  primitives.

- The `verb!` macro emits verb-body Term arenas without applying the
  ψ-residuals walk to those arenas. Verb bodies are admissible Term
  compositions per ADR-024’s three-layer closure, restricted only by
  substrate-vocabulary closure per ADR-013 + ADR-053. A verb’s body may
  use any `PrimitiveOp` discriminant from the canonical catalog, any
  prism operator per ADR-026, `Term::AxisInvocation` to compose axes,
  `Term::FirstAdmit` for bounded search per ADR-034, and any other Term
  variant the substrate vocabulary admits.

- The `axis!` macro per ADR-030 + ADR-052 + ADR-055 emits axis-impl-body
  Term arenas without applying the ψ-residuals walk. Axis bodies are
  admissible per ADR-055’s universal substrate-Term body discipline,
  restricted only by `SubstrateTermBody` decomposability per ADR-055.

The ψ-residuals walk that ADR-035 specifies is therefore a
**route-body-syntactic-surface** check. Verbs and axis impls called from
the route are opaque to the walk; their internal compositions are
governed by the substrate’s closure per ADR-013/TR-08 and by ADR-055’s
substrate-Term-body discipline, not by ADR-035’s discipline.

**Canonical use cases enabled**. The scope refinement enables
substrate-Term decomposition of every canonical axis impl per ADR-031 +
ADR-054 + ADR-055:

- SHA-2 / SHA-3 / BLAKE3 **compression functions** compose `Add`, `Xor`,
  `And`, `Or`, `Bnot` plus rotate per round at W32 / W64 widths.

- SHA-2 / SHA-3 **padding** composes `Concat` of input + delimiter
  byte + zero-pad + length suffix, with `Le`/`Lt` computing the padding
  length.

- **HMAC** verb composes `Concat` of `key XOR ipad` \|\| message, then
  hash composition with `Concat` of `key XOR opad` \|\| inner-hash.

- **Merkle tree** construction verb composes `Concat` of left-child \|\|
  right-child at each level, then hash per level, via `tree_fold` per
  ADR-026 G15.

- **Tensor saturation** verbs (`saturate_i8`, `clamp_to_range`,
  `relu_i8`) compose `Le` / `Ge` against the saturation bounds and
  `Match` per ADR-022 D3 G6 for the clamping decision.

- **Bounded-precision arithmetic** verbs (e.g., `field_inv_modp`,
  `mod_reduce`) compose `Le` / `Lt` for comparison-based reduction
  steps.

These are all valid substrate-Term verb bodies per ADR-055’s universal
discipline; ADR-056’s scope refinement closes the previous wiki-internal
contradiction without weakening ADR-035’s architectural intent.

**Consequences**: The standard library’s canonical axis impls per
ADR-031 + ADR-054 + ADR-055 have substrate-Term decompositions composing
the full substrate vocabulary in their `body` clauses without violating
ADR-035’s discipline. SHA padding, HMAC, Merkle, tensor saturation, and
analogous compound operations across the standard-library Layer-3
sub-crates are now implementable as conformant prism axis impls. The
framework’s verifiability commitment per ADR-001 + ADR-019 is unaffected
— the catamorphism’s structural reach extends through every verb and
axis surface to the leaf level per ADR-055, and the route’s typed-iso
surface remains structurally shaped per ADR-035.

The architectural commitment per ADR-035 — admission is structural, not
search-based — is preserved at the route-body layer where it matters.
The route author commits to a typed-iso surface whose admission is
determined by the value’s k-invariant signature (the canonical
k-invariants branch per ADR-035 ψ_1 → ψ_7 → ψ_8 → ψ_9 emitting a
structural κ-label). Compound operations the route composes are
substrate-vocabulary closures whose internal byte-level fold-rules are
fold-fused into the route’s structural evaluation per ADR-054.

Application authors with routes that previously appeared to require
byte-search operations restructure by introducing compound verbs that
internally compose those operations. The verb DECLARATION uses the full
substrate vocabulary; the route’s CALL to the verb uses the verb’s name
(a Layer-3 identifier per ADR-024). The discipline at compile time
rejects the literal `concat(a, b)` in the route body but accepts
`merkle_root(leaves)` where the `merkle_root` verb internally composes
`concat` calls.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**. ADR-056
is **not** a substrate amendment. It refines the proc-macro-time
enforcement scope of ADR-035’s pre-existing discipline; no substrate
primitives are added or removed; no Term variants change; no wire-format
fields change. The SDK proc-macro mechanism that walks the route closure
body is the same mechanism per ADR-035 + ADR-026’s identifier-resolution
rules; ADR-056 specifies the syntactic boundary of the walk’s scope.

**Rejected alternative 1**: Drop ADR-035’s ψ-residuals discipline
entirely. Rejected — the discipline is load-bearing for the framework’s
verifiability commitment per ADR-001 + ADR-019; without it, application
authors can write byte-search admission relations at the typed-iso
surface, defeating the structural-inference commitment that
distinguishes prism from arbitrary-Rust-compute frameworks. The
discipline’s purpose (route-body structural shape) is preserved; only
the scope is refined.

**Rejected alternative 2**: Maintain ADR-035’s broad scope and
re-engineer the canonical axis impls to avoid `Concat`/`Le`/etc.
Rejected — these primitives are foundational to cryptographic and tensor
compound operations; re-engineering would require parallel
non-byte-comparison primitives or routing the operations through
resolver bodies (where ψ-residuals are admissible per ADR-046). Both
alternatives create architectural complexity for an artificial
restriction; the discipline’s purpose is structural-admission shape at
the route layer, not vocabulary restriction at the substrate layer.

**Rejected alternative 3**: Move the discipline to a typed-iso-surface
annotation the author adds explicitly to the route signature. Rejected —
implicit-by-syntactic-position is simpler than explicit-by-annotation;
the proc-macro mechanism already distinguishes route-body emissions from
verb-body and axis-body emissions through the macro invocation surface;
adding an annotation requirement adds boilerplate without architectural
benefit.

**Rejected alternative 4**: Permit ψ-residuals in compound verb bodies
but maintain the ban on `Term::AxisInvocation` everywhere (including
verb bodies). Rejected — verbs that compose axis kernels (e.g., HMAC
composing two hash invocations) need `Term::AxisInvocation` in their
body. ADR-055’s universal substrate-Term verb body discipline already
accepts `Term::AxisInvocation` in axis impl bodies (where the
catamorphism’s `Term::AxisInvocation` fold-rule recursively folds them);
extending the same admission to compound verb bodies is structurally
identical and architecturally consistent.

## ADR-057 — Bounded recursive structural typing: `ConstraintRef::Recurse` substrate amendment and foundation shape-IRI registry

**Status**: Accepted.

**Context**: ADR-024 commits the framework’s three-layer algebraic
closure with implementation closure as Layer 3 — each application
declares verbs (named compositions of prism operators over substrate
primitives) and Layer-3 axes (substrate-extension vocabularies declared
via `axis!` per ADR-030). ADR-026 commits the `partition_product!` and
`partition_coproduct!` SDK macros as the structural-decomposition
machinery for typed input shapes; ADR-033 extends them with the
factor-field-directory mechanism (G20) for named-field forms. The
combination is the framework’s vocabulary for expressing typed
structural decomposition at the application level.

What is not yet expressible: **bounded recursive structural typing** at
the constraint-geometry level. Application-domain values whose typed
form admits self-reference up to a bounded depth — JSON values, XML
documents, syntax trees of programming languages, S-expressions of
homoiconic languages, ASN.1 or Protocol Buffer message families,
filesystem-like hierarchies, categorical constructions like rose trees
or bounded forests, any `partition_coproduct`-shaped vocabulary whose
operand set includes the vocabulary itself — cannot be declared as
`ConstrainedTypeShape` impls under the current macro surface. The
const-evaluation barrier makes direct self-reference in
`partition_coproduct!`'s operand list non-terminating: the macro’s
expansion calls \<#operand as ConstrainedTypeShape\>::SITE_COUNT in
const context per the emitted SITE_COUNT derivation, and Rust’s const
evaluator cannot resolve a self-referential constant. Indirect
self-reference (recursive trait impls with mutual references between
shape types) hits the same barrier through transitivity.

Static depth unrolling — instantiating ShapeAtDepth\<N\> for
`N = 0..=MAX_DEPTH` and assembling the recursive shape as a
const-generic-parameterized type family — is mechanically realizable but
combinatorially explosive. A JSON value at MAX_JSON_DEPTH = 32 with
MAX_ARRAY_ELEMENTS = 256 unrolls to a constraint set of size
`~256^32 ≈ 10^77` — beyond any plausible \<B as
HostBounds\>::NERVE_CONSTRAINTS_MAX or per-stage carrier ceiling. The
combinatorial wall is real; static unrolling is not the realizable path.

Three architectural readings of the gap, none satisfactory under the
current substrate vocabulary: (1) reduce the constraint-geometry depth
and fanout below the parser-level bounds, creating a model/parser bound
mismatch where values admissible to the parser carry no
constraint-geometry typing; (2) express only the top-level structural
cases at the constraint-geometry level, treating recursive content as
opaque bytes that resolvers decode internally — sacrificing the
typed-distinction-at-constraint-geometry commitment for the recursive
content; (3) duplicate the recursive-grammar handling per application,
with each application inventing its own mechanism for the const-eval
cycle break. Each fails the architectural goal of expressing the
application’s typed structural form at the framework’s natural level of
structural commitment.

The framework already has the primitives that compose to express bounded
recursive structure — they are not yet wired together at the
constraint-geometry level.
`Term::Recurse { measure_index, base_index, step_index }` per the
substrate-Term arena (foundation’s enforcement module) is the
value-level bounded-recursion primitive: the catamorphism evaluates the
descent measure to `n`, applies the base case when `n = 0`, and iterates
the step `n` times with the recursive-call placeholder bound to the
previous iteration’s result. The discrete-clock model per ADR-032
explicitly saturates `CYCLE_SIZE` at `u64::MAX` for cardinalities beyond
direct representation — the framework’s designated handling of
bounded-but-enormous populations.
`ConstraintRef::Bound { observable_iri, bound_shape_iri, args_repr }`
per ADR-040 already carries string-IRI references in the constraint
vocabulary, demonstrating that shape-IRI references at the constraint
level are within the framework’s primitive surface. What is missing is a
dedicated `ConstraintRef` variant for **bounded recursive shape
reference** — the structural analog of `Term::Recurse`.

**Decision**: ADR-057 commits a coupled substrate amendment introducing
the framework’s constraint-level bounded-recursion primitive plus the
shape-IRI registry mechanism that catalogs the shapes admissible as
recursion targets:

**(1) Foundation declares `ConstraintRef::Recurse` and the
`LeafConstraintRef::Recurse` parallel.** A new variant lands in
foundation’s `ConstraintRef` enum per the
substrate-amendment-via-foundation rule (ADR-013/TR-08):

``` rust
pub enum ConstraintRef {
    // ... existing variants (Residue, Hamming, Depth, Carry, Site,
    // Affine, SatClauses, Bound, Conjunction) ...

    /// Bounded recursive shape reference per ADR-057. The constraint
    /// references another `ConstrainedTypeShape` by its content-
    /// addressed IRI, with an explicit descent budget bounding the
    /// recursion at evaluation time. The constraint expands at the
    /// framework's ψ_1 NerveResolver to the referenced shape's
    /// `CONSTRAINTS` array unrolled up to `descent_bound` levels;
    /// `descent_bound = 0` terminates the recursion (the referenced
    /// shape contributes no further constraints at this depth).
    Recurse {
        shape_iri: &'static str,
        descent_bound: u32,
    },
}
```

The same variant lands in `LeafConstraintRef`. `Recurse` is itself
non-recursive at the variant level (the recursion is in the shape-IRI
reference graph, which is bounded by `descent_bound` at every reference)
so it composes with `Conjunction`'s leaf-conjuncts and with all other
variant slots without re-introducing the deep-Conjunction problem
ADR-040 already solved for `Bound`.

**(2) Foundation maintains a closed shape-IRI registry.** The foundation
crate hosts a `pub mod shape_iri_registry` module whose role mirrors the
observable-IRI registry per ADR-038/049: a closed catalog of shape IRIs
admissible as recursion targets, with foundation-vetted registration
semantics. Standard-library Layer-3 sub-crates per ADR-031 and
application crates register their `ConstrainedTypeShape` impls at
compile time via a `register_shape!` SDK macro emitting the registration
metadata into a foundation-known link-section, analogous to how the
observable-IRI registry collects observables across crates. The registry
is consulted by ψ_1’s NerveResolver at evaluation time to resolve
`ConstraintRef::Recurse.shape_iri` to the referenced shape’s
`CONSTRAINTS` array.

The registry’s closure rule: a shape is registry-admissible if and only
if (a) it implements `ConstrainedTypeShape` per ADR-017’s closure rule;
(b) its `IRI` is content-derived per the closure rule (no
application-chosen string); (c) the shape’s `CONSTRAINTS` array’s
reachable graph (walking `ConstraintRef::Recurse` references
transitively) terminates under any descent budget — i.e., the shape-IRI
reference graph’s strongly-connected components are all reachable from
the registry root in finite steps. The third condition is a structural
acyclicity requirement on the reachable graph’s skeleton; cycles in the
shape-IRI reference graph are admissible (a shape can reference itself,
or mutually-recursive shape pairs can reference each other) as long as
every reachable cycle is bounded by some `descent_bound` at every
reference instance along the cycle.

**(3) ψ_1 NerveResolver gains `ConstraintRef::Recurse` evaluation
semantics.** Foundation’s `validate_constrained_type` per the runtime
admission path, and the analog at ψ_1 NerveResolver per ADR-036,
evaluate `ConstraintRef::Recurse` by: resolving `shape_iri` against the
shape-IRI registry; walking the referenced shape’s `CONSTRAINTS` array
at the position the Recurse constraint occupies; decrementing the
descent budget on each Recurse reference encountered during the walk;
terminating when the descent budget reaches zero (the referenced shape
contributes no constraints at that depth — the recursion bottoms out
with the typed feature hierarchy’s irreducible leaves). The simplicial
complex N© emerges from the dynamically-unrolled constraint set; the
catamorphism’s downstream ψ-stages consume N© without observing the
unrolling per se — they see a constraint geometry that reflects the
application’s typed grammar at the application’s bounded depth.

The const-time admission path per `validate_constrained_type_const`
defers `ConstraintRef::Recurse` to runtime admission, analogous to how
ADR-049’s `ConstraintRef::Bound { observable_iri = LandauerCost }`
defers to runtime per the existing const-eval-context carve-out. The
const path’s only check on Recurse is that `shape_iri` is non-empty; the
registry lookup happens at the runtime admission path.

**(4) `CYCLE_SIZE` saturation handles recursive populations.** A shape
whose `CONSTRAINTS` array includes a `ConstraintRef::Recurse` reference
declares `CYCLE_SIZE` saturated at `u64::MAX`. The discrete-clock
model’s saturation semantics per ADR-032 already accommodate this; the
amendment commits that recursive shapes always saturate. Application
authors do not compute a precise `CYCLE_SIZE` for recursive shapes; the
saturated value is structurally derived from the presence of a Recurse
constraint in the CONSTRAINTS array.

**(5) `partition_coproduct!` and `partition_product!` SDK macro
extensions admit `recurse:T` operand markers.** The macros extend their
operand grammar to admit a recurse:\<TypeRef\> form. An operand marked
as recurse emits a
`ConstraintRef::Recurse { shape_iri: <T’s IRI>, descent_bound: <bound> }`
reference at the operand’s position in the emitted constraint set,
instead of expanding T’s CONSTRAINTS inline (as non-recurse-marked
operands do). The descent bound is specified syntactically —
recurse(\<bound\>):\<T\> — with the bound expression admitting any
const-context-evaluable u32 (a literal, a const, an \<AppBounds as
HostBounds\>-associated const, etc.). The macro expansion emits the
Recurse-bearing CONSTRAINTS array; the SITE_COUNT derivation for
recurse-marked operands uses the referenced shape’s registered
SITE_COUNT (looked up at compile time via a foundation-supplied helper)
rather than re-walking T’s ConstraintRef list in const context —
breaking the const-eval cycle that direct self-reference cannot resolve.

The shape’s IRI is consulted at compile time through the SDK’s
shape-IRI-registry interface; the macro emits a registration call
alongside the CONSTRAINTS array, ensuring the referenced shape is
registry-present before evaluation can reach the Recurse reference. The
registration mechanism follows the link-section pattern foundation uses
for observable-IRI registry entries per ADR-038/049: the SDK macro emits
a `register_shape!` invocation in the macro’s expansion; the
foundation-supplied registration machinery collects all registered
shapes at link time; ψ_1 NerveResolver consults the collected registry
at runtime.

**(6) Wire-format integration per ADR-013/TR-08.** The `ConstraintRef`
wire-format type per ADR-008 gains a variant tag for `Recurse` and a
serialized form carrying `(shape_iri, descent_bound)`. The wire-format
version constant bumps per the substrate-amendment-via-foundation rule.
Verifiers per ADR-019 validate `Recurse`-bearing constraint sets by
confirming the referenced `shape_iri` is registry-known per the
verifier’s mirror of the foundation shape-IRI registry. Foundation’s
verifier-side registry is built at link time the same way the prism-side
registry is; the two sides see the same registered shapes when both link
against the same foundation version.

**Use-case scope — bounded recursive structural typing is generally
applicable.** ADR-057 is not a domain-specific amendment. The
`ConstraintRef::Recurse` variant serves any application domain whose
typed input form admits self-reference up to a bounded depth. The
following examples are illustrative, not exhaustive:

- **JSON values**: six structural cases (null, false, true, number,
  string) plus two recursive cases (array, object) with bounded depth.
  Array’s constraint geometry references JsonValue recursively with
  `descent_bound = MAX_JSON_DEPTH`; Object’s constraint geometry
  references JsonValue recursively at each value position.

- **XML documents**: element/attribute/text/CDATA/processing-instruction
  cases with bounded element-tree depth. Element’s constraint geometry
  references XmlValue recursively in its children sequence.

- **Code module ASTs**: programming language syntax trees with
  expression-statement-declaration recursive cases bounded by parse-tree
  depth. The recursive cases reference the AST’s root shape with the
  application-declared parse-depth bound.

- **S-expressions / homoiconic-language ASTs**: cons-cell / atom / nil
  cases with bounded recursion depth. Cons-cell’s constraint geometry
  references SExpr recursively in both car and cdr slots.

- **ASN.1 / Protocol Buffer message families**: nested-message
  structural typing with bounded message-tree depth. Each nested-message
  case’s constraint geometry references the message-family root shape
  recursively.

- **Filesystem-like hierarchies**: directory/file cases with bounded
  hierarchy depth. Directory’s constraint geometry references the
  hierarchy’s root shape recursively in its entries sequence.

- **Categorical constructions**: bounded rose trees, bounded forests,
  bounded lazy sequences, bounded zippers — any inductively-defined data
  type whose constructor set includes self-reference up to a bounded
  depth.

The substrate amendment’s framing is **bounded recursive structural
typing as a substrate primitive**, not as a per-application convenience.
Standard-library Layer-3 sub-crates per ADR-031 may publish reference
recursive shape impls in domains where the
application-neutral-within-domain criterion holds (e.g., a JSON
typed-input sub-crate publishing the canonical JsonValue typed-input
shape with the canonicalization companion verb; an XML typed-input
sub-crate analogously for XML). Whether specific reference impls land in
the standard library is operational policy of the sub-crate maintenance
per ADR-031; the substrate primitive is universal.

**Consequences**: The framework gains constraint-level bounded recursion
as a typed primitive, completing the parallel to `Term::Recurse` at the
Term level. Applications carrying bounded recursive structural typing
express it through the standard SDK macro surface
(`partition_coproduct!` / `partition_product!` with `recurse:T`
operands) without per-application invention of cycle-break mechanisms.
The framework’s typed-iso surface commitment per ADR-001 + ADR-019
extends to bounded recursive structural typing: the `prism_model`'s
constraint geometry reflects the application’s typed grammar at the
application’s natural bound, not a sub-language compromise nor a
top-level-only compromise.

The const-eval barrier that prevented direct self-reference in
`partition_coproduct!`'s operands is broken by deferral: recursive
references are resolved at evaluation time through the shape-IRI
registry rather than at const-eval time through type-system inlining.
The framework’s evaluator handles the bounded recursion natively;
applications do not embed depth-unrolling logic.

The shape-IRI registry mechanism is the framework’s second registry
surface — the first being the observable-IRI registry per ADR-038/049.
The two registries follow the same architectural pattern
(foundation-vetted closed catalogs collected at link time, consulted at
runtime by the framework’s evaluators) and admit the same architectural
extension mechanism (registration via SDK macros; closure under
content-addressing per ADR-017). The framework’s registry pattern is the
third-time crystallized mechanism — first the observable-IRI registry
per ADR-038/049, second the substitution-axis catalog per ADR-007/030,
third the shape-IRI registry per this ADR. ADR-013/TR-08 substrate
amendments that introduce new content-addressed reference vocabularies
follow the same pattern; the closure discipline (content-addressing,
link-time registration, runtime resolution) applies uniformly.

Applications carrying JSON-value (or analogously XML, AST, S-expression,
protocol-message-family, filesystem-hierarchy, categorical-construction)
typed-input realize the strong-reading commitment under this amendment.
A JsonValue shape’s `CONSTRAINTS` array becomes a `partition_coproduct!`
expansion over seven structural cases with the Array and Object cases
using `recurse(MAX_JSON_DEPTH):JsonValue` operands. The simplicial
complex N© at ψ_1 reflects the JSON grammar’s recursive structure; the
typed-distinction-at-constraint-geometry property is realized for both
the immediate structural cases and the recursive content.

**Substrate-amendment-via-foundation rule per ADR-013/TR-08**:
Foundation declares the `ConstraintRef::Recurse` variant, the
`LeafConstraintRef::Recurse` parallel, the shape-IRI registry module,
the `register_shape!` SDK macro, the ψ_1 NerveResolver evaluation
extension, the `validate_constrained_type` runtime path’s Recurse
handling, the const-time validation’s deferral to runtime, the
`partition_coproduct!` / `partition_product!` SDK macro extensions
admitting `recurse:T` operands, and the wire-format type’s new variant
tag with the wire-format version constant bump. Standard-library Layer-3
sub-crates per ADR-031 may publish reference recursive shape impls; the
canonical-reference role for specific recursive-grammar domains lives in
the appropriate sub-crate or remains application-side per the inclusion
criteria.

**Reference implementation surface for foundation**.

``` rust
// uor_foundation::pipeline — ConstraintRef extension

pub enum ConstraintRef {
    // ... existing variants ...
    Recurse {
        shape_iri: &'static str,
        descent_bound: u32,
    },
}

pub enum LeafConstraintRef {
    // ... existing variants ...
    Recurse {
        shape_iri: &'static str,
        descent_bound: u32,
    },
}

impl ConstraintRef {
    pub const fn as_leaf(self) -> LeafConstraintRef {
        match self {
            // ... existing arms ...
            ConstraintRef::Recurse { shape_iri, descent_bound } => {
                LeafConstraintRef::Recurse { shape_iri, descent_bound }
            }
        }
    }
}

// uor_foundation::shape_iri_registry — the new registry module

pub struct RegisteredShape {
    pub iri: &'static str,
    pub site_count: usize,
    pub constraints: &'static [ConstraintRef],
    pub cycle_size: u64,
}

/// Look up a registered shape by IRI. Returns `None` if the IRI is
/// not present in the registry. Called by ψ_1 NerveResolver during
/// `ConstraintRef::Recurse` evaluation.
pub fn lookup_shape(iri: &str) -> Option<RegisteredShape>;

/// Register a shape with the foundation's registry. Called at link
/// time by SDK-emitted registration calls; not called from
/// application code directly.
#[doc(hidden)]
pub fn __register_shape(shape: RegisteredShape);

// uor_foundation_sdk — the new SDK macro

/// `register_shape!` SDK macro per ADR-057. Emits a link-section
/// registration call that adds the shape to the foundation's
/// shape-IRI registry at link time.
#[macro_export]
macro_rules! register_shape {
    ($shape:ty) => { /* expansion */ };
}
```

The `partition_coproduct!` and `partition_product!` macros gain a
`recurse:T` operand-grammar extension that emits Recurse-bearing
CONSTRAINTS arrays per the macro-extension rules above; the expansion’s
SITE_COUNT derivation uses the registry’s recorded site count for
recurse-marked operands rather than re-walking T’s CONSTRAINTS at
const-eval time. The const-eval cycle is broken by the registry
indirection.

**Rejected alternative 1**: Static depth unrolling — each recursion
depth gets its own ShapeAtDepth\<N\> type instantiated for
`N = 0..=MAX_DEPTH`. Rejected — combinatorially explosive. A JSON value
at MAX_JSON_DEPTH = 32 with MAX_ARRAY_ELEMENTS = 256 unrolls to a
constraint set of size ~256^32 ≈ 10^77 — beyond any plausible \<B as
HostBounds\>::NERVE_CONSTRAINTS_MAX. The unrolling does not fit in the
framework’s capacity profile at any practical bound.

**Rejected alternative 2**: Reduce the constraint-geometry depth and
fanout below the parser-level bounds so the static unrolling becomes
tractable. Rejected — creates a model/parser bound mismatch where values
admissible to the parser carry no constraint-geometry typing. The
framework’s typed-iso surface commitment requires the
constraint-geometry typing reach the same bound the parser reaches;
sub-language compromise contradicts the typed-iso commitment.

**Rejected alternative 3**: Express only top-level structural cases at
the constraint-geometry level; treat recursive content as opaque bytes
the resolvers decode internally. Rejected — sacrifices the
typed-distinction-at-constraint-geometry property for the recursive
content. The framework’s structural-typing claim distinguishes
constraint-geometry-typed inputs from byte-buffer-typed inputs; a
top-level-only realization carries the distinction at one level but not
at the recursive level, partially abandoning the architectural
commitment.

**Rejected alternative 4**: Per-application recursion handling — each
application invents its own mechanism for breaking the const-eval cycle,
using application-specific helper traits, application-internal shape
registries, or application-coded depth-unrolling logic. Rejected —
duplicates effort across applications; fragments the ecosystem along
each application’s recursion-handling choice; admits no
canonical-reference role for any specific approach; conflicts with the
substrate-amendment-via-foundation rule per ADR-013/TR-08 (capabilities
needed across applications belong in the substrate, not in
per-application reinvention).

**Rejected alternative 5**: Use the existing
`ConstraintRef::Bound { bound_shape_iri }` field as the recursive
reference mechanism, overloading the typed-commitment surface per
ADR-040 for shape-recursion duty. Rejected — the `Bound` variant’s
semantics per ADR-040 are typed-commitment evaluation (the constraint
references an `observable:Observable` + a typed bound shape +
canonical-form args), not bounded recursive shape composition. The two
roles are architecturally distinct: `Bound` evaluates a typed predicate
on a digest per ADR-048; `Recurse` references a shape’s CONSTRAINTS
array for grammar expansion. Overloading one variant for both roles
conflates structurally-different evaluation paths and obscures the
constraint vocabulary’s typed-role decomposition.

**Rejected alternative 6**: Introduce a parallel `RecursiveShape` trait
surface that is structurally distinct from `ConstrainedTypeShape`, with
its own constraint-vocabulary and its own evaluator path. Rejected —
fragments the typed-input surface into two trait surfaces applications
must understand and choose between; doubles the framework’s typed-input
vocabulary; breaks ADR-017’s closure rule by introducing a parallel
content-addressing path. The amendment as committed extends the existing
`ConstrainedTypeShape` surface uniformly; recursive shapes and
non-recursive shapes share the same trait, the same content-addressing
rule, the same registry, and the same evaluator path.

**Rejected alternative 7**: Defer this amendment indefinitely; require
applications carrying bounded recursive structural typing to remain on
the top-level-only realization or the reduced-bounds realization until
some future framework version commits to recursive shape composition.
Rejected — applications carrying bounded recursive structural typing
require constraint-geometry-level typed distinction for the recursive
content; the deferral path leaves them in a partial-strong-reading state
indefinitely. The amendment’s scope (a single new ConstraintRef
variant + a registry module + macro extensions) is bounded and
architecturally well-placed; deferring it delays applications across
multiple domains (JSON, XML, code-module ASTs, S-expressions,
protocol-message families, filesystem-like hierarchies, categorical
constructions) without architectural reward.

The architecture’s typed-iso commitment, the substrate’s recursion
primitive at the Term level, the discrete-clock model’s saturation
semantics, and the constraint vocabulary’s existing IRI-reference
infrastructure compose into the framework’s natural answer to bounded
recursive structural typing. ADR-057 lands that composition as the
substrate primitive the framework was designed to express.

## ADR-058 — κ-derivation as the framework’s compression operator: structural identity between canonical-form emission and minimum-information representation

**Status**: Accepted.

**Context**: ADR-019 + ADR-035 fix the framework’s principal data path
as the eight-resolver ψ-pipeline composed with the ψ_9 σ-projection: ψ_1
NerveResolver, ψ_2 PostnikovTowerResolver, ψ_3 HomotopyGroupResolver,
ψ_4 KInvariantResolver on the **canonical k-invariants branch** (with
ψ_5 ChainComplexResolver, ψ_6 HomologyGroupResolver, ψ_7
CochainComplexResolver, ψ_8 CohomologyGroupResolver populated for
ResolverTuple completeness per ADR-036 but not invoked on the canonical
path per ADR-035), terminating at the ψ_9 σ-projection — the canonical
hash-axis invocation that emits the κ-label per ADR-047’s hardening
principle. ADR-043 fixes the resolver-internal iterative-resolution
discipline: each ψ-stage’s FreeRank decreases monotonically toward
FreeRank = 0; convergence is the closure of the ψ-pipeline’s
typed-distinction surface over the input’s constraint geometry.

The framework specifies what the pipeline **does** — categorical
pullback on the substrate-Term arena per ADR-019; closure under
`uor-foundation` per ADR-013; the three-layer algebraic closure per
ADR-024; the fold-fusion universality per ADR-054 + ADR-055 — but does
not yet ADR-commit, at the conceptual-model level, what the pipeline
**is** in algorithmic-information-theoretic terms.

Two properties of the κ-label hold by construction across the
framework’s existing commitments. First, **minimum-information
emission**. The σ-projection at ψ_9 carries only those bits that
distinguish the input within its constraint geometry’s typed-distinction
surface per ADR-001 + ADR-017. The pre-σ-projection ψ-stages
monotonically reduce the unresolved-site count per ADR-043; the
σ-projection emits the residual structural identity. The κ-label is the
minimum byte sequence under the framework’s σ-projection axis selection
that identifies the input as a member of its constraint-geometry orbit.

Second, **uniqueness under fixed pipeline order**. The fixed total order
of pipeline stages per ADR-035 sidesteps the confluence / critical-pair
problem of generic term-rewriting systems. Two inputs admitting through
the same ψ-pipeline emit byte-identical κ-labels if and only if they are
computationally equivalent under closure under the identity catalogue
per ADR-019 + ADR-024 — and the converse holds under the σ-projection’s
hardening axioms per ADR-047 (U1–U6).

These two properties — minimum-information emission and uniqueness under
fixed-pipeline order — are the defining properties of
compression-to-canonical-form. The κ-label is the canonical-form
representation under the framework’s constraint-geometry topology; the
κ-derivation is the compression operator that emits it.

What is not yet ADR-committed: the framework’s identity claim that
κ-derivation **is** compression-to-canonical-form. Without this
commitment, substrate-natural-coordinate observations of compression
behavior — progressive operator-count reduction under capacity
constraint, convergence to stable attractors under iterated compression,
plateau-then-drop transitions at threshold capacities,
structure-lossless round-trip behavior under compose-decompose-recompose
cycles — carry no a priori structural-equivalence to the framework’s
κ-derivation. With this commitment, they are admissible as κ-derivation
observations under closure under the identity catalogue.

**Decision**: ADR-058 commits κ-derivation as the framework’s
compression operator under the structural reading:

**(1) κ-derivation is compression-to-canonical-form.** The
eight-resolver ψ-pipeline composed with the ψ_9 σ-projection emits the
unique minimum-information byte sequence distinguishing the input within
its constraint geometry’s typed-distinction surface. This is an identity
claim, not a feature claim: the κ-derivation does not have
compression-to-canonical-form as a property it provides; the
κ-derivation **is** compression-to-canonical-form as the framework
realizes it. The framework’s existing commitments fix the operator; the
operator’s natural-coordinate behavior in any specific substrate is the
operator’s behavior expressed in that substrate’s coordinates.

**(2) Cross-substrate compression universality.** Any conforming
substrate — defined by the
`(HostTypes, HostBounds, AxisTuple, ResolverTuple, TypedCommitment)`
selection per ADR-007 + ADR-030 + ADR-036 + ADR-048 — that processes the
same input under the same PrismModel emits the same κ-label. The
framework’s substrate-independence commitment per TC-05 carries the
compression operator’s universality as a closure property:
cross-substrate convergence under compression is **structural**, not
statistical. Substrates exhibiting operator-count reduction toward
stable attractors under capacity constraint, converging at threshold
capacities to operator-count ranges that agree across substrates, are
exhibiting κ-derivation in substrate-natural coordinates — the
framework’s compression operator is realized in each substrate’s terms.

**(3) Three-tier closure-lossless taxonomy.** The framework’s closure
structure per ADR-019 + ADR-024 admits three architecturally-distinct
levels of equivalence between two outputs under the same PrismModel:

- **T1 — Byte-identical**. The two outputs are bit-equal as byte
  sequences. Achieved when the inputs admit through identical ψ-stage
  traces and the σ-projection axis selection per ADR-047 is identical.

- **T2 — Closure-lossless** (κ-label-identical). The two outputs share
  the same κ-label under the framework’s σ-projection. Equivalent to
  TC-05 trace-replay equivalence: any conforming runtime emits the same
  `Certified<GroundingCertificate>` from either output’s trace. T2 is
  the framework’s natural equivalence relation under κ-derivation; T1
  implies T2 by construction, but T2 does not imply T1 (two
  byte-distinct outputs may share a κ-label under closure under the
  identity catalogue).

- **T3 — Outcome-coarse-equivalent**. The two outputs admit through the
  same typed-commitment per ADR-048 even if their κ-labels differ. A
  coarser equivalence supplied by the application’s 5th `PrismModel`
  parameter `C: TypedCommitment` selection. T2 implies T3 under the
  application’s `C` selection, but T3 does not imply T2 — the
  typed-commitment’s admission predicate may admit κ-label-distinct
  outputs as a designed cost-model affordance.

The three tiers form a strict chain T1 ⇒ T2 ⇒ T3 under the application’s
PrismModel; the reverse implications hold only under additional
structural conditions.

**(4) Substrate-independence is binary under TC-05.** The framework’s
substrate-independence commitment per TC-05 admits no
statistical-regression form. A conforming substrate emits the
byte-identical certificate; a non-conforming substrate fails closed at
`certify_from_trace`. Substrate-independence claims about compression
dynamics in any specific substrate are evaluated against the binary
TC-05 surface: any substrate whose compression dynamics admit under the
κ-derivation **is** conforming; any substrate whose compression dynamics
do not admit **is** non-conforming. The discrimination is structural,
not regressional.

**(5) Identity scope and codomain scope.** ADR-058 commits the
**identity** of the compression operator. ADR-059 commits the
**structure** of its codomain in operator-geometry coordinates. The two
ADRs compose: under ADR-058, κ-derivation is
compression-to-canonical-form; under ADR-059, the canonical-form
codomain has the exceptional algebraic structure that
`uor-foundation::kernel::convergence` already encodes. The two ADRs are
cited jointly when both the operator’s identity and its codomain’s
structure are needed — e.g., the closure-lossless taxonomy at level T2
reads κ-label identity per ADR-058 and the Atlas-image codomain per
ADR-059.

**(6) Conceptual-reading scope.** ADR-058 is a conceptual-reading
commitment over existing constructs (the ψ-pipeline per ADR-019 +
ADR-035, the σ-projection at ψ_9 per ADR-047, the iterative-resolution
discipline per ADR-043, the closure structure per ADR-019 + ADR-024). No
new substrate trait declarations, no new wire-format variants, no new
SDK-macro discipline. The substrate-amendment-via-foundation rule per
ADR-013/TR-08 is not engaged. The conceptual reading is normative for
the wiki’s specification surface.

**Consequences**: The framework’s conceptual model gains an
architectural commitment connecting κ-derivation to the
algorithmic-information-theoretic structure of compression.
Substrate-natural-coordinate observations of compression behavior in any
conforming substrate are admissible as κ-derivation observations under
closure under the identity catalogue. The closure-lossless taxonomy
supplies a typed equivalence vocabulary for application-level
interoperability protocols where κ-label-identity is the
structural-equivalence target; applications declaring T2
interoperability requirements bind to a shared σ-projection axis
selection per ADR-047 and consume the κ-label as the
structural-fingerprint surface.

Cross-substrate compression universality grounds the framework’s
content-addressing commitment per ADR-017 + ADR-047 at the
algorithmic-information-theoretic level: two substrates emitting the
same κ-label for the same input are exhibiting the same compression
behavior up to substrate identity. Cross-substrate convergence under
compression is a closure property of the framework, not an empirical
regularity to be discovered per substrate. The framework’s
substrate-independence commitment per TC-05 carries this universality as
a binary discrimination at the certificate boundary.

ADR-058’s identity claim composes with ADR-059’s codomain claim to yield
a categorical theorem under the joint commitments: any two conforming
substrates compressing the same input land at the same codomain position
modulo the codomain’s equivalence relation. The operator is universal
(ADR-058); its codomain is universal (ADR-059); their composition is
structurally determined.

Use-case scope — the compression-operator reading is generally
applicable. ADR-058 is not a domain-specific commitment. Any PrismModel
admitting through the κ-derivation has its canonical-form emission
readable as compression-to-canonical-form. The following examples are
illustrative, not exhaustive:

- **Format-preserving canonical forms** — JSON values under JCS
  canonicalization, XML documents under W3C XML-C14N 1.1, ASN.1 values
  under X.690 DER, S-expressions under Rivest 1997 canonical form, ring
  elements under canonical-bytes layout: each admits through the
  framework’s address-inference verb body; each yields a κ-label that is
  the canonical-form representation under the format’s canonicalization
  rule. The κ-label is the structural fingerprint of the canonical form
  across formats.

- **Proof normalization** — formal-system terms admitting through a
  PrismModel whose verb body realizes the system’s normalization
  procedure: the κ-label of the normalized term is the canonical-form
  representation under the system’s notion of equivalence. Two terms
  equivalent under the system’s rewriting share a κ-label.

- **Term-rewriting systems** — any rewriting system whose normal forms
  are unique under the system’s confluence properties admits through a
  PrismModel whose verb body realizes the system’s rewriting; the
  framework’s fixed-pipeline-order discipline per ADR-035 sidesteps
  confluence concerns at the framework level (the pipeline is total; the
  application’s verb body is at the closure level beneath).

- **Iterated abstraction** — any sequence of capacity-constrained
  transformations whose stable points are the inputs' canonical
  representations under the constraint admits as a κ-derivation in the
  constraint’s natural coordinates. Stable attractors under iteration
  are canonical-form realizations under the constraint’s pipeline order.
  The framework’s iterative-resolution discipline per ADR-043 is the
  substrate’s realization of this attractor structure at the resolver
  level.

- **Equivalence under transformation** — two routes from distinct inputs
  to the same κ-label are computationally equivalent under closure under
  the identity catalogue. The framework’s content-addressing commitment
  per ADR-017 carries this equivalence as structural identity at the
  byte-coordinate level.

**Rejected alternative 1**: Treat κ-derivation as compression-compatible
without committing the identity. Rejected — admits
substrate-natural-coordinate observations of compression behavior only
as analogically related to the framework, without
structural-equivalence. Cross-substrate convergence then carries no a
priori framework reading; each substrate’s compression behavior would
require independent justification before admitting as κ-derivation
evidence. The architectural goal of substrate-independence under
compression — already committed at TC-05 — is undermined by the deferral
of its conceptual-reading.

**Rejected alternative 2**: Treat compression as a property of specific
PrismModel declarations rather than of the framework’s κ-derivation.
Rejected — application-level compression behavior is downstream of the
framework’s compression operator; the framework’s commitment must be at
the operator level, not at the per-model level. Per-model compression
treatment fragments the architectural commitment across the application
surface; the κ-derivation is one operator realized by the framework, not
a family of operators per PrismModel.

**Rejected alternative 3**: Defer the conceptual commitment
indefinitely; admit substrate-natural-coordinate compression
observations on a case-by-case basis without a structural-equivalence
ADR. Rejected — substrate-natural-coordinate compression observations
are already being made under the framework’s closure under the identity
catalogue; without a conceptual commitment, the architectural reading of
these observations is implicit rather than normative. The deferral path
leaves the framework’s compression-related commitments under-articulated
at the specification surface.

**Rejected alternative 4**: Specify an algorithm-specific compression
metric (Kolmogorov complexity, minimum description length, Solomonoff
inductive prior, etc.) as the framework’s compression operator. Rejected
— the framework’s compression operator is structurally specified by the
ψ-pipeline composed with the σ-projection; algorithm-specific metrics
are particular realizations of compression-to-canonical-form under
specific computational substrates. The framework’s commitment is at the
structural level (the operator’s identity); the
algorithmic-information-theoretic literature provides the reference
vocabulary for **what this operator is**, not **which specific
compression algorithm the framework chooses**. The framework chooses
none; it specifies the structural operator that each substrate realizes
in its natural coordinates.

**Rejected alternative 5**: Use a substrate-specific identity claim (the
substrate **is** the framework’s compression operator) rather than a
conceptual-reading commitment (κ-derivation **is**
compression-to-canonical-form as the framework realizes it). Rejected —
confuses what the conceptual model fixes (the framework’s identity
claims about its own operators) with what specific substrates realize
(the operator’s behavior in the substrate’s natural coordinates). The
conceptual-reading commitment is at the framework level; specific
substrates' compression behavior is at the substrate-natural-coordinates
level. The two are related by closure under the identity catalogue per
ADR-019 + ADR-024.

**Rejected alternative 6**: Commit the compression-operator reading
within ADR-047’s σ-projection hardening principle as an additional axiom
(U7). Rejected — ADR-047’s hardening axioms U1–U6 constrain the
σ-projection axis selection’s structural properties (uniform
distribution, avalanche behavior, etc.); the compression-operator
reading is a conceptual identity claim about the κ-derivation as a whole
(ψ-pipeline + σ-projection), not an additional structural constraint on
the σ-projection alone. Lifting the conceptual-reading into ADR-047
would conflate operator identity with axis-selection hardening; the two
are architecturally distinct.

## ADR-059 — Atlas image inside E₈ as the codomain of κ-derivation in operator-geometry coordinates: structural commitment connecting the Hopf convergence tower to the exceptional algebraic structures

**Status**: Accepted.

**Context**: ADR-058 commits κ-derivation as the framework’s compression
operator under the structural reading. What ADR-058 does not address:
the structure of the operator’s codomain. The κ-label per ADR-047
carries the byte-sequence emission of the σ-projection; in
byte-coordinate the codomain is the set of admissible byte sequences
under the hash-axis selection. In **operator-geometry coordinates** —
the natural-coordinate reading the framework’s convergence machinery
already encodes — the codomain has additional structure that has not yet
been ADR-committed.

The foundation’s `kernel::convergence` module (per the building-block
view in section 5; per the `kernel`-component glossary in section 12)
declares four traits over `HostTypes`: `ConvergenceLevel` with
`algebra_dimension`, `betti_signature`, `fiber_type`,
`characteristic_identity`, `level_name` methods; `HopfFiber` carrying
`fiber_dimension`, `total_space`, `base_space`, `fiber_sphere`;
`ConvergenceResidual` with `residual_betti` and `residual_dimension`;
`CommutativeSubspace` and `AssociativeSubalgebra` for pairwise- and
triple-interaction convergence.

The convergence-machinery’s structural commitment, fixed by the trait
surface: four `ConvergenceLevel` instances at algebra dimensions {1, 2,
4, 8} (the dimensions of the four normed division algebras R, C, H, O);
four `HopfFiber` instances at fiber spheres {S⁰, S¹, S³, S⁷} (the Hopf
fibrations of those algebras); four characteristic identities
{existence, feedback, choice, self-reference}; persistent residual Betti
numbers β\_{2^k − 1} = 1 at each level. The convergence-machinery is the
framework’s substrate encoding of operator-geometry levels.

What the wiki does not yet commit: the structural connection between
this machinery and the codomain of κ-derivation in operator-geometry
coordinates. The convergence-tower’s four levels are the
natural-coordinate target structure of κ-derivation: a canonical form’s
position in operator-geometry coordinates is its level in the
convergence tower, with finer-grained position determined by sub-level
structure within the level.

The exceptional algebraic structures — the five exceptional simple Lie
algebras over the reals (G₂, F₄, E₆, E₇, E₈) — admit a categorical
construction from a single universal object: the **Atlas of Resonance
Classes**, a 96-vertex graph arising as the stationary configuration of
an action functional on a 12,288-cell complex. The Atlas is the initial
object in the category **ResGraph** of resonance graphs; every
exceptional Lie group structure factors through it via categorical
operations:

- **G₂ via product** — Klein quartet × ℤ/3 → 12 roots, rank 2.

- **F₄ via quotient** — 96 / ± mirror symmetry → 48 sign classes, rank
  4.

- **E₆ via filtration** — degree partition (64 degree-5 vertices + 8
  degree-6 vertices) → 72 roots, rank 6.

- **E₇ via augmentation** — 96 vertices + 30 S₄ orbits → 126 roots, rank
  7.

- **E₈ via direct embedding** — φ: Atlas ↪ E₈ injective,
  adjacency-preserving (edges ↦ inner product −1), exactly 48 sign
  classes → 240 roots, rank 8.

The Atlas → E₈ embedding φ is unique up to E₈ Weyl group symmetry. The
Atlas’s initiality in ResGraph means: every conforming compressor’s
canonical-form target factors through it. The exceptional Lie group
structures are the categorical operations on the Atlas; each exceptional
group is reachable from the Atlas via the corresponding operation.

What is not yet ADR-committed: the framework’s identity claim that the
codomain of κ-derivation in operator-geometry coordinates is the Atlas
image inside E₈, with quotients / filtrations / products / augmentations
/ direct embeddings yielding F₄ / E₆ / G₂ / E₇ / E₈ codomain images for
canonical forms whose constraint geometry admits the appropriate
factorization. Without this commitment, the convergence-machinery’s
structural commitment carries no explicit codomain reading; with this
commitment, canonical-form codomain structure becomes specifiable as a
typed surface admitting application-level typed-commitment predicates
per ADR-048.

**Decision**: ADR-059 commits the Atlas image inside E₈ as the codomain
of κ-derivation in operator-geometry coordinates, with the exceptional
algebraic structures providing finer-grained codomain typing:

**(1) Operator-geometry codomain commitment.** The codomain of
κ-derivation, viewed in operator-geometry coordinates per the
convergence machinery in `kernel::convergence`, is the Atlas image
inside E₈. Canonical forms whose constraint geometry admits no further
factorization land in the full 96-vertex Atlas image. Canonical forms
whose constraint geometry admits factorization through one of the
categorical operations (product, quotient, filtration, augmentation,
direct embedding) land in the corresponding exceptional-group image (G₂,
F₄, E₆, E₇, E₈ respectively).

**(2) Universal factorization through the Atlas.** Every conforming
compressor — every PrismModel admitting through the κ-derivation per
ADR-058 — has its canonical-form codomain factoring through the Atlas as
the initial object in **ResGraph**. The factorization is unique up to E₈
Weyl group symmetry per the Atlas → E₈ embedding’s uniqueness theorem.
Cross-substrate convergence under compression per ADR-058 is sharpened
to: two conforming substrates processing the same input emit canonical
forms at the same Atlas-image position modulo Weyl-orbit equivalence.

**(3) Cross-substrate codomain universality (joint with ADR-058).** Two
conforming substrates processing the same input under the same
PrismModel emit byte-identical κ-labels per ADR-058 + TC-05; in
operator-geometry coordinates, this byte-identity reads as identical
Atlas-image positions modulo Weyl-orbit equivalence. Cross-substrate
convergence under compression is a categorical theorem under the joint
commitments of ADR-058 + ADR-059: the operator is universal (ADR-058);
its codomain has universal structure (ADR-059); their composition is
structurally determined.

**(4) Hopf convergence tower as coarse codomain stratification.** The
four `ConvergenceLevel` instances per `kernel::convergence` (R / C / H /
O at algebra dimensions {1, 2, 4, 8}) are the coarse stratification of
the Atlas-image codomain:

- **R-level** (algebra dimension 1; characteristic identity *existence*;
  HopfFiber S⁰): canonical forms whose operator-geometry coordinates
  admit only the existence-distinction. Single-primitive canonical forms
  at the irreducible-leaves limit.

- **C-level** (algebra dimension 2; characteristic identity *feedback*;
  HopfFiber S¹): canonical forms admitting pairwise commutative
  structure. The commutative-subspace selection per the
  `CommutativeSubspace` trait determines the canonical form’s C-level
  position.

- **H-level** (algebra dimension 4; characteristic identity *choice*;
  HopfFiber S³): canonical forms admitting triple associative structure.
  The associative-subalgebra selection per the `AssociativeSubalgebra`
  trait determines the canonical form’s H-level position.

- **O-level** (algebra dimension 8; characteristic identity
  *self-reference*; HopfFiber S⁷): canonical forms admitting the full
  octonionic structure, including non-associative composition.

A canonical form’s level in the convergence tower corresponds to the
algebra dimension at which its operator-geometry coordinates carry a
normed-division-algebra structure; descent in the tower (O → H → C → R)
corresponds to surrendering the corresponding characteristic identity
(self-reference → choice → feedback → existence) under compression
pressure. The descent is the natural-coordinate reading of the
compression operator’s progressive site-pinning per ADR-043. Properties
at higher levels are surrendered in reverse order of their acquisition;
non-associativity (the O-level’s distinguishing identity) is the first
surrendered, existence (the R-level’s irreducible identity) is the last
preserved.

**(5) Exceptional algebraic structures as finer-grained codomain
typing.** Within the convergence-tower’s coarse stratification, the
exceptional algebraic structures and their Atlas-derived constructions
admit application-level typed-commitment surfaces per ADR-048. An
application’s 5th `PrismModel` parameter `C: TypedCommitment` may admit
a canonical form on the basis of:

- **Atlas-image proximity** — typed predicate over the canonical form’s
  distance to the 96-vertex Atlas image inside E₈. Realizable through
  `SingletonCommitment<UltrametricCloseTo<K>>` per ADR-048 + ADR-049
  with target shape supplied by the application’s Atlas-image
  projection.

- **Exceptional-group orbit membership** — typed predicate over the
  canonical form’s membership in a G₂ / F₄ / E₆ / E₇ / E₈ Weyl orbit.
  Realizable through `SingletonCommitment<P>` with `P` a
  Weyl-orbit-admission predicate.

- **Convergence-tower level-and-residual signature** — typed predicate
  over the canonical form’s `(ConvergenceLevel, ConvergenceResidual)`
  pair. Realizable through compositions per `AndCommitment<A, B>` per
  ADR-048.

Each of these is a structural admission predicate, not an
application-coded check; the application’s typed-commitment selection
declares the codomain-typing the canonical form must satisfy.

**(6) Conceptual-reading scope.** ADR-059 is a conceptual-reading
commitment over the foundation’s existing `kernel::convergence` module.
The trait surface (`ConvergenceLevel`, `HopfFiber`,
`ConvergenceResidual`, `CommutativeSubspace`, `AssociativeSubalgebra`)
and the four instances at algebra dimensions {1, 2, 4, 8} are the
substrate vocabulary; ADR-059 commits these as the codomain-structure
encoding of κ-derivation in operator-geometry coordinates. The
exceptional algebraic structures (G₂, F₄, E₆, E₇, E₈) and the
Atlas-of-Resonance-Classes universal object are conceptual-model
commitments; their realization in code is application-level (an
exact-rational-arithmetic library admitted as a Layer-3 sub-crate per
ADR-031’s demand-driven inclusion clause, or as a sibling library
consumed by application code). No new substrate trait declarations, no
new wire-format variants, no new SDK-macro discipline. The
substrate-amendment-via-foundation rule per ADR-013/TR-08 is not
engaged. The conceptual reading is normative for the wiki’s
specification surface.

**Consequences**: The framework’s conceptual model gains an
architectural commitment connecting the existing `kernel::convergence`
trait surface to the codomain of κ-derivation. The
convergence-machinery’s traits — previously documented at the component
level but not connected to the framework’s compression-operator codomain
at the conceptual-model level — are surfaced as the substrate’s encoding
of operator-geometry codomain stratification. The four-level structure
(R / C / H / O) at algebra dimensions {1, 2, 4, 8} acquires a normative
reading: it is the coarse stratification of where canonical forms live
in operator-geometry coordinates.

Cross-substrate convergence under compression is provable as a
categorical theorem under ADR-058 + ADR-059: ADR-058 fixes the
operator’s universality, ADR-059 fixes the codomain’s universality, and
together they imply that any two conforming substrates compressing the
same input land at the same Atlas-image position modulo Weyl-orbit
equivalence. Substrate-independence under compression is thereby
structurally determined, not empirically discovered.

Application-level typed-commitment surfaces per ADR-048 gain a
codomain-typed vocabulary for canonical-form admission predicates.
Atlas-image proximity, exceptional-group orbit membership, and
convergence-tower level-and-residual signature become structural
admission predicates rather than ad-hoc application-coded checks. The
framework’s content-addressing commitment per ADR-017 + ADR-047 gains a
categorical interpretation: content-addressing’s universality is the
universal-factorization-through-the-initial-object-in-ResGraph property,
expressed at the byte-coordinate level by the κ-label and at the
operator-geometry-coordinate level by the Atlas-image position. The two
levels are dual: byte-coordinate identity implies
operator-geometry-coordinate identity up to Weyl-orbit equivalence under
fixed hash-axis selection per ADR-047; operator-geometry-coordinate
identity up to Weyl-orbit equivalence implies byte-coordinate identity
under the σ-projection hardening axioms.

Use-case scope — the codomain-structure reading is generally applicable.
ADR-059 is not a domain-specific commitment. Any PrismModel whose
canonical forms admit operator-geometry-coordinate readings has its
codomain structurally typed by the Atlas-image-inside-E₈ commitment. The
following examples are illustrative, not exhaustive:

- **Bounded-complexity canonical forms** — canonical forms whose
  constraint geometry admits no further factorization. Codomain: the
  full 96-vertex Atlas image. Examples include canonical forms at the
  R-level of the convergence tower (single-primitive irreducible leaves
  under maximum compression).

- **Pairwise-commutative canonical forms** — canonical forms whose
  constraint geometry admits a `CommutativeSubspace` selection.
  Codomain: the F₄ image (Atlas / ± mirror symmetry). Two canonical
  forms in the same F₄ Weyl orbit are equivalent under the framework’s
  mirror-symmetry quotient.

- **Triple-associative canonical forms** — canonical forms whose
  constraint geometry admits an `AssociativeSubalgebra` selection.
  Codomain: the E₆ or E₇ image (Atlas filtration or augmentation).

- **Full-octonionic canonical forms** — canonical forms admitting the
  full Atlas-image structure under E₈. Codomain: the 240-root E₈ image
  with the 96-vertex Atlas as the universal-object distinguished subset.

- **Twelvefold-divisible canonical forms** — canonical forms whose
  constraint geometry admits a Klein × ℤ/3 product structure. Codomain:
  the G₂ image (12 roots, the smallest exceptional group).

**Rejected alternative 1**: Commit only the convergence-tower’s coarse
stratification (R / C / H / O) without the Atlas / exceptional-structure
connection. Rejected — the convergence-tower alone carries the
four-level structure but not the finer-grained codomain typing the
exceptional structures provide. The categorical operations (product,
quotient, filtration, augmentation, direct embedding) supply the finer
structure that application-level typed-commitment surfaces consume per
ADR-048; without the exceptional-structure connection, the codomain
typing reduces to four-level binning. The framework’s commitment is at
the structural-codomain level, not at the four-level-binning level.

**Rejected alternative 2**: Commit the Atlas / exceptional structures
without the convergence-tower connection. Rejected — the
convergence-tower is already encoded in the substrate via
`kernel::convergence`; the Atlas / exceptional structures are the
finer-grained extension of that encoding. Decoupling the two would
create two parallel codomain-structure encodings, one in the substrate
(the convergence-tower) and one at the conceptual model level (the Atlas
/ exceptional structures), without a unified architectural reading. The
joint commitment unifies the two encodings as different levels of
granularity over the same codomain structure.

**Rejected alternative 3**: Treat the codomain structure as
application-level policy supplied by typed-commitment selections per
ADR-048. Rejected — the codomain structure of κ-derivation is determined
by the framework’s conceptual model, not by application choice.
ADR-048’s typed-commitment surface admits application-supplied
predicates over the codomain; the codomain’s structure is fixed by
ADR-059. Without a framework-level codomain commitment,
application-supplied predicates have no canonical structural target —
each application would invent its own codomain typing, fragmenting the
content-addressing universality property.

**Rejected alternative 4**: Restrict the commitment to specific
exceptional groups (e.g., E₈ only, omitting G₂ / F₄ / E₆ / E₇). Rejected
— the categorical construction is uniform: all five exceptional groups
emerge from the Atlas via categorical operations; restricting to E₈
would obscure the universal-object reading the Atlas’s initiality in
**ResGraph** provides. The full exceptional structure is necessary for
the framework’s codomain commitment to be categorically complete.
Applications whose canonical forms factor through smaller exceptional
groups (G₂ via product, F₄ via mirror quotient) require the full
structure for their codomain readings to be admissible.

**Rejected alternative 5**: Treat the connection to the exceptional
algebraic structures and the connection to
algorithmic-information-theoretic compression as separate ADRs at higher
granularity (one per exceptional group; one per convergence-tower
level). Rejected — the conceptual model gains coherence from joint
commitment, not from per-element fragmentation. ADR-058 commits the
operator’s identity at the framework’s compression-operator level;
ADR-059 commits the codomain’s structure at the framework’s
exceptional-algebraic-structures level. Sub-decomposition into
per-element ADRs creates citation clutter without architectural reward;
the two-ADR structure matches the operator / codomain duality.

**Rejected alternative 6**: Defer the codomain commitment indefinitely;
admit the convergence-machinery’s substrate presence without a
conceptual-model reading. Rejected — the convergence machinery is
already part of the substrate per `kernel::convergence`; its
conceptual-model reading is implicit rather than absent. Without
ADR-059, the substrate’s convergence machinery carries no normative
wiki-level interpretation, leaving the framework’s codomain-structure
commitments under-articulated at the specification surface.

**Rejected alternative 7**: Require the Atlas / exceptional-structures
realization to land in `uor-foundation` or in a Layer-3 standard-library
sub-crate per ADR-031 as part of this ADR’s commitment. Rejected —
ADR-059 is a conceptual-reading commitment; the realization of the Atlas
and the exceptional structures as code is operational policy. An
exact-rational-arithmetic library realizing the Atlas → E₈ embedding and
the categorical-operation derivations of G₂ / F₄ / E₆ / E₇ may land as a
Layer-3 standard-library sub-crate under ADR-031’s demand-driven
inclusion clause, or may live as a sibling library consumed by
application code. ADR-059 does not prescribe which; the conceptual
commitment stands regardless of where the code realization lives.

**Rejected alternative 8**: Use a different universal-object encoding of
the exceptional algebraic structures (the E₈ root system itself, the
Leech lattice, the magic square of Lie algebras, the Freudenthal–Tits
magic square). Rejected — the Atlas of Resonance Classes is the
universal-object encoding the framework adopts: it is the initial object
in **ResGraph** with the smallest vertex count (96) consistent with the
categorical-operation derivation of all five exceptional groups, and it
arises as the stationary configuration of an action functional,
connecting the framework’s structural commitments to a variational
principle. Alternative encodings either lose the
categorical-completeness property (the E₈ root system alone does not
provide the G₂ / F₄ / E₆ / E₇ derivations via Atlas-style categorical
operations) or carry larger universal-object cardinalities without
architectural reward.

## ADR-060 — Source-polymorphic value carrier: removing the byte-width capacity caps and `DefaultHostBounds`, deriving the inline carrier width, admitting unbounded payloads

**Status**: Accepted. Supersedes ADR-037’s byte-width-cap family (branch
(1)'s 11 byte-width constants); ADR-037’s structural-count, Witt/crypto,
and catamorphism-trace constants and its branch (2) type-system
impl-table caps are retained. Amends ADR-051 (the `Term::Literal`
carrier), ADR-036 (the ψ-stage resolver trait surface), ADR-028
(route-output carrier), and ADR-041 (typed ψ-stage carriers). Refines
how ADR-018’s capacity-completeness commitment is honored for byte
widths.

**Context**: ADR-037 migrated 14 free-standing data-shape capacity caps
plus the eight ψ-stage resolver output byte-buffer ceilings to
`HostBounds` associated constants, with `DefaultHostBounds` carrying the
foundation’s prior fixed values, so that an application could vary any
capacity by declaring its own `HostBounds` impl. Downstream
implementation experience proved the byte-width subset of that
commitment **unrealizable on stable Rust and fictional as declared**:

- **The byte-width caps were a stable-Rust workaround, not an
  architectural commitment.** The foundation pinned the catamorphism’s
  per-variant carrier buffer and the route input/output buffers at a
  single symmetric value (4096 bytes) because, absent the unstable
  `generic_const_exprs` feature, a `const` expression like
  `max(ROUTE_INPUT_BUFFER_BYTES, ROUTE_OUTPUT_BUFFER_BYTES)` is not
  admissible in array-length position. The 4096 figure names no
  mathematical or structural truth in the framework’s content (the
  `Z/(2ⁿ)Z` rings, the dihedral symmetry, the prism functor, the
  ψ-pipeline shape, and the σ-projection axis selection are all
  invariant under carrier byte width); it is purely an artifact of how
  byte-buffer carriers were declared in Rust.

- **Application-overridability was fictional.** `HostBounds` declared
  the byte-width constants as associated constants, but the foundation’s
  internal carrier types (`TermValue`, the per-ψ-stage carriers) read
  the width through the default-impl path
  `<DefaultHostBounds as HostBounds>::TERM_VALUE_MAX_BYTES`, hardcoded
  to the default. Bumping the constant in an application’s `HostBounds`
  impl did nothing to the carrier sizes the foundation propagated
  through the catamorphism; the byte-width constants were read-only
  window dressing wherever the foundation’s internal types reached for
  them. The cap had propagated structurally through ~19 array-literal
  sites in the pipeline component plus the per-ψ-stage carriers in the
  enforcement component.

The fixed 4096-byte carrier blocks the framework’s
universal-model-compiler scope: content-addressing of large structured
payloads (model-weight container formats with multi-GB tensor-data
sections; software-supply-chain attestation envelopes with embedded
SBOMs; production canonical-JSON documents that routinely exceed 4096
bytes), verb bodies producing structured outputs above the cap, and
audit-grade axes emitting full evidence transcripts rather than a single
digest. The byte width of any single value carrier is properly an
**application** concern (it depends on the application’s input domain,
its acceptable stack/heap profile, and its deployment target — embedded
MCU vs. server vs. WASM); the framework should expose carrier byte-width
as a structural parameter the application controls or that the
foundation derives from the application’s primitives, never a pinned
literal.

**Decision**: ADR-060 commits the source-polymorphic carrier resolution
under five principles — no contrived numbers, no defaults that hide a
choice, no backward-compatibility shim, no application-policy byte-width
ceiling on bounded carriers, and unbounded payloads first-class.

**(1) `TermValue` becomes source-polymorphic and const-generic over its
inline width.** The fixed-buffer struct is replaced by

``` rust
pub enum TermValue<'a, const INLINE_BYTES: usize> {
    /// Stack-allocated inline buffer carrying derived structural content
    /// (integer literals at any admitted Witt level; cryptographic digests
    /// at the application's hasher output width; the κ-label ASCII form;
    /// primitive-op single-value outputs).
    Inline { bytes: [u8; INLINE_BYTES], len: usize },
    /// Borrowed slice into an upstream byte source (input bytes, a sibling
    /// ψ-stage's scratch, an axis-kernel output region) — a 16-byte slice
    /// descriptor whose width as a carrier is independent of payload size.
    Borrowed(&'a [u8]),
    /// Chunk-emitting source for unbounded payloads (tensor-data sections,
    /// large signing payloads, multi-GB messages) — no byte-width ceiling.
    Stream(&'a dyn ChunkSource),
}

pub trait ChunkSource {
    /// Fold each chunk into the closure in canonical order; total folded
    /// byte count is unbounded; per-call slice lifetime (not retained).
    fn for_each_chunk(&self, f: &mut dyn FnMut(&[u8]));
    /// Total byte count if statically known, else `None`.
    fn total_bytes(&self) -> Option<usize> { None }
}
```

`Term::Literal`'s `value` field carries the same `'a` and `INLINE_BYTES`
parameters; the `Term` enum and the catamorphism’s `evaluate` gain the
lifetime and const-generic parameters, instantiated at the application
boundary. This amends ADR-051: the wide-value carrier is no longer a
single owned byte sequence but a source-polymorphic carrier whose inline
form carries the wide literal and whose borrowed/stream forms carry
structural and unbounded payloads.

**(2) The inline width is foundation-derived, never declared.**
Applications instantiate `TermValue` at `carrier_inline_bytes::<B>()`, a
foundation `const fn` computing the minimum admissible inline width from
the application’s `HostBounds` primitives. The inline carrier must admit
every value class that flows inline: an integer literal at the
application’s maximum Witt level (`WITT_LEVEL_MAX_BITS / 8` bytes), a
cryptographic digest at the application’s maximum fingerprint width
(`FINGERPRINT_MAX_BYTES`), and the κ-label ASCII serialization
(`HASHER_IDENTIFIER_BYTES + 1 + 2 × FINGERPRINT_MAX_BYTES` — the
hex-encoded digest doubles the fingerprint width). The derivation is the
maximum over all three:

``` rust
pub const fn carrier_inline_bytes<B: HostBounds>() -> usize {
    let witt_bytes = B::WITT_LEVEL_MAX_BITS as usize / 8;
    let kappa_bytes = HASHER_IDENTIFIER_BYTES + 1 + 2 * B::FINGERPRINT_MAX_BYTES;
    max3(witt_bytes, B::FINGERPRINT_MAX_BYTES, kappa_bytes)
}
```

The application has no opportunity to pick an arbitrary number; the
foundation computes the width from primitives the application has
already committed to. Per-`TermValue` stack-copy cost is the minimum the
mathematical content admits, with no padding for hypothetical larger
structural payloads (those flow as `Borrowed` or `Stream`).
(Architectural note: the three-term maximum — including the κ-label
width — is the self-consistent derivation; a two-term
`max(witt_bytes, fingerprint_bytes)` form does not in general admit the
κ-label, whose hex-doubled digest can exceed a fingerprint-sized
buffer.)

**(3) Bounded and unbounded payloads have no carrier-side byte-width
ceiling.** `Borrowed` references an upstream byte source whose lifetime
the catamorphism propagates; its width as a carrier is
`mem::size_of::<&[u8]>()`, independent of payload size. `Stream`
references a `dyn ChunkSource`; its width is the dyn-trait descriptor
size, also payload-independent. There is no carrier-side fixed
allocation that depends on payload size, so there is no carrier-side
ceiling to declare. The σ-projection at ψ_9 folds `Stream` chunks
directly into the `Hasher` via `Hasher::fold_bytes` per ADR-022 D5;
structural fold-rules read the chunks as a flat byte sequence via
`for_each_chunk`.

**(4) The 12 byte-width capacity constants and `DefaultHostBounds` are
removed.** `HostBounds` sheds `TERM_VALUE_MAX_BYTES`,
`AXIS_OUTPUT_BYTES_MAX`, `ROUTE_INPUT_BUFFER_BYTES`,
`ROUTE_OUTPUT_BUFFER_BYTES`, and the eight ψ-stage \*\_OUTPUT_BYTES_MAX
ceilings (4 + 8 = 12). Each ψ-stage carrier’s byte width derives from a
foundation `const fn` (`nerve_carrier_bytes::<B>()`,
`chain_complex_carrier_bytes::<B>()`, …,
`k_invariants_carrier_bytes::<B>()`) computing structural-element-count
(the retained `NERVE_SITES_MAX`, `NERVE_CONSTRAINTS_MAX`,
`BETTI_DIMENSION_MAX`, `FINGERPRINT_MAX_BYTES`, …) × foundation-fixed
per-element wire width (`SITE_DESCRIPTOR_BYTES`,
`CONSTRAINT_DESCRIPTOR_BYTES`, the per-stage wire-format header widths
the SimplicialComplex / ChainComplex / … serializations pin per
ADR-014 + ADR-020). Every previously-application-declared byte-width
ceiling decomposes into an application-declared structural count × a
foundation-fixed per-element width; the application declares only the
counts. `HostBounds` drops from 26 associated constants to 14: the 4
pre-ADR-018 constants (`FINGERPRINT_MIN_BYTES`, `FINGERPRINT_MAX_BYTES`,
`TRACE_MAX_EVENTS`, `WITT_LEVEL_MAX_BITS`) plus the 10 retained migrated
constants (`FOLD_UNROLL_THRESHOLD`, `BETTI_DIMENSION_MAX`,
`NERVE_CONSTRAINTS_MAX`, `NERVE_SITES_MAX`, `JACOBIAN_SITES_MAX`,
`RECURSION_TRACE_DEPTH_MAX`, `OP_CHAIN_DEPTH_MAX`, `AFFINE_COEFFS_MAX`,
`CONJUNCTION_TERMS_MAX`, `UNFOLD_ITERATIONS_MAX`). The type-system
impl-table caps `MAX_AXIS_TUPLE_ARITY` / `MAX_RESOLVER_TUPLE_ARITY`
(ADR-037 branch (2)) are separate and unaffected. `DefaultHostBounds` is
removed: there is no "default" application, so the foundation supplies
no default policy. Every application declares its own `impl HostBounds`,
and every numeric constant the foundation honors at runtime traces to an
application’s explicit declaration. The foundation supplies the
`const fn` derivations that compute per-carrier sizes from the declared
primitives; it does not supply default values for the primitives.

**(5) The ψ-stage resolver traits return a `TermValue`; the
streaming-σ-projection is foundation-level.** The eight resolver traits
per ADR-036 change from the writer-style
`fn resolve(&self, input: &[u8], out: &mut [u8]) → Result<usize, ShapeViolation>`
to
`fn resolve(&self, input: TermValue<'a, {carrier_inline_bytes::<B>()}>) → Result<TermValue<'a, {carrier_inline_bytes::<B>()}>, ShapeViolation>`.
The resolver constructs whichever carrier variant its output requires
(Inline for structural identities that fit the derived inline width;
Borrowed into resolver-owned scratch; Stream for unbounded structural
sequences). The σ-projection (ψ_9 `KInvariantResolver`) dispatches on
the carrier variant — Inline/Borrowed fold their bytes once, Stream
folds chunk-by-chunk via `for_each_chunk` — and emits the κ-label, which
is always Inline (its width is bounded by `carrier_inline_bytes::<B>()`
by construction per principle (2)). The streaming-σ-projection is
therefore a foundation-level surface every realization gains by
returning `TermValue::Stream` from its canonicalization step; it is no
longer a downstream realization-level workaround.

**(6) Wholesale replacement, no shim.** The 0.5.0 surface is the only
surface: no `#[deprecated]` aliases, no migration wrappers, no
`evaluate_owned()` fallback. Downstream code that held carriers across
the catamorphism’s lifetime boundary restructures to hold the byte
source for the needed lifetime, or materializes a `Borrowed`/`Stream`
into an owned buffer via an `alloc`-gated `TermValue::to_vec()` helper
(the only allocation surface, opt-in per caller). Declaring any removed
constant (`TERM_VALUE_MAX_BYTES`, etc.) in a `HostBounds` impl is a
compile error — the names no longer exist.

**Consequences**: The carrier byte width is architecturally grounded
rather than pinned: the Inline width is the foundation-derived
mathematical minimum, the Borrowed carrier carries structural payloads
by reference with no copy and no ceiling, and the Stream carrier admits
unbounded payloads with peak resident memory of
`carrier_inline_bytes::<B>()` plus the chunk source’s internal state —
never the full canonical byte sequence. Content-addressing of multi-GB
inputs flows natively through the ψ-pipeline. `HostBounds` carries only
constants the framework’s mathematical content cannot derive (13
application-policy primitives + the 4 pre-ADR-018 constants), and every
byte width derives from those. The removal of `DefaultHostBounds` makes
the architecture’s parametric-in-capacity commitment per ADR-018
load-bearing in fact rather than in name: there is no default impl whose
constants the foundation silently reads instead of the application’s.

The wire format is unchanged. The κ-label, trace, and certificate
serializations are byte-identical to the pre-0.5.0 surface (the
σ-projection’s mathematical content is invariant under carrier byte
width); the conformance corpus verifies the same reference κ-labels. The
ψ-stage carriers (`SimplicialComplexBytes`, …) per ADR-041 are in-memory
typed carriers threaded between stages, not wire-format types; their
byte widths becoming derived rather than ceiling-capped does not touch
the wire format. ADR-018’s commitment is honored more strictly than
before — bounded carriers have no application-policy byte-width ceiling
because their widths are derived, and unbounded payloads have no ceiling
at all.

The framework’s mathematical content is unchanged. The contrived 4096
limit was an artifact of stable-Rust workarounds the foundation source
documented as such; ADR-060 eliminates the artifact and replaces it with
the carrier surface the framework’s mathematical content already
implied.

**Rejected alternative 1**: Raise the cap to a larger fixed value (e.g.,
1 MiB). Rejected — the magic number remains, just larger; it still
blocks unbounded payloads (multi-GB tensor data) and still pins a byte
width the framework’s content does not name. Per ADR-037
rejected-alternative-3, the commitment is **no** contrived byte-width
cap, not a generous one.

**Rejected alternative 2**: Keep the byte-width caps on `HostBounds` but
fix the foundation’s internal types to read the application’s impl
rather than `DefaultHostBounds`. Rejected — this preserves
application-declared byte-width ceilings, which (a) still cannot admit
unbounded payloads (an application cannot declare a multi-GB inline
buffer), and (b) re-introduce a per-application byte-width number that
names no mathematical truth. The source-polymorphic carrier removes the
need for any inline-buffer ceiling for bounded payloads (Borrowed) and
unbounded payloads (Stream) alike, and derives the residual inline width
for the values that genuinely flow inline.

**Rejected alternative 3**: Gate the const-generic carrier on the
unstable `generic_const_exprs` feature so applications can size carriers
by arbitrary `const` expressions. Rejected — the foundation commits to
stable Rust; depending on an unstable feature is the very situation that
produced the contrived 4096 workaround. The
`carrier_inline_bytes::<B>()` derivation and the per-ψ-stage `const fn`
derivations are admissible in array-length position on stable Rust
because they are plain `const fn` calls on the application’s
already-committed `HostBounds` constants, not `generic_const_exprs`
arithmetic over generic parameters.

**Rejected alternative 4**: Retain `DefaultHostBounds` as an ergonomic
convenience for applications whose capacities match the prior defaults.
Rejected — a default that the foundation’s internal types silently read
is exactly the mechanism that made byte-width overridability fictional.
The load-bearing commitment is that every constant the foundation honors
traces to an application’s explicit declaration; a default policy hides
a choice the application must own. Applications wanting the prior values
declare them explicitly in their own `impl HostBounds`.

**Rejected alternative 5**: Keep the writer-style resolver signature
(`&mut [u8]` output + byte-count return) and add a separate streaming
entry point for unbounded payloads. Rejected — two resolver surfaces
fragment the ψ-stage contract and force every realization to choose
between them per stage; the source-polymorphic `TermValue` return
unifies bounded and unbounded outputs under one signature, with the
carrier variant carrying the bounded/unbounded distinction. The
σ-projection’s three-variant `match` is the single dispatch point.

**Rejected alternative 6**: Provide an `evaluate_owned()` fallback that
materializes all carriers into owned buffers, preserving the pre-0.5.0
lifetime-free `evaluate` ergonomics. Rejected — a foundation-level
owning fallback re-introduces allocation on the principal data path
(violating the `#![no_std]`-without-alloc commitment) and hides the
lifetime structure the source-polymorphic carrier makes explicit.
Materialization is available as the opt-in, `alloc`-gated, per-caller
`TermValue::to_vec()` helper, not as a foundation-level evaluation mode.
