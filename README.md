# HaNix application registry

This repository is a thin Nix flake catalog. Each application lives in its
own versioned repository and exports its package, native NixOS module and
`hanixApps.<name>` contract. The registry pins those flakes, exposes the
combined `hanixApps` catalog and imports the registered modules through one
`nixosModules.default` output.

The registry owns no application implementation, site configuration,
credentials or runtime state. Its lock file pins the exact application and
core revisions; fleets pin the registry independently from HaNix core.

See [the authoring guide](wiki/app-authoring.md) for the contract and
deployment workflow.
