# Conceptual Model

OPM (ISO 19450) conceptual model of Prism. Each OPD is presented with its rendering and the canonical OPL declaration.

## SD

![SD](images/opm-SD.svg)

```opl
Application Author is environmental and physical.
Application User is environmental and physical.
Rust Toolchain is environmental and informatical.
Author Source is informatical.
Host Bytes is informatical.
Grounded Output is informatical.
Trace is informatical.
Certified Output is informatical.
Prism is informatical.
Application Author handles Prism.
Application User handles Prism.
Prism requires Rust Toolchain.
Prism requires Author Source.
Prism requires Host Bytes.
Prism yields Grounded Output.
Prism yields Trace.
Prism yields Certified Output.

```

## SD1 Prism Structure

![SD1 Prism Structure](images/opm-SD1-Prism-Structure.svg)

```opl
Prism is informatical.
Substrate is informatical.
Runtime is informatical.
Replay Surface is informatical.
Type Vocabulary is informatical.
Mint Primitive is informatical.
Wire Format Type is informatical.
Pipeline Runtime is informatical.
Sealed Type is informatical.
Trace is informatical.
Certificate is informatical.
Prism consists of Substrate, Runtime, and Replay Surface.
Substrate exhibits Type Vocabulary.
Substrate exhibits Mint Primitive.
Substrate exhibits Wire Format Type.
Runtime exhibits Pipeline Runtime.
Runtime exhibits Sealed Type.
Replay Surface exhibits Wire Format Type.
Replay Surface exhibits Sealed Type.
Pipeline Runtime requires Mint Primitive.
Pipeline Runtime yields Trace.
Pipeline Runtime yields Certificate.

```

## SD2 Principal Data Path

![SD2 Principal Data Path](images/opm-SD2-Principal-Data-Path.svg)

```opl
Application User is environmental and physical.
Host Bytes is informatical.
Datum is informatical.
Compile Unit is informatical.
Validated Compile Unit is informatical.
Grounded Output is informatical.
Trace is informatical.
Impossibility Witness is informatical.
Grounding is informatical.
Compile Unit Construction is informatical.
Validation is informatical.
Pipeline Run is informatical.
Application User handles Grounding.
Grounding requires Host Bytes.
Grounding yields Datum.
Grounding yields Impossibility Witness.
Grounding invokes Compile Unit Construction.
Compile Unit Construction requires Datum.
Compile Unit Construction yields Compile Unit.
Compile Unit Construction invokes Validation.
Validation requires Compile Unit.
Validation yields Validated Compile Unit.
Validation yields Impossibility Witness.
Validation invokes Pipeline Run.
Pipeline Run requires Validated Compile Unit.
Pipeline Run yields Grounded Output.
Pipeline Run yields Trace.

```

## SD3 Verification

![SD3 Verification](images/opm-SD3-Verification.svg)

```opl
Application User is environmental and physical.
Trace is informatical.
Hasher Identifier is informatical.
Hasher Selection is informatical.
Trace Event is informatical.
Content Address is informatical.
Content Fingerprint is informatical.
Certificate is informatical.
Certified Output is informatical.
Replay Error is informatical.
Trace Reception is informatical.
Structural Validation is informatical.
Certificate Reconstruction is informatical.
Sealing is informatical.
Trace exhibits Trace Event.
Trace exhibits Content Fingerprint.
Trace exhibits Hasher Identifier.
Certificate exhibits Content Address.
Application User handles Trace Reception.
Trace Reception requires Trace.
Trace Reception requires Hasher Identifier.
Trace Reception yields Hasher Selection.
Trace Reception invokes Structural Validation.
Structural Validation requires Trace.
Structural Validation invokes Certificate Reconstruction.
Structural Validation yields Replay Error.
Certificate Reconstruction requires Trace.
Certificate Reconstruction requires Hasher Selection.
Certificate Reconstruction yields Certificate.
Certificate Reconstruction invokes Sealing.
Sealing requires Certificate.
Sealing yields Certified Output.

```

## SD4 UORassembly Enforcement

![SD4 UORassembly Enforcement](images/opm-SD4-UORassembly-Enforcement.svg)

```opl
Application Author is environmental and physical.
Rust Toolchain is environmental and informatical.
Author Source is informatical.
Substrate is informatical.
Runtime is informatical.
UORassembly Contract is informatical.
Compiled Executable is informatical.
Compilation is informatical.
Bound Checking is informatical.
Application Author handles Compilation.
Compilation requires Rust Toolchain.
Compilation requires Author Source.
Compilation requires Substrate.
Compilation requires Runtime.
Compilation invokes Bound Checking.
Bound Checking requires UORassembly Contract.
Compilation yields Compiled Executable.

```

## SD5 Distribute And Run

![SD5 Distribute And Run](images/opm-SD5-Distribute-and-Run.svg)

```opl
Application Author is environmental and physical.
Application User is environmental and physical.
Distribution Channel is environmental and informatical.
Compiled Executable is informatical.
Trace is informatical.
Certified Output is informatical.
Publication is informatical.
Retrieval is informatical.
Execution is informatical.
Verification is informatical.
Application Author handles Publication.
Publication requires Compiled Executable.
Publication affects Distribution Channel.
Application User handles Retrieval.
Retrieval requires Distribution Channel.
Retrieval yields Compiled Executable.
Application User handles Execution.
Execution requires Compiled Executable.
Execution yields Trace.
Application User handles Verification.
Verification requires Trace.
Verification yields Certified Output.

```

