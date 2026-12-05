# Stalwart mail server (container). Fetchmail (fetchmail.nix) pulls the Hetzner catchall
# mailbox and hands each mail to the SMTP listener below; clients read via IMAPS.
#
# Stalwart >= 1.0 has no config.toml: only config.json (data store) lives on disk, the rest
# (domains, accounts, relay route, listeners) is stored in the data store and is configured
# once via the web UI / stalwart-cli. See the first-run notes in the commit / chat.
{
  config,
  webParams,
  ...
}:
{
  # Smarthost password is injected as env var; reference it in the relay route as
  # authSecret = EnvironmentVariable "SMARTHOST_PASSWORD". Reuses the credentials Authelia
  # already uses to send via the Hetzner submission service.
  sops.templates."stalwart-env".content = ''
    SMARTHOST_PASSWORD=${config.sops.placeholder."authelia/smtp/password"}
  '';

  systemd.tmpfiles.rules = [
    "d ${webParams.webdata}/stalwart 0750 root root -"
    "d ${webParams.webdata}/stalwart/etc 0750 root root -"
    "d ${webParams.webdata}/stalwart/data 0750 root root -"
  ];

  virtualisation.oci-containers.containers."stalwart" = {
    # fully qualified: no containers-registries.conf here, so short names don't resolve
    image = "docker.io/stalwartlabs/stalwart:v1"; # follows the newest 1.x release
    ports = [
      # HTTP (admin UI / JMAP) behind traefik + authelia
      "127.0.0.1:${toString webParams.internalPorts.stalwart}:8080"
      # MX stays at Hetzner, so SMTP is only reachable locally (fetchmail)
      "127.0.0.1:${toString webParams.internalPorts.stalwartSmtp}:25"
      # Mail clients. NOTE: podman publishes bypass the NixOS firewall, these are public.
      "465:465"
      "993:993"
    ];
    volumes = [
      "${webParams.webdata}/stalwart/etc:/etc/stalwart"
      "${webParams.webdata}/stalwart/data:/var/lib/stalwart"
    ];
    # The image runs as an unprivileged user that can't traverse the root-owned (0750) bind
    # mounts ("Permission denied" on /etc/stalwart/config.json). Run as root instead.
    user = "0:0";
    environmentFiles =[ config.sops.templates."stalwart-env".path ];
    extraOptions = [ "--init" ];
  };

  systemd.services.podman-stalwart = {
    startLimitIntervalSec = 0;
    serviceConfig.RestartSec = 5;
  };
}
