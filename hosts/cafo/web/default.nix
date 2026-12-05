{
  config,
  pkgs,
  ...
}:
let
in
{
  imports = [
    ../../../modules/web/traefik.nix
    ../../../modules/web/authelia.nix
    ../../../modules/web/ttyd.nix
    ../../../modules/web/mealie.nix
    ../../../modules/web/stalwart.nix
    ../../../modules/web/fetchmail.nix
    ../../../modules/web/bulwark.nix
  ];

  # Open required firewall ports (include ssh here!)
  networking.firewall.allowedTCPPorts = [
    22
    80
    443
    465 # Stalwart submission (implicit TLS)
    993 # Stalwart IMAPS
  ];
}
