{pkgs}: let
  releases = {
    "2.7".hash = "sha256-ne19EAMT9rxah0BKQEizdF1h8jMvmewUAKfE7ZSF1FI=";
    "2.8".hash = "sha256-f2vzNWNPr+z/h4143jiVYup/c6c2fyaLZtN+oTYXoro=";
    "2.9a".hash = "sha256-g50WekUXpr/6a2B06JqahjBUey3qIIbx+tFa8SqyOyU=";
    "3.0a".hash = "sha256-StHfKLSvqWnlnAgGG0UIL9xJ/1EvMPyOQyF9ew5fjbk=";
    "3.1c".hash = "sha256-kY9yIER77zOhkC1Pr/BTF6/Z20rhyZcb71x4esbIg4Y=";
    "3.2a".hash = "sha256-VRVTpPgr6qja3JJWgAvMKE18AACB5Hqm7Ltv826s0F8=";

    "3.3a" = buildOptionsFrom3_3a // {hash = "sha256-5P00eEO9B3LE9I1t3mJbCxCbejgP8V2yHpfBGk3N+T8=";};
    "3.4" = buildOptionsFrom3_4 // {hash = "sha256-VRq43qC/UFwK1re7Ne9WfN3gzLhDV98ULCVPNaI+Gao=";};
    "3.5a" = buildOptionsFrom3_4 // {hash = "sha256-FiFr0IdxcN/MZBVwhbqQE2ELErCCVIx8lULMAQMZiVE=";};
    "3.6a" = buildOptionsFrom3_4 // {hash = "sha256-ttjZx2WF2471+gDUkxkC+kuMvoFm9Sj0T8QDlho/N1k=";};
  };

  # Since 3.3a, configure requires an explicit utf8proc choice on macOS.
  # Disable it to keep the test build's dependencies small.
  buildOptionsFrom3_3a = {configureFlags = ["--disable-utf8proc"];};

  # Since 3.4, configure requires yacc even when the archive contains the generated parser.
  buildOptionsFrom3_4 = buildOptionsFrom3_3a // {nativeBuildInputs = [pkgs.bison];};

  buildTmux = {
    version,
    hash,
    nativeBuildInputs ? [],
    configureFlags ? [],
  }:
    pkgs.stdenv.mkDerivation {
      pname = "tmux";
      inherit version nativeBuildInputs configureFlags;

      src = pkgs.fetchurl {
        url = "https://github.com/tmux/tmux/releases/download/${version}/tmux-${version}.tar.gz";
        inherit hash;
      };

      buildInputs = [pkgs.libevent pkgs.ncurses];
      strictDeps = true;
      enableParallelBuilding = true;
      # The tests only need the executable, so skip the upstream man-page hook.
      installTargets = ["install-binPROGRAMS"];
      meta.mainProgram = "tmux";
    };
in {
  versions = builtins.attrNames releases;

  # The callback f takes an upstream version string and its tmux derivation.
  # It returns a lib.nameValuePair for the resulting attribute set.
  withEachTmux = f:
    pkgs.lib.mapAttrs' (version: args: f version (buildTmux (args // {inherit version;}))) releases;
}
