# Brave left nixpkgs on 2026-11-03 (NixOS/nixpkgs#582838), so it is packaged here. / nixpkgs から削除された Brave をここで管理する。
# When the Ironbar NIX segment reports a newer Brave, run `make update-brave` and switch. / Ironbar の NIX に新しい Brave が出たら `make update-brave` を実行して切り替える。
{ callPackage }:

let
  version = "1.101.67";
  releaseBase = "https://github.com/brave/brave-browser/releases/download/v${version}";
in
callPackage
  (import ./make-brave.nix {
    pname = "brave";
    inherit version;

    archives = {
      aarch64-linux = {
        url = "${releaseBase}/brave-browser_${version}_arm64.deb";
        hash = "sha256-lPCipQbZWgPXERcQofaCxOCc5ji7YlhYaOmOfsBARrI=";
      };
      x86_64-linux = {
        url = "${releaseBase}/brave-browser_${version}_amd64.deb";
        hash = "sha256-LAZfkaFH3Srt2jjkXinUhaEbvx9Q9B5kQHtPQHVJajY=";
      };
      aarch64-darwin = {
        url = "${releaseBase}/Brave-Browser-arm64.dmg";
        hash = "sha256-LoL9vJ/+9vydXMR9w7fpjde3rZvnGxWoV1pfFuzKwbk=";
      };
    };

    optStem = "brave";
    fileStem = "brave-browser";
    appIdStem = "com.brave.Browser";
    darwinStem = "Brave Browser";
    changelogFile = "CHANGELOG_DESKTOP.md";
    homepage = "https://brave.com/";
    innerBinary = "brave";
  })
{ }
