{ pkgs, src }:
pkgs.buildGoModule {
  pname = "jailed-proxy";
  version = "0.1.0";
  inherit src;
  vendorHash = "sha256-q4AT9A260YVF2VBqUYxN1bBA5ktDc5GNclsERryR8ZQ=";
  subPackages = [ "." ];
  meta.mainProgram = "jailed-proxy";
}
