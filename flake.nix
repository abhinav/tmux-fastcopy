{
  description = "easymotion-style text copying for tmux.";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";

    stitchmd = {
      url = "path:./nix/stitchmd";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    nixpkgs,
    stitchmd,
    ...
  }: let
    systems = ["aarch64-darwin" "aarch64-linux" "x86_64-linux"];
    eachSystem = f:
      nixpkgs.lib.genAttrs systems (
        system: f {pkgs = import nixpkgs {inherit system;};}
      );

    fastcopy = {pkgs}: import ./nix/package.nix {inherit pkgs;};

    outputs = pkgs: let
      goModule = fastcopy {inherit pkgs;};
      integration = import ./nix/integration.nix {inherit pkgs;};
      lintSettings = import ./nix/golangci-lint-settings.nix;
      tmux = import ./nix/tmux.nix {inherit pkgs;};
    in
      import ./nix/eval-outputs.nix {
        inherit pkgs;
        modules = [
          ./nix/actions-lock.nix
          ./nix/ci.nix
          ./nix/golangci-lint.nix
          ./nix/gomock
          stitchmd.lib.module
          integration.module
          ./nix/unit.nix
        ];

        config = {
          ci = {
            checks = [
              "ci-workflow"
              "actions-lock"
              "golangci-lint-integration"
              "golangci-lint-main"
              "mockgen"
              "readme"
            ];
            unit = {
              check = "unit";
              coverageFile = "cover.out";
            };
            integration = {
              inherit (tmux) versions;
              coverageFile = "cover.integration.out";
            };
          };

          golangci-lint.targets = {
            main = {
              inherit goModule;
              directory = ".";
              settings = lintSettings;
            };

            integration = {
              inherit (integration) goModule;
              directory = "integration";
              settings = lintSettings;
            };
          };

          mockgen = {
            inherit goModule;
            mocks = let
              modulePath = "github.com/abhinav/tmux-fastcopy";
            in [
              {
                sourcePackage = "${modulePath}/internal/fastcopy";
                interfaces = ["Handler"];
                packageName = "fastcopy";
                output = "internal/fastcopy/mock_handler_test.go";
              }
              {
                sourcePackage = "${modulePath}/internal/ui";
                interfaces = ["Widget"];
                packageName = "ui";
                output = "internal/ui/mock_widget_test.go";
              }
              {
                sourcePackage = "${modulePath}/internal/tmux";
                interfaces = ["Driver"];
                packageName = "tmuxtest";
                output = "internal/tmux/tmuxtest/mock_driver.go";
              }
            ];
          };

          stitchmd.documents.readme = {
            root = ./.;
            summary = "doc/README.md";
            output = "README.md";
          };

          integration.fastcopy = goModule;
          unit.goModule = goModule;
        };
      };
  in {
    packages = eachSystem ({pkgs}: {
      default = fastcopy {inherit pkgs;};
    });

    checks = eachSystem ({pkgs}: (outputs pkgs).checks);

    apps = eachSystem ({pkgs}: (outputs pkgs).apps);

    devShells = eachSystem ({pkgs}: {
      default = import ./nix/shell.nix {inherit pkgs;};
    });
  };
}
