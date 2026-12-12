{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) concatMapStringsSep escapeShellArg escapeShellArgs mkIf mkOption types;
  cfg = config.mockgen;
  generate = import ./generate.nix {inherit lib;};

  compareMock = mock: let
    inherit (mock) output;
    generated = generate cfg.goModule mock;
    actual = "${cfg.goModule.src}/${cfg.goModule.modRoot}/${output}";
    copyCommand = escapeShellArgs ["cp" "--" generated output];
  in ''
    diff -u --new-file \
      --label ${escapeShellArg output} --label ${escapeShellArg "${output} (expected)"} \
      ${escapeShellArgs [actual generated]} || {
        if [ "$?" -eq 1 ]; then
          printf '%s is out of date. Please run:\n  %s\n' ${escapeShellArgs [output copyCommand]}
        fi
        failed=1
      }
  '';
in {
  options.mockgen = {
    goModule = mkOption {
      type = types.package;
      description = "The buildGoModule derivation whose go.mod declares mockgen.";
    };

    mocks = mkOption {
      type = types.listOf (types.submodule {
        options = {
          sourcePackage = mkOption {
            type = types.str;
            description = "Go import path containing the interfaces to mock.";
          };

          interfaces = mkOption {
            type = types.nonEmptyListOf types.str;
            description = "Interface names in the source package.";
          };

          packageName = mkOption {
            type = types.str;
            description = "Go package name of the generated file.";
          };

          output = mkOption {
            type = types.pathWith {absolute = false;};
            description = "Path to the checked-in mock relative to the Go module root.";
          };
        };
      });
      default = [];
      description = "Package-mode mockgen invocations to check.";
    };
  };

  config.checks.mockgen = mkIf (cfg.mocks != []) (pkgs.runCommand "mockgen-check" {
      meta.description = "Check generated Go mocks";
    } ''
      failed=0
      ${concatMapStringsSep "\n" compareMock cfg.mocks}
      test "$failed" -eq 0
      touch "$out"
    '');
}
