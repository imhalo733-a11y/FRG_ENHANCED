// La rosa dei venti dell'avvio (schermata_avvio.gd): metallo spento che si riempie di luce, una punta alla volta in
// senso orario mentre l'anello gira insieme. Mockup approvato dal responsabile il 25/12/2026.
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D accesa : filter_linear_mipmap;  // la rosa di luce; la trasparenza dice dov'è il metallo
uniform sampler2D alone : filter_linear;  // quanta luce si spande attorno al metallo
uniform sampler2D soglia : filter_nearest;  // a che punto si accende ogni pixel: 16 bit, in rosso gli alti e in verde i bassi
uniform vec4 luce : source_color;
uniform vec4 fronte : source_color;
uniform float punto = 0.0;
uniform float respiro = 0.0;  // da -1 a 1: la luce vive anche quando una tappa è lunga
uniform float lampo = 0.0;  // la rosa piena, un attimo prima del menu

const float RAGGIO = 0.43;  // della rosa, in parti dell'immagine
const float DA = -0.02;  // a punto 0 è tutto spento, anche il centro
const float A = 1.025;  // a punto 1 anche l'ultimo pixel è del tutto acceso

float si_accende(vec2 uv) {
	vec2 m = texture(soglia, uv).rg * 255.0;
	return (m.r * 256.0 + m.g) / 65535.0;
}

void fragment() {
	float r = length(UV - 0.5) / RAGGIO;
	float q = mix(DA, A, punto);
	vec4 pietra = texture(TEXTURE, UV);
	vec4 metallo = texture(accesa, UV);
	// Quattro letture vicine: fra una punta e l'altra il confine resta liscio
	float acceso = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 o = vec2(float(i % 2) - 0.5, float(i / 2) - 0.5) * 0.001;
		float s = si_accende(UV + o);
		acceso += smoothstep(s - 0.003, s + 0.018, q) * 0.25;
	}
	float vicino = exp(-pow((q - si_accende(UV) - 0.012) / 0.016, 2.0)) * (1.0 - step(0.999, punto));
	float vivo = 1.0 + 0.035 * respiro;
	vec3 oro = mix(metallo.rgb * vivo, fronte.rgb, clamp(vicino * 0.75 + lampo * 0.55, 0.0, 1.0));
	// La luce sulla pietra: quanto del metallo attorno è già acceso
	float sparsa = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 2.3999;
		sparsa += smoothstep(-0.02, 0.05, q - si_accende(UV + vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 12.0) * 0.056));
	}
	sparsa = sparsa / 12.0 * texture(alone, UV).r * (1.0 - smoothstep(1.0, 1.155, r)) * (0.42 + lampo * 0.5) * vivo;
	vec3 c = pietra.rgb * pietra.a + luce.rgb * sparsa;
	COLOR = vec4(mix(c, oro, metallo.a * acceso), pietra.a);
}
