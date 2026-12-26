{
  flake.aspects.pi.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      pi = config.programs.pi-coding-agent;
      json = pkgs.formats.json { };
      inherit (config.programs) mcp;
    in
    {
      # Pi expects strings in env, so wrap commands that use file-backed secrets.
      home.file."${pi.configDir}/mcp.json" = lib.mkIf (pi.enable && mcp.enable && mcp.servers != { }) {
        source = json.generate "pi-mcp.json" {
          mcpServers = lib.mapAttrs (
            name: server:
            lib.hm.mcp.transformMcpServer {
              inherit server;
              extraTransforms = [ (lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; }) ];
            }
          ) mcp.servers;
        };
      };
    };
}
