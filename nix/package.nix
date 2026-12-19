{pkgs}: let
  inherit (pkgs.lib) fileset;
in
  pkgs.buildGoModule {
    name = "tmux-fastcopy";
    src = fileset.toSource {
      root = ../.;

      # Keep the main module's Go sources, including its unit tests.
      # The integration suite has its own module and dependency set.
      fileset = fileset.unions [
        ../go.mod
        ../go.sum
        (fileset.difference (fileset.fileFilter (file: file.hasExt "go") ../.) ../integration)
      ];
    };
    vendorHash = "sha256-AmUWUzYLDHlzTqz53fGNMsIqC3giecbd9Qzrnu+q/MQ=";
    goSum = ../go.sum;
  }
