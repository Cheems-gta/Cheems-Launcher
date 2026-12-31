package win.cheems.lab.passes;

import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.ModifyArgs;
import org.spongepowered.asm.mixin.injection.invoke.arg.Args;

/** Iris 1.1.x creates an empty ProgramSource when a pack omits a pass.
 * With no terrain override, Sodium 0.3/0.4 draws to the wrong framebuffer.
 * Supply the missing inputs before Iris transforms them. No changes on disk.
 */
@Mixin(targets = "net.coderbot.iris.shaderpack.ProgramSet", remap = false)
abstract class MissingPasses {
    @ModifyArgs(method = "readProgramSource", require = 1, remap = false,
        at = @At(value = "INVOKE", remap = false,
            target = "Lnet/coderbot/iris/shaderpack/ProgramSource;<init>(Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Ljava/lang/String;Lnet/coderbot/iris/shaderpack/ProgramSet;Lnet/coderbot/iris/shaderpack/ShaderProperties;)V"))
    private static void cheems$missing(Args args) {
        // Preserve partial/invalid stages too. Iris must surface their errors.
        if (args.get(1) != null || args.get(2) != null || args.get(3) != null) return;
        String pass = args.get(0);
        int mask = Integer.getInteger("cheems.lab.missingPasses", 0);
        String vertex, fragment;
        if ((mask & 1) != 0 && ("gbuffers_terrain".equals(pass) ||
                "gbuffers_entities".equals(pass) || "gbuffers_textured_lit".equals(pass))) {
            vertex = "#version 120\nvarying vec4 tint; varying vec2 uv, lightUV;\n" +
                     "void main(){gl_Position=ftransform(); tint=gl_Color;" +
                     "uv=(gl_TextureMatrix[0]*gl_MultiTexCoord0).xy;" +
                     "lightUV=(gl_TextureMatrix[1]*gl_MultiTexCoord1).xy;}\n";
            fragment = "#version 120\nuniform sampler2D texture, lightmap;\n" +
                       "varying vec4 tint; varying vec2 uv, lightUV;\n/* DRAWBUFFERS:0 */\n" +
                       "void main(){vec4 base=texture2D(texture,uv)*tint;" +
                       "if(base.a<0.1)discard;" +
                       "gl_FragData[0]=vec4(base.rgb*texture2D(lightmap,lightUV).rgb,base.a);}\n";
        } else if ((mask & 2) != 0 && "gbuffers_skybasic".equals(pass)) {
            vertex = "#version 120\nvarying vec3 ray;\n" +
                     "void main(){gl_Position=ftransform();ray=(gl_ModelViewMatrix*gl_Vertex).xyz;}\n";
            fragment = "#version 120\nuniform vec3 skyColor, fogColor;\n" +
                       "uniform mat4 gbufferModelViewInverse; varying vec3 ray;\n/* DRAWBUFFERS:0 */\n" +
                       "void main(){float h=(mat3(gbufferModelViewInverse)*normalize(ray)).y;" +
                       "gl_FragData[0]=vec4(mix(fogColor,skyColor,smoothstep(0.,0.38,h)),1.);}\n";
        } else return;
        args.set(1,vertex);
        args.set(3,fragment);
        System.out.println("Cheems Lab supplied missing Iris stage " + pass);
    }
}
