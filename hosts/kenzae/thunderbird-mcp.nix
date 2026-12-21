{ pkgs, ... }:
let
  rev = "7aa257345dfdfe8f62064630d428bb859b0ce40e";
  id = "thunderbird-mcp@tkasperczyk.dev";
  mcp = pkgs.stdenvNoCC.mkDerivation {
    pname = "thunderbird-mcp";
    version = "0.11.0";
    src = pkgs.fetchurl {
      name = "source";
      url = "https://codeload.github.com/TKasperczyk/thunderbird-mcp/tar.gz/${rev}";
      hash = "sha256-AXN2Pw8YnXKyQKZeMs4VVYlHonRLZUEVvJNtlOD86gQ=";
    };
    unpackPhase = "tar xzf $src --strip-components=1";
    nativeBuildInputs = [ pkgs.zip pkgs.makeWrapper ];
    # Agents obtain one-time approval in chat. The server cannot verify it.
    # Exclude scheduling, calendar invitations and moves into the Outbox.
    patchPhase = ''
      sed -i '/"update_url":/d' extension/manifest.json
      # Distinguish this policy build from the earlier review-only XPI.
      substituteInPlace extension/manifest.json \
        --replace-fail '"version": "0.11.0"' '"version": "0.11.0.1"'
      substituteInPlace extension/mcp_server/api.js \
        --replace-fail 'function resolveSendLaterSchedule(sendAt) {' 'function resolveSendLaterSchedule(sendAt) {
          if (sendAt != null) return { error: "Scheduled delivery is disabled on Kenzae. Omit sendAt." };' \
        --replace-fail 'function isToolEnabled(toolName) {' 'function isToolEnabled(toolName) {
          if (!["listAccounts", "listFolders", "searchMessages", "getMessage",
                "getMessages", "getMessageHeaders", "batchGetMessageHeaders",
                "searchByThread", "searchAttachments", "getRecentMessages",
                "displayMessage", "dryRunCompose", "sendMail", "replyToMessage", "forwardMessage",
                "saveDraft", "updateDraft"].includes(toolName)) return false;'
    '';
    installPhase = ''
      install -Dm644 mcp-bridge.cjs "$out/lib/mcp-bridge.cjs"
      makeWrapper ${pkgs.nodejs}/bin/node "$out/bin/thunderbird-mcp" \
        --add-flags "$out/lib/mcp-bridge.cjs"
      cd extension
      zip -Xqr "$out/thunderbird-mcp.xpi" .
    '';
  };
in {
  system.build.thunderbirdMcp = mcp;
  environment.systemPackages = [ mcp ];
  programs.thunderbird = {
    enable = true;
    preferences."extensions.thunderbird-mcp.blockSkipReview" = false;
    preferencesStatus = "locked";
    policies.ExtensionSettings."${id}" = {
      installation_mode = "normal_installed";
      install_url = "file://${mcp}/thunderbird-mcp.xpi";
      updates_disabled = true;
    };
  };
}
