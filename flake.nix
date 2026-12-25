{
  description = "Pinned catalog of independent HaNix application flakes";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    hanix.url = "github:SWFL-Electronics/hanix/main";
    hanix.inputs.nixpkgs.follows = "nixpkgs";
    portal.url = "github:SWFL-Electronics/hanix-portal/main";
    portal.inputs.nixpkgs.follows = "nixpkgs";
    resume.url = "github:SWFL-Electronics/hanix-resume/main";
    resume.inputs.nixpkgs.follows = "nixpkgs";
    outline.url = "github:SWFL-Electronics/hanix-outline/main";
    outline.inputs.nixpkgs.follows = "nixpkgs";
    postgresql.url = "github:SWFL-Electronics/hanix-postgresql/main";
    postgresql.inputs.nixpkgs.follows = "nixpkgs";
    forgejo.url = "github:SWFL-Electronics/hanix-forgejo/main";
    vaultwarden.url = "github:SWFL-Electronics/hanix-vaultwarden/main";
    authentik.url = "github:SWFL-Electronics/hanix-authentik/56f2d53";
    cloudflared.url = "github:SWFL-Electronics/hanix-cloudflared/main";
    cloudflared.inputs.nixpkgs.follows = "nixpkgs";
    pxe.url = "github:SWFL-Electronics/hanix-pxe/main";
    pxe.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, hanix, portal, resume, outline, postgresql, forgejo, vaultwarden, authentik, cloudflared, pxe, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      catalog = {
        hanix-portal = portal.hanixApps.hanix-portal;
        resume = resume.hanixApps.resume;
        outline = outline.hanixApps.outline;
        postgresql = postgresql.hanixApps.postgresql;
        forgejo = forgejo.hanixApps.forgejo;
        vaultwarden = vaultwarden.hanixApps.vaultwarden;
        authentik = authentik.hanixApps.authentik;
        cloudflared = cloudflared.hanixApps.cloudflared;
        pxe = pxe.hanixApps.pxe;
      };
      appIds = map (app: app.appId) (builtins.attrValues catalog);
      validApp = name: app:
        builtins.match "[a-z][a-z0-9-]*" name != null
        && app.schemaVersion == 1
        && app.instanceId == name
        && app.appId != ""
        && app.version != ""
        && app.module != null
        && app.package != null
        && app.mainUnit != ""
        && builtins.elem app.mainUnit app.units
        && (app.readiness != "http" || (
          builtins.isString app.readinessPath
          && builtins.substring 0 1 app.readinessPath == "/"
        ))
        && app.systems != [ ];
      catalogValid = builtins.all (entry: validApp entry.name entry.value)
        (builtins.attrValues (builtins.mapAttrs (name: value: { inherit name value; }) catalog))
        && builtins.length appIds == builtins.length (nixpkgs.lib.unique appIds);
      applicationManifest = app: settings:
        let
          spec = {
            schemaVersion = 1;
            inherit (app) instanceId appId version;
            package = toString app.package;
            appType = settings.appType;
            inherit (settings) units mainUnit port readiness readinessPath startupTimeout shutdownTimeout;
            resources = settings.resources;
            dependencies = settings.dependencies;
            storage = settings.storage;
            storageRequired = settings.storageRequired;
            capabilities = app.capabilities;
            web = settings.web;
            sso = settings.sso;
          } // (if settings.readinessHost == "127.0.0.1" then { } else {
            readinessHost = settings.readinessHost;
          });
        in spec // {
          specDigest = builtins.hashString "sha256" (builtins.toJSON spec);
        };
      outlineSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.outline = {
            enabled = true;
            databaseHost = "192.0.2.10";
            storage = [ "/srv/hanix/apps/outline" ];
          };
        } ];
      };
      forgejoSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.forgejo = {
            enabled = true;
            port = 3100;
            interface = "test0";
            databaseHost = "192.0.2.10";
            databasePasswordFile = "/run/secrets/forgejo-postgresql";
            storage = [ "/srv/hanix/apps/forgejo" ];
            web = { enable = true; domain = "git.example.com"; serveVip = true; };
          };
        } ];
      };
      vaultwardenSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.vaultwarden = {
            enabled = true;
            interface = "test0";
            storage = [ "/srv/hanix/apps/vaultwarden" ];
            web = { enable = true; domain = "vault.example.com"; serveVip = true; };
          };
        } ];
      };
      authentikSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.authentik = {
            enabled = true;
            databaseHost = "192.0.2.10";
            databasePasswordFile = "/run/secrets/authentik-postgresql";
            secretKeyFile = "/run/secrets/authentik-secret-key";
            bootstrapEmailFile = "/run/secrets/authentik-bootstrap-email";
            bootstrapPasswordFile = "/run/secrets/authentik-bootstrap-password";
            storage = [ "/srv/hanix/apps/authentik" ];
            web = { enable = true; domain = "auth.example.com"; serveVip = true; };
          };
        } ];
      };
      postgresqlSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.postgresql = {
            enabled = true;
            readinessHost = "192.0.2.10";
            storage = [ "/srv/hanix/apps/postgresql" ];
          };
        } ];
      };
      portalSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.hanix-portal.enabled = true;
        } ];
      };
      resumeSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.resume.enabled = true;
        } ];
      };
      cloudflaredSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.cloudflared.enabled = true;
        } ];
      };
      pxeSystem = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        modules = [ self.nixosModules.default {
          system.stateVersion = "24.11";
          services.hanix.hanixapp.pxe.enabled = true;
        } ];
      };
      moduleFor = app: { config, lib, ... }:
        let settings = config.services.hanix.hanixapp.${app.instanceId};
        in {
          config = lib.mkMerge [
            {
              services.hanix.hanixapp.${app.instanceId} = {
                inherit (app)
                  units
                  mainUnit
                  readiness
                  readinessPath
                  startupTimeout
                  shutdownTimeout
                  resources
                  dependencies
                  storage
                  ;
                readinessHost = lib.mkDefault (app.readinessHost or "127.0.0.1");
                port = lib.mkDefault app.port;
                package = app.package;
                capabilities = {
                  sso = app.capabilities.sso;
                  storage = app.capabilities.storage;
                };
              };
            }
            (lib.mkIf settings.enabled {
              environment.etc."hanix/apps/${app.instanceId}.json".text =
                builtins.toJSON (applicationManifest app settings);
            })
          ];
        };
    in {
      hanixApps = catalog;
      inherit applicationManifest;
      nixosModules.default = { config, pkgs, ... }:
        assert catalogValid;
        {
          imports = builtins.concatMap (app: [
            (hanix.applicationOptions app.instanceId)
            app.module
            (moduleFor app)
          ]) (builtins.attrValues catalog);
          config.assertions = [
            {
              assertion = builtins.all (name: builtins.hasAttr name catalog)
                (builtins.attrNames (config.services.hanix.hanixapp or { }));
              message = "HaNix group configuration names an application absent from the pinned registry";
            }
          ] ++ map (app: {
            assertion = builtins.elem pkgs.system app.systems;
            message = "HaNix app ${app.instanceId} does not support ${pkgs.system}";
          }) (builtins.attrValues catalog);
        };
      checks = nixpkgs.lib.genAttrs systems (system:
        let pkgs = import nixpkgs { inherit system; };
        in {
          catalog = pkgs.runCommand "hanix-registry-catalog" { } ''
            test "${toString (builtins.length (builtins.attrNames catalog))}" -ge 1
            ${nixpkgs.lib.concatMapStringsSep "\n" (name: ''
              test "${toString catalog.${name}.schemaVersion}" -ge 1
              test "${catalog.${name}.instanceId}" = ${name}
              test -e ${catalog.${name}.module}
              test -e ${catalog.${name}.package}
            '') (builtins.attrNames catalog)}
            touch $out
          '';
          application = pkgs.runCommand "hanix-registry-application-contract" { } ''
            ${nixpkgs.lib.concatMapStringsSep "\n" (name: ''
              test -n "${toString ((nixpkgs.lib.nixosSystem {
                inherit system;
                modules = [ self.nixosModules.default {
                  services.hanix.hanixapp.${name}.enabled = true;
                } ];
              }).config.services.hanix.hanixapp.${name}.units)}"
            '') (builtins.attrNames catalog)}
            test "${toString (builtins.elem "redis-outline.service" outlineSystem.config.services.hanix.hanixapp.outline.units)}" = 1
            test "${toString (builtins.length outlineSystem.config.systemd.services.redis-outline.wantedBy)}" = 0
            test "${toString (builtins.length outlineSystem.config.systemd.services.outline.wantedBy)}" = 0
            test "${toString (builtins.elem "redis-outline.service" outlineSystem.config.systemd.services.outline.requires)}" = 1
            test "${toString (builtins.elem "/srv/hanix/apps/outline/redis" outlineSystem.config.systemd.services.redis-outline.unitConfig.RequiresMountsFor)}" = 1
            test "${if outlineSystem.config.systemd.services.redis-outline.serviceConfig.PrivateUsers then "1" else "0"}" = 0
            test "${toString outlineSystem.config.services.redis.servers.outline.appendOnly}" = 1
            test "${outlineSystem.config.services.redis.servers.outline.bind}" = 127.0.0.1
            test "${toString outlineSystem.config.services.redis.servers.outline.port}" = 6380
            test "${outlineSystem.config.services.hanix.hanixapp.outline.databaseHost}" = 192.0.2.10
            test "${outlineSystem.config.services.redis.servers.outline.settings.dir}" = /srv/hanix/apps/outline/redis
            test "${toString (builtins.elem outlineSystem.config.services.hanix.hanixapp.outline.dataPath outlineSystem.config.services.hanix.hanixapp.outline.storage)}" = 1
            test -n "${toString outlineSystem.config.services.hanix.hanixapp.outline.package}"
            test "${forgejoSystem.config.services.hanix.hanixapp.forgejo.package.version}" = 17.0.3
            test "${toString (builtins.elem "forgejo.service" forgejoSystem.config.services.hanix.hanixapp.forgejo.units)}" = 1
            test "${toString (builtins.elem "forgejo-secrets.service" forgejoSystem.config.services.hanix.hanixapp.forgejo.units)}" = 1
            test "${toString (builtins.length forgejoSystem.config.systemd.services.forgejo.wantedBy)}" = 0
            test "${toString (builtins.length forgejoSystem.config.systemd.services.forgejo-secrets.wantedBy)}" = 0
            test "${toString (builtins.elem "forgejo-secrets.service" forgejoSystem.config.systemd.services.forgejo.requires)}" = 1
            test "${if builtins.elem "sops-install-secrets.service" forgejoSystem.config.systemd.services.forgejo.requires then "1" else "0"}" = 0
            test "${if builtins.elem "sops-install-secrets.service" forgejoSystem.config.systemd.services.forgejo-secrets.requires then "1" else "0"}" = 0
            test "${forgejoSystem.config.services.forgejo.database.type}" = postgres
            test "${if forgejoSystem.config.services.forgejo.database.createDatabase then "1" else "0"}" = 0
            test "${forgejoSystem.config.services.forgejo.database.host}" = 192.0.2.10
            test "${forgejoSystem.config.services.forgejo.stateDir}" = /srv/hanix/apps/forgejo
            test "${toString (builtins.elem 3100 forgejoSystem.config.networking.firewall.interfaces.test0.allowedTCPPorts)}" = 1
            test "${toString (builtins.elem 2222 forgejoSystem.config.networking.firewall.interfaces.test0.allowedTCPPorts)}" = 1
            test "${toString forgejoSystem.config.services.forgejo.settings.server.HTTP_PORT}" = 3100
            test "${if forgejoSystem.config.systemd.services.forgejo.serviceConfig.PrivateUsers then "1" else "0"}" = 0
            test "${vaultwardenSystem.config.services.hanix.hanixapp.vaultwarden.package.version}" = 1.37.5
            test "${toString (builtins.elem "vaultwarden.service" vaultwardenSystem.config.services.hanix.hanixapp.vaultwarden.units)}" = 1
            test "${toString (builtins.elem 8222 vaultwardenSystem.config.networking.firewall.interfaces.test0.allowedTCPPorts)}" = 1
            test "${if vaultwardenSystem.config.systemd.services.vaultwarden.serviceConfig.PrivateUsers then "1" else "0"}" = 0
            test "${toString vaultwardenSystem.config.services.vaultwarden.dbBackend}" = sqlite
            test "${vaultwardenSystem.config.services.vaultwarden.config.DATA_FOLDER}" = /srv/hanix/apps/vaultwarden
            test "${if vaultwardenSystem.config.services.vaultwarden.config.SIGNUPS_ALLOWED then "1" else "0"}" = 0
            test "${if vaultwardenSystem.config.services.vaultwarden.config.INVITATIONS_ALLOWED then "1" else "0"}" = 0
            test "${toString vaultwardenSystem.config.services.vaultwarden.config.WEBSOCKET_ENABLED}" = 1
            test "${toString (builtins.length vaultwardenSystem.config.systemd.services.vaultwarden.wantedBy)}" = 0
            test "${toString (builtins.elem "authentik-server.service" authentikSystem.config.services.hanix.hanixapp.authentik.units)}" = 1
            test "${toString (builtins.elem "authentik-worker.service" authentikSystem.config.services.hanix.hanixapp.authentik.units)}" = 1
            test "${toString (builtins.elem "authentik-bootstrap-env.service" authentikSystem.config.services.hanix.hanixapp.authentik.units)}" = 1
            test "${toString (builtins.elem "redis-authentik.service" authentikSystem.config.services.hanix.hanixapp.authentik.units)}" = 1
            test "${authentikSystem.config.services.hanix.hanixapp.authentik.package.version}" = "${authentik.hanixApps.authentik.version}"
            test "${toString (builtins.length authentikSystem.config.systemd.services.authentik-server.wantedBy)}" = 0
            test "${toString (builtins.length authentikSystem.config.systemd.services.authentik-worker.wantedBy)}" = 0
            test "${toString (builtins.length authentikSystem.config.systemd.services.authentik-env.wantedBy)}" = 0
            test "${toString (builtins.length authentikSystem.config.systemd.services.authentik-migrate.wantedBy)}" = 0
            test "${toString (builtins.length authentikSystem.config.systemd.services.authentik-bootstrap-env.wantedBy)}" = 0
            test "${toString (builtins.length authentikSystem.config.systemd.services.redis-authentik.wantedBy)}" = 0
            test "${authentikSystem.config.systemd.services.authentik-server.serviceConfig.ExecStart}" = "${authentik.hanixApps.authentik.package}/bin/ak server"
            test "${authentikSystem.config.systemd.services.authentik-worker.serviceConfig.ExecStart}" = "${authentik.hanixApps.authentik.package}/bin/ak worker"
            test "${toString (builtins.elem "/run/authentik/bootstrap-environment" authentikSystem.config.systemd.services.authentik-worker.serviceConfig.EnvironmentFile)}" = 1
            test "${toString (authentikSystem.config.systemd.services.authentik-env.script != "")}" = 1
            test "${toString (builtins.elem "/srv/hanix/apps/authentik" authentikSystem.config.services.hanix.hanixapp.authentik.storage)}" = 1
            test "${toString (builtins.length postgresqlSystem.config.systemd.services.postgresql.wantedBy)}" = 0
            test "${toString (builtins.length postgresqlSystem.config.systemd.targets.postgresql.wantedBy)}" = 0
            test "${postgresqlSystem.config.services.hanix.hanixapp.postgresql.readinessHost}" = 192.0.2.10
            test "${toString (builtins.length portalSystem.config.systemd.services.hanix-portal.wantedBy)}" = 0
            test "${toString (portalSystem.config.users.users.hanix-portal.uid == 992)}" = 1
            test "${toString (portalSystem.config.users.groups.hanix-portal.gid == 992)}" = 1
            test "${toString (builtins.length resumeSystem.config.systemd.services.resume.wantedBy)}" = 0
            test "${toString (builtins.length cloudflaredSystem.config.systemd.services.cloudflared.wantedBy)}" = 0
            test "${toString (builtins.elem "tunnel-token:/run/secrets/cloudflare-tunnel-token" cloudflaredSystem.config.systemd.services.cloudflared.serviceConfig.LoadCredential)}" = 1
            test "${if builtins.match ".*--token-file.*tunnel-token.*" cloudflaredSystem.config.systemd.services.cloudflared.serviceConfig.ExecStart != null then "1" else "0"}" = 1
            test "${toString (builtins.length pxeSystem.config.systemd.services.hanix-pxe.wantedBy)}" = 0
            test "${toString (builtins.length pxeSystem.config.systemd.services.dnsmasq.wantedBy)}" = 0
            test "${toString (builtins.elem "dnsmasq.service" pxeSystem.config.services.hanix.hanixapp.pxe.units)}" = 1
            test "${toString pxeSystem.config.services.dnsmasq.enable}" = 1
            test "${if pxeSystem.config.services.hanix.hanixapp.pxe.dhcpEnable then "1" else "0"}" = 0
            test -e ${pxeSystem.config.environment.etc."hanix/pxe/tftp".source}/ipxe.efi
            test -e ${pxeSystem.config.environment.etc."hanix/pxe/tftp".source}/undionly.kpxe
            touch $out
          '';
          unknownRejected = pkgs.runCommand "hanix-registry-rejects-unknown-application" { } ''
            test "${toString (let invalid = builtins.tryEval (builtins.deepSeq ((nixpkgs.lib.nixosSystem {
              inherit system;
              modules = [ self.nixosModules.default {
                services.hanix.hanixapp.not-registered.enabled = true;
              } ];
            }).config.assertions) true); in !invalid.success)}" = 1
            touch $out
          '';
        });
    };
}
