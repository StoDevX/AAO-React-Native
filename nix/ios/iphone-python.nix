# A stand-in for pymobiledevice3, which x86sim's setup insists on although only
# installing to a real iPhone uses it, and which is broken in nixpkgs. It holds
# no code, so anything that does need it stops with a Python error.
{ python3, writeTextDir }:
let
  placeholder = python3.pkgs.toPythonModule (
    writeTextDir "${python3.sitePackages}/pymobiledevice3/__init__.py" ''
      """Placeholder: installing to a real iPhone does not work here."""
    ''
  );
in
python3.withPackages (python: [
  python.cryptography
  placeholder
])
