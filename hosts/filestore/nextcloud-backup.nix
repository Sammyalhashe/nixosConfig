{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.host;
  podman = "${pkgs.podman}/bin/podman";
  dumpDir = "/var/backup/nextcloud-db";
in
{
  config = lib.mkIf cfg.enableNextcloudBackup {
    # Reached over the tailnet, because the NAS has no public IP and QuickConnect
    # cannot carry SFTP. Run `sudo tailscale up` once on filestore to join it.
    services.tailscale.enable = true;

    sops.secrets.nas_tailnet = { };
    sops.secrets.nextcloud_backup_password = { };
    sops.secrets.nextcloud_backup_ssh_key = { };

    sops.templates."nextcloud-backup-repo".content =
      "sftp:backup-filestore@${config.sops.placeholder.nas_tailnet}:/nextcloud-backup";

    # Matched on the remote user so the NAS hostname stays out of the Nix store.
    programs.ssh.extraConfig = ''
      Match user backup-filestore
        IdentityFile ${config.sops.secrets.nextcloud_backup_ssh_key.path}
        IdentitiesOnly yes
        StrictHostKeyChecking accept-new
    '';

    services.restic.backups.nextcloud = {
      initialize = true;
      repositoryFile = config.sops.templates."nextcloud-backup-repo".path;
      passwordFile = config.sops.secrets.nextcloud_backup_password.path;

      # The live Postgres directory (/nextcloud/db) is not crash-consistent, so
      # the dump below stands in for it. Files are read after the dump, so they
      # are never older than the DB; run `occ files:scan --all` after a restore.
      paths = [
        "/nextcloud"
        dumpDir
      ];
      exclude = [ "/nextcloud/db" ];

      backupPrepareCommand = ''
        mkdir -p ${dumpDir}
        ${podman} exec nextcloud-db pg_dump -U nextcloud --clean --if-exists nextcloud \
          > ${dumpDir}/nextcloud.sql.tmp
        mv ${dumpDir}/nextcloud.sql.tmp ${dumpDir}/nextcloud.sql
      '';

      pruneOpts = [
        "--keep-daily 7"
        "--keep-weekly 4"
        "--keep-monthly 6"
      ];

      timerConfig = {
        OnCalendar = "03:30";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };

    systemd.services.restic-backups-nextcloud = {
      after = [
        "podman-nextcloud-db.service"
        "tailscaled.service"
      ];
      requires = [ "podman-nextcloud-db.service" ];
    };
  };
}
