{
  flake.aspects.pi.sandbox =
    { homeConfig, lib, ... }:
    let
      inherit (homeConfig.programs) mcp;
      context7 = mcp.servers.context7 or { };
      keyFile = context7.env.CONTEXT7_API_KEY.file or null;
    in
    {
      # A new MCP server must not implicitly grant Pi access to more secrets.
      integrations.context7 =
        lib.mkIf (mcp.enable && keyFile != null && lib.hm.mcp.resolveEnabled context7 != false)
          {
            nono.filesystem.read_file = lib.mkBefore [ keyFile ];
            domains = [
              "context7.com"
              "mcp.context7.com"
            ];
          };
    };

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
