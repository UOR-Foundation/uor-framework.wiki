# Solution Strategy

This chapter records the load-bearing strategic decisions that shape
Prism’s architecture. Each decision is summarized here and elaborated
either in the Architecture Decisions chapter (section 9) or in
subsequent chapters that depend on it. The decisions below are not
exhaustive; only those that shape Prism’s structure — its decomposition,
its enforcement model, and its substitution surface — appear here.

## Strategic Decisions

| Decision                                                                                                                                                                                                                                                   | Rationale                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | Where elaborated                                                                                |
|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------|
| Decompose Prism into three crates: `uor-foundation`, `uor-foundation-sdk`, `uor-foundation-verify`.                                                                                                                                                        | The three concerns — defining the system’s types and principal data path, enforcing the UORassembly contract at compile time, and validating produced traces — have distinct consumers, distinct change cadences, and distinct conformance properties. Combining them into a single crate would conflate definition with enforcement and force users of any single concern to depend on all three.                                                                                                                                                                                                               | ADR-005 (section 9); section 5.1.                                                               |
| Enforce architectural correctness through the Rust type system at compile time, not through runtime checks.                                                                                                                                                | Constraint TC-01 requires zero-cost runtime; constraint TC-02 requires sealing of certified types; constraint TC-04 requires UORassembly bilateral compile-time enforcement. A runtime-check architecture would violate all three. The Rust type system, with sealed traits, sealed structs, and trait-bound resolution, provides the mechanical means to satisfy these constraints without a runtime layer.                                                                                                                                                                                                     | ADR-006 (section 9); section 5.1.                                                               |
| Make the UORassembly contract bilateral.                                                                                                                                                                                                                   | The contract MUST hold across the boundary between `uor-foundation` and `uor-foundation-sdk` (so that the foundation cannot drift from what the SDK requires) and across the boundary between `uor-foundation-sdk` and the application author’s crate (so that author code that violates the contract cannot reach an executable). Unilateral enforcement (SDK-checks-author only) would admit foundation drift; unilateral enforcement (foundation-checks-author only) would admit SDK drift. Bilateral enforcement is the only configuration that prevents both.                                               | ADR-006 (section 9); section 5.1; section 8 (UORassembly contract definition).                  |
| Allocate the three substitution axes (`HostTypes`, `HostBounds`, `Hasher`) across the crates such that the foundation defines the trait, the SDK declares the bound the trait must satisfy, and the application author’s crate selects the implementation. | The three-position allocation makes each axis substitutable without compromising any of the architectural constraints. The foundation’s trait definition gives the bound a precise contract; the SDK’s bound declaration is what `uor-foundation` MUST satisfy and what the author’s crate MUST select against; the author’s selection is the only point where the variation actually occurs. No axis is fixed at any other position.                                                                                                                                                                            | ADR-007 (section 9); section 5.1; section 8 (substitution axes).                                |
| Verification (`uor-foundation-verify`) is a separate crate, not a feature of `uor-foundation`.                                                                                                                                                             | Constraint TC-05 requires that the verifier never invokes the author’s deciders. If verification were a feature of the foundation, an application author would have to depend on the verification machinery to produce outputs, even though they don’t run it. More importantly, the application user, who runs only verification, would have to depend on the entire foundation surface even though they only use a small portion of it. Splitting verification into its own crate keeps each consumer’s dependency graph minimal and keeps the verifier’s surface free of the foundation’s pipeline machinery. | ADR-005 (section 9); section 5.1.                                                               |
| The principal data path is singular and there is exactly one constructor for `Grounded<T>`.                                                                                                                                                                | Constraint TC-03 mandates this. A second constructor — a proc-macro back-door, a feature-gated alternative, a deprecated path — would create a path through which UORassembly enforcement could be bypassed. The architecture admits no such second path.                                                                                                                                                                                                                                                                                                                                                        | Constraint TC-03 (section 2); section 5.1; section 6 (runtime view of the principal data path). |

## How These Decisions Compose

The decisions above produce a system in which:

- `uor-foundation` is the smallest crate that defines the principal data
  path types and the trait surface against which conforming code is
  written.

- `uor-foundation-sdk` is the crate that declares the bounds
  `uor-foundation` MUST satisfy and that an application author MUST
  select implementations against. It contains the proc-macro and trait
  surface the author imports; it contains no runtime code that executes
  during the application.

- `uor-foundation-verify` is the crate the application user (or a third
  party they trust) imports to perform replay verification. It depends
  on the foundation’s type definitions but not on the foundation’s
  pipeline machinery.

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
