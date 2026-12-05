# Fetchmail (container) pulls the Hetzner catchall mailbox via IMAP (IDLE) and delivers each
# mail to Stalwart's SMTP listener, using the "Envelope-to" header Hetzner (Exim) adds as
# RCPT TO (multidrop). Stalwart then routes to the individual accounts/aliases.
{
  config,
  pkgs,
  webParams,
  ...
}:
let
  imapHost = "mail.your-server.de";
  catchallUser = "catchall@milanmueller.de";
  # Receives mails fetchmail cannot deliver (instead of bouncing to the sender = backscatter)
  postmaster = "mail@milanmueller.de";

  image = pkgs.dockerTools.buildLayeredImage {
    name = "fetchmail";
    tag = "nix";
    contents = [
      pkgs.fetchmail
      pkgs.cacert
      pkgs.dockerTools.fakeNss # /etc/passwd: fetchmail refuses to run for an unknown uid
    ];
    config.Env = [ "HOME=/data" ]; # pid file lives in $HOME (persistent bind mount)
    config.Cmd = [
      "${pkgs.fetchmail}/bin/fetchmail"
      "--nodetach"
      "-v"
      "-f"
      "/config/fetchmailrc"
    ];
  };
in
{
  sops.secrets."fetchmail/catchall_password" = { };

  # Rendered at activation (contains the password); fetchmail requires mode <= 0710
  sops.templates."fetchmailrc" = {
    mode = "0600";
    content = ''
      set daemon 600
      set idfile "/data/idfile"
      set no bouncemail
      set postmaster "${postmaster}"

      poll ${imapHost} proto imap
        port 993 # the image has no /etc/services, so "imaps" can't be resolved
        envelope "Envelope-to:"
        localdomains milanmueller.de
        user "${catchallUser}" there with password "${config.sops.placeholder."fetchmail/catchall_password"}" is * here
        ssl
        sslcertck
        sslcertfile "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
        idle
        keep
        no rewrite
        smtpaddress mail.milanmueller.de # EHLO name; Stalwart rejects non-FQDN like "cafo"
        smtphost 127.0.0.1/${toString webParams.internalPorts.stalwartSmtp}
    '';
  };

  systemd.tmpfiles.rules = [
    "d ${webParams.webdata}/fetchmail 0700 root root -"
  ];

  virtualisation.oci-containers.containers."fetchmail" = {
    image = "fetchmail:nix";
    imageFile = image;
    volumes = [
      "${config.sops.templates."fetchmailrc".path}:/config/fetchmailrc:ro"
      "${webParams.webdata}/fetchmail:/data"
    ];
    # reach Stalwart's loopback-published SMTP port
    extraOptions = [ "--network=host" ];
  };

  systemd.services.podman-fetchmail = {
    after = [ "podman-stalwart.service" ];
    startLimitIntervalSec = 0;
    serviceConfig.RestartSec = 30;
  };
}
