{
  flake.aspects.aerospace.darwin =
    { lib, ... }:
    let
      workspaces = map toString (lib.range 1 9);
      workspaceBindings = lib.mergeAttrsList (
        map (ws: {
          "alt-${ws}" = "workspace ${ws}";
          "alt-shift-${ws}" = "move-node-to-workspace ${ws}";
        }) workspaces
      );
    in
    {
      services.aerospace = {
        enable = true;
        settings = {
          config-version = 2;
          experimental-native-tabs = true;
          persistent-workspaces = workspaces;

          gaps = {
            inner.horizontal = 5;
            inner.vertical = 5;
            outer.left = 5;
            outer.bottom = 5;
            outer.top = [
              { monitor."built-in" = 3; }
              5
            ];
            outer.right = 5;
          };

          mode.main.binding = workspaceBindings // {
            alt-h = "focus left";
            alt-j = "focus down";
            alt-k = "focus up";
            alt-l = "focus right";

            alt-shift-h = "move left";
            alt-shift-j = "move down";
            alt-shift-k = "move up";
            alt-shift-l = "move right";

            alt-shift-minus = "resize smart -50";
            alt-shift-equal = "resize smart +50";

            alt-tab = "workspace-back-and-forth";
            alt-shift-tab = "move-workspace-to-monitor --wrap-around next";
            alt-shift-semicolon = "mode service";
          };

          mode.service.binding = {
            esc = [
              "reload-config"
              "mode main"
            ];
            r = [
              "flatten-workspace-tree"
              "mode main"
            ]; # reset layout
            f = [
              "layout floating tiling"
              "mode main"
            ]; # Toggle between floating and tiling layout
            shift-f = [
              "layout floating --for-next-detected-window"
              "mode main"
            ];
            backspace = [
              "close-all-windows-but-current"
              "mode main"
            ];

            alt-shift-h = [
              "join-with left"
              "mode main"
            ];
            alt-shift-j = [
              "join-with down"
              "mode main"
            ];
            alt-shift-k = [
              "join-with up"
              "mode main"
            ];
            alt-shift-l = [
              "join-with right"
              "mode main"
            ];
          };
        };
      };
    };
}
