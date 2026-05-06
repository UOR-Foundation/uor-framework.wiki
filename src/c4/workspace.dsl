workspace "Prism" "Architecture specification of the Prism system" {

    model {
        applicationAuthor = person "Application Author" {
            description "Authors a Rust crate that imports prism; distributes the resulting executable."
        }

        applicationUser = person "Application User" {
            description "Runs the application author's executable on local hardware; verifies received outputs locally."
        }

        rustToolchain = softwareSystem "Rust Toolchain" {
            description "The cargo and rustc ecosystem. Compiles Rust source to WASM or native executables. Prism delegates compilation to the Rust toolchain."
            tags "External"
        }

        prismSystem = softwareSystem "Prism" {
            description "System for authoring Rust applications whose executables run at zero cost on user hardware and produce sealed outputs the user can verify locally. Realized by uor-foundation, prism, and prism-verify."

            uorFoundation = container "uor-foundation" {
                description "Substrate. Type-declaration vocabulary (including the shape proc-macros via an internal sub-crate; Cargo packaging detail not exposed in the wiki). Four UOR-domain sealed types (Datum, Triad, Derivation, FreeRank). Trace and certificate wire-format types as data definitions. Mint primitives as the cross-crate construction surface."
                technology "Rust crate; #![no_std] by default"

                enforcementComp = component "enforcement" {
                    description "The sealed-type construction surface for the four UOR-domain types. Crate-internal constructors for Datum, Triad, Derivation, FreeRank. Sub-modules: resolver, calibrations, transcendentals, combinators (UOR-domain composition only; the Prism-mechanism combinators relocate to prism's seal regime)."
                }
                mintPrimitivesComp = component "mint primitives" {
                    description "The cross-crate construction surface. Public functions (mint_datum, mint_triad, mint_derivation, mint_freerank, mint_product_witness, mint_coproduct_witness, mint_cartesian_witness) that take type-level-validated inputs and internally call the pub(crate) constructors of the four UOR-domain sealed types. The architectural commitment — not a Rust-language access restriction — is that prism's pipeline is the only sanctioned caller (ADR-016)."
                }
                bridgeComp = component "bridge" {
                    description "The author-implemented trait surface and the wire-format data definitions. Hosts ConstrainedTypeShape, Grounding, observable surface, certificate type definitions (Certificate, CertificateKind, GroundingCertificate, ContentAddress, ContentFingerprint, Hasher), trace type definitions (Trace, TraceEvent), resolver façades."
                }
                kernelComp = component "kernel" {
                    description "The substitution-axis machinery. HostTypes, HostBounds traits; address/carry/convergence/operad algebras."
                }
                primitivesComp = component "primitives" {
                    description "The primitive-operation catalog. Bit-rotation, content-comparison, depth-projection, integer-handling, lookup, observable-arithmetic. PrimitiveOp discriminants."
                }
                userComp = component "user" {
                    description "The application-author-facing type-construction surface. Morphism, state, and type-witness scaffolds the shape proc-macros emit code against."
                }
                productShapeMacro = component "product_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl and mint_product_witness helper for the UOR product type A × B. Lives in uor-foundation's internal proc-macro sub-crate; reached through prism's vocabulary re-exports."
                }
                coproductShapeMacro = component "coproduct_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl and mint_coproduct_witness helper for the UOR sum type A + B. Lives in uor-foundation's internal proc-macro sub-crate."
                }
                cartesianProductShapeMacro = component "cartesian_product_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl, CartesianProductShape marker impl, and mint_cartesian_witness helper for the UOR Cartesian-partition product A ⊠ B. Lives in uor-foundation's internal proc-macro sub-crate."
                }
                shapeArgsParser = component "ShapeArgs parser" {
                    description "Compile-time input parser for the shape macros. Validates the input form and extracts identifiers."
                }

                mintPrimitivesComp -> enforcementComp "Invokes crate-internal constructors of"
                bridgeComp -> kernelComp "Builds on substitution-axis traits from"
                bridgeComp -> primitivesComp "References PrimitiveOp discriminants from"
                enforcementComp -> bridgeComp "References wire-format type definitions from"
                userComp -> bridgeComp "Builds on author-implemented trait surface from"
                productShapeMacro -> shapeArgsParser "Invokes for input parsing"
                coproductShapeMacro -> shapeArgsParser "Invokes for input parsing"
                cartesianProductShapeMacro -> shapeArgsParser "Invokes for input parsing"
            }

            prism = container "prism" {
                description "Prism runtime. The pipeline runtime; the three Prism-mechanism sealed types (Validated, Grounded, Certified); the operation-declaration vocabulary; the standard library of pre-declared types. Closed under uor-foundation's vocabulary (every type prism exposes is derived from uor-foundation's type-declaration vocabulary; every operation declaration composes uor-foundation::PrimitiveOp discriminants). Re-exports uor-foundation's type-declaration vocabulary so application authors import only prism."
                technology "Rust crate; #![no_std] by default"

                pipelineComp = component "pipeline" {
                    description "The principal data path implementation. Provides pipeline::run, the singular function from Validated<CompileUnit, Phase> to Grounded<T> plus Trace. The Datum admission stage calls uor-foundation's mint primitives."
                }
                sealRegimeComp = component "seal regime" {
                    description "The pub(crate) constructors for the three Prism-mechanism sealed types: Validated, Grounded, Certified. Reachable from outside prism only via pipeline::run return values or the replay machinery."
                }
                replayComp = component "replay" {
                    description "Houses certify_from_trace. Takes Trace and Hasher; performs structural validation; passes ContentFingerprint through unchanged; returns Certified<GroundingCertificate> or ReplayError. Constructs Certified through the seal regime; calls no Hasher and no decider. Exposed publicly so prism-verify can re-export it."
                }
                operationDeclarationComp = component "operation declaration" {
                    description "The vocabulary application authors use to declaratively express operations. prism ships the vocabulary, not operations themselves. Operation declarations compose uor-foundation::PrimitiveOp discriminants (closure under uor-foundation, ADR-013)."
                }
                standardTypeLibraryComp = component "standard type library" {
                    description "Pre-declared types built from uor-foundation's type-declaration vocabulary. Available to application authors as a starting point; expressible solely through the same vocabulary the author would use directly."
                }
                vocabularyReExportsComp = component "vocabulary re-exports" {
                    description "Re-exports of uor-foundation's type-declaration vocabulary (ConstrainedTypeShape, Grounding, HostTypes, HostBounds, Hasher, the shape proc-macros, the four UOR-domain sealed type definitions Datum/Triad/Derivation/FreeRank, the wire-format types) so application authors import only prism."
                }

                pipelineComp -> sealRegimeComp "Invokes crate-internal constructors of (for Validated, Grounded, Certified)"
                pipelineComp -> vocabularyReExportsComp "References ConstrainedTypeShape, Grounding through"
                replayComp -> sealRegimeComp "Constructs Certified through"
                replayComp -> vocabularyReExportsComp "References Trace, Certificate, Hasher through"
                operationDeclarationComp -> vocabularyReExportsComp "Composes PrimitiveOp discriminants from"
                standardTypeLibraryComp -> vocabularyReExportsComp "Built from"
            }

            prismVerify = container "prism-verify" {
                description "Replay surface. Thin façade re-exporting prism's certify_from_trace and uor-foundation's wire-format types. Gives application users a single import for verification without exposing the rest of prism."
                technology "Rust crate; #![no_std] by default"

                certifyFromTraceReExportComp = component "certify_from_trace re-export" {
                    description "Re-export of prism's certify_from_trace as the user-facing entry point. Implementation lives in prism's replay component; prism-verify is a façade."
                }
                reExportsComp = component "Re-exports" {
                    description "Re-exports of types the user code touches: from prism, the Prism-mechanism sealed type Certified plus associated error variants; from uor-foundation, the wire-format types (Trace, TraceEvent, Certificate, CertificateKind, GroundingCertificate, ContentAddress, ContentFingerprint, Hasher, BindingsTableError, ReplayError, PrimitiveOp), the HostBounds trait surface (whose associated constants carry every capacity bound — section 2, ADR-018), and the wire-format version constant TRACE_REPLAY_FORMAT_VERSION."
                }
            }

            prism -> uorFoundation "Declares bounds against; consumes type-declaration vocabulary, mint primitives, and wire-format type definitions from"
            prismVerify -> prism "Re-exports certify_from_trace and Certified from"
            prismVerify -> uorFoundation "Re-exports wire-format type definitions from"

            productShapeMacro -> bridgeComp "Emits absolute-path references into"
            coproductShapeMacro -> bridgeComp "Emits absolute-path references into"
            cartesianProductShapeMacro -> bridgeComp "Emits absolute-path references into"

            pipelineComp -> mintPrimitivesComp "Calls (for Datum, Triad, Derivation, FreeRank construction)"
            pipelineComp -> kernelComp "Uses substitution-axis traits and algebras from"
            pipelineComp -> primitivesComp "Invokes primitive operations from"
            vocabularyReExportsComp -> bridgeComp "Re-exports type-declaration vocabulary from"
            vocabularyReExportsComp -> enforcementComp "Re-exports UOR-domain sealed type definitions from"
            vocabularyReExportsComp -> mintPrimitivesComp "Re-exports mint primitives from"
            certifyFromTraceReExportComp -> replayComp "Re-export of"
            reExportsComp -> sealRegimeComp "Re-exports Certified from"
            reExportsComp -> bridgeComp "Re-exports wire-format types from"
        }

        applicationAuthor -> prismSystem "Imports prism; provides ConstrainedTypeShape declarations, Grounding impls, HostTypes / HostBounds / Hasher selections, and runtime input"
        prismSystem -> applicationAuthor "Returns sealed pipeline outputs (Validated, Grounded, Certified, Triad, Derivation, FreeRank, Datum), Trace values, and typed impossibility witnesses"

        applicationUser -> prismSystem "Provides Trace and matching Hasher selection identifier"
        prismSystem -> applicationUser "Returns Certified<GroundingCertificate> on successful replay, or typed ReplayError"

        applicationAuthor -> rustToolchain "Submits Rust source for compilation"
        rustToolchain -> applicationAuthor "Returns compiled WASM or native executable"

        applicationUser -> rustToolchain "Submits Rust verification source for compilation"
        rustToolchain -> applicationUser "Returns compiled verification executable"

        applicationAuthor -> prism "Imports; writes ConstrainedTypeShape declarations, Grounding impls, and substitution-axis selections against (prism re-exports uor-foundation's vocabulary)"
        applicationAuthor -> prism "Indirectly invokes pipeline::run from compiled executable; receives sealed outputs and Trace values from"
        applicationAuthor -> uorFoundation "Indirectly invokes mint primitives from compiled executable (via the author's Grounding impl, before pipeline entry)"
        prism -> applicationAuthor "Returns sealed outputs (Grounded<T>, Trace, Certified<GroundingCertificate>) at runtime; macro expansions reach author's crate through prism's vocabulary re-exports of uor-foundation's internal proc-macro sub-crate at compile time"
        prism -> uorFoundation "Calls mint primitives at the Datum/Triad/Derivation/FreeRank admission stages of pipeline::run"

        applicationUser -> prismVerify "Imports; submits Trace and Hasher to; receives Certified<GroundingCertificate> or ReplayError from"
        prismVerify -> applicationUser "Returns Certified<GroundingCertificate> or ReplayError at runtime"

        rustToolchain -> uorFoundation "Compiles; publishes surface to dependents"
        rustToolchain -> prism "Compiles against uor-foundation; checks bounds (foundation-side UORassembly enforcement)"

        applicationAuthor -> applicationUser "Distributes compiled executable through a channel of the author's choosing (Prism does not participate)"

        deploymentEnvironment "Prism deployment topology" {
            authorCompilation = deploymentNode "Application Author's Compilation Environment" {
                description "The author's hardware where the Rust toolchain compiles the author's crate against uor-foundation and prism."
                technology "Any platform supporting the Rust toolchain"

                rustToolchainInstance = infrastructureNode "Rust Toolchain Installation" {
                    description "cargo, rustc, linker, and supporting tools."
                }
                authorCrateSource = infrastructureNode "Author's Crate Source" {
                    description "Rust source files including ConstrainedTypeShape impls, Grounding impls, substitution-axis selections, domain logic."
                }
                uorFoundationDep = containerInstance uorFoundation
                prismDep = containerInstance prism
                outputExecutable = infrastructureNode "Output Executable" {
                    description "Compiled WASM or native executable; self-contained per constraint TC-01."
                    technology "WASM or native binary"
                }

                rustToolchainInstance -> authorCrateSource "Compiles"
                rustToolchainInstance -> uorFoundationDep "Compiles"
                rustToolchainInstance -> prismDep "Compiles against uor-foundation"
                rustToolchainInstance -> outputExecutable "Emits"
            }

            userExecution = deploymentNode "Application User's Execution Environment" {
                description "The user's hardware where the author's compiled executable runs. May be hosted OS, bare-metal embedded, WASM runtime, or any platform the author's executable targets."
                technology "Any Rust target platform"

                executableInstance = infrastructureNode "Author's Executable" {
                    description "The binary the user obtained from the distribution channel. Runs at zero cost on the user's hardware."
                }
                uorFoundationLinked = containerInstance uorFoundation
                prismLinked = containerInstance prism
                runtimeIO = infrastructureNode "Runtime Input/Output" {
                    description "Domain-specific input the user provides; sealed values, traces, certificates the executable produces."
                }

                executableInstance -> prismLinked "Linked statically against; invokes pipeline::run"
                executableInstance -> uorFoundationLinked "Linked statically against; pipeline calls mint primitives in"
                executableInstance -> runtimeIO "Reads / writes"
            }

            userVerification = deploymentNode "Application User's Verification Environment" {
                description "The user's hardware where verification runs. May coincide with the execution environment or be distinct in space or time."
                technology "Any Rust target platform"

                verificationExecutable = infrastructureNode "Verification Executable" {
                    description "Binary that imports prism-verify; invoked by the user against received traces."
                }
                prismVerifyLinked = containerInstance prismVerify
                prismLinkedInVerify = containerInstance prism
                uorFoundationVerifyLinked = containerInstance uorFoundation
                hasherInstance = infrastructureNode "Hasher Instance" {
                    description "The matching Hasher implementation. Identifier MUST match the trace's hasher_identifier."
                }
                traceInput = infrastructureNode "Trace Input" {
                    description "The Trace value being verified, deserialized from the wire format."
                }

                verificationExecutable -> prismVerifyLinked "Imports; invokes certify_from_trace re-export"
                verificationExecutable -> prismLinkedInVerify "Linked statically against (prism-verify re-exports certify_from_trace from)"
                verificationExecutable -> uorFoundationVerifyLinked "Linked statically against (prism-verify re-exports wire-format types from)"
                verificationExecutable -> hasherInstance "Provides to verifier for identifier match"
                verificationExecutable -> traceInput "Verifies"
            }

            authorCompilation -> userExecution "Distributes executable (channel external to Prism)"
            userExecution -> userVerification "Optionally produces traces verified locally"
        }
    }

    views {
        systemContext prismSystem "c4-l1-system-context" {
            include *
            # Hub-and-spoke (1 system + 3 actors): left-to-right reads
            # cleanly with the system in the middle.
            autoLayout lr 200 100
            description "Level 1: Prism in its system context. Three external actors: the application author, the application user, and the Rust toolchain."
        }

        container prismSystem "c4-l2-prism-containers" {
            include *
            # Three containers stacked top-to-bottom; tighter node sep
            # than the default 600 keeps the diagram from spreading.
            autoLayout tb 250 150
            description "Level 2: Prism's three containers — uor-foundation, prism, prism-verify — and their relationships to the external actors and to each other."
        }

        component uorFoundation "c4-l3-foundation-components" {
            include *
            # Densest component view (10 components + boundaries).
            # Top-bottom with tight rank/node separation fits within
            # the wiki page width without horizontal scrolling.
            autoLayout tb 200 120
            description "Level 3: uor-foundation components — enforcement (4 UOR-domain sealed types), mint primitives (cross-crate construction surface), bridge (author traits + wire-format type definitions), kernel, primitives, user, and the three shape proc-macros + ShapeArgs parser (internal proc-macro sub-crate)."
        }

        component prism "c4-l3-sdk-components" {
            include *
            autoLayout tb 200 150
            description "Level 3: prism components — pipeline runtime, seal regime (3 Prism-mechanism sealed types), replay (certify_from_trace), operation declaration vocabulary, standard type library, vocabulary re-exports from uor-foundation."
        }

        component prismVerify "c4-l3-verify-components" {
            include *
            # Sparse view (2 components); left-right fits the page.
            autoLayout lr 200 100
            description "Level 3: prism-verify components — re-export of prism's certify_from_trace and re-exports of prism's Certified plus uor-foundation's wire-format types. A thin façade."
        }

        dynamic prismSystem "c4-dynamic-principal-data-path" {
            description "Scenario 1: Principal Data Path Execution. The application author's compiled executable processes input through prism's pipeline::run; pipeline calls uor-foundation's mint primitives at the UOR-domain admission stages."
            applicationAuthor -> uorFoundation "1. Invokes Grounding impl on host bytes; receives Datum via uor-foundation's mint_datum primitive (or impossibility witness)"
            applicationAuthor -> prism "2. Invokes CompileUnitBuilder (prism vocabulary); receives Validated<CompileUnit, Phase>"
            applicationAuthor -> prism "3. Invokes pipeline::run with Validated and (HostTypes, HostBounds, Hasher)"
            prism -> uorFoundation "4. Pipeline calls uor-foundation's mint primitives at the Datum/Triad/Derivation/FreeRank admission stages"
            prism -> applicationAuthor "5. Returns (Grounded<T>, Trace); Hasher invoked exactly once at certificate emission"
            # Sequence flow reads top-to-bottom; tighten node separation
            # so the per-step labels stay legible.
            autoLayout tb 220 150
        }

        dynamic prismSystem "c4-dynamic-trace-replay" {
            description "Scenario 2: Trace-Replay Verification. The application user invokes certify_from_trace through prism-verify; the implementation lives in prism's replay component."
            applicationUser -> prismVerify "1. Invokes certify_from_trace(trace, hasher_instance) (re-exported entry point)"
            prismVerify -> prism "2. Delegates to prism's replay implementation; reads wire-format definitions (Trace, TraceEvent, Certificate, Hasher) from uor-foundation"
            prism -> prismVerify "3. Returns Certified<GroundingCertificate> or ReplayError (no Hasher invoked, no decider invoked)"
            prismVerify -> applicationUser "4. Returns Certified<GroundingCertificate> or ReplayError"
            autoLayout tb 220 150
        }

        dynamic prismSystem "c4-dynamic-uorassembly-enforcement" {
            description "Scenario 3: Compile-Time UORassembly Enforcement. The Rust toolchain compiles the application author's source against prism; bilateral checks span uor-foundation/prism and prism/author."
            applicationAuthor -> rustToolchain "1. Invokes cargo build on author's crate"
            rustToolchain -> uorFoundation "2. Compiles uor-foundation; publishes its surface"
            rustToolchain -> prism "3. Compiles prism against uor-foundation; checks each bound (foundation-side enforcement)"
            rustToolchain -> applicationAuthor "4. Halts with type error if uor-foundation does not satisfy prism's bounds"
            prism -> applicationAuthor "5. Macro expansions reach the author's crate through prism's vocabulary re-exports of uor-foundation's internal proc-macro sub-crate; emissions still use absolute paths into uor-foundation"
            rustToolchain -> applicationAuthor "6. Checks author's impls and selections against prism's exposed surface (author-side enforcement)"
            rustToolchain -> applicationAuthor "7. Emits compiled executable on success (containing prism's pipeline runtime as compiled code; no UORassembly enforcement code), or halts with type error pointing at violated UORassembly clause"
            autoLayout tb 220 150
        }

        dynamic * "c4-dynamic-distribute-and-run" {
            description "Scenario 4: Distribute and Run. The executable transits a distribution channel from author to user; the user runs it locally."
            applicationAuthor -> applicationUser "Publishes executable to distribution channel of author's choosing (Prism does not participate)"
            applicationUser -> prismSystem "Runs executable on local hardware; executable performs Scenario 1 internally"
            prismSystem -> applicationUser "Application's domain logic surfaces produced (Grounded<T>, Trace) per its own UI"
            autoLayout tb 220 150
        }

        deployment * "Prism deployment topology" "c4-deployment-application" {
            include authorCompilation
            include userExecution
            # Nested deployment-node hierarchy reads top-to-bottom.
            autoLayout tb 220 150
            description "Deployment view: how the application reaches the user. The author's compilation environment produces an executable that transits a distribution channel to the user's execution environment."
        }

        deployment * "Prism deployment topology" "c4-deployment-verifier" {
            include userExecution
            include userVerification
            autoLayout tb 220 150
            description "Deployment view: how verification runs. The user's verification environment receives a trace from the user's execution environment (or any other source) and runs certify_from_trace locally."
        }

        styles {
            element "Person" {
                shape person
                background #08427b
                color #ffffff
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            element "External" {
                background #999999
                color #ffffff
            }
            element "Deployment Node" {
                # Subtle off-white fill + dark stroke. Pure-white fill
                # with the Structurizr-default faint stroke disappears
                # against the wiki page background; this style keeps
                # the deployment-node boundary visible while leaving
                # the interior light enough that contained
                # infrastructure nodes and container instances stay
                # the visual focus.
                background #fafafa
                color #000000
                stroke #1f2933
                strokeWidth 4
            }
            element "Infrastructure Node" {
                background #dddddd
                color #000000
                stroke #1f2933
                strokeWidth 2
            }
            # In deployment views, every Container Instance otherwise
            # renders its parent Container's full description — a
            # paragraph appropriate to L2 but visually overwhelming
            # in a topology diagram. Hide description and metadata on
            # container instances; L2 container view still shows both
            # because that view targets the bare Container element,
            # not the deployment-time instance.
            element "Container Instance" {
                description false
                metadata false
            }
        }
    }
}
