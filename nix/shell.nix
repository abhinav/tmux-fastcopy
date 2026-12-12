{pkgs}:
pkgs.mkShell {
  packages = with pkgs; [
    changie
    go
    golangci-lint
    gopls
    tmux
  ];
}
