# The code in the generated project that is the app's own: its Swift, and the
# lists of modules that Expo and React Native write for it. Apart from the rest
# of the project, which compiling it does not read.
{ runCommand, project }:
runCommand "app-sources" { disallowedReferences = [ project ]; } ''
  cd ${project}/ios
  mkdir $out
  cp -rL --parents --no-preserve=mode AllAboutAnything 'Pods/Target Support Files/Pods-AllAboutAnything' \
    build/generated/ios/{ReactAppDependencyProvider,ReactCodegen} $out/
''
