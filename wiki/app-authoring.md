# Authoring a registry application

Each app has its own repository and flake. Its flake exports a package, one
NixOS module, and a `hanixApps.<name>` record with the stable app ID and
instance ID, version, compatible systems, capabilities, unit contract,
readiness, resources, dependencies and storage requirements. The module owns
typed app-specific settings and its managed unit; it does not own placement,
etcd state or failover.

The registry pins each app input and exposes the records as `hanixApps`. Its
single `nixosModules.default` imports the core's typed common option module
and each app module, then supplies the catalog's package and common defaults.
There is no second hand-maintained metadata list or application implementation
in the registry.

## Group declaration

Enable any registered app with the same public option:

```nix
services.hanix.hanixapp.example.enabled = true;
```

Groups may set common placement, web, storage or SSO values. App-specific
values use typed options declared by that app's module below the same app key.
Unknown app names, invalid common values, duplicate stable IDs and unsupported
systems fail evaluation.

## Test and pin

The app repository tests its module and package with `nix flake check`. The
registry checks catalog metadata and evaluates an enabled app. After an app
release, update its pinned registry input and lock file, then update the
private fleet's pinned registry revision. Evaluate and deploy that immutable
fleet revision; a source push alone is not deployment evidence.
