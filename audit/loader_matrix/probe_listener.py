"""Run the same listener bytecode with four pinned dependencies under JDK 21."""
from pathlib import Path
import hashlib
import json
import subprocess
import sys
from tempfile import TemporaryDirectory

from forge_inspect import read

PINS = {
    '0.6.0':'5ee0affdd38ec5d1ad51d3eb7ae900dbac8c7c8586cbe68cb0994b3373da6b8a',
    '0.6.1':'efe8aaa2db383a151e318810400804c3992bde543e74a4d72dea27ed5474cafa',
    '0.8.1':'9c24afa5096f58ea22c247c7b460fe920fac3ac1810711e8d3be36d9f4ae71fd',
    '0.8.3':'f853e21f7de6bd192f0ce09e64a6c8b0e154c9cf9f34e62f08d5e26f73ce3b19',
}


def run(cache):
    java = subprocess.check_output(['java','-version'],stderr=subprocess.STDOUT,text=True).splitlines()[0]
    if 'version "21.' not in java:
        raise ValueError('Java 21 required')
    results = {}
    with TemporaryDirectory() as tmp:
        for version,digest in PINS.items():
            jar = Path(tmp)/(version+'.jar')
            url = f'https://maven.minecraftforge.net/net/jodah/typetools/{version}/typetools-{version}.jar'
            data = (cache/jar.name).read_bytes() if cache else read(url,256*1024)
            if hashlib.sha256(data).hexdigest()!=digest:
                raise ValueError(url)
            jar.write_bytes(data)
            if not results:
                source = Path(__file__).resolve().parents[1]/'ForgeListenerProbe.java'
                subprocess.run(['javac','-cp',jar,'-d',tmp,source],check=True)
            child = subprocess.run(['java','-cp',tmp+':'+str(jar),'ForgeListenerProbe'],
                                   capture_output=True,text=True,timeout=12)
            if child.returncode==0 and 'class ForgeListenerProbe$RegistrationEvent' in child.stdout:
                outcome='resolved'
            elif child.returncode==1 and 'AssertionError: class net.jodah.typetools.TypeResolver$Unknown' in child.stderr:
                outcome='unknown'
            else:
                raise RuntimeError(child.stderr or child.stdout)
            results[version]=dict(url=url,sha256=digest,outcome=outcome)
    return dict(java=java,results=results)


if __name__=='__main__':
    print(json.dumps(run(Path(sys.argv[1]) if len(sys.argv)>1 else None),indent=2))
