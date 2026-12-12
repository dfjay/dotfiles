{
  flake.aspects.idea.darwin =
    { ... }:
    {
      homebrew.casks = [ "intellij-idea" ];

      system.defaults.CustomUserPreferences."com.jetbrains.intellij".AppleWindowTabbingMode = "always";
    };

  flake.aspects.idea.homeManager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      homeDir = lib.escapeShellArg config.home.homeDirectory;
    in
    {
      home.file.".ideavimrc".text = ''
        " Same keys as in nvim where the IDE has an equivalent

        let mapleader = " "

        set scrolloff=5
        set incsearch hlsearch
        set ignorecase
        set smartcase
        set relativenumber number
        set clipboard+=unnamed,ideaput
        set ideajoin

        " Which-Key plugin waits for the next key instead of timing out
        set which-key
        set notimeout

        Plug 'machakann/vim-highlightedyank'
        Plug 'tpope/vim-commentary'
        " s and S jump to any place by two characters, as flash in nvim
        Plug 'justinmk/vim-sneak'

        map Q gq

        " Find
        let g:WhichKeyDesc_find = "<leader>f Find"
        nmap <leader>ff <Action>(GotoFile)
        nmap <leader>fg <Action>(FindInPath)
        nmap <leader>fo <Action>(RecentFiles)
        nmap <leader>fs <Action>(GotoSymbol)
        nmap <leader>fd <Action>(ActivateProblemsViewToolWindow)
        nmap <leader>sr <Action>(ReplaceInPath)

        " Code navigation
        nmap grr <Action>(ShowUsages)
        nmap gri <Action>(GotoImplementation)
        nmap grt <Action>(GotoTypeDeclaration)
        nmap grn <Action>(RenameElement)
        nmap gra <Action>(ShowIntentionActions)
        nmap gO <Action>(FileStructurePopup)
        nmap ]d <Action>(GotoNextError)
        nmap [d <Action>(GotoPreviousError)
        nmap ]f <Action>(MethodDown)
        nmap [f <Action>(MethodUp)
        nmap <leader>ii <Action>(CallHierarchy)
        nmap <leader>it <Action>(TypeHierarchy)

        " Panels
        nmap <leader>e <Action>(ActivateProjectToolWindow)
        nmap <leader>o <Action>(ActivateStructureToolWindow)
        nmap <leader>- <Action>(SelectInProjectView)
        nmap <leader>bd <Action>(CloseContent)

        " Git
        nmap <leader>gh <Action>(Vcs.ShowTabbedFileHistory)

        " Folds
        nmap zR <Action>(ExpandAllRegions)
        nmap zM <Action>(CollapseAllRegions)
      '';

      programs.claude-code.mcpServers.intellij = lib.mkIf config.programs.claude-code.enable {
        type = "http";
        url = "http://127.0.0.1:64342/stream";
      };

      # IDEA bundles skills for its own tools only inside the jar. Air passes them to
      # ACP agents, not to this CLI, so they are copied into ~/.claude/skills
      home.activation.jetbrainsBundledSkills = lib.mkIf config.programs.claude-code.enable (
        lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          jar=$(
            ${pkgs.coreutils}/bin/ls -1d \
              "/Applications/IntelliJ IDEA"*.app/Contents/plugins/air-plugin/lib/modules/intellij.aiagentextensions.contrib.ide.idea.jar \
              ${homeDir}"/Applications/IntelliJ IDEA"*.app/Contents/plugins/air-plugin/lib/modules/intellij.aiagentextensions.contrib.ide.idea.jar \
              2>/dev/null | ${pkgs.coreutils}/bin/head -1 || true
          )

          if [ -n "$jar" ]; then
            staged=$(${pkgs.coreutils}/bin/mktemp -d)
            for skill in ij-debugger jvm-imports refactor-jvm-jb; do
              if ${pkgs.unzip}/bin/unzip -qo "$jar" "bundledSkills/$skill/*" -d "$staged" 2>/dev/null \
                   && [ -s "$staged/bundledSkills/$skill/SKILL.md" ]; then
                target=${homeDir}/.claude/skills/$skill
                if ! ${pkgs.diffutils}/bin/diff -rq "$staged/bundledSkills/$skill" "$target" >/dev/null 2>&1; then
                  run ${pkgs.coreutils}/bin/rm -rf "$target"
                  run ${pkgs.coreutils}/bin/mkdir -p ${homeDir}/.claude/skills
                  run ${pkgs.coreutils}/bin/cp -R "$staged/bundledSkills/$skill" "$target"
                fi
              fi
            done
            ${pkgs.coreutils}/bin/rm -rf "$staged"
          fi
        ''
      );
    };
}
