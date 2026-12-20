# pc2: AMD Ryzen 9 9950X3D / RTX 5080 / ZHITAI TiPlus9100 2TB (nvme0n1)
{
  config,
  lib,
  pkgs,
  modulesPath,
  ...
}:

let
  # Bluetooth firmware of the MT7927 (MT6639) combo module. The mainline
  # btmtk driver requests mediatek/mt7927/BT_RAM_CODE_MT6639_2_1_hdr.bin, which
  # linux-firmware does not ship: the upstream MR !946 is still waiting for
  # MediaTek's redistribution confirmation. Without the file the driver fails
  # with -ENOENT and resets the USB device in an endless loop (~2/s). The blob
  # is extracted from the mtkwlan.dat container of ASUS's Windows driver
  # package with the extractor of jetm/mediatek-mt7927-dkms.
  mt7927BtFirmware = pkgs.stdenvNoCC.mkDerivation {
    pname = "mt7927-bt-firmware";
    version = "2025-07-09";
    dontUnpack = true;
    nativeBuildInputs = [ pkgs.python3 ];
    env = {
      asusDriver = pkgs.fetchurl {
        url = "https://dlcdnets.asus.com/pub/ASUS/mb/08WIRELESS/DRV_WiFi_MTK_MT7925_MT7927_TP_W11_64_V5603998_20250709R.zip";
        hash = "sha256-s3f/+iggi7FnGg6yGchMYvukzW+SFht05LCQlHYwfMg=";
      };
      extractFirmware = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/jetm/mediatek-mt7927-dkms/master/extract_firmware.py";
        hash = "sha256-5k/1cm7OPi4wRd1Sd6XorNbxRPLVwihzjP6x2OPIpY4=";
      };
    };
    buildPhase = ''
      runHook preBuild
      python3 "$extractFirmware" "$asusDriver" firmware/
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm644 firmware/BT_RAM_CODE_MT6639_2_1_hdr.bin \
        "$out/lib/firmware/mediatek/mt7927/BT_RAM_CODE_MT6639_2_1_hdr.bin"
      runHook postInstall
    '';
    # Redistribution is unconfirmed; same category as the vendor-only blobs.
    meta.license = lib.licenses.unfreeFirmware;
  };
in
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  fileSystems."/" = {
    device = "none";
    fsType = "tmpfs";
    options = [
      "defaults"
      "size=4G"
      "mode=755"
    ];
  };

  fileSystems."/nix" = {
    device = "/dev/disk/by-uuid/5e0d1251-162d-4749-a021-6c463d082539";
    fsType = "btrfs";
    options = [ "subvol=@nix" "compress-force=zstd" ];
  };

  fileSystems."/home" = {
    device = "/dev/disk/by-uuid/5e0d1251-162d-4749-a021-6c463d082539";
    fsType = "btrfs";
    options = [ "subvol=@home" "compress-force=zstd" ];
  };

  fileSystems."/persist" = {
    device = "/dev/disk/by-uuid/5e0d1251-162d-4749-a021-6c463d082539";
    fsType = "btrfs";
    neededForBoot = true;
    options = [ "subvol=@persist" "compress-force=zstd" ];
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/E0E9-9338";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };

  swapDevices = [
    { device = "/dev/disk/by-uuid/06d2e607-d80b-4a33-8a59-fab49a506110"; }
  ];

  hardware.firmware = [
    pkgs.linux-firmware
    mt7927BtFirmware
  ];
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
