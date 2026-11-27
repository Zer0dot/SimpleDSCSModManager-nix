{
  description = "SimpleDSCSModManager - Mod manager for Digimon Story: Cyber Sleuth Complete Edition";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      python = pkgs.python3;

      pythonWithDeps = python.withPackages (ps: [
        ps.pyqt5
        ps.cython
        ps.setuptools
      ]);

      pythonRuntime = python.withPackages (ps: [
        ps.pyqt5
      ]);

      boostIncDir = "${pkgs.boost.dev}/include";
      boostLibDir = "${pkgs.boost.out}/lib";

    in {
      packages.${system}.default = pkgs.stdenv.mkDerivation {
        pname = "SimpleDSCSModManager";
        version = "unstable";

        src = ./.;

        nativeBuildInputs = [
          pythonWithDeps
          pkgs.boost.dev
          pkgs.qt5.wrapQtAppsHook
          pkgs.makeWrapper
        ];

        buildInputs = [
          pkgs.boost
          pkgs.qt5.qtbase
        ];

        # Replace DSCSTools setup.py with one that uses system boost
        postPatch = ''
          cp nix/dscstools-setup.py libs/dscstools/setup.py
        '';

        BOOST_INC_DIR = boostIncDir;
        BOOST_LIB_DIR = boostLibDir;

        buildPhase = ''
          runHook preBuild

          # Build DSCSTools (needs boost)
          pushd libs/dscstools
          python setup.py build_ext --inplace
          popd

          # Build Squirrel compiler
          pushd libs/squirrel
          python setup.py build_ext --inplace
          popd

          # Build NutCracker decompiler
          pushd libs/nutcracker
          python setup.py build_ext --inplace
          popd

          # Copy structure files needed by DSCSTools at runtime
          cp -r libs/dscstools/DSCSTools/DSCSTools/structures ./structures

          runHook postBuild
        '';

        installPhase = ''
          runHook preInstall

          appdir="$out/lib/SimpleDSCSModManager"
          mkdir -p "$appdir"

          cp SimpleDSCSModManager.py "$appdir/"
          cp -r src "$appdir/"
          cp -r plugins "$appdir/"
          cp -r data "$appdir/"
          cp -r structures "$appdir/"

          # Copy libs with compiled extensions
          mkdir -p "$appdir/libs/dscstools"
          cp libs/dscstools/DSCSTools.so "$appdir/libs/dscstools/"

          mkdir -p "$appdir/libs/squirrel"
          cp libs/squirrel/sq.so "$appdir/libs/squirrel/"

          mkdir -p "$appdir/libs/nutcracker"
          cp libs/nutcracker/NutCracker.so "$appdir/libs/nutcracker/"

          # Copy pure-Python libs
          cp -r libs/dscs_model_tools "$appdir/libs/"

          # Create launcher script
          mkdir -p "$out/bin"
          makeWrapper ${pythonRuntime}/bin/python "$out/bin/SimpleDSCSModManager" \
            --chdir "$appdir" \
            --add-flags "SimpleDSCSModManager.py" \
            --prefix PYTHONPATH : "$appdir"

          runHook postInstall
        '';

        dontWrapQtApps = false;

        meta = with pkgs.lib; {
          description = "Mod manager for Digimon Story: Cyber Sleuth Complete Edition";
          license = licenses.unfree;
          platforms = [ "x86_64-linux" ];
          mainProgram = "SimpleDSCSModManager";
        };
      };

      devShells.${system}.default = pkgs.mkShell {
        buildInputs = [
          pythonWithDeps
          pkgs.boost.dev
          pkgs.boost
          pkgs.qt5.qtbase
        ];

        nativeBuildInputs = [
          pkgs.qt5.wrapQtAppsHook
        ];

        BOOST_INC_DIR = boostIncDir;
        BOOST_LIB_DIR = boostLibDir;

        shellHook = ''
          echo "SimpleDSCSModManager dev shell"
          echo "  Build extensions: python setup.py"
          echo "  Run app:          python SimpleDSCSModManager.py"
        '';
      };

      apps.${system}.default = {
        type = "app";
        program = "${self.packages.${system}.default}/bin/SimpleDSCSModManager";
      };
    };
}
