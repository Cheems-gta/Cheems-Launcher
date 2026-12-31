#!/usr/bin/env bash
set -euo pipefail
out=$1
tmp=$(mktemp -d)
# Compile only. The classes on device come from the existing Fabric runtime.
dep='net/fabricmc/sponge-mixin/0.15.5+mixin.0.8.7/sponge-mixin-0.15.5+mixin.0.8.7.jar'
curl -fsSL --proto '=https' --retry 3 "https://maven.fabricmc.net/$dep" -o "$tmp/mixin.jar"
echo "01dd2b778ed5283bce6b6b07d9690d86d956b17a7103efafad47073db1599584  $tmp/mixin.jar" | sha256sum -c -
mkdir "$tmp/classes"
javac -proc:none -source 16 -target 16 -cp "$tmp/mixin.jar" -d "$tmp/classes" runtime/lab-passes/MissingPasses.java
python3 - "$tmp/classes" "$out" <<'PY'
import json,sys,zipfile
from pathlib import Path
root=Path(sys.argv[1])
metadata=dict(schemaVersion=1,id='cheems_lab_passes',version='1.0.0',environment='client',
              mixins=['cheems-passes.json'],depends={'minecraft':['1.17','1.18'],'iris':'1.1.x'})
config=dict(required=True,package='win.cheems.lab.passes',compatibilityLevel='JAVA_16',
            minVersion='0.8',client=['MissingPasses'])
with zipfile.ZipFile(sys.argv[2],'w',compression=zipfile.ZIP_DEFLATED) as z:
    name='win/cheems/lab/passes/MissingPasses.class'
    z.write(root/name,name)
    z.writestr('fabric.mod.json',json.dumps(metadata))
    z.writestr('cheems-passes.json',json.dumps(config))
PY
