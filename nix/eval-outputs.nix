{
  pkgs,
  modules,
  config,
}: let
  inherit (pkgs.lib) evalModules mkOption types;
in
  (evalModules {
    specialArgs = {inherit pkgs;};
    modules =
      [
        {
          options = {
            checks = mkOption {
              type = types.lazyAttrsOf types.package;
              default = {};
              description = "Named derivations built by nix flake check.";
            };

            apps = mkOption {
              type = types.lazyAttrsOf (types.submodule {
                options = {
                  type = mkOption {
                    type = types.enum ["app"];
                    description = "Flake app type tag.";
                  };

                  program = mkOption {
                    type = types.str;
                    description = "Absolute Nix store path of the executable.";
                  };
                };
              });
              default = {};
              description = "Named executables run by nix run.";
            };
          };
        }
      ]
      ++ modules
      ++ [{inherit config;}];
  }).config
