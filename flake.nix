{
  description = "Nefit Easy Go library - XMPP client for Bosch/Nefit thermostats";

  # Placeholders so plain flakes can `follows` them (manic-systems/tack#260);
  # the real inputs are tack pins (.tack/pins.toml).
  inputs = {
    empty = {
      url = "file+https://raw.githubusercontent.com/NixOS/nixpkgs/619c39f6eac5d1ed6b8f073a9414baf7034b2356/nixos/tests/empty-file";
      flake = false;
    };
    nixpkgs.follows = "empty";
    go.follows = "empty";
    flake-utils.follows = "empty";
  };

  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack) {
        overrides = args.tackOverrides or { };
        flakeInputs = args;
      };
      inherit (inputs) nixpkgs flake-utils;
      kn = inputs.kranix.lib;
      callApp = pkgs: kn.callGoApp pkgs inputs.go ./package.nix { };
      module = import ./nix/module.nix { inherit callApp; };
    in
    {
      overlays.default = final: _: { nefit-go = callApp final; };
      nixosModules.default = module;
    }
    # Not eachDefaultSystem: nixpkgs does not evaluate on x86_64-darwin.
    // flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        nefit-go = callApp pkgs;
        common = {
          inherit pkgs;
          root = ./.;
          pname = "nefit-go";
          inherit (nefit-go) vendorHash;
          goSource = inputs.go;
          package = nefit-go;
        };
        tools = kn.goDevTools common;
      in
      {
        packages.default = nefit-go;

        formatter = kn.formatter common;

        checks = {
          # Runs the unit tests too (package.nix keeps doCheck on).
          build = nefit-go;
          # The race detector needs cgo; stdenv supplies the C compiler.
          gotest-race = kn.goTest (
            common
            // {
              name = "nefit-go-gotest-race";
              goRace = true;
              testEnv = "export CGO_ENABLED=1";
            }
          );
          golangci-lint = kn.goLint common;
          formatting = kn.goFormat common;
          research =
            let
              corpusSource = nixpkgs.lib.fileset.toSource {
                root = ./.;
                fileset = nixpkgs.lib.fileset.unions [
                  ./research
                  ./protocol/testdata/xmpp
                ];
              };
            in
            pkgs.runCommand "nefit-corpus-tests" { nativeBuildInputs = [ pkgs.python3 ]; } ''
              export PYTHONDONTWRITEBYTECODE=1
              python3 -m unittest discover -s ${corpusSource}/research -p 'test_*.py'
              touch "$out"
            '';
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          nixos-module = import ./nix/module-check.nix {
            inherit pkgs nixpkgs module;
          };
        };

        devShells.default = pkgs.mkShell {
          packages = [
            tools.go
            tools.gopls
            tools.gotools
            tools.go-tools
            tools.golangci-lint
            tools.delve
            pkgs.prek
            pkgs.nixfmt
            pkgs.python3
          ];

          # Static builds.
          CGO_ENABLED = "0";
        };
      }
    );
}
