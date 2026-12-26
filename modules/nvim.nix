{ inputs, lib, ... }:

{
  forwardTo.homeManager.nvf = { module, ... }: { options, ... }: {
    config = lib.optionalAttrs (options.programs ? nvf) {
      programs.nvf.settings.imports = [ module ];
    };
  };

  flake.aspects.nvim.homeManager =
    { config, lib, ... }:
    {
      imports = [ inputs.nvf.homeModules.default ];

      programs.nvf = {
        enable = true;
        defaultEditor = true;
        settings = {
          _module.args.homeProfile = config.home.profileDirectory;
          vim.utility.yazi-nvim.enable = config.programs.yazi.enable;
          vim.keymaps = lib.optional config.programs.lazygit.enable {
            mode = "n";
            key = "<leader>gg";
            # Don't override Home Manager's LazyGit theme.
            action = "function() Snacks.lazygit({ configure = false }) end";
            lua = true;
            silent = true;
            desc = "Open LazyGit";
          };
        };
      };
    };

  flake.aspects.nvim.nvf =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (config) vim;
      neoTreeWidth = "math.max(30, math.min(40, math.floor(vim.o.columns * 0.2)))";
      filler-begone = pkgs.vimUtils.buildVimPlugin {
        pname = "filler-begone.nvim";
        version = inputs.filler-begone.lastModifiedDate;
        src = inputs.filler-begone;
        # Allow a small EOF margin in the plugin's pre-draw calculation, without a WinScrolled jump.
        postPatch = ''
          substituteInPlace lua/filler-begone.lua \
            --replace-fail 'local win_height = math.min(vim.fn.winheight(win), line_count)' \
            'local height = vim.fn.winheight(win)
            local padding = math.min(vim.g.filler_begone_padding or 0, math.floor(height / 2))
            local win_height = math.min(height - padding, line_count)'
        '';
      };
    in
    {
      vim = {
        viAlias = true;
        vimAlias = true;

        options = {
          shiftwidth = 2;
          tabstop = 2;
          scrolloff = 5;
          mousescroll = "ver:1,hor:6";
          cursorline = true;
          cursorlineopt = "both";
          cmdheight = 0;
          laststatus = 3;
          showmode = false;
          showcmdloc = "statusline";
          # nvim-ufo folds by itself, so everything starts unfolded
          foldlevel = 99;
          foldlevelstart = 99;
          # "blank" would save the empty windows of the file tree and outline
          sessionoptions = "buffers,curdir,folds,tabpages,winsize,localoptions";
        };

        # Share the nixpkgs dependencies of CodeDiff and Yazi with nvf's Neo-tree.
        pluginOverrides = {
          inherit (pkgs.vimPlugins) nui-nvim plenary-nvim;
        };

        globals.filler_begone_padding = 5;
        startPlugins = [
          pkgs.vimPlugins.github-nvim-theme
          filler-begone
        ];
        luaConfigRC.theme = lib.nvim.dag.entryBefore [ "pluginConfigs" "lazyConfigs" ] ''
          require("github-theme").setup({
            specs = {
              github_dark_default = {
                -- Use GitHub's function purple instead of diagnostic-like red.
                syntax = {
                  keyword = "syntax.func",
                  conditional = "syntax.func",
                  statement = "syntax.func",
                  preproc = "syntax.func",
                  builtin1 = "syntax.func",
                },
              },
            },
            groups = {
              github_dark_default = {
                RainbowDelimiterRed = { fg = "palette.pink.bright" },
                RainbowDelimiterYellow = { fg = "palette.yellow.bright" },
                RainbowDelimiterBlue = { fg = "palette.blue.bright" },
                RainbowDelimiterOrange = { fg = "palette.orange" },
                RainbowDelimiterGreen = { fg = "palette.green.bright" },
                RainbowDelimiterViolet = { fg = "palette.magenta.bright" },
                RainbowDelimiterCyan = { fg = "palette.cyan" },
              },
            },
          })
          vim.cmd.colorscheme("github_dark_default")
        '';

        highlight = {
          TreesitterContext.link = "CursorLine";
          TabLineSel.link = "Normal"; # Barbar uses this for the active buffer.

          "@string.special.symbol.elixir".link = "@property";
          "@constructor.gleam".link = "@constant";
          "@constant.builtin.gleam".link = "@constructor.gleam"; # Ok, Error
        };

        # Apply personal hooks and mappings after nvf's plugin defaults.
        autocmds = lib.mkAfter [
          {
            event = [
              "FocusGained"
              "BufEnter"
              "CursorHold"
            ];
            command = "if mode() != 'c' | checktime | endif";
            desc = "Reload files changed outside of nvim";
          }
          {
            event = [ "VimEnter" ];
            nested = true;
            callback = lib.generators.mkLuaInline ''
              function()
                -- `nvim` without arguments reopens what was open in this directory, as IDEA does
                if vim.fn.argc() == 0 and not vim.g.started_with_stdin then
                  require("lz.n").trigger_load("persisted")
                  require("persisted").load()
                end
              end
            '';
            desc = "Restore the session of the directory";
          }
          {
            event = [ "BufReadPost" ];
            callback = lib.generators.mkLuaInline ''
              function(args)
                -- commit and rebase messages are fresh files every time
                local name = vim.fs.basename(vim.api.nvim_buf_get_name(args.buf))
                if name == "COMMIT_EDITMSG" or name == "git-rebase-todo" or name:match("%.jjdescription$") then
                  return
                end
                local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
                if mark[1] > 1 and mark[1] <= vim.api.nvim_buf_line_count(args.buf) then
                  pcall(vim.api.nvim_win_set_cursor, 0, mark)
                end
              end
            '';
            desc = "Open files where they were left";
          }
          {
            event = [ "VimResized" ];
            callback = lib.generators.mkLuaInline ''
              function()
                local width = ${neoTreeWidth}
                for _, win in ipairs(vim.api.nvim_list_wins()) do
                  local buf = vim.api.nvim_win_get_buf(win)
                  if vim.b[buf].neo_tree_position == "right" then
                    vim.api.nvim_win_set_width(win, width)
                  end
                end
              end
            '';
            desc = "Resize the Neo-tree sidebar with the terminal";
          }
        ];

        searchCase = "smart";
        undoFile.enable = true;

        clipboard = {
          enable = true;
          registers = "unnamedplus";
          providers.wl-copy.enable = pkgs.stdenv.hostPlatform.isLinux;
        };

        lsp = {
          enable = true;
          formatOnSave = true;
          inlayHints.enable = true;
          trouble.enable = true;
        };

        languages = {
          enableTreesitter = true;
          enableFormat = vim.lsp.enable;
          enableExtraDiagnostics = vim.lsp.enable;

          bash.enable = true;
          json.enable = true;
          markdown.enable = true;
          nix.enable = true;
          toml.enable = true;
          yaml.enable = true;
        };

        treesitter.context = {
          enable = true;
          setupOpts = {
            mode = "topline";
            max_lines = "10%";
            min_window_height = 18;
            separator = null;
            multiline_threshold = 1;
            trim_scope = "outer";
          };
        };

        luaConfigRC.context-queries = lib.nvim.dag.entryAnywhere ''
          -- Keep JSON keys, not anonymous objects inside arrays.
          vim.treesitter.query.set("json", "context", "(pair) @context")

          -- Preserve Nix bindings and lambdas, but skip a multiline argument list starting with a lone "{".
          vim.treesitter.query.set("nix", "context", [[
            ((function_expression
              body: (_ (_) @context.end)) @context
              (#not-lua-match? @context "^{%s*\n"))

            (binding expression: (_ (_) @context.end)) @context
          ]])
        '';

        autocomplete.blink-cmp = {
          enable = true;
          setupOpts.completion.menu.draw = {
            # colorful-menu merges the label and its description into one label
            columns = lib.generators.mkLuaInline ''{ { "kind_icon" }, { "label", gap = 1 } }'';
            components.label = {
              text = lib.generators.mkLuaInline ''
                function(ctx)
                  return require("colorful-menu").blink_components_text(ctx)
                end
              '';
              highlight = lib.generators.mkLuaInline ''
                function(ctx)
                  return require("colorful-menu").blink_components_highlight(ctx)
                end
              '';
            };
          };
        };
        autopairs.nvim-autopairs.enable = true;
        binds.whichKey = {
          enable = true;
          register = {
            "<leader>b" = "+Buffer";
            "<leader>bm" = "+Move buffer";
            "<leader>bs" = "+Sort buffers";
          };
        };
        session.persisted = {
          enable = true;
          # one session per branch, the branch-less one is the fallback
          setupOpts.use_git_branch = true;
        };
        statusline.lualine = {
          enable = true;
          setupOpts = {
            options = {
              theme = "auto";
              globalstatus = true;
              section_separators = "";
              component_separators = "";
            };
            sections = {
              lualine_a = [ "mode" ];
              lualine_b = [ "branch" ];
              lualine_c = [
                {
                  "@1" = "filename";
                  path = 1; # relative to the working directory
                  symbols = {
                    modified = "●";
                    readonly = "ro";
                  };
                }
              ];
              lualine_x = [
                "%S" # pending keys, e.g. the first d in dd
                {
                  "@1" = "diagnostics";
                  sections = [
                    "error"
                    "warn"
                  ];
                }
              ];
              lualine_y = [ "location" ];
              lualine_z = [ ];
            };
          };
        };
        extraPlugins.barbar = {
          package = pkgs.vimPlugins.barbar-nvim;
          setup = ''
            require("barbar").setup({
              animation = false,
              auto_hide = 1,
              maximum_padding = 1,
              icons = {
                button = "×",
                modified = { button = "●" },
                diagnostics = {
                  [vim.diagnostic.severity.ERROR] = { enabled = true, icon = " " },
                },
              },
            })
          '';
        };
        treesitter.textobjects.enable = true;

        git = {
          gitlinker-nvim.enable = true;
          gitsigns.enable = true;
        };

        lazy.plugins."codediff.nvim" = {
          package = pkgs.vimPlugins.codediff-nvim;
          cmd = [ "CodeDiff" ];
          setupModule = "codediff";
          setupOpts = {
            diff = {
              cycle_hunks_across_files = true;
              disable_inlay_hints = false;
            };
            explorer = {
              view_mode = "tree";
              auto_open_on_cursor = true;
            };
            keymaps.view = {
              quit = [
                "q"
                "<leader>gq"
              ];
              next_file = "<Tab>";
              prev_file = "<S-Tab>";
            };
          };
        };

        fzf-lua.enable = true;
        extraPackages = lib.mkAfter [
          pkgs.fd
          pkgs.ripgrep
        ];

        filetree.neo-tree = {
          enable = true;
          setupOpts = {
            window = {
              position = "right";
              width = lib.generators.mkLuaInline "function() return ${neoTreeWidth} end";
            };
            auto_clean_after_session_restore = true;
            filesystem = {
              follow_current_file.enabled = true;
              filtered_items.hide_dotfiles = false;
            };
          };
        };

        # nvf's ui2 defaults still pass msg.msg.timeout and msg.cmd.height, removed in 0.13.
        luaConfigRC.ui2 = lib.nvim.dag.entryAnywhere ''
          vim.opt.messagesopt:append("timeout:1800")
          require("vim._core.ui2").enable({ msg = { targets = "msg" } })
        '';

        ui = {
          borders.enable = true;
          colorful-menu-nvim.enable = true;
          illuminate.enable = true;
          nvim-ufo.enable = true;
          # line length guide that shows up only when a line exceeds the limit
          smartcolumn = {
            enable = true;
            setupOpts = {
              colorcolumn = "100";
              custom_colorcolumn.python = "88";
            };
          };
        };

        visuals = {
          fidget-nvim.enable = true;
          indent-blankline.enable = true;
          nvim-web-devicons.enable = true;
          rainbow-delimiters.enable = true;
          satellite-nvim.enable = true;
        };

        utility = {
          snacks-nvim.enable = true;
          sleuth.enable = true;
          grug-far-nvim.enable = true;
          motion.flash-nvim.enable = true;
          outline.aerial-nvim = {
            enable = true;
            mappings.toggle = "<leader>o";
          };
        };

        luaConfigRC.autosave = lib.nvim.dag.entryAnywhere ''
          -- Like IDEA: save when the window loses focus and when typing stops for a while
          local group = vim.api.nvim_create_augroup("autosave", { clear = true })
          local idle_ms = 15000
          local timer = assert(vim.uv.new_timer())
          local skip_filetypes = { gitcommit = true, gitrebase = true, jjdescription = true }

          local function mtime(buf)
            local stat = vim.uv.fs_stat(vim.api.nvim_buf_get_name(buf))
            return stat and (stat.mtime.sec .. "." .. stat.mtime.nsec) or nil
          end

          -- FileChangedShellPost also fires when :checktime keeps a modified buffer.
          -- Only trust the timestamp of a file we actually read or wrote.
          vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
            group = group,
            callback = function(args)
              vim.b[args.buf].autosave_mtime = mtime(args.buf)
            end,
          })

          local function save(buf, format)
            if not vim.api.nvim_buf_is_valid(buf) then
              return
            end
            local bo = vim.bo[buf]
            if not (bo.modified and bo.modifiable and not bo.readonly and bo.buftype == "") then
              return
            end
            if skip_filetypes[bo.filetype] then
              return
            end
            -- :write would ask what to do with a file changed on disk (agents, git), which
            -- freezes the editor, so such a buffer is left to the user. New files are too
            local known = vim.b[buf].autosave_mtime
            if known == nil or known ~= mtime(buf) then
              return
            end
            -- formatting under the cursor while typing would move the text, so only the
            -- save on leaving the buffer or the window formats
            local previous = vim.b[buf].nvf_format_save
            if not format then
              vim.b[buf].nvf_format_save = false
            end
            pcall(vim.api.nvim_buf_call, buf, function()
              vim.cmd("silent! update")
            end)
            vim.b[buf].nvf_format_save = previous
          end

          local function save_all(format)
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
              save(buf, format)
            end
          end

          -- Let :update run BufWritePre (formatting) and BufWritePost (mtime tracking).
          vim.api.nvim_create_autocmd("FocusLost", {
            group = group,
            nested = true,
            callback = function()
              save_all(true)
            end,
          })
          vim.api.nvim_create_autocmd("BufLeave", {
            group = group,
            nested = true,
            callback = function(args)
              save(args.buf, true)
            end,
          })
          vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "TextChangedP" }, {
            group = group,
            callback = function()
              timer:start(idle_ms, 0, vim.schedule_wrap(function()
                save_all(false)
              end))
            end,
          })
        '';

        luaConfigRC.fzf-lua-ui-select = lib.nvim.dag.entryAnywhere ''
          -- code actions and other vim.ui.select lists in fzf-lua, loaded on first use
          vim.ui.select = function(...)
            require("lz.n").trigger_load("fzf-lua")
            require("fzf-lua").register_ui_select()
            return vim.ui.select(...)
          end
        '';

        luaConfigRC.diffopt = lib.nvim.dag.entryAnywhere ''
          -- histogram keeps moved blocks of code readable in diffs
          vim.opt.diffopt:append("algorithm:histogram")
        '';

        keymaps =
          let
            map = mode: key: action: desc: {
              inherit
                mode
                key
                action
                desc
                ;
              silent = true;
            };
            nmap = map "n";
            # with lua = true the action is an expression, so it is wrapped to run on the keypress
            lua =
              mode: key: action: desc:
              (map mode key "function() ${action} end" desc) // { lua = true; };
            textobject =
              key: query: desc:
              lua [ "x" "o" ] key ''
                require("nvim-treesitter-textobjects.select").select_textobject("${query}", "textobjects")
              '' desc;
            jump =
              key: fn: query: desc:
              lua [ "n" "x" "o" ] key ''
                require("nvim-treesitter-textobjects.move").${fn}("${query}", "textobjects")
              '' desc;
          in
          lib.mkAfter [
            # Navigation: results in a picker, as in IDEA
            (nmap "gd" "<cmd>FzfLua lsp_definitions<cr>" "Go to definition")
            (nmap "grr" "<cmd>FzfLua lsp_references<cr>" "References")
            (nmap "gri" "<cmd>FzfLua lsp_implementations<cr>" "Implementations")
            (nmap "grt" "<cmd>FzfLua lsp_typedefs<cr>" "Type definition")
            (nmap "gO" "<cmd>FzfLua lsp_document_symbols<cr>" "File structure")

            # Find
            (nmap "<leader>ff" "<cmd>FzfLua files<cr>" "Files")
            (nmap "<leader>fg" "<cmd>FzfLua live_grep<cr>" "Grep")
            (map [ "n" "x" ] "<leader>fw" "<cmd>FzfLua grep_cword<cr>" "Grep word under cursor")
            (nmap "<leader>fb" "<cmd>FzfLua buffers<cr>" "Buffers")
            (nmap "<leader>fo" "<cmd>FzfLua oldfiles<cr>" "Recent files")
            (nmap "<leader>fs" "<cmd>FzfLua lsp_live_workspace_symbols<cr>" "Symbols in project")
            (nmap "<leader>fd" "<cmd>FzfLua diagnostics_document<cr>" "Diagnostics in file")
            (nmap "<leader>fD" "<cmd>FzfLua diagnostics_workspace<cr>" "Diagnostics in project")
            (nmap "<leader>fr" "<cmd>FzfLua resume<cr>" "Resume last search")
            (nmap "<leader>fh" "<cmd>FzfLua helptags<cr>" "Help")
            (nmap "<leader>fk" "<cmd>FzfLua keymaps<cr>" "Keymaps")
            (nmap "<leader>fvf" "<cmd>FzfLua git_files<cr>" "Git files")
            (nmap "<leader>fvs" "<cmd>FzfLua git_status<cr>" "Git status")
            (nmap "<leader>fvc" "<cmd>FzfLua git_commits<cr>" "Git commits")
            (nmap "<leader>fvb" "<cmd>FzfLua git_branches<cr>" "Git branches")
            (nmap "<leader>fvx" "<cmd>FzfLua git_stash<cr>" "Git stash")

            # Call and type hierarchy
            (lua "n" "<leader>ii" "vim.lsp.buf.incoming_calls()" "Incoming calls")
            (lua "n" "<leader>io" "vim.lsp.buf.outgoing_calls()" "Outgoing calls")
            (lua "n" "<leader>it" "vim.lsp.buf.typehierarchy('supertypes')" "Supertypes")
            (lua "n" "<leader>iT" "vim.lsp.buf.typehierarchy('subtypes')" "Subtypes")

            # Panels
            (nmap "<leader>e" "<cmd>Neotree toggle reveal<cr>" "Project tree")
            (lua [ "n" "t" ] "<C-t>" ''
              Snacks.terminal(nil, { count = (vim.b.snacks_terminal or {}).id, win = { height = 15 } })
            '' "Toggle terminal")

            # Buffers
            (lua "n" "<leader>bd" "Snacks.bufdelete()" "Close buffer")
            (nmap "<leader>bn" "<cmd>BufferNext<cr>" "Next buffer")
            (nmap "<leader>bp" "<cmd>BufferPrevious<cr>" "Previous buffer")
            (nmap "<leader>bc" "<cmd>BufferPick<cr>" "Pick buffer")
            (nmap "<leader>bmn" "<cmd>BufferMoveNext<cr>" "Move buffer right")
            (nmap "<leader>bmp" "<cmd>BufferMovePrevious<cr>" "Move buffer left")
            (nmap "<leader>bse" "<cmd>BufferOrderByLanguage<cr>" "Sort buffers by filetype")
            (nmap "<leader>bsd" "<cmd>BufferOrderByDirectory<cr>" "Sort buffers by directory")
            (nmap "<leader>bsi" "<cmd>BufferOrderByBufferNumber<cr>" "Sort buffers by ID")

            # Git
            (nmap "<leader>gd" "<cmd>CodeDiff<cr>" "Review local changes")
            (nmap "<leader>gD" "<cmd>CodeDiff origin/HEAD...HEAD<cr>" "Review branch commits")
            (nmap "<leader>gh" "<cmd>CodeDiff history %<cr>" "File history")
            (nmap "<leader>gH" "<cmd>CodeDiff history<cr>" "Project history")
            (map [ "n" "x" ] "<leader>gy" "<cmd>GitLink<cr>" "Copy link to the line on the git host")
            (map [ "n" "x" ] "<leader>gY" "<cmd>GitLink!<cr>" "Open the line on the git host")

            (nmap "<leader>sr" "<cmd>GrugFar<cr>" "Replace in project")

            # Folds from nvim-ufo
            (lua "n" "zR" "require('ufo').openAllFolds()" "Open all folds")
            (lua "n" "zM" "require('ufo').closeAllFolds()" "Close all folds")

            # Treesitter text objects and jumps between functions and classes
            (textobject "af" "@function.outer" "Around function")
            (textobject "if" "@function.inner" "Inside function")
            (textobject "ac" "@class.outer" "Around class")
            (textobject "ic" "@class.inner" "Inside class")
            (jump "]f" "goto_next_start" "@function.outer" "Next function")
            (jump "[f" "goto_previous_start" "@function.outer" "Previous function")
            (jump "]k" "goto_next_start" "@class.outer" "Next class")
            (jump "[k" "goto_previous_start" "@class.outer" "Previous class")
          ];
      };
    };
}
