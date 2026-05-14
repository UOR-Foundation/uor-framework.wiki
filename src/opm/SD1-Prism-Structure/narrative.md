**OPD kind**: In-zoom of the `Prism` informatical object from SD (per ISO 19450 §6.5.4). Refines Prism's internal structure by enumerating its `consists of` constituents — the three architectural containers (`Substrate`, `Runtime`, `Replay Surface`) — and their `exhibits` attributes.

**Architectural commitment**: This OPD declares Prism's three-container decomposition per ADR-002 (three-crate architecture: `uor-foundation` is `Substrate`; `prism` is `Runtime`; `prism-verify` is `Replay Surface`). Each container's attribute set is enumerated: Substrate exhibits `Type Vocabulary`, `Mint Primitive`, and `Wire Format Type`; Runtime exhibits `Pipeline Runtime` and `Sealed Type`; Replay Surface exhibits `Wire Format Type` and `Sealed Type`. The procedural relations declare Pipeline Runtime's dependencies and emissions: it `requires Mint Primitive` (admission via foundation's sealed-type construction primitives per ADR-016) and `yields Trace` plus `yields Certificate`.

**Cost-model commitments upheld**:
- **C2 (zero runtime movement)** is upheld structurally by the *Sealed Type* attribute appearing on both Runtime and Replay Surface (the type-system mechanism per ADR-011 + ADR-016 that prevents allocation-forcing intermediate constructions; sealed types descend only from sanctioned construction paths, so the principal data path has no escape into heap-allocated intermediate forms).
- **C3 (structural inference)** is upheld through the `Pipeline Runtime requires Mint Primitive` link — admission to the principal data path is structural mint, not search-based intake. The mint primitive surface is constrained per ADR-016 to a single sanctioned caller (`prism`'s pipeline), making the construction path of every sealed value structural.
- **C4 (axis qualification)** is upheld by the *Type Vocabulary* attribute on Substrate — the canonical hash axis selection lives in the substrate's vocabulary (per ADR-030 + ADR-031); axis-qualification per the Hardening Principle (ADR-047) applies at the substrate layer where the vocabulary is declared.

**ISO 19450 vocabulary used**:
- `consists of` relation (§7.3.1): the structural-aggregation link — `Prism consists of Substrate, Runtime, and Replay Surface.`
- `exhibits` relation (§7.3.1): the attribute-on-object link — each container `exhibits` its declared attribute set.
- In-zoom (§6.5.4): the diagrammatic refinement of an SD-level object into its constituent structure.

**Arc42 cross-reference**: Chapter 5 (Building Block View) — the SD1 is the OPM realization of §5.1 (Whitebox Overall System); chapter 2 (Architecture Constraints) — the three-container decomposition is constrained by TC-02 (sealed-type construction discipline) elaborated in §2.2. ADR-002 commits the three-crate decomposition; ADR-011 + ADR-016 commit the seal regime the *Sealed Type* attribute realizes.
