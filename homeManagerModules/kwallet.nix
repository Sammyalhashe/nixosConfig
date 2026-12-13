{
  config,
  lib,
  pkgs,
  ...
}:
let
  kwriteconfig = "${pkgs.kdePackages.kconfig}/bin/kwriteconfig6";
  walletDir = "${config.xdg.dataHome}/kwalletd";
  legacyWalletDir = "${config.home.homeDirectory}/.local/share/kwalletd";
in
{
  # KWallet is the Secret Service apps like the Nextcloud client store their
  # login in; with it off they ask again every session.
  home.activation.enableKwallet = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${kwriteconfig} --file kwalletrc --group Wallet --key Enabled true
    run ${kwriteconfig} --file kwalletrc --group org.freedesktop.secrets --key apiEnabled true

    # pam_kwallet may look in ~/.local/share while kwalletd uses XDG_DATA_HOME;
    # one directory for both. The first run sets the old wallets aside.
    if [ ! -L "${legacyWalletDir}" ]; then
      if [ -e "${legacyWalletDir}" ]; then run mv "${legacyWalletDir}" "${legacyWalletDir}.bak"; fi
      if [ -e "${walletDir}" ]; then run mv "${walletDir}" "${walletDir}.bak"; fi
      run mkdir -p "${walletDir}" "$(dirname "${legacyWalletDir}")"
      run ln -s "${walletDir}" "${legacyWalletDir}"
    fi
  '';
}
