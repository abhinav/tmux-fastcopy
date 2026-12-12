{
  lib,
  render,
  runCommand,
}:
# Check the existing output against the rendered summary.
# summary and output are paths relative to the source tree root.
# On a match, the derivation writes an empty file to $out.
# A content mismatch prints a copy command to run from the checkout root.
{
  root,
  summary,
  output,
}: let
  # Keep output inside the copied tree so its basename need not be a store name.
  actual = "${root}/${output}";
  generated = render {inherit root summary;};
  copyCommand = lib.escapeShellArgs [
    "cp"
    "--"
    generated
    output
  ];
in
  runCommand "stitchmd-check"
  {
    meta.description = "Check ${output}";
    inherit
      actual
      generated
      output
      copyCommand
      ;
  }
  ''

    diff -u \
      --label "$output" --label "$output (expected)" \
      "$actual" "$generated" || {
        status=$?
        if [ $status -eq 1 ]; then
          echo "$output is out of date. Please run:"
          printf '  %s\n' "$copyCommand"
        fi
        exit $status
      }
    touch "$out"
  ''
