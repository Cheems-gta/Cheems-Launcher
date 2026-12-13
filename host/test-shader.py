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
void main(){
    gl_FragColor=texture2D(colortex0,uv)*vec4(0.55,1.0,0.65,1.0);
    // The center of each stripe is sampled from the frame after joining.
    if (abs(uv.y-0.5)<0.025 && abs(uv.x-0.25)<0.025)
        gl_FragColor=uv.x<0.25 ? vec4(1.,0.,1.,1.) : vec4(0.,1.,1.,1.);
}
""")
