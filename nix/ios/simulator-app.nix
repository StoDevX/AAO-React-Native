# The compiled app with its JavaScript inside, and the UI tests beside it, as
# the simulator and `x86sim test` take them. The JavaScript is the UI tests', with
# its mocks in it (see javascript.nix), so this cannot show what Sentry sends.
{
  runCommand,
  app,
  javascript,
  uitests,
}:
runCommand "all-about-olaf-for-simulator" { } ''
  cp -r ${app} $out
  chmod -R u+w $out
  cp -r ${uitests}/. $out/
  chmod -R u+w $out
  inside=$out/Debug-iphonesimulator/AllAboutAnything.app
  cp ${javascript}/main.jsbundle ${javascript}/main.jsbundle.map $inside/
  rm -rf $inside/assets
  cp -r ${javascript}/assets $inside/assets
''
