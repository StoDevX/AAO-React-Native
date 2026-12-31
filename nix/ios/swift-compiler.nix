# The part of Swift that compiles and archives a module: no package manager,
# debugger or editor support, and none of the standard libraries for the
# systems it can compile for, as Apple's SDK has the simulator's.
{ runCommand, swift }:
runCommand "swift-compiler-${swift.version}" { disallowedReferences = [ swift ]; } ''
  from=${swift}/usr
  to=$out/usr
  mkdir -p $to/bin $to/lib/clang/21 $to/lib/swift/{host,linux}
  cp -a $from/bin/{clang,clang++,clang-21,llvm-ar,swift-driver,swift-frontend,swiftc} $to/bin/
  cp -a $from/include $to/
  # Clang's own headers, such as stdarg.h
  cp -a $from/lib/clang/21/include $to/lib/clang/21/
  cp -a $from/lib/swift/host/{compiler,plugins,*.so} $to/lib/swift/host/
  # What the compiler itself runs on
  cp -a $from/lib/swift/linux/*.so $to/lib/swift/linux/
''
