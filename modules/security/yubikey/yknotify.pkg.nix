{
  lib,
  buildGoModule,
  src,
}:

buildGoModule {
  pname = "yknotify";
  version = src.lastModifiedDate;
  inherit src;

  # Upstream treats any USB HID device opened via IOHIDLibUserClient as a
  # security key, so touchscreens and other HID readers trigger FIDO2 alerts.
  # Only count devices on the FIDO HID usage page (0xF1D0).
  patches = [ ./fido-only.patch ];

  vendorHash = null;

  meta = {
    mainProgram = "yknotify";
    platforms = lib.platforms.darwin;
  };
}
