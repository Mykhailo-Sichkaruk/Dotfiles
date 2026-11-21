{ pkgs, ... }:

{
  services.netdata = {
    enable = true;
    package = pkgs.netdataCloud;
    config.web."bind to" = "127.0.0.1";
  };
}
