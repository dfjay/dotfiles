{
  homeModule =
    { ... }:
    {
      programs.opencode = {
        enable = true;
        enableMcpIntegration = true;
        settings = {
          experimental.todo = true;
          formatter = true;
        };
      };
    };
}
