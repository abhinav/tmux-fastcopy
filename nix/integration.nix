{pkgs}: let
  inherit (pkgs.lib) fileset;

  goModule = pkgs.buildGoModule {
    name = "tmux-fastcopy-integration-tests";
    # Keep the parent module at ../ for integration/go.mod's replace directive.
    src = fileset.toSource {
      root = ../.;
      fileset = fileset.unions [
        ../go.mod
        ../go.sum
        ../integration
        (fileset.fileFilter (file: file.hasExt "go") ../.)
      ];
    };
    modRoot = "integration";
    goSum = ../integration/go.sum;
    vendorHash = "sha256-H/rEJ6zVXKT2X/GAEnhQqLYyMa7aoTPEzhS7HWxGPKQ=";
    # Cache downloaded modules in the fixed-output derivation.
    # Go resolves the local replacement from src.
    proxyVendor = true;
    buildTestBinaries = true;
    subPackages = ["."];
  };
in {
  inherit goModule;

  module = {
    config,
    lib,
    ...
  }: let
    inherit (import ./tmux.nix {inherit pkgs;}) withEachTmux;
    inherit (config.integration) fastcopy;

    fastcopyCovered = fastcopy.overrideAttrs (old: {
      doCheck = false;
      env = old.env // {CGO_ENABLED = "1";};
      # The build sandbox may omit /usr/bin/env.
      ldflags =
        old.ldflags
        ++ [
          "-X github.com/abhinav/tmux-fastcopy/internal/tmux._defaultEnv=${pkgs.coreutils}/bin/env"
        ];
      postConfigure = ''
        ${old.postConfigure or ""}
        export GOFLAGS="$GOFLAGS -race -cover -coverpkg=./..."
      '';
    });
  in {
    options.integration.fastcopy = lib.mkOption {
      type = lib.types.package;
      description = "The fastcopy Go derivation used to build the coverage-enabled binary for the integration tests.";
    };

    config.checks = withEachTmux (version: tmux: let
      name = "integration-${builtins.replaceStrings ["."] ["_"] version}";
      check =
        pkgs.runCommand name {
          meta.description = "Integration test / tmux ${version}";
          nativeBuildInputs = [
            tmux
            fastcopyCovered
            fastcopy.go
            pkgs.bash
            pkgs.coreutils
            pkgs.ncurses
          ];
        } ''
          tmux -V
          coverageDir=$(mktemp -d)

          # The harness forwards GOCOVERDIR to the tmux-fastcopy subprocesses.
          GOCOVERDIR="$coverageDir" ${goModule}/bin/integration.test -test.timeout=10m
          mkdir -p "$out"
          GOCACHE="$TMPDIR/go-cache" go tool covdata textfmt \
            -i="$coverageDir" -o="$out/cover.integration.out"
          test -s "$out/cover.integration.out"
        '';
    in
      pkgs.lib.nameValuePair name check);
  };
}
