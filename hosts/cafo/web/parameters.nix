{
  webdata = "/persist/webdata"; # must be on a persistent dataset, / is rolled back on boot
  webdataSysGroup = "webdata";
  internalPorts = {
    ttyd = 1080;
    authelia = 2080;
    mealie = 3080;
    stalwart = 4080; # Stalwart admin/JMAP HTTP listener (container :8080)
    stalwartSmtp = 2525; # Stalwart SMTP (container :25), loopback only, used by fetchmail
    bulwark = 5080; # Bulwark webmail (container :3000)
  };
}
