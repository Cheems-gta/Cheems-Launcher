"""Additional programs in the disposable shader test only. Keep final pass intact."""
from pathlib import Path
from zipfile import ZipFile
import sys

VERTEX="""#version 120
varying vec2 baseUV;
varying vec2 lightUV;
varying vec4 vertexColor;
void main() {
    gl_Position = ftransform();
    baseUV = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lightUV = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vertexColor = gl_Color;
}
"""
FRAGMENT="""#version 120
uniform sampler2D texture;
uniform sampler2D lightmap;
varying vec2 baseUV;
varying vec2 lightUV;
varying vec4 vertexColor;
/* DRAWBUFFERS:0 */
void main() {
    vec4 surface = texture2D(texture, baseUV) * vertexColor;
    if (surface.a < 0.1) discard;
    gl_FragData[0] = vec4(surface.rgb * texture2D(lightmap, lightUV).rgb, surface.a);
}
"""


def append(path):
    assert path.name=='CheemsTest.zip'
    with ZipFile(path,'a') as z:
        assert set(z.namelist())=={'shaders/final.vsh','shaders/final.fsh'}
        for name in ('terrain','entities','textured_lit'):
            z.writestr(f'shaders/gbuffers_{name}.vsh',VERTEX)
            z.writestr(f'shaders/gbuffers_{name}.fsh',FRAGMENT)
    print('Verified geometry shader fixture with terrain, entities, textured_lit and original final',flush=True)


if __name__=='__main__':
    append(Path(sys.argv[1]))
