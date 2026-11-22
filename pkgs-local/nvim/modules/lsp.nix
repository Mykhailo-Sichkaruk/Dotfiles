{
  lib,
  nixTools,
  pkgs-unstable,
  jscpd,
  jscpdClient,
  ...
}:
{
  lsp.servers.jscpd = {
    enable = true;
    package = jscpd;
    config = {
      cmd = [
        "${jscpd}/bin/jscpd"
        "--lsp"
        "--lsp-analyses"
        "clones,semantic"
        "--semantic-url"
        jscpdClient.url
        "--semantic-model"
        jscpdClient.model
      ];
      root_markers = [
        ".jscpd.json"
        ".git"
      ];
      workspace_required = true;
    };
  };

  plugins.lsp = {
    enable = true;
    inlayHints = true;
    capabilities = ''
      capabilities = require("cmp_nvim_lsp").default_capabilities(capabilities)
    '';
    onAttach = ''
      if client.name == "ts_ls" or client.name == "tsgo" then
        client.server_capabilities.documentFormattingProvider = false
      end

      local map = function(keys, func, desc)
        vim.keymap.set("n", keys, func, { buffer = bufnr, desc = "LSP: " .. desc })
      end

      map("gD", vim.lsp.buf.declaration, "Go to declaration")
      map("gd", vim.lsp.buf.definition, "Go to definition")
      map("gI", vim.lsp.buf.implementation, "Go to implementation")
      map("gr", vim.lsp.buf.references, "List references")
      map("K", function()
        vim.lsp.buf.hover({ border = "rounded" })
      end, "Hover documentation")
      map("<F2>", vim.lsp.buf.rename, "Rename symbol")
      map("<leader>a", vim.lsp.buf.code_action, "Code action")
      map("<leader>e", vim.diagnostic.open_float, "Line diagnostics")
      map("[d", vim.diagnostic.goto_prev, "Previous diagnostic")
      map("]d", vim.diagnostic.goto_next, "Next diagnostic")
      map("<leader>dq", vim.diagnostic.setloclist, "Diagnostics to loclist")
    '';

    servers = {
      # Project-local .nvim.lua files enable these using tools from the dev shell.
      rust_analyzer = {
        enable = true;
        package = null;
        cmd = [ "rust-analyzer" ];
        installCargo = false;
        installRustc = false;
        autostart = false;
      };

      jsonls = {
        enable = true;
        package = null;
        cmd = [
          "vscode-json-language-server"
          "--stdio"
        ];
        autostart = false;
      };

      eslint = {
        enable = true;
        packageFallback = true;
        settings.workingDirectory.mode = "auto";
      };

      graphql = {
        enable = true;
        package = null;
        cmd = [
          "graphql-lsp"
          "server"
          "-m"
          "stream"
        ];
        autostart = false;
      };

      lua_ls = {
        enable = true;
        package = null;
        cmd = [ "lua-language-server" ];
        autostart = false;
        settings.Lua = {
          completion.callSnippet = "Replace";
          diagnostics.globals = [ "vim" ];
          telemetry.enable = false;
          workspace.checkThirdParty = false;
        };
      };

      nixd = {
        enable = true;
        package = nixTools.nixd;
        packageFallback = true;
      };

      ruff = {
        enable = true;
        package = null;
        cmd = [
          "ruff"
          "server"
        ];
        autostart = false;
        filetypes = [ "python" ];
        rootMarkers = [
          "pyproject.toml"
          "ruff.toml"
          ".ruff.toml"
          ".git"
        ];
      };

      tsgo = {
        enable = true;
        package = pkgs-unstable.typescript;
        cmd = [
          "${pkgs-unstable.typescript}/bin/tsc"
          "--lsp"
          "--stdio"
        ];
        settings.typescript.inlayHints = {
          variableTypes.enabled = false;
          parameterTypes.enabled = false;
          propertyDeclarationTypes.enabled = false;
          functionLikeReturnTypes.enabled = false;
        };

        filetypes = lib.mkForce [
          "javascript"
          "javascriptreact"
          "typescript"
          "typescriptreact"
        ];
      };
    };
  };
}
