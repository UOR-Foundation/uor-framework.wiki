# Building Block View

This chapter specifies Prism’s static structure. The structure is
hierarchical:

- The Whitebox Overall System (this section, immediately below) opens
  Prism — the single black box from section 3 — and decomposes it into
  three contained black boxes.

- Level 2 (below) opens each of those three black boxes and decomposes
  it into components.

- Level 3 (below) opens any component whose internal structure is
  architecturally significant.

The L2 decomposition is shown in the diagram below.

<figure>
<img src="images/c4-l2-prism-containers.svg" alt="Level 2 Containers" />
</figure>

## Whitebox Overall System

Prism, when opened, contains exactly three black boxes:

| Building Block          | Responsibility                                                                                                                                                                                                                                                                                                                                                                                                                                          |
|-------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `uor-foundation`        | Defines the principal data path, the sealed certified types (`Validated`, `Grounded`, `Certified`, `Triad`, `Derivation`, `FreeRank`, `Datum`), the substitution-axis traits (`HostTypes`, `HostBounds`, `Hasher`), and the application-author-implemented traits (`ConstrainedTypeShape`, `Grounding`). Provides `pipeline::run` as the singular function that consumes a `Validated<CompileUnit, Phase>` and produces a `Grounded<T>` plus a `Trace`. |
| `uor-foundation-sdk`    | Declares the bounds that `uor-foundation` MUST satisfy and that the application author’s crate MUST satisfy. Enforces the UORassembly contract bilaterally through the Rust type system (constraint TC-04). Exposes the modeling surface the application author imports — proc-macro entry points, trait surfaces, type-level constraints — through which the author specifies their domain logic.                                                      |
| `uor-foundation-verify` | Validates traces produced when conforming code executes. Provides the verification surface that re-derives a `Certified<GroundingCertificate>` from a `Trace` and the matching `Hasher` selection, without invoking the application author’s deciders and without invoking any cryptographic hash function (constraint TC-05).                                                                                                                          |

### Black box description: `uor-foundation`

| Aspect                                                                                      | Specification                                                                                                                                                                                                                                                                               |
|---------------------------------------------------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Purpose                                                                                     | Define Prism’s principal data path types and the trait surface against which all conforming code is written. This is the smallest crate that establishes what Prism’s outputs are.                                                                                                          |
| Interface (consumed by other Prism crates)                                                  | The sealed types listed above; the trait surface (`HostTypes`, `HostBounds`, `Hasher`, `ConstrainedTypeShape`, `Grounding`); `pipeline::run`. These are the only public symbols that another Prism crate or an application author’s crate can name.                                         |
| Interface (consumed by application author’s crate, indirectly through `uor-foundation-sdk`) | The same surface, accessed through the SDK’s re-exports and macro expansions. The application author does not depend directly on `uor-foundation`; they depend on `uor-foundation-sdk`, which re-exports the necessary foundation symbols and applies the SDK’s UORassembly bounds to them. |
| Quality / performance characteristics                                                       | `#![no_std]` by default. No allocation outside `alloc`-feature-gated paths. No runtime dispatch — all dispatch is resolved by the Rust toolchain at compile time. The crate contains no Prism runtime layer (constraint TC-01).                                                             |

### Black box description: `uor-foundation-sdk`

| Aspect                                             | Specification                                                                                                                                                                                                                                                 |
|----------------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Purpose                                            | Enforce the UORassembly contract at compile time, bilaterally. Provide the surface through which an application author specifies their domain logic in a UORassembly-conforming way.                                                                          |
| Interface (consumed by application author’s crate) | Proc-macros that expand into UORassembly-conforming Rust source; trait surfaces with bounds expressing the contract; type-level constraints that the Rust toolchain enforces during the author’s `cargo build`.                                               |
| Interface (consumed against `uor-foundation`)      | The bounds the SDK declares against `` uor-foundation’s trait surface. If `uor-foundation `` ever fails to satisfy these bounds, `uor-foundation-sdk` fails to compile against it; this is the foundation-side enforcement of UORassembly (constraint TC-04). |
| Quality / performance characteristics              | Compile-time only. Contains no runtime code that executes during the application’s execution. Adds no runtime cost to the produced executable beyond what the foundation itself contributes.                                                                  |

### Black box description: `uor-foundation-verify`

| Aspect                                                                             | Specification                                                                                                                                                                                                                                                                                                                             |
|------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Purpose                                                                            | Validate traces. Re-derive a `Certified<GroundingCertificate>` from a `Trace` and the matching `Hasher` selection, demonstrating that the certificate the application author originally produced can be reproduced by an independent party without invoking the deciders or any hash function.                                            |
| Interface (consumed by application user’s crate or a third party’s verifier crate) | A verification function (or set of functions) that takes a `Trace` and a `Hasher` instantiation and returns either `Certified<GroundingCertificate>` (on successful re-derivation) or a typed `ReplayError` (on failure).                                                                                                                 |
| Interface (consumed against `uor-foundation`)                                      | The sealed type definitions (`Trace`, `Certified`, `GroundingCertificate`) and the parts of the trait surface needed for verification. `uor-foundation-verify` does not depend on the foundation’s pipeline machinery; it depends only on the type definitions necessary to materialize a `Certified<GroundingCertificate>` from a trace. |
| Quality / performance characteristics                                              | Replay performance scales with trace size. No cryptographic hash function is invoked during verification (constraint TC-05). No remote service is contacted. The verification executable runs locally on the application user’s hardware.                                                                                                 |

### Important interfaces between containers

| From                            | To                      | Interface                                  | Direction                                                                                                                                                                                        |
|---------------------------------|-------------------------|--------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `uor-foundation-sdk`            | `uor-foundation`        | Trait bounds and re-exports                | Compile time only. The SDK references foundation types and traits; the foundation MUST satisfy the SDK’s bounds.                                                                                 |
| `uor-foundation-verify`         | `uor-foundation`        | Sealed type definitions, replay primitives | Compile time only. The verifier references foundation types necessary for re-derivation.                                                                                                         |
| Application author’s crate      | `uor-foundation-sdk`    | Modeling surface                           | Compile time. The author imports the SDK’s macros and traits.                                                                                                                                    |
| Application user’s crate        | `uor-foundation-verify` | Verification surface                       | Compile time. The user (or third party) imports the verifier’s surface.                                                                                                                          |
| Application author’s executable | `uor-foundation`        | `pipeline::run` invocation                 | Runtime. The compiled executable calls into the foundation’s pipeline as a native function call. No runtime dispatch occurs at this boundary; the call is resolved at the author’s compile time. |

There is no runtime interface between `uor-foundation-sdk` and
`uor-foundation` (the SDK contains no runtime code), and no runtime
interface between `uor-foundation-verify` and `uor-foundation` other
than the function calls the verifier makes into foundation’s
type-construction primitives during re-derivation.

## Level 2

This section opens each of Prism’s three containers and decomposes it
into components. The L3 component diagrams are embedded with each
container’s sub-section.

### Whitebox: `uor-foundation`

`uor-foundation` is the largest of Prism’s three containers. It contains
the components that define the principal data path, the sealed types,
the substitution-axis traits, and the type construction primitives.

<figure>
<img src="images/c4-l3-foundation-components.svg"
alt="Level 3: uor-foundation Components" />
</figure>

| Component     | Responsibility                                                                                                                                                                                                                                                                                                                                                                                               |
|---------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `pipeline`    | The principal data path implementation. Provides `pipeline::run`, the singular function that consumes a `Validated<CompileUnit, Phase>` and produces a `Grounded<T>` plus a `Trace`. Constraint TC-03 establishes that this is the only path from input to `Grounded<T>`; the `pipeline` component is the sole implementation of that path.                                                                  |
| `enforcement` | The sealed type construction surface. Contains the constructors for `Validated`, `Grounded`, `Certified`, `Triad`, `Derivation`, `FreeRank`, `Datum`, and the certificate types. All construction is gated through this component; the seal (constraint TC-02) is enforced by making these constructors `pub(crate)` to `uor-foundation` only, accessible from outside only through the principal data path. |
| `bridge`      | The author-implemented trait surface. Contains `ConstrainedTypeShape`, `Grounding`, the observable trait surface, the certificate type definitions, the trace type definitions, and the resolver façades. This is the surface that `uor-foundation-sdk` declares bounds against (constraint TC-04, ADR-007).                                                                                                 |
| `kernel`      | The substitution-axis machinery. Contains the trait definitions for `HostTypes`, `HostBounds`, the address algebra, the carry algebra, the convergence machinery, and the operad surface that the principal data path uses. Substitution along the `HostTypes` and `HostBounds` axes is performed by the application author selecting concrete types that satisfy this component’s traits (ADR-007).         |
| `primitives`  | The primitive-operation catalog. Defines the closed set of primitive operations a Prism implementation provides: bit-rotation, content-comparison, depth-projection, integer-handling, lookup, observable-arithmetic. Components elsewhere in the foundation reference primitives by `PrimitiveOp` discriminant; primitives themselves are pure, total, and sealed.                                          |
| `user`        | The application-author-facing type-construction surface. Contains the morphism, state, and type-witness scaffolds that `` uor-foundation-sdk’s proc-macros emit code against. The author’s `ConstrainedTypeShape `` impls and `Grounding` impls land in this component’s surface.                                                                                                                            |

The six components form a layered structure. `kernel` and `primitives`
are the foundation’s lowest layer (no internal dependencies on other
foundation components); `bridge` and `user` build on them; `enforcement`
references `bridge` for its certificate and trace type definitions;
`pipeline` is the highest layer, depending on all of the others. The
sealing discipline (constraint TC-02) is concentrated in `enforcement`:
the constructors that produce sealed values are crate-internal there,
and `pipeline` is the only path outside `enforcement` that can invoke
them.

### Whitebox: `uor-foundation-sdk`

`uor-foundation-sdk` is a procedural-macro crate. It contains no runtime
code; everything in this container expands at the application author’s
compile time and contributes only to the type-system enforcement of
UORassembly (constraint TC-04, ADR-006).

<figure>
<img src="images/c4-l3-sdk-components.svg"
alt="Level 3: uor-foundation-sdk Components" />
</figure>

| Component                  | Responsibility                                                                                                                                                                                      |
|----------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `product_shape!`           | Procedural macro emitting a `ConstrainedTypeShape` impl and a `mint_product_witness` helper for the UOR product type `A × B`.                                                                       |
| `coproduct_shape!`         | Procedural macro emitting a `ConstrainedTypeShape` impl and a `mint_coproduct_witness` helper for the UOR sum type `A + B`.                                                                         |
| `cartesian_product_shape!` | Procedural macro emitting a `ConstrainedTypeShape` impl, a `CartesianProductShape` marker impl, and a `mint_cartesian_witness` helper for the UOR Cartesian-partition product `A ⊠ B`.              |
| `ShapeArgs` parser         | Compile-time input parser. Each shape macro’s input is a comma-separated list of identifier tokens; this component validates the input form and extracts the identifiers the macro expands against. |

The four components form a flat structure. The three shape macros each
invoke the parser and then emit Rust code referencing absolute paths
into `uor-foundation` (e.g.,
`::uor_foundation::bridge::ConstrainedTypeShape`). The emitted code is
what the application author’s crate compiles against, with the SDK’s
bounds enforced bilaterally: if the foundation does not provide the
absolute paths the macros emit, the author’s crate fails to compile
against the SDK, which is the foundation-side enforcement of
UORassembly.

The SDK’s `#![feature(generic_const_exprs)]` opt-in is required because
the emitted `ConstrainedTypeShape` impls reference
`<H as HostBounds>::CAP` at array-size positions. This is the only Rust
nightly feature the SDK depends on, and it is required for the
substitution-axis allocation in ADR-007 to function.

### Whitebox: `uor-foundation-verify`

`uor-foundation-verify` is the smallest of Prism’s three containers. It
is a thin façade over the foundation’s replay primitives, providing the
verification surface the application user invokes.

<figure>
<img src="images/c4-l3-verify-components.svg"
alt="Level 3: uor-foundation-verify Components" />
</figure>

| Component            | Responsibility                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
|----------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `certify_from_trace` | The verification entry point, re-exported from `uor_foundation::enforcement::replay::certify_from_trace`. Takes a `Trace` and a `Hasher` instantiation; performs structural validation of the trace events; passes the trace’s content fingerprint through unchanged; returns either `Certified<GroundingCertificate>` or `ReplayError`. This component does not invoke the application author’s deciders and does not invoke any cryptographic hash function (constraint TC-05).                                                                                                           |
| Re-exports           | Re-exports of the foundation’s verification-relevant types: `BindingsTableError`, `Certificate`, `CertificateKind`, `Certified`, `ContentAddress`, `ContentFingerprint`, `GroundingCertificate`, `Hasher`, `ReplayError`, `Trace`, `TraceEvent`, `FINGERPRINT_MAX_BYTES`, `FINGERPRINT_MIN_BYTES`, `TRACE_MAX_EVENTS`, `TRACE_REPLAY_FORMAT_VERSION`, and `PrimitiveOp`. The application user’s crate imports these from `uor-foundation-verify` rather than from `uor-foundation` directly, so that the verifier’s API surface is the only foundation-derived surface the user depends on. |

The two components produce an extremely small public surface. The
application user’s verification code typically consists of a single call
to `certify_from_trace` against a deserialized `Trace`, with the user’s
crate selecting the matching `Hasher` instantiation. Because the
verifier never invokes the deciders (constraint TC-05), the foundation
components that implement the deciders are not transitively required by
the verifier, and the user’s compiled binary is correspondingly small.

The round-trip property the verifier provides is bit-identical: for
every `Grounded<T>` value `g` that the application author’s executable
produced through `pipeline::run`, the call
`certify_from_trace(&g.derivation().replay()).certificate()` returns the
same certificate as `g.certificate()`. The verifier is thus not a
re-derivation in the sense of recomputing — it is a structural
revalidation that confirms the trace’s content matches what would have
been produced.

## Level 3

This section zooms into the components from Level 2 whose internal
structure is architecturally significant. Three components warrant Level
3 decomposition because the corresponding constraints (TC-02, TC-03,
TC-05) impose normative structure on their internals.

### Whitebox: `enforcement` — sealing mechanism

The `enforcement` component implements the sealing discipline that
constraint TC-02 mandates. Its internal structure is:

| Sub-component                             | Responsibility                                                                                                                                                                                                                                                                                                                     |
|-------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Sealed-type module                        | Defines the seven sealed types (`Validated`, `Grounded`, `Certified`, `Triad`, `Derivation`, `FreeRank`, `Datum`). Each is a `pub struct` whose fields are `pub(crate)`; combined with the absence of public constructor functions, this makes the types nameable by external code but unconstructable by it.                      |
| Crate-internal constructors               | `pub(crate) fn` constructors for each sealed type, accessible only to other modules within `uor-foundation`. The crate-internal scope is what enforces TC-02: external code, including code in `uor-foundation-sdk` and `uor-foundation-verify`, cannot call these constructors.                                                   |
| `enforcement::replay::certify_from_trace` | The single sanctioned entry point through which a `Certified<GroundingCertificate>` can be produced from outside the foundation’s pipeline path. This is what `uor-foundation-verify` re-exports. The function calls the crate-internal constructors on behalf of the verifier; the verifier never sees the constructors directly. |
| `enforcement::resolver`                   | Resolver façades implementing the foundation-side of the substitution-axis contract for `Hasher`. Any `Hasher` impl the application author selects must satisfy the trait this sub-component defines.                                                                                                                              |
| `enforcement::calibrations`               | Calibration types that bind the substitution-axis selections to specific physical constants (e.g., `FINGERPRINT_MIN_BYTES`, `FINGERPRINT_MAX_BYTES`). These constants bound the Hasher’s output width within the foundation’s correctness budget.                                                                                  |
| `enforcement::transcendentals`            | Mathematical constants required by the principal data path that are not derived from the substitution axes (e.g., `TRACE_REPLAY_FORMAT_VERSION`, `TRACE_MAX_EVENTS`). These are fixed at the foundation level and do not vary across implementations.                                                                              |
| `enforcement::combinators`                | Combinator surface for composing sealed values along the principal data path. The combinators are the only public composition operations on sealed values; ad-hoc composition is unavailable because the underlying field accessors are crate-internal.                                                                            |

The seal is enforced exclusively by Rust’s visibility rules. There is no
runtime sentinel, no token type, no checksum. The Rust compiler is the
entire enforcement mechanism; if the visibility rules in this component
are correct, TC-02 holds; if they are not, the wiki specifies that the
foundation does not conform.

### Whitebox: `pipeline` — staged transitions

The `pipeline` component implements the principal data path. Constraint
TC-03 specifies the path’s singularity; the component’s internals show
the staged transitions through which an input becomes a `Grounded<T>`.

| Stage                    | Input                                                  | Output                                        | Notes                                                                                                                                                                                                                                             |
|--------------------------|--------------------------------------------------------|-----------------------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Datum admission          | Host bytes plus a `Grounding` impl                     | `Datum`                                       | The `Grounding` impl interprets host bytes as a candidate. The `Datum` constructor in `enforcement` is the gate; admission may fail with a typed impossibility witness rather than producing a `Datum`.                                           |
| CompileUnit construction | `Datum` plus a `ConstrainedTypeShape` impl             | `Validated<CompileUnit, Phase>` (in-progress) | `CompileUnitBuilder` accumulates the constraints declared by the `ConstrainedTypeShape` impl; the result is a partial `Validated` value at intermediate phases.                                                                                   |
| Validation               | `Validated<CompileUnit, Phase>` at intermediate phases | `Validated<CompileUnit, FinalPhase>`          | The validation phase confirms all `ConstrainedTypeShape` constraints are satisfied. Validation may fail with a typed `ShapeViolation`; `Validated` at the final phase is only constructible if every constraint passed.                           |
| Pipeline run             | `Validated<CompileUnit, FinalPhase>`                   | `Grounded<T>` plus `Trace`                    | `pipeline::run` is the singular function. The stage produces both the sealed `Grounded<T>` and the `Trace` simultaneously; the trace is constructed from the same data the `Grounded<T>` carries, so replayability (TC-05) holds by construction. |
| Certificate emission     | `Grounded<T>`                                          | `Certified<GroundingCertificate>`             | The certificate is a structured statement about the `Grounded<T>` value. Its content fingerprint is computed by the substituted `Hasher` at this stage, exactly once.                                                                             |

Each stage’s transition is a function in `pipeline` whose input and
output types are both sealed; the stages cannot be invoked out of order
because the input type of stage N+1 is the output type of stage N, and
there is no constructor for stage N+1’s input outside the foundation’s
crate-internal surface.

### Whitebox: `bridge::trace` and `bridge::cert` — replay-relevant types

These two sub-components together specify the types that constraint
TC-05 (replayability without deciders or hashing) binds. Their internal
structure is:

| Sub-component                      | Responsibility                                                                                                                                                                                                                                                                                                                                     |
|------------------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `bridge::trace::Trace`             | The trace value type. Contains a sequence of `TraceEvent` values, the `ContentFingerprint` carried by the trace (computed once by the author’s `Hasher` at mint time), the trace format version (`TRACE_REPLAY_FORMAT_VERSION`), and the trace event count (bounded by `TRACE_MAX_EVENTS`). The wire format is specified normatively in section 8. |
| `bridge::trace::TraceEvent`        | The discriminated union of trace event variants. Each variant records one stage transition along the principal data path. The verifier’s structural validation walks this sequence; the validation succeeds if the event sequence forms a well-typed path through the staged transitions.                                                          |
| `bridge::cert::Certificate`        | The certificate value type. Wraps `CertificateKind` and the content addresses (`ContentAddress`) the certificate vouches for. The certificate is what `Certified<C>` seals.                                                                                                                                                                        |
| `bridge::cert::CertificateKind`    | The discriminated union of certificate variants. `GroundingCertificate` is the variant produced by `pipeline::run`; other variants exist for certificate-of-certificate composition along the principal data path.                                                                                                                                 |
| `bridge::cert::ContentFingerprint` | The substitution-axis-substituted content address. Its byte width is bounded by `[FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES]`; the substituted `Hasher` selects the actual width within this range.                                                                                                                                             |
| `bridge::cert::ContentAddress`     | The fixed-format content address used inside certificates. Wraps a `ContentFingerprint` with the metadata necessary for cross-implementation interoperability (e.g., the `Hasher`-identifier the fingerprint was computed by).                                                                                                                     |

The wire format of `Trace` (specified in section 8) is what makes
cross-party replay work: the trace is a sequence of `TraceEvent` values
plus a `ContentFingerprint`; the verifier walks the sequence, confirms
each event is well-typed against the next, and emits a
`Certified<GroundingCertificate>` whose certificate matches the
original. No `Hasher` invocation occurs during this walk, because the
fingerprint is data carried by the trace, not data computed during
replay.
