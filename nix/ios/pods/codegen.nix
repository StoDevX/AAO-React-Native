# The C++ and Objective-C that React Native generates from a pod's TypeScript.
# React Native's own script handles every pod at once from the app's
# node_modules; this reads one package, so that others don't matter.
{
  importNpmLock,
  nodejs_24,
  runCommand,
}:
let
  generator = importNpmLock.buildNodeModules {
    npmRoot = ./codegen;
    nodejs = nodejs_24;
  };
in
{
  # The unpacked npm package, with this repo's patches
  package,
  # From codegenConfig in its package.json
  library,
  sources,
}:
runCommand "codegen-${library}" { nativeBuildInputs = [ nodejs_24 ]; } ''
  codegen=${generator}/node_modules/@react-native/codegen/lib
  node $codegen/cli/combine/combine-js-to-schema-cli.js --platform ios schema.json ${package}/${sources}
  mkdir $out
  node -e '
    const {generate} = require(process.argv[1] + "/generators/RNCodegen")
    const schema = JSON.parse(require("fs").readFileSync("schema.json", "utf8"))
    const [library, out] = process.argv.slice(2)
    generate(
      {libraryName: library, schema, outputDirectory: out, packageName: "", assumeNonnull: true, useLocalIncludePaths: false, includeGetDebugPropsImplementation: false},
      {generators: ["componentsIOS", "modulesIOS", "modulesCxx"]},
    )
  ' "$codegen" ${library} "$out"
''
