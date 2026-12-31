# The code in the generated project that is the app's own: its Swift, and the
# lists of modules that Expo and React Native write for it. Apart from the rest
# of the project, which compiling it does not read. The App Intents, which the
# project compiles into the app from their module, come straight from there.
{ runCommand, project }:
runCommand "app-sources" { disallowedReferences = [ project ]; } ''
  cd ${project}/ios
  mkdir $out
  cp -rL --parents --no-preserve=mode AllAboutAnything 'Pods/Target Support Files/Pods-AllAboutAnything' \
    build/generated/ios/{ReactAppDependencyProvider,ReactCodegen} $out/
  cp -r ${../../modules/campus-answers/ios/AppTarget} $out/AppIntents
''
