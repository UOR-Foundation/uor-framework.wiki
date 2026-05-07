# Solution Strategy

This chapter records the load-bearing strategic decisions that shape
Prism’s architecture. Each decision is summarized here and elaborated
either in the Architecture Decisions chapter (section 9) or in
subsequent chapters that depend on it. The decisions below are not
exhaustive; only those that shape Prism’s structure — its decomposition,
its enforcement model, and its substitution surface — appear here.

## Strategic Decisions

| Decision                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Rationale                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Where elaborated                                                                                |
|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| Decompose Prism into three crates: `uor-foundation`, `prism`, `prism-verify`.                                                                                                                                                                                                                                                                                                                                                                                             | The three concerns are: (a) UOR vocabulary — substrate, type-declaration vocabulary, the four UOR-domain sealed types, wire-format type definitions, mint primitives; (b) Prism runtime — pipeline, the three Prism-mechanism sealed types, operation-declaration vocabulary, standard type library; (c) replay surface — a thin façade re-exporting the relevant subset for verification consumers. The concerns have distinct consumers, distinct change cadences, and distinct conformance properties. Combining any two would conflate substrate vocabulary with runtime mechanism, or runtime mechanism with verification surface, and force users of any single concern to depend on the others. | ADR-005 (section 9); section 5.1.                                                               |
| Enforce architectural correctness through the Rust type system at compile time, not through runtime checks.                                                                                                                                                                                                                                                                                                                                                               | Constraint TC-01 requires zero-cost runtime; constraint TC-02 requires sealing of certified types; constraint TC-04 requires UORassembly bilateral compile-time enforcement. A runtime-check architecture would violate all three. The Rust type system, with sealed traits, sealed structs, and trait-bound resolution, provides the mechanical means to satisfy these constraints without a runtime layer.                                                                                                                                                                                                                                                                                           | ADR-006 (section 9); section 5.1.                                                               |
| Make the UORassembly contract bilateral.                                                                                                                                                                                                                                                                                                                                                                                                                                  | The contract MUST hold across the boundary between `uor-foundation` and `prism` (so that the foundation cannot drift from what `prism` requires) and across the boundary between `prism` and the application author’s crate (so that author code that violates the contract cannot reach an executable). Unilateral enforcement (`prism`-checks-author only) would admit foundation drift; unilateral enforcement (foundation-checks-author only) would admit `prism` drift. Bilateral enforcement is the only configuration that prevents both.                                                                                                                                                       | ADR-006 (section 9); section 5.1; section 8 (UORassembly contract definition).                  |
| Allocate the three substitution axes (`HostTypes`, `HostBounds`, `Hasher`) across the crates such that `uor-foundation` defines the trait, `prism` declares the bound the trait must satisfy, and the application author’s crate selects the implementation.                                                                                                                                                                                                              | The three-position allocation makes each axis substitutable without compromising any of the architectural constraints. The foundation’s trait definition gives the bound a precise contract; `` prism’s bound declaration is what `uor-foundation `` MUST satisfy and what the author’s crate MUST select against; the author’s selection is the only point where the variation actually occurs. No axis is fixed at any other position.                                                                                                                                                                                                                                                               | ADR-007 (section 9); section 5.1; section 8 (substitution axes).                                |
| Commit the architecture to **three layers of algebraic closure**: substrate (foundation primitives + substrate operator set), prism (operator set on routes over substrate-closed shapes), and implementation (verb sets composed from prism operators applied to substrate primitives). Each layer’s closure is parametric in the substitution axes; the operator sets at substrate and prism are normatively specified; implementation verb sets are pattern-specified. | The framework is parametric in the substitution axes by ADR-007’s three-position pattern; without an explicit closure framing, the operator sets that compose foundation primitives into routes and routes into verbs are unspecified. Substrate closure (ADR-013) addresses one of the three layers; ADR-024, ADR-025, and ADR-026 together address all three. The three-layer closure is what makes the framework parametric in scale: nothing is hardcoded at a specific catalog enumeration, a specific Witt-level ceiling, or a specific verb count, and the closure procedures are theorems whose conformance is checked at each implementation’s compile time.                                  | ADR-024, ADR-025, ADR-026 (section 9); section 8 (Closure Across Layers).                       |
| Verification (`prism-verify`) is a separate crate, not a feature of `uor-foundation` or `prism`.                                                                                                                                                                                                                                                                                                                                                                          | Constraint TC-05 requires that the verifier never invokes the author’s deciders. The application user, who runs only verification, MUST be able to depend on a minimal surface — `Trace`, `Hasher`, `Certified<GroundingCertificate>`, `ReplayError` — without dragging in the pipeline runtime or `` uor-foundation’s full vocabulary. `prism-verify `` is the façade that exposes that minimal surface; it re-exports `` prism’s `certify_from_trace `` (the implementation) and the relevant wire-format types from `uor-foundation`.                                                                                                                                                               | ADR-005 (section 9); section 5.1.                                                               |
| The principal data path is singular and is defined by `prism`. There is exactly one constructor for `Grounded<T>`.                                                                                                                                                                                                                                                                                                                                                        | Constraint TC-03 mandates this. A second constructor — a proc-macro back-door, a feature-gated alternative, a deprecated path — would create a path through which UORassembly enforcement could be bypassed. The architecture admits no such second path.                                                                                                                                                                                                                                                                                                                                                                                                                                              | Constraint TC-03 (section 2); section 5.1; section 6 (runtime view of the principal data path). |

## How These Decisions Compose

The decisions above produce a system in which:

- `uor-foundation` is the substrate. It owns the type-declaration
  vocabulary (including the shape proc-macros via an internal sub-crate,
  a Cargo packaging detail not exposed in the wiki); the four UOR-domain
  sealed types (`Datum`, `Triad`, `Derivation`, `FreeRank`); the trace
  and certificate wire-format types as data definitions; the mint
  primitives that are the cross-crate construction surface for the four
  UOR-domain types.

- `prism` is the Prism runtime. It owns the pipeline runtime; the three
  Prism-mechanism sealed types (`Validated`, `Grounded`, `Certified`);
  the operation-declaration vocabulary; a standard library of
  pre-declared types. It is closed under
  `` uor-foundation’s vocabulary (every type it exposes is derived from `uor-foundation’s type-declaration vocabulary; every operation declaration composes `uor-foundation::PrimitiveOp ``
  discriminants). It re-exports
  `` uor-foundation’s vocabulary so application authors import only `prism ``.
  It declares the bounds `uor-foundation` MUST satisfy and the surface
  the author MUST select against.

- `prism-verify` is the replay surface. A thin façade re-exporting
  `` prism’s `certify_from_trace `` and `Certified`, plus
  \`uor-foundation’s wire-format type definitions. It carries no
  implementation of its own; the verification machinery lives in
  \`prism’s replay component.

The three crates compose into Prism through their published interfaces.
There is no shared internal state; there is no runtime registry; there
is no plugin mechanism. Composition is accomplished entirely by the Rust
toolchain at compile time, applying trait-bound resolution and
sealed-type discipline to produce a single executable from the
application author’s source plus the three crates' source.

The type-system enforcement choice and the bilateral UORassembly
contract together ensure that any executable produced by this
composition satisfies the architectural constraints in section 2. An
executable that fails to satisfy them either does not exist (because
compilation rejected it) or is not a Prism implementation (because it
was produced through some path other than the three crates).

The substitution axes are the only points at which a single
application’s code varies. The choice of `HostTypes`, `HostBounds`, and
`Hasher` is the application author’s; everything else is fixed by the
architecture. This produces a system in which two applications using the
same axis selections produce executables with identical structural
properties, differing only in the domain logic the authors specified.

Layered atop the three-crate decomposition is the three-layer algebraic
closure: substrate closure (foundation primitives composed under the
substrate operator set), prism closure (routes composed under the prism
operator set over substrate-closed shapes), and implementation closure
(verb sets composed under the prism operator set as named, reusable
units). The three closures inherit the axis-allocation pattern’s
parametric scaling; each closure’s enumeration at any committed
substitution-axis selection is derivable, none is hardcoded.
