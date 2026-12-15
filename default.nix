{ pkgs }:
pkgs.rustPlatform.buildRustPackage {
  pname = "umbra-settings";
  version = "0.1.0";
  src = pkgs.lib.cleanSource ./.;
  cargoLock.lockFile = ./Cargo.lock;
  nativeBuildInputs = [ pkgs.makeWrapper ];
  postPatch = ''
    substituteInPlace backend.rs \
      --replace-fail '@NIX@' '${pkgs.nix}/bin/nix' \
      --replace-fail '@NIXOS_REBUILD@' '${pkgs.nixos-rebuild}/bin/nixos-rebuild'
  '';
  postInstall = ''
    mkdir -p "$out/share/applications"
    cat > "$out/share/applications/umbra-settings.desktop" <<EOF
    [Desktop Entry]
    Type=Application
    Name=UmbraOS Settings
    Comment=Change UmbraOS system settings (terminal UI)
    Exec=$out/bin/umbra-settings
    Icon=preferences-system
    Terminal=true
    Categories=System;Settings;
    StartupNotify=true
    EOF
  '';
}
