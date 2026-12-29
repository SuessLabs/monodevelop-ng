# MonoDevelop C/C++ binding

Vendored from [DamianSuess/cbinding at ef8c8e9](https://github.com/DamianSuess/cbinding/tree/ef8c8e9938f5e1b2b6db29d362d37b21274c09c2).
Keep the original source license notices when updating this copy.

## Windows

Build either `main/MonoDevelop.sln` or `main/MonoDevelop-Lite.sln` in
`DebugWin32 | Any CPU`. Both build the .NET Framework 4.7.2 add-in using the IDE's
GtkSharp 3 references and put it and its tool launcher in `main/build/AddIns/CBinding`.

* Install a MinGW-w64 toolchain, such as MSYS2 UCRT64 GCC and binutils.
  Include its bin directory on PATH before starting MonoDevelop.
  Check that gcc, g++ and ar are available from the same installation.
* In New Project, select Other > Miscellaneous > C/C++. Choose a console,
  static library, shared library or empty template and select C or C++.
* Build the generated .cproj inside MonoDevelop. Native Debug and Release
  configurations use GCC or G++ and produce .exe, .a or .dll files.
  The .cproj format uses the IDE build pipeline and has no standalone MSBuild targets.

The Windows launcher resets the inherited GTK DLL directory in a child process
so GCC's subprocesses load the toolchain runtime. New G++ console projects
link libgcc and libstdc++ statically by default. These flags can be changed
in the project linker options.

The optional legacy indexer targets the clang37 API. The upstream macOS
libclang-binary submodule is not included. Neither libclang nor AddinMaker
is required to create or build C and C++ projects.
