# The C++ and Objective-C that React Native generates from a pod's TypeScript.
# React Native's own script handles every pod at once from the app's
# node_modules; this reads one package, so that others don't matter.
{
  importNpmLock,
  jq,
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
runCommand "codegen-${library}"
  {
    nativeBuildInputs = [
      jq
      nodejs_24
    ];
  }
  ''
    codegen=${generator}/node_modules/@react-native/codegen/lib
    node $codegen/cli/combine/combine-js-to-schema-cli.js --platform ios schema.json ${package}/${sources}
    mkdir $out
    node -e '
      const {generate} = require(process.argv[1] + "/generators/RNCodegen")
      const schema = JSON.parse(require("fs").readFileSync("schema.json", "utf8"))
      const [library, out, type] = process.argv.slice(2)
      const generators = {
        all: ["componentsIOS", "modulesIOS", "modulesCxx"],
        components: ["componentsIOS"],
        modules: ["modulesIOS", "modulesCxx"],
      }
      generate(
        {libraryName: library, schema, outputDirectory: out, packageName: "", assumeNonnull: true, useLocalIncludePaths: false, includeGetDebugPropsImplementation: false},
        {generators: generators[type]},
      )
    ' "$codegen" ${library} "$out" "$(jq -r .codegenConfig.type ${package}/package.json)"
  ''
