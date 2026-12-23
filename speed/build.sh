set -euo pipefail
cp -r speed $RUNNER_TEMP/speed; git checkout -q -f $1; git log -1 --format='building %h %s'
if [ $TARGET = desktop ]; then
  export CARGO_TARGET_DIR=$HOME/rust-target
  (cd Devkit/desktop && ./package.sh) > b.log 2>&1 || { grep -E "error" b.log | sort -u | head -40; tail -30 b.log; exit 1; }
  grep -E "Finished|Build complete" b.log; mv Devkit/desktop/dist/LoomDesktop bin
else
  mkdir -p Sources/speedbench; cp $RUNNER_TEMP/speed/main.swift $RUNNER_TEMP/speed/Mark.swift Sources/speedbench/
  uses=$(grep -hoE '^(@[a-zA-Z_]+(\([A-Za-z]+\))? )*import Loom[A-Za-z0-9]+' Sources/speedbench/main.swift | awk '{print $NF}' | sort -u | sed 's/.*/"&"/' | paste -sd,)
  printf '\npackage.targets.append(.executableTarget(name: "speedbench", dependencies: [%s]))\n' "$uses" >> Package.swift; tail -1 Package.swift
  swift build -c release --static-swift-stdlib --product speedbench > b.log 2>&1 || { grep -E "error" b.log | sort -u | head -40; tail -30 b.log; exit 1; }
  p=$(swift build -c release --static-swift-stdlib --show-bin-path); mkdir bin; cp $p/speedbench bin/; cp -R $p/*.resources bin/ 2>/dev/null || true
fi
cp "$(find $HOME /opt /usr -name swift-demangle \( -type f -o -type l \) 2>/dev/null | head -1)" bin/swift-demangle
du -sh bin
