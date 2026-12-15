{
  description = "UmbraOS Settings — terminal UI backed by a privileged, schema-validated daemon";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  };
  outputs =
    inputs@{ nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forSystem =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          pkg = pkgs.callPackage ./default.nix { inherit pkgs; };
        in
        {
          packages.${system} = {
            umbra-settings = pkg;
            default = pkg;
          };
          apps.${system} = {
            umbra-settings = {
              type = "app";
              program = "${pkg}/bin/umbra-settings";
            };
            default = self.apps.${system}.umbra-settings;
          };
        };
      self = inputs.self;
    in
    nixpkgs.lib.foldl' nixpkgs.lib.recursiveUpdate { } (map forSystem systems);
}
