"""Read-only evidence capture from a running, explicitly selected Core Lab device.

Never records names, tokens, ADB serial numbers, screenshots or full game logs.
A hardware renderer string is suggestive. It cannot verify correct world output.
"""
import argparse
import json
import re
import subprocess
from pathlib import Path

PACKAGE = "win.cheems.launcher.coretest"
def inspect(text, emulator):
    def last(pattern):
        # Avoid treating chat messages or untrusted free text as renderer records.
        matches = re.findall(pattern, text, re.M)
        return matches[-1].strip() if matches else ""
    renderer = last(r"^\[\d\d:\d\d:\d\d\] \[Render thread/INFO\]: OpenGL Renderer: ([^\r\n]{1,160})$")
    vendor = last(r"^\[\d\d:\d\d:\d\d\] \[Render thread/INFO\]: OpenGL Vendor: ([^\r\n]{1,100})$")
    # Emit only known families, never a raw device or arbitrary user string.
    software = re.search("llvmpipe|softpipe|swiftshader|lavapipe|software rasterizer",renderer,re.I)
    mobile = re.search("Adreno|Mali|Immortalis|Xclipse|PowerVR|Tegra",renderer,re.I)
    gpu = ("software" if software else "emulator" if emulator else
           "mobile-hardware-reported" if mobile else "unconfirmed")
    return {
        "renderer_family": software.group(0) if software else mobile.group(0) if mobile else "unknown",
        "vendor_logged":bool(vendor), "backend":gpu,
        "upstream_core":bool(re.search(r'CheemsHMCL resolved upstream=62858009\b',text)),
        "fabric":bool(re.search(r'Loading Minecraft 1\.21\.1 with Fabric Loader',text)),
        "iris":bool(re.search(r'\biris 1\.8\.8\b',text,re.I)),
        "miniature": bool(re.search(r"Using shaderpack: miniature-shader-2[.]19(-cheems)?[.]zip",text)),
        "variant":"Using shaderpack: miniature-shader-2.19-cheems.zip" in text,
        "fog_warning":bool(re.search("fogMix.*uninitialized",text,re.I)),
        "zink":"zink" in renderer.lower(),
        "pipeline":"Creating pipeline for dimension minecraft:overworld" in text,
        "joined":bool(re.search(r"\[Server thread/INFO\]: [a-zA-Z0-9_]{1,16} joined the game",text)),
        "saved":bool(re.search(r"\[Server thread/INFO\]: ThreadedAnvilChunkStorage: All dimensions are saved",text)),
        "graphics_failure":bool(re.search("failed to compile|shader program linking failed|failed to load shaderpack",text,re.I)),
        "needs_visual_review":True
    }

def collect(serial, instance):
    def read(*args):
        command=["adb","-s",serial,"shell",*args]
        result=subprocess.run(command,timeout=30,capture_output=True,text=True,errors="replace")
        if result.returncode: raise RuntimeError("Device evidence unavailable. Check the test package and instance.")
        return result.stdout.strip()
    emulated=any(read("getprop",prop)=="1" for prop in ("ro.kernel.qemu","ro.boot.qemu"))
    # Never guess that the phone GPU matches a driver setting or the SurfaceFlinger GPU.
    text=read("run-as",PACKAGE,"tail","-n","3000",f"files/instances/{instance}/logs/latest.log")
    # HMCL stdout precedes Minecraft log initialization. Only associate this
    # marker if the launcher log is for the requested instance and same run.
    data=inspect(text,emulated)
    try:
        launch=read("run-as",PACKAGE,"tail","-n","3000","files/core-runtime/log/latest_game.log")
        if (re.search(r"^Minecraft argument: [^\n]*/files/instances/"+re.escape(instance)+r"$",launch,re.M)
                and "MainClass: win.cheems.bootstrap.AndroidEntry" in launch
                and any(line in launch for line in text.splitlines() if "[Render thread/INFO]: Sound engine started" in line)):
            data["upstream_core"]=bool(re.search(r"^CheemsHMCL resolved upstream=62858009\b",launch,re.M))
    except RuntimeError:
        data["upstream_core"]=False
    data.update(emulator=emulated, page_size=int(read("getconf","PAGE_SIZE")),
                abi=read("getprop","ro.product.cpu.abi"), sdk=int(read("getprop","ro.build.version.sdk")))
    return data

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    source=p.add_mutually_exclusive_group(required=True)
    source.add_argument("--serial")
    source.add_argument("--emulator-log",type=Path)
    p.add_argument("--instance",choices=["1.21.1","1.21.1-fabric"],default="1.21.1-fabric")
    a=p.parse_args()
    evidence=inspect(a.emulator_log.read_text(),True) if a.emulator_log else collect(a.serial,a.instance)
    print(json.dumps(evidence,indent=2,ensure_ascii=False))
