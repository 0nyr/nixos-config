# Send-only mail for the services of this server. Postfix accepts mail from the loopback and from the container
# networks listed below, signs it with DKIM and delivers it straight to the recipients over IPv4.
# Nothing is received: port 25 stays closed on the public interface and no domain is delivered locally.
#
# DNS needed for each sender domain (Cloudflare, zone onyr.net):
#   SPF    TXT <domain>                        "v=spf1 ip4:<address of this server> -all"
#   DKIM   TXT <selector>._domainkey.<domain>  the content of /var/lib/opendkim/keys/<selector>.txt
# The reverse DNS of the address must be the server name below, and that name must resolve to the address.
{ config, lib, pkgs, ... }:
let
  serverName = "zynzen.onyr.net";
  # Domains that appear in the From address of the mails sent from here.
  senderDomains = [ "aelkyr.onyr.net" ];
  selector = "zynzen1";
  # Container networks allowed to hand mail over. Each one is a fixed bridge of a compose project.
  clients = [
    { bridge = "br-aelkyr"; subnet = "172.30.95.0/24"; }
  ];
  subnets = map (c: c.subnet) clients;
  milter = "inet:8891@127.0.0.1";
in
{
  services.postfix = {
    enable = true;
    settings.main = {
      myhostname = serverName;
      myorigin = serverName;
      mydestination = [ ];
      local_transport = "error:this server does not receive mail";
      inet_interfaces = "all";
      inet_protocols = "ipv4";
      mynetworks = [ "127.0.0.0/8" ] ++ subnets;
      smtpd_relay_restrictions = [ "permit_mynetworks" "reject" ];
      smtpd_recipient_restrictions = [ "permit_mynetworks" "reject" ];
      disable_vrfy_command = true;
      smtp_tls_security_level = "may";
      smtpd_milters = [ "inet:127.0.0.1:8891" ];
      non_smtpd_milters = [ "inet:127.0.0.1:8891" ];
      # A stopped signer must not block the mails. SPF alone still satisfies DMARC.
      milter_default_action = "accept";
    };
  };

  services.opendkim = {
    enable = true;
    socket = milter;
    domains = "csl:${lib.concatStringsSep "," senderDomains}";
    inherit selector;
    settings = {
      Mode = "s";
      Canonicalization = "relaxed/relaxed";
      OversignHeaders = "From";
      # Mail handed over by the containers is ours to sign, not only mail from the loopback.
      InternalHosts = "csl:${lib.concatStringsSep "," ([ "127.0.0.1" ] ++ subnets)}";
    };
  };

  # The module of nixpkgs creates the key with the default size of opendkim-genkey. Create it first, 2048 bits.
  systemd.services.opendkim.preStart = lib.mkBefore ''
    if ! test -f "${config.services.opendkim.keyPath}/${selector}.private"; then
      ( cd "${config.services.opendkim.keyPath}" && ${pkgs.opendkim}/bin/opendkim-genkey -b 2048 -s ${selector} -d ${builtins.head senderDomains} )
    fi
  '';

  # Port 25 is reachable from the listed container bridges only, never from the public interface.
  networking.firewall.interfaces = lib.listToAttrs (map (c: {
    name = c.bridge;
    value.allowedTCPPorts = [ 25 ];
  }) clients);
}
