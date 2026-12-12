{
  extensions,
  statusMessage,
  # Runs for both agents and must only touch "$file".
  format,
  # Claude Code only: Pi checks once per task, not after every edit.
  verify ? "",
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  name = builtins.head extensions;

  formatFile = pkgs.writeShellScript "format-${name}" ''
    set -euo pipefail
    file=$1
    [[ -f "$file" ]] || exit 0
    ${format}
  '';

  runForFile = pkgs.writeShellScript "post-edit-${name}" ''
    set -euo pipefail
    file=$1
    ${formatFile} "$file"
    ${verify}
  '';

  editedFiles = pkgs.writeText "post-edit-files.jq" ''
    .cwd as $cwd
    | .tool_input.file_path // empty
    | . as $path
    | select(any($extensions[]; . as $ext | $path | endswith("." + $ext)))
    | if startswith("/") then . else $cwd + "/" + . end
  '';

  dispatch = pkgs.writeShellScript "agent-post-edit-${name}" ''
    set -o pipefail
    ${lib.getExe pkgs.jq} --raw-output0 \
      --argjson extensions ${lib.escapeShellArg (builtins.toJSON extensions)} -f ${editedFiles} |
      ${lib.getExe' pkgs.findutils "xargs"} -0 -r -n 1 ${runForFile} >&2 || exit 2
  '';
in
{
  programs.claude-code.settings.hooks.PostToolUse = lib.mkIf config.programs.claude-code.enable [
    {
      matcher = "^(Edit|Write)$";
      hooks = [
        {
          type = "command";
          inherit statusMessage;
          command = toString dispatch;
        }
      ];
    }
  ];

  # Pi runs these once at the end of a run, see modules/agents/pi/post-edit-format.ts.
  home.file = lib.mkIf config.programs.pi-coding-agent.enable (
    lib.genAttrs' extensions (
      ext:
      lib.nameValuePair "${config.programs.pi-coding-agent.configDir}/post-edit-format/${ext}" {
        source = formatFile;
      }
    )
  );
}
