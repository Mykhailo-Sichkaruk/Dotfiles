_:

{
  services.autorandr =
    let
      laptopEdid = builtins.concatStringsSep "" [
        "00ffffffffffff0030ae5990000000001f1f0104a52213780754a5a7544c9b26"
        "0f50540000000101010101010101010101010101010147798018713860403020"
        "360058c21000001a000000000000000000000000000000000000000000fd003c"
        "a5c1c128010a202020202020000000fe004c454e313536464844202020200056"
      ];

      samsungEdid = builtins.concatStringsSep "" [
        "00ffffffffffff004c2d107643344130ffff0103803c22782a94e5a6574da326"
        "0a5054254b00714f810081c081809500a9c0b3000101565e00a0a0a029503020"
        "350055512100001a000000fd0032641e973c000a202020202020000000fc004c"
        "53323744363078550a202020000000ff00484b32593730303939350a20200171"
        "020332f14790401f041303122309070783010000e2004fe305c00067030c0010"
        "00b84467d85dc401788000e60605015a5a005aa000a0a0a04650302035005551"
        "2100001a023a801871382d40582c450055512100001e00000000000000000000"
        "00000000000000000000000000000000000000000000000000000000000000f0"
      ];

      samsung5Edid = builtins.concatStringsSep "" [
        "00ffffffffffff004c2d107643344130ffff0103803c22782a94e5a6574da326"
        "0a5054254b00714f810081c081809500a9c0b3000101565e00a0a0a029503020"
        "350055512100001a000000fd0032641e973c000a202020202020000000fc004c"
        "53323744363078550a202020000000ff00484b32593530303531380a2020017c"
        "020332f14790401f041303122309070783010000e2004fe305c00067030c0010"
        "00b84467d85dc401788000e60605015a5a005aa000a0a0a04650302035005551"
        "2100001a023a801871382d40582c450055512100001e00000000000000000000"
        "00000000000000000000000000000000000000000000000000000000000000f0"
      ];

      samsung7Edid = builtins.concatStringsSep "" [
        "00ffffffffffff004c2d107643344130ffff0103803c22782a94e5a6574da326"
        "0a5054254b00714f810081c081809500a9c0b3000101565e00a0a0a029503020"
        "350055512100001a000000fd0032641e973c000a202020202020000000fc004c"
        "53323744363078550a202020000000ff00484b32593730313032350a20200180"
        "020332f14790401f041303122309070783010000e2004fe305c00067030c0010"
        "00b84467d85dc401788000e60605015a5a005aa000a0a0a04650302035005551"
        "2100001a023a801871382d40582c450055512100001e00000000000000000000"
        "00000000000000000000000000000000000000000000000000000000000000f0"
      ];

      samsung8Edid = builtins.concatStringsSep "" [
        "00ffffffffffff004c2d107643344130ffff0103803c22782a94e5a6574da326"
        "0a5054254b00714f810081c081809500a9c0b3000101565e00a0a0a029503020"
        "350055512100001a000000fd0032641e973c000a202020202020000000fc004c"
        "53323744363078550a202020000000ff00484b32593630303539320a20200179"
        "020332f14790401f041303122309070783010000e2004fe305c00067030c0010"
        "00b84467d85dc401788000e60605015a5a005aa000a0a0a04650302035005551"
        "2100001a023a801871382d40582c450055512100001e00000000000000000000"
        "00000000000000000000000000000000000000000000000000000000000000f0"
      ];

      samsung19Edid = builtins.concatStringsSep "" [
        "00ffffffffffff004c2d7271513245301d200103803c22782a2f95a9544ca326"
        "0f5054bfef80b300810081c081809500a9c0714f0101d97600a0a0a034503020"
        "350055512100001a000000fd00324b1e701f000a202020202020000000fc004c"
        "53323741363030550a202020000000ff00484e4d543730313133330a202001b0"
        "020323f146901f041303122309070783010000e305c00067030c001000b83ee3"
        "060501023a801871382d40582c450055512100001e023a80d072382d40102c45"
        "8055512100001e011d007251d01e206e28550055512100001e565e00a0a0a029"
        "503020350055512100001a8c0ad08a20e02d10103e96005551210000180000b2"
      ];

      lgEdid = builtins.concatStringsSep "" [
        "00ffffffffffff001e6d965ca0bf07000c230103803c2278ea8cb5af4f43ab26"
        "0e5054210800d1c06140010101010101010101010101efe700a0a0a04c503020"
        "350055502100001a000000fd0030901ee63c000a202020202020000000fc004c"
        "4720554c545241474541520a000000ff003531324e544c4545583830380a0154"
        "020350f1230907074d100403011f13123f5d5e5f6061830100006d030c001000"
        "b83c20006001020367d85dc401788003e30f00186d1a0000020130900004614c"
        "614ce2006ae305c000e606050161614f6fc200a0a0a055503020350055502100"
        "001a565e00a0a0a029503020350055502100001a0000000000000000000000a1"
      ];

      laptop = {
        enable = true;
        primary = true;
        mode = "1920x1080";
        rate = "120.00";
      };

      mkSamsungProfile =
        {
          edid,
          rate ? "99.95",
        }:
        {
          fingerprint = {
            eDP = laptopEdid;
            HDMI-A-0 = edid;
          };

          config = {
            eDP = laptop // {
              position = "0x1440";
            };

            HDMI-A-0 = {
              enable = true;
              primary = false;
              mode = "2560x1440";
              inherit rate;
              position = "0x0";
            };
          };
        };
    in
    {
      enable = true;
      matchEdid = true;

      profiles = {
        laptop-internal = {
          fingerprint."eDP-1-0" = laptopEdid;

          config."eDP-1-0" = laptop // {
            position = "0x0";
          };
        };

        home-ls-ultragear = {
          fingerprint = {
            "eDP-1-0" = laptopEdid;
            "HDMI-A-1-0" = lgEdid;
          };

          config = {
            "eDP-1-0" = laptop // {
              position = "0x1440";
            };

            "HDMI-A-1-0" = {
              enable = true;
              primary = false;
              mode = "2560x1440";
              rate = "143.99";
              position = "0x0";
            };
          };
        };

        ynet-samsung-2 = {
          fingerprint = {
            "eDP-1-0" = laptopEdid;
            "HDMI-A-1-0" = samsungEdid;
          };

          config = {
            "eDP-1-0" = laptop // {
              position = "0x1440";
            };

            "HDMI-A-1-0" = {
              enable = true;
              primary = false;
              mode = "2560x1440";
              rate = "99.95";
              position = "0x0";
            };
          };
        };

        ynet-samsung-5 = mkSamsungProfile { edid = samsung5Edid; };
        ynet-samsung-7 = mkSamsungProfile { edid = samsung7Edid; };
        ynet-samsung-8 = mkSamsungProfile { edid = samsung8Edid; };
        ynet-samsung-19 = mkSamsungProfile {
          edid = samsung19Edid;
          rate = "74.97";
        };
      };
    };
}
