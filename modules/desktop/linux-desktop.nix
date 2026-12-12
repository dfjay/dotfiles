{ aspects, ... }:

{
  flake.aspects.linux-desktop.includes = with aspects; [
    audio
    bluetooth
    desktop-hyprland
    desktop-noctalia
    locale
  ];
}
