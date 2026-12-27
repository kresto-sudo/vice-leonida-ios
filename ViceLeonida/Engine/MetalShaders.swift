import SceneKit

/// Native Metal Shader Modifiers injected into SceneKit's physically-based pipeline.
enum MetalShaders {
    /// Animated tropical ocean vertex waves (runs natively on Apple GPU via Metal).
    static let oceanGeometryModifier = """
    #pragma body
    float t = scn_frame.time;
    float wx = _geometry.position.x;
    float wz = _geometry.position.z;
    float w1 = sin(wx * 0.16 + t * 1.8 + wz * 0.09) * 0.24;
    float w2 = cos(wz * 0.21 - t * 1.4 + wx * 0.07) * 0.18;
    _geometry.position.y += w1 + w2;
    """

    /// Animated shallow-turquoise to deep-azure ocean surface with shoreline surf foam & wave normals.
    static let oceanSurfaceModifier = """
    #pragma body
    float t = scn_frame.time;
    float3 wp = (scn_node.modelTransform * float4(_surface.position, 1.0)).xyz;
    float2 p = wp.xz;
    float h1 = sin(p.x * 0.25 + t * 2.2 + p.y * 0.12);
    float h2 = cos(p.y * 0.29 - t * 1.9 - p.x * 0.10);
    float h3 = sin((p.x - p.y) * 0.55 + t * 3.1) * 0.45;
    _surface.normal = normalize(_surface.normal + float3((h1 + h3) * 0.12, 0.0, h2 * 0.12));

    float shore = clamp((wp.x - 156.0) / 80.0, 0.0, 1.0);
    float3 shallowCol = float3(0.05, 0.56, 0.62);
    float3 deepCol = float3(0.02, 0.14, 0.30);
    float3 waterCol = mix(shallowCol, deepCol, shore);

    float surfZone = 1.0 - smoothstep(0.0, 11.0, abs(wp.x - 159.0));
    float foam = smoothstep(0.35, 0.82, sin(wp.x * 0.8 - t * 2.6 + sin(wp.z * 0.12) * 2.0) * 0.5 + 0.5);
    waterCol = mix(waterCol, float3(0.96, 0.98, 1.0), surfZone * foam * 0.72);

    _surface.diffuse.rgb = waterCol;
    _surface.roughness = 0.10;
    _surface.metalness = 0.12;
    """
}
