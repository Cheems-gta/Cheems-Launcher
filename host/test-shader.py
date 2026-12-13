"""Small independent Iris fixture. A green tint identifies the final render pass."""
import sys,zipfile
with zipfile.ZipFile(sys.argv[1],"w") as z:
    z.writestr("shaders/final.vsh", """#version 120
varying vec2 uv;
void main() { gl_Position = ftransform(); uv=gl_MultiTexCoord0.xy; }
""")
    z.writestr("shaders/final.fsh", """#version 120
uniform sampler2D colortex0;
varying vec2 uv;
void main(){gl_FragColor=texture2D(colortex0,uv)*vec4(0.55,1.0,0.65,1.0);}
""")
