# Aelkyr (alpha): the game runs as the compose project "aelkyr-prod" of the repository 0nyr/aelkyr-docker,
# checked out under /srv/aelkyr/aelkyr-docker. This module gives it its secrets, its directories, a unit that
# starts it after Docker, and its Caddy site. The images are built off the server and loaded with "docker load".
# Written to move as one piece to a dedicated machine later: nothing here depends on the other sites.
{ config, inputs, lib, pkgs, ... }:
let
  root = "/srv/aelkyr";
  repo = "${root}/aelkyr-docker";
  host = "aelkyr.onyr.net";
  port = 8095;
  # Tag printed by "tools/prod build": <commit of the game>-<commit of aelkyr-docker>. Changed at each deployment.
  imageTag = "9ca3430ac-7a3ffbf";
  # The send-only mail service of the host (modules/server/mail.nix), seen from the container.
  mailerDsn = "smtp://host.docker.internal:25";
  docker = config.virtualisation.docker.package;
  secretNames = [
    "aelkyr_app_secret"
    "aelkyr_db_password"
    "aelkyr_db_root_password"
    "aelkyr_mercure_jwt_secret"
    "aelkyr_hook_token"
    "aelkyr_webpush_public"
    "aelkyr_webpush_private"
  ];
  secret = name: config.sops.placeholder.${name};
in
{
  sops.secrets = lib.genAttrs secretNames (_: {
    sopsFile = "${inputs.nixos-secrets}/aelkyr.yaml";
  });

  # The env file of tools/prod (AELKYR_ENV_FILE). Plain KEY=value lines, read by root only.
  sops.templates."aelkyr.env" = {
    mode = "0400";
    content = ''
      AELKYR_TAG=${imageTag}
      AELKYR_HOST=${host}
      AELKYR_PUBLIC_URL=https://${host}
      AELKYR_PORT=${toString port}
      AELKYR_BACKUP_DIR=${root}/backups
      AELKYR_BACKUP_TIME=23:30
      AELKYR_BACKUP_KEEP_DAYS=7
      AELKYR_DOCUMENTS_DIR=${root}/documents
      MAILER_DSN=${mailerDsn}
      DB_NAME=aelkyr
      DB_USER=aelkyr
      APP_SECRET=${secret "aelkyr_app_secret"}
      DB_PASSWORD=${secret "aelkyr_db_password"}
      DB_ROOT_PASSWORD=${secret "aelkyr_db_root_password"}
      MERCURE_JWT_SECRET=${secret "aelkyr_mercure_jwt_secret"}
      WEBPUSH_PUBLIC=${secret "aelkyr_webpush_public"}
      WEBPUSH_PRIVATE=${secret "aelkyr_webpush_private"}
      GITLAB_HOOK_TOKEN=${secret "aelkyr_hook_token"}
    '';
  };

  # The containers write the backups as uid 1000. The legal pages are read-only for them.
  systemd.tmpfiles.rules = [
    "d ${root}            0755 onyr users - -"
    "d ${root}/backups    0700 onyr users - -"
    "d ${root}/documents  0755 onyr users - -"
  ];

  # Docker restarts the containers by itself (restart: unless-stopped). This unit brings the project up in the
  # right order after a boot or a deployment, and does nothing until the checkout exists.
  systemd.services.aelkyr = {
    description = "Aelkyr game (compose project aelkyr-prod)";
    wantedBy = [ "multi-user.target" ];
    after = [ "docker.service" "network-online.target" ];
    requires = [ "docker.service" ];
    wants = [ "network-online.target" ];
    unitConfig.ConditionPathExists = "${repo}/tools/prod";
    path = [ docker pkgs.bash ];
    environment.AELKYR_ENV_FILE = config.sops.templates."aelkyr.env".path;
    restartTriggers = [ config.sops.templates."aelkyr.env".content ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      WorkingDirectory = repo;
      ExecStart = "${repo}/tools/prod up";
      ExecStop = "${repo}/tools/prod down";
      TimeoutStartSec = "10min";
      TimeoutStopSec = "3min";
    };
  };

  # From docker/prod/site.caddy of aelkyr-docker. No HSTS for the alpha, as for the other sites.
  services.caddy.virtualHosts.${host}.extraConfig = ''
    @forbidden {
      path_regexp ^/(_profiler|_wdt|_error)(/|$)|/\.
      not path /.well-known/mercure /.well-known/acme-challenge/*
    }
    respond @forbidden 404

    header {
      X-Content-Type-Options "nosniff"
      X-Frame-Options "SAMEORIGIN"
      Referrer-Policy "strict-origin-when-cross-origin"
      -Server
    }

    reverse_proxy 127.0.0.1:${toString port} {
      flush_interval -1
      header_up -X-Forwarded-Port
      header_up -X-Forwarded-Prefix
      header_up -Forwarded
    }
  '';
}
