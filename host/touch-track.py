"""Build a one-block step in the temporary test world's loaded chunk, once.
The only player movement after positioning is a real joystick + sprint gesture.
"""
import io, json, zipfile, subprocess, time, shlex

def prepare(level, ui):
    adb=ui["adb"]
    assert adb("getprop","ro.kernel.qemu")=="1"
    assert level.startswith(ui['instance']+'/saves/') and level.endswith('/level.dat')
    folder=level.removesuffix('/level.dat')
    data=io.BytesIO()
    with zipfile.ZipFile(data,"w") as pack:
        pack.writestr("pack.mcmeta",json.dumps({"pack":{"pack_format":48,"description":"Cheems one-step test"}}))
        pack.writestr("data/minecraft/tags/function/tick.json",'{"values":["cheems:check"]}')
        pack.writestr("data/cheems/function/check.mcfunction","""execute as @a[tag=!on_track] at @s run function cheems:setup
execute as @a[tag=on_track,tag=!landed,nbt={OnGround:1b}] at @s if block ~ ~-1 ~ minecraft:gold_block run function cheems:landed
""")
        pack.writestr("data/cheems/function/setup.mcfunction","""execute align xz run fill ~-3 230 ~-3 ~3 230 ~4 minecraft:stone
execute align xz run fill ~-3 231 ~5 ~3 231 ~35 minecraft:gold_block
execute align xz run fill ~-3 232 ~35 ~3 234 ~35 minecraft:glass
execute align xz run tp @s ~0.5 231 ~0.5 0 10
tag @s add on_track
say CHEEMS_TRACK_READY
""")
        pack.writestr("data/cheems/function/landed.mcfunction","tag @s add landed\nsay CHEEMS_STEP_LANDED\n")
    dest=shlex.quote(folder+'/datapacks')
    target=dest+'/step.zip'
    subprocess.run(['adb','shell','-T',f'mkdir -p {dest} && cat > {target} && chmod 644 {target}'],input=data.getvalue(),check=True)
    print("Prepared elevated step in disposable save",flush=True)

def exercise(pid,ui):
    adb=ui['adb']
    options=adb("cat",ui['instance']+"/options.txt").splitlines()
    print('Movement options',[k for k in options if k.startswith(('autoJump:', 'toggleSprint:', 'key_key.sprint:'))],flush=True)
    assert 'autoJump:true' in options and 'toggleSprint:false' in options
    ui['capture']('before-step')
    log=adb('cat',ui['log'])
    for line in log.splitlines():
        if 'cheems:' in line.lower() or 'step.zip' in line: print(line[:200])
    assert 'CHEEMS_TRACK_READY' in log and 'CHEEMS_STEP_LANDED' not in log
    probe=subprocess.Popen(['adb','shell','am','instrument','-w','win.cheems.probe/.TouchProbe'],stdout=subprocess.PIPE,text=True)
    time.sleep(2)
    ui['capture']('running')
    proof=probe.communicate(timeout=20)[0]
    print(proof,flush=True)
    assert "two pointers released" in proof
    time.sleep(3)
    ui['capture']('after-step')
    ui['wait_for'](pid,'CHEEMS_STEP_LANDED',15)

def stats(path,ui):
    folder=shlex.quote(path.removesuffix('/level.dat')+'/stats')
    stats=json.loads(ui['adb']('cat',folder+'/*.json'))['stats']['minecraft:custom']
    print('sprint cm',stats.get('minecraft:sprint_one_cm'), 'jump count',stats.get('minecraft:jump'),flush=True)
    assert stats.get('minecraft:sprint_one_cm',0)>100 and stats.get('minecraft:jump',0)>0
