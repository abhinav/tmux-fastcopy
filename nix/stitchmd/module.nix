{check}: {
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;
  relativePath = types.pathWith {absolute = false;};
in {
  options.stitchmd.documents = mkOption {
    default = {};
    description = "Stitchmd documents keyed by flake check name.";
    type = types.attrsOf (types.submodule {
      options = {
        root = mkOption {
          type = types.path;
          description = "Source tree containing the summary, its inputs, and the checked-in output.";
        };

        summary = mkOption {
          type = relativePath;
          description = "Stitchmd summary file relative to the source tree root.";
        };

        output = mkOption {
          type = relativePath;
          description = "Checked-in rendered file relative to the source tree root.";
        };
      };
    });
  };

  config.checks =
    lib.mapAttrs (
      _: document: check pkgs {inherit (document) root summary output;}
    )
    config.stitchmd.documents;
}
