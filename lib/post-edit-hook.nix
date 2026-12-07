{
  extensions,
  statusMessage,
  command,
}:
{ lib, pkgs, ... }:
let
  runForFile = pkgs.writeShellScript "post-edit-${builtins.head extensions}" ''
    set -euo pipefail
    file=$1
    [[ -f "$file" ]] || exit 0
    ${command}
  '';

  editedFiles = pkgs.writeText "post-edit-files.jq" ''
    .cwd as $cwd
    | if .tool_name == "apply_patch" then
        select(.tool_response | strings | startswith("Exit code: 0\n") or startswith("Success. Updated the following files:"))
        |
        [.tool_input.command
         | scan("(?m)^[*]{3} (?:Add File|Update File): ([^\\r\\n]+)(?:\\r?\\n[*]{3} Move to: ([^\\r\\n]+))?")
         | .[1] // .[0]] | unique[]
      else
        .tool_input.file_path // empty
      end
    | . as $path
    | select(any($extensions[]; . as $ext | $path | endswith("." + $ext)))
    | if startswith("/") then . else $cwd + "/" + . end
  '';

  dispatch = pkgs.writeShellScript "agent-post-edit-${builtins.head extensions}" ''
    set -o pipefail
    ${lib.getExe pkgs.jq} --raw-output0 \
      --argjson extensions ${lib.escapeShellArg (builtins.toJSON extensions)} -f ${editedFiles} |
      ${lib.getExe' pkgs.findutils "xargs"} -0 -r -n 1 ${runForFile} >&2 || exit 2
  '';

  # Codex also matches apply_patch against the Edit and Write aliases.
  postEdit = [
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
in
{
  programs.claude-code.settings.hooks.PostToolUse = postEdit;
  programs.codex.hooks.PostToolUse = postEdit;
}
