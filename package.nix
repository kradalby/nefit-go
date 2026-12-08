# callPackage-style, so `.override { buildGoModule = …; }` swaps the Go.
{ lib, buildGoModule }:
buildGoModule (finalAttrs: {
  pname = "nefit-go";
  version = "0-unstable-2026-12-01";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./go.mod
      ./go.sum
      ./protocol/testdata
      (lib.fileset.fileFilter (f: f.hasExt "go") ./.)
    ];
  };
  vendorHash = "sha256-9I4lg8EK+EfUtDnaSAUU7snl21i4Za+fw3ql+vNlyx0=";
  ldflags = [
    "-s"
    "-w"
    "-X main.version=${finalAttrs.version}"
  ];
  meta = {
    description = "Nefit Easy XMPP client and local device server";
    homepage = "https://github.com/kradalby/nefit-go";
    license = lib.licenses.eupl12;
    mainProgram = "nefit";
  };
})
