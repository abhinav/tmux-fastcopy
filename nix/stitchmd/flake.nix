{
  inputs.nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";

  outputs = {nixpkgs, ...}: let
    systems = builtins.attrNames (import ./assets.nix);
    eachSystem = f:
      nixpkgs.lib.genAttrs systems (
        system: f {pkgs = import nixpkgs {inherit system;};}
      );

    packageFor = pkgs: pkgs.callPackage ./package.nix {};
  in {
    packages = eachSystem ({pkgs}: {
      default = packageFor pkgs;
    });

    # Use the caller's package set for both the helpers and the stitchmd binary.
    lib = rec {
      render = pkgs:
        import ./render.nix {
          inherit (pkgs) lib runCommand;
          stitchmd = packageFor pkgs;
        };

      check = pkgs:
        import ./check.nix {
          inherit (pkgs) lib runCommand;
          render = render pkgs;
        };

      module = import ./module.nix {inherit check;};
    };
  };
}
