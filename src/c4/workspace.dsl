workspace "Prism" "Architecture specification of the Prism system" {

    model {
        applicationAuthor = person "Application Author" {
            description "Authors a Rust crate that imports uor-foundation-sdk; distributes the resulting executable."
        }

        applicationUser = person "Application User" {
            description "Runs the application author's executable on local hardware; verifies received outputs locally."
        }

        rustToolchain = softwareSystem "Rust Toolchain" {
            description "The cargo and rustc ecosystem. Compiles Rust source to WASM or native executables. Prism delegates compilation to the Rust toolchain."
            tags "External"
        }

        prism = softwareSystem "Prism" {
            description "System for authoring Rust applications whose executables run at zero cost on user hardware and produce sealed outputs the user can verify locally. Realized by uor-foundation, uor-foundation-sdk, and uor-foundation-verify."

            uorFoundation = container "uor-foundation" {
                description "Defines the principal data path, the sealed certified types, the substitution-axis traits, and the application-author-implemented traits. Provides pipeline::run."
                technology "Rust crate; #![no_std] by default"

                pipelineComp = component "pipeline" {
                    description "The principal data path implementation. Provides pipeline::run, the singular function from Validated<CompileUnit, Phase> to Grounded<T> plus Trace."
                }
                enforcementComp = component "enforcement" {
                    description "The sealed type construction surface. Crate-internal constructors for Validated, Grounded, Certified, Triad, Derivation, FreeRank, Datum. Sub-modules: replay, resolver, calibrations, transcendentals, combinators."
                }
                bridgeComp = component "bridge" {
                    description "The author-implemented trait surface. Hosts ConstrainedTypeShape, Grounding, observable surface, certificate types, trace types, resolver façades."
                }
                kernelComp = component "kernel" {
                    description "The substitution-axis machinery. HostTypes, HostBounds traits; address/carry/convergence/operad algebras."
                }
                primitivesComp = component "primitives" {
                    description "The primitive-operation catalog. Bit-rotation, content-comparison, depth-projection, integer-handling, lookup, observable-arithmetic. PrimitiveOp discriminants."
                }
                userComp = component "user" {
                    description "The application-author-facing type-construction surface. Morphism, state, and type-witness scaffolds the SDK macros emit code against."
                }

                pipelineComp -> enforcementComp "Invokes crate-internal constructors of"
                pipelineComp -> bridgeComp "References ConstrainedTypeShape, Grounding from"
                pipelineComp -> kernelComp "Uses substitution-axis traits and algebras from"
                pipelineComp -> primitivesComp "Invokes primitive operations from"
                bridgeComp -> kernelComp "Builds on substitution-axis traits from"
                bridgeComp -> primitivesComp "References PrimitiveOp discriminants from"
                enforcementComp -> bridgeComp "References certificate and trace types from"
                userComp -> bridgeComp "Builds on author-implemented trait surface from"
            }

            uorFoundationSdk = container "uor-foundation-sdk" {
                description "Enforces the UORassembly contract bilaterally at compile time. Exposes the modeling surface the application author imports. Contains no runtime code."
                technology "Rust crate with proc-macros"

                productShapeMacro = component "product_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl and mint_product_witness helper for the UOR product type A × B."
                }
                coproductShapeMacro = component "coproduct_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl and mint_coproduct_witness helper for the UOR sum type A + B."
                }
                cartesianProductShapeMacro = component "cartesian_product_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape impl, CartesianProductShape marker impl, and mint_cartesian_witness helper for the UOR Cartesian-partition product A ⊠ B."
                }
                shapeArgsParser = component "ShapeArgs parser" {
                    description "Compile-time input parser for the shape macros. Validates the input form and extracts identifiers."
                }

                productShapeMacro -> shapeArgsParser "Invokes for input parsing"
                coproductShapeMacro -> shapeArgsParser "Invokes for input parsing"
                cartesianProductShapeMacro -> shapeArgsParser "Invokes for input parsing"
            }

            uorFoundationVerify = container "uor-foundation-verify" {
                description "Validates traces. Re-derives Certified<GroundingCertificate> from a Trace and the matching Hasher, without invoking the author's deciders or any hash function."
                technology "Rust crate"

                certifyFromTraceComp = component "certify_from_trace" {
                    description "The verification entry point. Takes Trace and Hasher; performs structural validation; passes ContentFingerprint through unchanged; returns Certified<GroundingCertificate> or ReplayError."
                }
                reExportsComp = component "Re-exports" {
                    description "Re-exports of foundation types: Trace, TraceEvent, Certificate, CertificateKind, Certified, ContentAddress, ContentFingerprint, Hasher, ReplayError, BindingsTableError, GroundingCertificate, FINGERPRINT_MIN_BYTES, FINGERPRINT_MAX_BYTES, TRACE_MAX_EVENTS, TRACE_REPLAY_FORMAT_VERSION, PrimitiveOp."
                }
            }

            uorFoundationSdk -> uorFoundation "Declares bounds against; re-exports type definitions from"
            uorFoundationVerify -> uorFoundation "Depends on sealed type definitions and replay primitives from"

            productShapeMacro -> bridgeComp "Emits absolute-path references into"
            coproductShapeMacro -> bridgeComp "Emits absolute-path references into"
            cartesianProductShapeMacro -> bridgeComp "Emits absolute-path references into"

            certifyFromTraceComp -> enforcementComp "Invokes replay primitives from"
            reExportsComp -> bridgeComp "Re-exports types from"
            reExportsComp -> enforcementComp "Re-exports types from"
        }

        applicationAuthor -> prism "Imports uor-foundation-sdk; provides ConstrainedTypeShape declarations, Grounding impls, HostTypes / HostBounds / Hasher selections, and runtime input"
        prism -> applicationAuthor "Returns sealed pipeline outputs (Validated, Grounded, Certified, Triad, Derivation, FreeRank, Datum), Trace values, and typed impossibility witnesses"

        applicationUser -> prism "Provides Trace and matching Hasher selection identifier"
        prism -> applicationUser "Returns Certified<GroundingCertificate> on successful replay, or typed ReplayError"

        applicationAuthor -> rustToolchain "Submits Rust source for compilation"
        rustToolchain -> applicationAuthor "Returns compiled WASM or native executable"

        applicationUser -> rustToolchain "Submits Rust verification source for compilation"
        rustToolchain -> applicationUser "Returns compiled verification executable"

        applicationAuthor -> uorFoundationSdk "Imports; writes ConstrainedTypeShape declarations, Grounding impls, and substitution-axis selections against"
        applicationAuthor -> uorFoundation "Indirectly invokes pipeline::run from compiled executable; receives sealed outputs and Trace values from"
        uorFoundation -> applicationAuthor "Returns sealed outputs (Grounded<T>, Trace, Certified<GroundingCertificate>) at runtime"
        uorFoundationSdk -> applicationAuthor "Macro expansions emit Rust source into the author's crate at compile time"

        applicationUser -> uorFoundationVerify "Imports; submits Trace and Hasher to; receives Certified<GroundingCertificate> or ReplayError from"
        uorFoundationVerify -> applicationUser "Returns Certified<GroundingCertificate> or ReplayError at runtime"
        uorFoundation -> uorFoundationVerify "Provides replay primitives that uorFoundationVerify wraps"

        rustToolchain -> uorFoundation "Compiles; publishes surface to dependents"
        rustToolchain -> uorFoundationSdk "Compiles against uor-foundation; checks bounds (foundation-side UORassembly enforcement)"

        applicationAuthor -> applicationUser "Distributes compiled executable through a channel of the author's choosing (Prism does not participate)"

        deploymentEnvironment "Prism deployment topology" {
            authorCompilation = deploymentNode "Application Author's Compilation Environment" {
                description "The author's hardware where the Rust toolchain compiles the author's crate against uor-foundation and uor-foundation-sdk."
                technology "Any platform supporting the Rust toolchain"

                rustToolchainInstance = infrastructureNode "Rust Toolchain Installation" {
                    description "cargo, rustc, linker, and supporting tools."
                }
                authorCrateSource = infrastructureNode "Author's Crate Source" {
                    description "Rust source files including ConstrainedTypeShape impls, Grounding impls, substitution-axis selections, domain logic."
                }
                uorFoundationDep = containerInstance uorFoundation
                uorFoundationSdkDep = containerInstance uorFoundationSdk
                outputExecutable = infrastructureNode "Output Executable" {
                    description "Compiled WASM or native executable; self-contained per constraint TC-01."
                    technology "WASM or native binary"
                }

                rustToolchainInstance -> authorCrateSource "Compiles"
                rustToolchainInstance -> uorFoundationDep "Compiles"
                rustToolchainInstance -> uorFoundationSdkDep "Compiles against uor-foundation"
                rustToolchainInstance -> outputExecutable "Emits"
            }

            userExecution = deploymentNode "Application User's Execution Environment" {
                description "The user's hardware where the author's compiled executable runs. May be hosted OS, bare-metal embedded, WASM runtime, or any platform the author's executable targets."
                technology "Any Rust target platform"

                executableInstance = infrastructureNode "Author's Executable" {
                    description "The binary the user obtained from the distribution channel. Runs at zero cost on the user's hardware."
                }
                uorFoundationLinked = containerInstance uorFoundation
                runtimeIO = infrastructureNode "Runtime Input/Output" {
                    description "Domain-specific input the user provides; sealed values, traces, certificates the executable produces."
                }

                executableInstance -> uorFoundationLinked "Linked statically against; invokes pipeline::run"
                executableInstance -> runtimeIO "Reads / writes"
            }

            userVerification = deploymentNode "Application User's Verification Environment" {
                description "The user's hardware where verification runs. May coincide with the execution environment or be distinct in space or time."
                technology "Any Rust target platform"

                verificationExecutable = infrastructureNode "Verification Executable" {
                    description "Binary that imports uor-foundation-verify; invoked by the user against received traces."
                }
                uorFoundationVerifyLinked = containerInstance uorFoundationVerify
                hasherInstance = infrastructureNode "Hasher Instance" {
                    description "The matching Hasher implementation. Identifier MUST match the trace's hasher_identifier."
                }
                traceInput = infrastructureNode "Trace Input" {
                    description "The Trace value being verified, deserialized from the wire format."
                }

                verificationExecutable -> uorFoundationVerifyLinked "Linked statically against; invokes certify_from_trace"
                verificationExecutable -> hasherInstance "Provides to verifier for identifier match"
                verificationExecutable -> traceInput "Verifies"
            }

            authorCompilation -> userExecution "Distributes executable (channel external to Prism)"
            userExecution -> userVerification "Optionally produces traces verified locally"
        }
    }

    views {
        systemContext prism "c4-l1-system-context" {
            include *
            autoLayout
            description "Level 1: Prism in its system context. Three external actors: the application author, the application user, and the Rust toolchain."
        }

        container prism "c4-l2-prism-containers" {
            include *
            autoLayout
            description "Level 2: Prism's three containers — uor-foundation, uor-foundation-sdk, uor-foundation-verify — and their relationships to the external actors and to each other."
        }

        component uorFoundation "c4-l3-foundation-components" {
            include *
            autoLayout
            description "Level 3: uor-foundation components — pipeline, enforcement, bridge, kernel, primitives, user — and their internal relationships."
        }

        component uorFoundationSdk "c4-l3-sdk-components" {
            include *
            autoLayout
            description "Level 3: uor-foundation-sdk components — three shape macros and the ShapeArgs parser they share."
        }

        component uorFoundationVerify "c4-l3-verify-components" {
            include *
            autoLayout
            description "Level 3: uor-foundation-verify components — certify_from_trace and the foundation type re-exports."
        }

        dynamic prism "c4-dynamic-principal-data-path" {
            description "Scenario 1: Principal Data Path Execution. The application author's compiled executable processes input through pipeline::run."
            applicationAuthor -> uorFoundation "1. Invokes Grounding impl on host bytes; receives Datum or impossibility witness"
            applicationAuthor -> uorFoundation "2. Invokes CompileUnitBuilder; receives Validated<CompileUnit, Phase>"
            applicationAuthor -> uorFoundation "3. Invokes pipeline::run with Validated and (HostTypes, HostBounds, Hasher)"
            uorFoundation -> applicationAuthor "4. Returns (Grounded<T>, Trace); Hasher invoked exactly once at certificate emission"
            autoLayout
        }

        dynamic prism "c4-dynamic-trace-replay" {
            description "Scenario 2: Trace-Replay Verification. The application user invokes certify_from_trace against a Trace they received."
            applicationUser -> uorFoundationVerify "1. Invokes certify_from_trace(trace, hasher_instance)"
            uorFoundationVerify -> uorFoundation "2. Validates format_version and hasher_identifier; walks TraceEvent sequence"
            uorFoundation -> uorFoundationVerify "3. Returns walk result (no Hasher invoked, no decider invoked)"
            uorFoundationVerify -> applicationUser "4. Returns Certified<GroundingCertificate> or ReplayError"
            autoLayout
        }

        dynamic prism "c4-dynamic-uorassembly-enforcement" {
            description "Scenario 3: Compile-Time UORassembly Enforcement. The Rust toolchain compiles the application author's source against the SDK."
            applicationAuthor -> rustToolchain "1. Invokes cargo build on author's crate"
            rustToolchain -> uorFoundation "2. Compiles uor-foundation; publishes its surface"
            rustToolchain -> uorFoundationSdk "3. Compiles SDK against uor-foundation; checks each bound (foundation-side enforcement)"
            rustToolchain -> applicationAuthor "4. Halts with type error if foundation does not satisfy SDK bounds"
            uorFoundationSdk -> applicationAuthor "5. Macro expansions emit absolute-path references into uor-foundation"
            rustToolchain -> applicationAuthor "6. Checks author's impls and selections against SDK bounds (author-side enforcement)"
            rustToolchain -> applicationAuthor "7. Emits compiled executable on success, or halts with type error pointing at violated UORassembly clause"
            autoLayout
        }

        dynamic * "c4-dynamic-distribute-and-run" {
            description "Scenario 4: Distribute and Run. The executable transits a distribution channel from author to user; the user runs it locally."
            applicationAuthor -> applicationUser "Publishes executable to distribution channel of author's choosing (Prism does not participate)"
            applicationUser -> prism "Runs executable on local hardware; executable performs Scenario 1 internally"
            prism -> applicationUser "Application's domain logic surfaces produced (Grounded<T>, Trace) per its own UI"
            autoLayout
        }

        deployment * "Prism deployment topology" "c4-deployment-application" {
            include authorCompilation
            include userExecution
            autoLayout
            description "Deployment view: how the application reaches the user. The author's compilation environment produces an executable that transits a distribution channel to the user's execution environment."
        }

        deployment * "Prism deployment topology" "c4-deployment-verifier" {
            include userExecution
            include userVerification
            autoLayout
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
                background #ffffff
                color #000000
            }
            element "Infrastructure Node" {
                background #dddddd
                color #000000
            }
        }
    }
}
