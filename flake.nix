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
      boost = pkgs.boost178; # Match upstream's target Boost version

      pythonWithDeps = python.withPackages (ps: [
        ps.pyqt5
        ps.cython
        ps.setuptools
      ]);

      pythonRuntime = python.withPackages (ps: [
        ps.pyqt5
      ]);

      boostIncDir = "${boost.dev}/include";
      boostLibDir = "${boost.out}/lib";

      # GCC 14 + Boost 1.78: matches upstream build expectations
      # (GCC 15 is too strict for the Cython-generated and upstream C++ code)
      stdenv = pkgs.gcc14Stdenv;

    in {
      packages.${system}.default = stdenv.mkDerivation {
        pname = "SimpleDSCSModManager";
        version = "unstable";

        src = ./.;

        nativeBuildInputs = [
          pythonWithDeps
          boost.dev
          pkgs.makeWrapper
        ];

        buildInputs = [
          boost
          pkgs.qt5.qtbase
          pkgs.qt5.qtwayland
        ];

        postPatch = ''
          # Use system boost instead of downloading it
          cp nix/dscstools-setup.py libs/dscstools/setup.py

          # Remove unused inline wrapper that generates invalid C++ with modern Cython
          sed -i '/cdef CppArchiveInfo getArchiveInfoWrapper/,/return _py_getArchiveInfo/d' \
            libs/dscstools/DSCSTools.pyx

          # Add missing <memory> include for std::make_unique (not transitively included in GCC 14+)
          for f in libs/dscstools/DSCSTools/DSCSTools/{AFS2,EXPA,MDB1,SaveFile}.cpp; do
            sed -i '1s/^/#include <memory>\n/' "$f"
          done

          # MDB1 names pad 3-char extensions with a space ("mbe "). Windows
          # drops trailing spaces in filenames; Linux keeps them, so trim.
          sed -i 's|std::string str = toString();|&\n\t\t\t\tstr.erase(str.find_last_not_of(" ") + 1);|' \
            libs/dscstools/DSCSTools/DSCSTools/include/MDB1.h

          # Fix structure.json path separators: regex uses \\\\ (Windows backslash)
          # but Linux paths use /. Change \\\\ to [/\\\\] so both match.
          sed -i 's|\\\\\\\\|[/\\\\\\\\]|g' libs/dscstools/DSCSTools/DSCSTools/structures/structure.json

          # Treat empty CSV values as 0 for numeric types (matches Windows release behavior)
          sed -i 's|int8_t value = std::stoi(col);|int8_t value = col.empty() ? 0 : std::stoi(col);|' \
            libs/dscstools/DSCSTools/DSCSTools/EXPA.cpp
          sed -i 's|int16_t value = std::stoi(col);|int16_t value = col.empty() ? 0 : std::stoi(col);|' \
            libs/dscstools/DSCSTools/DSCSTools/EXPA.cpp
          sed -i 's|int32_t value = std::stoi(col);|int32_t value = col.empty() ? 0 : std::stoi(col);|' \
            libs/dscstools/DSCSTools/DSCSTools/EXPA.cpp
          sed -i 's|float value = std::stof(col);|float value = col.empty() ? 0.0f : std::stof(col);|' \
            libs/dscstools/DSCSTools/DSCSTools/EXPA.cpp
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

          # Copy structure files from vendored DSCSTools, then overlay with
          # the v0.1 release versions (in nix/structures/) which have the field
          # names that existing mods expect.
          cp -r libs/dscstools/DSCSTools/DSCSTools/structures ./structures
          cp nix/structures/*.json ./structures/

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

          # Create launcher that sets up a mutable working directory.
          # The app expects to write data/mods, data/config, etc. next to its script,
          # so we symlink read-only assets into a writable XDG_DATA_HOME location.
          mkdir -p "$out/bin"
          cat > "$out/bin/SimpleDSCSModManager" <<'LAUNCHER'
          #!/usr/bin/env bash
          set -e
          APPDIR="@appdir@"
          DATADIR="''${XDG_DATA_HOME:-$HOME/.local/share}/SimpleDSCSModManager"
          mkdir -p "$DATADIR"

          # Copy the entry point (app uses realpath(__file__) to find its root,
          # so a symlink would resolve back into the read-only Nix store)
          cp -f "$APPDIR/SimpleDSCSModManager.py" "$DATADIR/SimpleDSCSModManager.py"

          # Symlink read-only assets from the Nix store
          for item in src plugins libs structures; do
            ln -sfn "$APPDIR/$item" "$DATADIR/$item"
          done

          # Ensure data dir exists and seed read-only defaults
          mkdir -p "$DATADIR/data"
          for item in "$APPDIR"/data/*; do
            name="$(basename "$item")"
            # Only symlink if the user doesn't already have a mutable copy
            if [ ! -e "$DATADIR/data/$name" ]; then
              if [ -d "$item" ]; then
                cp -r --no-preserve=mode "$item" "$DATADIR/data/$name"
              else
                ln -sfn "$item" "$DATADIR/data/$name"
              fi
            fi
          done

          cd "$DATADIR"
          export PYTHONPATH="$DATADIR''${PYTHONPATH:+:$PYTHONPATH}"
          export QT_PLUGIN_PATH="@qt_plugin_path@''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
          # Prefer Wayland, fall back to X11; respect a user override
          export QT_QPA_PLATFORM="''${QT_QPA_PLATFORM:-wayland;xcb}"
          exec @python@ SimpleDSCSModManager.py "$@"
          LAUNCHER
          chmod +x "$out/bin/SimpleDSCSModManager"

          substituteInPlace "$out/bin/SimpleDSCSModManager" \
            --replace-fail "@appdir@" "$appdir" \
            --replace-fail "@python@" "${pythonRuntime}/bin/python" \
            --replace-fail "@qt_plugin_path@" "${pkgs.qt5.qtbase.bin}/${pkgs.qt5.qtbase.qtPluginPrefix}:${pkgs.qt5.qtwayland.bin}/${pkgs.qt5.qtbase.qtPluginPrefix}"

          runHook postInstall
        '';

        dontWrapQtApps = true;

        meta = with pkgs.lib; {
          description = "Mod manager for Digimon Story: Cyber Sleuth Complete Edition";
          license = licenses.gpl3Only;
          platforms = [ "x86_64-linux" ];
          mainProgram = "SimpleDSCSModManager";
        };
      };

      devShells.${system}.default = pkgs.mkShell {
        buildInputs = [
          pythonWithDeps
          boost.dev
          boost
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
