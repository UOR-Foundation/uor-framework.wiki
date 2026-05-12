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
                    description "The author-implemented trait surface and the wire-format data definitions. Hosts ConstrainedTypeShape, Grounding, the closed Observable taxonomy (seven internally-derived categories plus observable:AxisProjectionObservable per ADR-038), the closed BoundShape catalogue of 7 individuals (EqualBound, LessEqBound for integer-valued observables, GreaterEqBound, RangeContainBound, ResidueClassBound, AffineEqualBound, LexicographicLessEqBound for byte-sequence-valued observables per ADR-040), certificate type definitions (Certificate, CertificateKind, GroundingCertificate, cert:InhabitanceCertificate, cert:InhabitanceImpossibilityCertificate per ADR-039, ContentAddress, ContentFingerprint, Hasher), proof type definitions (proof:InhabitanceImpossibilityWitness per ADR-039), trace type definitions (Trace, TraceEvent, trace:InhabitanceSearchTrace per ADR-039), resolver façades — including the homology-bridge Handle/Record/Resolved triplets and the eight ψ-chain resolver traits per ADR-036 (NerveResolver<H>, ChainComplexResolver<H>, HomologyGroupResolver<H>, CochainComplexResolver<H>, CohomologyGroupResolver<H>, PostnikovResolver<H>, HomotopyGroupResolver<H>, KInvariantResolver<H>) plus the ResolverTuple trait, the Has<Category>Resolver<H> marker traits, the ResolverCategory enum, and the Null* resolver-absent baselines."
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
                outputShapeMacro = component "output_shape!" {
                    description "Procedural macro emitting ConstrainedTypeShape, __sdk_seal::Sealed, GroundedShape, and IntoBindingValue impls for application-declared custom Output shapes used as PrismModel::Output (ADR-027). Lives in uor-foundation's internal proc-macro sub-crate."
                }
                shapeArgsParser = component "ShapeArgs parser" {
                    description "Compile-time input parser for the shape macros. Validates the input form and extracts identifiers."
                }

                mintPrimitivesComp -> enforcementComp "invokes"
                bridgeComp -> kernelComp "uses"
                bridgeComp -> primitivesComp "references"
                enforcementComp -> bridgeComp "references"
                userComp -> bridgeComp "builds on"
                productShapeMacro -> shapeArgsParser "parses via"
                coproductShapeMacro -> shapeArgsParser "parses via"
                cartesianProductShapeMacro -> shapeArgsParser "parses via"
                outputShapeMacro -> shapeArgsParser "parses via"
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
                    description "The vocabulary application authors use to declaratively express operations. prism ships the vocabulary, not operations themselves. Operation declarations compose uor-foundation::PrimitiveOp discriminants (ADR-013) under the seven prism-layer operators (compose, parallel_compose, fold_n, tree_fold, first_admit, partition_product, partition_coproduct; ADR-026). Surfaced through the SDK proc-macros prism_model! (route declarations), verb! (named compositions), use_verbs! (cross-implementation imports) — ADR-022, ADR-024."
                }
                standardTypeLibraryComp = component "standard type library" {
                    description "Pre-declared types built from uor-foundation's type-declaration vocabulary. Available to application authors as a starting point; expressible solely through the same vocabulary the author would use directly."
                }
                vocabularyReExportsComp = component "vocabulary re-exports" {
                    description "Re-exports of uor-foundation's type-declaration vocabulary (ConstrainedTypeShape with CYCLE_SIZE per ADR-032; Grounding; HostTypes; HostBounds with 22 ADR-037-migrated data-shape associated constants plus the four ADR-018 baseline constants; AxisExtension and AxisTuple per ADR-030 plus the axis! macro; ResolverTuple, the eight ψ-chain resolver traits, the Has<Category>Resolver<H> marker traits, ResolverCategory, MAX_RESOLVER_TUPLE_ARITY per ADR-036/037 with structural lower bound card(ResolverCategory), plus the resolver! macro per ADR-036; the closed Observable taxonomy including observable:AxisProjectionObservable per ADR-038; the inhabitance verdict envelope types cert:InhabitanceCertificate / cert:InhabitanceImpossibilityCertificate / proof:InhabitanceImpossibilityWitness per ADR-039; the shape proc-macros; the four UOR-domain sealed type definitions Datum/Triad/Derivation/FreeRank; the wire-format types) plus the standard-library Layer-3 sub-crates' built-in axes (HashAxis from prism-crypto per ADR-031, etc.) so application authors import only prism."
                }

                pipelineComp -> sealRegimeComp "constructs via"
                pipelineComp -> vocabularyReExportsComp "references"
                replayComp -> sealRegimeComp "constructs via"
                replayComp -> vocabularyReExportsComp "references"
                operationDeclarationComp -> vocabularyReExportsComp "composes from"
                standardTypeLibraryComp -> vocabularyReExportsComp "built from"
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

            prism -> uorFoundation "depends on"
            prismVerify -> prism "re-exports"
            prismVerify -> uorFoundation "re-exports"

            productShapeMacro -> bridgeComp "emits paths into"
            coproductShapeMacro -> bridgeComp "emits paths into"
            cartesianProductShapeMacro -> bridgeComp "emits paths into"
            outputShapeMacro -> bridgeComp "emits paths into"

            pipelineComp -> mintPrimitivesComp "calls"
            pipelineComp -> kernelComp "uses"
            pipelineComp -> primitivesComp "invokes"
            vocabularyReExportsComp -> bridgeComp "re-exports"
            vocabularyReExportsComp -> enforcementComp "re-exports"
            vocabularyReExportsComp -> mintPrimitivesComp "re-exports"
            certifyFromTraceReExportComp -> replayComp "re-export of"
            reExportsComp -> sealRegimeComp "re-exports"
            reExportsComp -> bridgeComp "re-exports"
        }

        applicationAuthor -> prismSystem "imports + provides"
        prismSystem -> applicationAuthor "returns sealed outputs"

        applicationUser -> prismSystem "submits Trace"
        prismSystem -> applicationUser "returns Certified"

        applicationAuthor -> rustToolchain "submits source"
        rustToolchain -> applicationAuthor "returns executable"

        applicationUser -> rustToolchain "submits source"
        rustToolchain -> applicationUser "returns executable"

        applicationAuthor -> prism "imports"
        applicationAuthor -> prism "invokes"
        applicationAuthor -> uorFoundation "invokes"
        prism -> applicationAuthor "returns sealed"
        prism -> uorFoundation "mint primitives"

        applicationUser -> prismVerify "submits Trace"
        prismVerify -> applicationUser "returns Certified"

        rustToolchain -> uorFoundation "compiles"
        rustToolchain -> prism "compiles + checks"

        applicationAuthor -> applicationUser "distributes"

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

                rustToolchainInstance -> authorCrateSource "compiles"
                rustToolchainInstance -> uorFoundationDep "compiles"
                rustToolchainInstance -> prismDep "compiles"
                rustToolchainInstance -> outputExecutable "emits"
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

                executableInstance -> prismLinked "linked"
                executableInstance -> uorFoundationLinked "linked"
                executableInstance -> runtimeIO "reads"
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

                verificationExecutable -> prismVerifyLinked "imports + invokes"
                verificationExecutable -> prismLinkedInVerify "linked"
                verificationExecutable -> uorFoundationVerifyLinked "linked"
                verificationExecutable -> hasherInstance "uses"
                verificationExecutable -> traceInput "verifies"
            }

            authorCompilation -> userExecution "distributes executable"
            userExecution -> userVerification "produces traces"
        }
    }

    views {
        systemContext prismSystem "c4-l1-system-context" {
            include *
            # Hub-and-spoke (1 system + 3 actors): left-to-right reads
            # cleanly with the system in the middle.
            autoLayout
            description "Level 1: Prism in its system context. Three external actors: the application author, the application user, and the Rust toolchain."
        }

        container prismSystem "c4-l2-prism-containers" {
            include *
            # Three containers stacked top-to-bottom; tighter node sep
            # than the default 600 keeps the diagram from spreading.
            autoLayout
            description "Level 2: Prism's three containers — uor-foundation, prism, prism-verify — and their relationships to the external actors and to each other."
        }

        component uorFoundation "c4-l3-foundation-components" {
            include *
            # Densest component view (10 components + boundaries).
            # Top-bottom with tight rank/node separation fits within
            # the wiki page width without horizontal scrolling.
            autoLayout
            description "Level 3: uor-foundation components — enforcement (4 UOR-domain sealed types), mint primitives (cross-crate construction surface), bridge (author traits + wire-format type definitions), kernel, primitives, user, and the three shape proc-macros + ShapeArgs parser (internal proc-macro sub-crate)."
        }

        component prism "c4-l3-sdk-components" {
            include *
            autoLayout
            description "Level 3: prism components — pipeline runtime, seal regime (3 Prism-mechanism sealed types), replay (certify_from_trace), operation declaration vocabulary, standard type library, vocabulary re-exports from uor-foundation."
        }

        component prismVerify "c4-l3-verify-components" {
            include *
            # Sparse view (2 components); left-right fits the page.
            autoLayout
            description "Level 3: prism-verify components — re-export of prism's certify_from_trace and re-exports of prism's Certified plus uor-foundation's wire-format types. A thin façade."
        }

        # Dynamic-view labels: Structurizr auto-numbers each step (renders
        # as "N: <label>"); the labels here drop a separate "N." prefix
        # to avoid the "1: 1. ..." double-numbering. Labels are kept short
        # so Structurizr's auto-sized label boxes contain them — the
        # surrounding chapter prose carries the detail.

        dynamic prismSystem "c4-dynamic-principal-data-path" {
            description "Scenario 1: Principal Data Path Execution. The application author's compiled executable processes input through prism's pipeline::run; pipeline calls uor-foundation's mint primitives at the UOR-domain admission stages."
            applicationAuthor -> uorFoundation "invokes Grounding"
            applicationAuthor -> prism "invokes builder"
            applicationAuthor -> prism "invokes pipeline::run"
            prism -> uorFoundation "mint primitives"
            prism -> applicationAuthor "returns Grounded + Trace"
            autoLayout
        }

        dynamic prismSystem "c4-dynamic-trace-replay" {
            description "Scenario 2: Trace-Replay Verification. The application user invokes certify_from_trace through prism-verify; the implementation lives in prism's replay component."
            applicationUser -> prismVerify "invokes certify_from_trace"
            prismVerify -> prism "delegates to replay"
            prism -> prismVerify "returns Certified"
            prismVerify -> applicationUser "returns Certified"
            autoLayout
        }

        dynamic prismSystem "c4-dynamic-uorassembly-enforcement" {
            description "Scenario 3: Compile-Time UORassembly Enforcement. The Rust toolchain compiles the application author's source against prism; bilateral checks span uor-foundation/prism and prism/author."
            applicationAuthor -> rustToolchain "invokes cargo build"
            rustToolchain -> uorFoundation "compiles uor-foundation"
            rustToolchain -> prism "compiles + checks bounds"
            rustToolchain -> applicationAuthor "halts on bound failure"
            prism -> applicationAuthor "macro expansions"
            rustToolchain -> applicationAuthor "checks author"
            rustToolchain -> applicationAuthor "emits executable"
            autoLayout
        }

        dynamic * "c4-dynamic-distribute-and-run" {
            description "Scenario 4: Distribute and Run. The executable transits a distribution channel from author to user; the user runs it locally."
            applicationAuthor -> applicationUser "publishes executable"
            applicationUser -> prismSystem "runs locally"
            prismSystem -> applicationUser "surfaces outputs"
            autoLayout
        }

        # One deployment view per environment. Structurizr's autoLayout
        # cannot position multiple top-level deployment nodes within a
        # single view (they anchor at the same coordinate and overlap),
        # so each environment gets its own view. The author→user→
        # verifier flow between environments is conveyed in chapter 7
        # prose (and visually in the dynamic-distribute-and-run view).

        deployment * "Prism deployment topology" "c4-deployment-author-compilation" {
            include authorCompilation
            autoLayout
            description "Deployment view: the application author's compilation environment. The Rust toolchain compiles the author's crate against uor-foundation and prism, emitting the application executable."
        }

        deployment * "Prism deployment topology" "c4-deployment-user-execution" {
            include userExecution
            autoLayout
            description "Deployment view: the application user's execution environment. The compiled executable runs on the user's hardware, with prism's runtime + uor-foundation linked statically; runtime input/output is domain-specific."
        }

        deployment * "Prism deployment topology" "c4-deployment-user-verification" {
            include userVerification
            autoLayout
            description "Deployment view: the application user's verification environment. A verification executable imports prism-verify and invokes certify_from_trace against a Trace and the matching Hasher; runs locally with no service."
        }

        styles {
            # Element font + box sizing. Structurizr's defaults render
            # 24-33px text in 450x300 boxes that are too small for the
            # content the wiki carries — title + technology + multi-line
            # description routinely overflow. Two compounding fixes:
            # (1) explicit width/height on each element class, larger
            # than Structurizr's defaults so descriptions actually fit;
            # (2) explicit fontSize so the title (Structurizr scales it
            # 1.4x of fontSize) does not blow past the box width.
            element "Element" {
                fontSize 22
                width 500
                height 350
            }
            element "Person" {
                shape person
                background #08427b
                color #ffffff
                fontSize 22
                width 350
                height 400
            }
            element "Software System" {
                background #1168bd
                color #ffffff
                fontSize 22
                width 500
                height 350
            }
            element "Container" {
                background #438dd5
                color #ffffff
                fontSize 22
                width 600
                height 400
            }
            element "Component" {
                background #85bbf0
                color #000000
                fontSize 20
                width 550
                height 350
            }
            element "External" {
                background #999999
                color #ffffff
            }
            relationship "Relationship" {
                # Structurizr's rect-sizing algorithm undersizes the
                # bounding box for relationship labels regardless of
                # font size — even single-word labels at 14px overflow
                # by 15-22%. In compact diagrams, that overflow runs
                # into adjacent boxes' content. The only reliable
                # mitigation in Structurizr's static-SVG-export mode
                # is to drop the labels entirely. The arrows still
                # convey direction; the chapter prose carries the
                # semantics of each relationship.
                fontSize 14
                color #1f2933
                thickness 2
                description false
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
