{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) concatMapStringsSep escapeShellArg makeBinPath mkOption types;
  yaml = pkgs.formats.yaml {};

  targets =
    lib.mapAttrs (name: target: {
      inherit (target) goModule directory;
      configFile = yaml.generate "golangci-lint-${name}.yml" (target.settings // {version = "2";});
    })
    config.golangci-lint.targets;

  check = {
    goModule,
    configFile,
    ...
  }:
    goModule.overrideAttrs (old: {
      meta = (old.meta or {}) // {description = "Run golangci-lint";};
      doCheck = false;

      buildPhase = ''
        runHook preBuild
        GOLANGCI_LINT_CACHE="$TMPDIR/golangci-lint-cache" \
          ${lib.getExe pkgs.golangci-lint} run --config "${configFile}" ./...
        runHook postBuild
      '';

      installPhase = ''
        touch "$out"
      '';
    });

  lint = pkgs.writeShellApplication {
    name = "lint";
    runtimeInputs = [pkgs.golangci-lint];
    text = ''
      unset GOROOT
      export GOTOOLCHAIN=local
      status=0
      ${concatMapStringsSep "\n" (target: ''
        (
          cd -- ${escapeShellArg target.directory} || exit
          PATH=${escapeShellArg (makeBinPath [target.goModule.go])}:"$PATH" \
            exec golangci-lint run --config "${target.configFile}" "$@"
        ) || status=$?
      '') (lib.attrValues targets)}
      exit "$status"
    '';
  };
in {
  options.golangci-lint.targets = mkOption {
    type = types.attrsOf (types.submodule {
      options = {
        goModule = mkOption {
          type = types.package;
          description = "The buildGoModule derivation supplying the lint check's Go environment.";
        };

        directory = mkOption {
          type = types.pathWith {absolute = false;};
          description = "Go module directory relative to the checkout root for nix run .#lint.";
        };

        settings = mkOption {
          type = types.submodule {
            freeformType = yaml.type;
            options = {
              issues.max-issues-per-linter = mkOption {
                type = types.ints.unsigned;
                description = "Maximum reported issues per linter. Zero disables the limit.";
              };

              issues.max-same-issues = mkOption {
                type = types.ints.unsigned;
                description = "Maximum reported issues with the same text. Zero disables the limit.";
              };

              linters.enable = mkOption {
                type = types.listOf types.str;
                description = "Additional linters to enable.";
              };

              formatters.enable = mkOption {
                type = types.listOf types.str;
                description = "Go formatters to enable.";
              };
            };
          };
          default = {};
          description = "Golangci-lint settings rendered as v2 YAML.";
        };
      };
    });
    default = {};
    description = "Go modules keyed by their lint target name.";
  };

  config = {
    checks =
      lib.mapAttrs' (name: target:
        lib.nameValuePair "golangci-lint-${name}" (check target))
      targets;

    apps.lint = lib.mkIf (targets != {}) {
      type = "app";
      program = lib.getExe lint;
    };
  };
}
