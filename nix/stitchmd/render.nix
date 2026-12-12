{
  lib,
  runCommand,
  stitchmd,
}:
# Render summary, a path relative to the source tree root.
# The derivation's output is the rendered Markdown file itself.
{
  root,
  summary,
}: let
  stitchmdExe = lib.getExe stitchmd;
  stitchmdArgs = lib.escapeShellArgs [
    "--"
    summary
  ];
in
  runCommand "stitchmd-render"
  {
    inherit root;
  }
  ''
    cd "$root"
    ${stitchmdExe} ${stitchmdArgs} > "$out"
  ''
