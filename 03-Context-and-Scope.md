# Context and Scope

The system specified by this wiki is Prism. Prism is realized by the
three crates `uor-foundation`, `uor-foundation-sdk`, and
`uor-foundation-verify`. At Level 1 of the C4 model, Prism is one
logical entity; its decomposition into these three crates is a Level 2
concern (section 5).

Prism interacts with three external actors. No fourth actor exists in
the system context.

<figure>
<img src="images/c4-l1-system-context.svg"
alt="Level 1 System Context" />
</figure>

## Business Context

The business context specifies the actors that exchange information with
Prism, and what information is exchanged.

| Actor              | Role                                                                                                                                        | Information sent to Prism                                                                                                                                                     | Information received from Prism                                                                                                                                                                          |
|--------------------|---------------------------------------------------------------------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| Application author | A person or team that authors a Rust crate importing `uor-foundation-sdk` and distributes the resulting executable.                         | `ConstrainedTypeShape` declarations; `Grounding` impls; selection of `HostTypes`, `HostBounds`, and `Hasher`; runtime input bytes that the executable will process.           | Sealed pipeline outputs (`Validated`, `Grounded`, `Certified`, `Triad`, `Derivation`, `FreeRank`, `Datum`); `Trace` values; typed impossibility witnesses when the input does not admit a `Grounded<T>`. |
| Application user   | A person who runs the application author’s executable on local hardware. May be the same person as the application author; may be distinct. | `Trace` values produced by the application author’s executable; the matching `Hasher` selection identifier (received out-of-band, alongside the trace).                       | `Certified<GroundingCertificate>` values re-derived from the trace, or typed `ReplayError` values when re-derivation does not succeed.                                                                   |
| Rust toolchain     | The `cargo` plus `rustc` ecosystem that compiles Rust source to executable form.                                                            | The application author’s Rust source, including the SDK-using crate; the application user’s verification source, including the crate that calls into `uor-foundation-verify`. | Compiled WASM or native executables.                                                                                                                                                                     |

The application author publishes the executable to a distribution
channel of their choosing. The application user obtains the executable
from that channel. Prism is silent on the channel: it MAY be a release
page, a package registry, a peer-to-peer network, a signed Git
repository, removable media, or any other mechanism that conveys a
binary from author to user. Prism does not interact with the channel;
the channel does not appear as an actor in the system context.

## Technical Context

The technical context specifies the channels through which the actors
exchange information with Prism, and the form of the information at each
channel.

| Channel              | Endpoints                                                                    | Form                                                                                                                                                                                                                                                                                                  |
|----------------------|------------------------------------------------------------------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| SDK API              | Application author’s source code → `uor-foundation-sdk` types and traits     | Rust source code, statically type-checked at compile time. Failure to satisfy the SDK’s declared types MUST cause `rustc` to reject the source.                                                                                                                                                       |
| Foundation API       | `uor-foundation-sdk` → `uor-foundation` types and traits                     | Rust source code, statically type-checked at compile time. Failure of `uor-foundation` to satisfy the bounds `uor-foundation-sdk` declares MUST cause `rustc` to reject `uor-foundation-sdk`.                                                                                                         |
| Pipeline runtime     | Application author’s compiled code → `uor-foundation::pipeline::run`         | Native function call. Inputs are sealed values constructed via the principal data path. Outputs are sealed `Grounded<T>` values plus `Trace` values.                                                                                                                                                  |
| Verification API     | Application user’s source code → `uor-foundation-verify` types and functions | Rust source code, statically type-checked at compile time. The verification surface accepts a `Trace` and a `Hasher` and returns either `Certified<GroundingCertificate>` or `ReplayError`.                                                                                                           |
| Toolchain delegation | Application author’s source / application user’s source → Rust toolchain     | Rust source code (`*.rs` files, `Cargo.toml` manifests). The toolchain produces compiled artifacts (WASM or native executables, library crates as compilation dependencies). Prism does not specify the toolchain invocation; this is the application author’s and application user’s responsibility. |
| Trace conveyance     | Application author’s executable → application user                           | `Trace` values, in the wire format specified normatively in section 8 (Cross-cutting Concepts). The `Hasher` identifier is conveyed out-of-band alongside the trace; the wire format of the trace does not embed the hasher.                                                                          |

## Cross-boundary Properties

Five properties hold at every boundary listed above. These restate the
constraints in section 2 in terms of the boundary they apply to.

- **Sealing.** Across the SDK API and Foundation API channels, no caller
  can construct a sealed certified type by any path other than
  `uor-foundation::pipeline::run`. (Constraint TC-02, TC-03.)

- **Compile-time UORassembly enforcement.** Across the SDK API and
  Foundation API channels, the Rust toolchain rejects source code that
  violates the UORassembly contract. (Constraint TC-04.)

- **Zero-cost runtime.** On the Pipeline runtime channel, no Prism
  runtime layer mediates the function call. (Constraint TC-01.)

- **Replay equivalence.** Across the Verification API channel, the
  verifier never invokes the author’s deciders or any hash function. The
  trace and matching `Hasher` are sufficient. (Constraint TC-05.)

- **No author infrastructure.** Across the Trace conveyance channel and
  the application’s runtime, no service operated by the application
  author is required for the application to function or for the user to
  verify its outputs. (Constraint TC-06.)
