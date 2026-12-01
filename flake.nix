{
  description = "Browse Universal Ctags JSON output in a collapsible magit-section tree";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      # One nixpkgs closure: the formatter shares our package set.
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The house Emacs package build, ERT run, lint gate and formatter.
    common.url = "github:nagy/common";
  };

  outputs =
    inputs@{
      flake-parts,
      treefmt-nix,
      common,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        treefmt-nix.flakeModule
        common.flakeModules.treefmt
        common.flakeModules.emacs
      ];

      systems = [ "x86_64-linux" ];

      perSystem =
        { config, pkgs, ... }:
        {
          # Version, description, licence, homepage and maintainers come from
          # the header of ctags-mode.el; so does the ctags store path, via the
          # `;; NIX-EMACS-PROGRAM:' annotation above its defcustom.
          nagy.emacs = {
            enable = true;
            src = ./.;
            name = "ctags-mode";

            # From the Package-Requires header.
            packageRequires = [ pkgs.emacsPackages.magit-section ];

            # Gives Emacs a writable HOME, so the builder needs no
            # `export HOME=$TMPDIR' line and no two checks share a home
            # directory. The ctags binary the directory-backed tests drive is
            # the patched-in store path, so nothing has to be on PATH.
            checkInputs = [ pkgs.writableTmpDirAsHomeHook ];

            # package-lint assumes online ELPA, so a dependency that normally
            # resolves from an ELPA archive needs a stub entry. The stub rides
            # `package-initialize', which rebuilds its package state on every
            # call.
            lint.extraEval = [
              ''
                (advice-add (quote package-initialize) :after
                  (lambda (&rest _)
                    (push (cons (quote magit-section) (list (package-desc-create :name (quote magit-section) :version (quote (4 0 0)) :reqs nil :kind (quote single) :archive "stub" :summary "stub"))) package-alist)))''
            ];

            # The part fills the shell with the build Emacs, which carries only
            # `buildRequires'; `packageRequires' reach the package build through
            # the setup hook of the dependency. Put the dependency in the shell
            # too, so the suite runs ad hoc against the checkout.
            devShell.extraPackages = [ pkgs.emacsPackages.magit-section ];
          };

          # The Emacs part runs ERT inside the package build, so keep the
          # package under `checks' for the suite to stay in the gate.
          checks.default = config.packages.ctags-mode;
        };
    };
}
