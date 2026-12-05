# Bulwark Webmail (container): JMAP webmail frontend for Stalwart (see stalwart.nix).
# The browser talks JMAP directly to Stalwart's public URL, so Stalwart needs
# "Permissive CORS policy" enabled (Settings > Network > HTTP > Security).
# Login is plain email + password (checked against Stalwart); OAuth is left off.
{
  webParams,
  ...
}:
{
  systemd.tmpfiles.rules = [
    # image runs as uid/gid 1001; holds config, generated session secret and settings
    "d ${webParams.webdata}/bulwark 0750 1001 1001 -"
  ];

  virtualisation.oci-containers.containers."bulwark" = {
    image = "ghcr.io/bulwarkmail/webmail:1"; # follows 1.x; Stalwart 1.x needs Bulwark >= 1.18
    ports = [
      "127.0.0.1:${toString webParams.internalPorts.bulwark}:3000"
    ];
    volumes = [
      "${webParams.webdata}/bulwark:/app/data"
    ];
    environment = {
      JMAP_SERVER_URL = "https://mail.milanmueller.de";
      APP_NAME = "Webmail";
      # no SESSION_SECRET: Bulwark generates one into /app/data (persistent) on first start
    };
  };

  systemd.services.podman-bulwark = {
    startLimitIntervalSec = 0;
    serviceConfig.RestartSec = 5;
  };
}
