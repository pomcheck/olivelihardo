shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Realistischer Oberflächen-Shader für das Möbelhaus.
// Statt Toon-Stufen nutzt er Godots physikalisch basierte Beleuchtung (echte Schatten,
// Glanzlichter, Reflexionen, SSAO aus der Umgebung) und ergänzt pro Material:
//   * Relief (Bump) aus der Textur: Holzmaserung, Fugen der Fliesen, Webstruktur des Stoffs
//   * passende Rauheit: glänzende Fliesen, seidenmatter Lack, stumpfer Stoff
//   * feine, weltfeste Gebrauchsspuren (Helligkeit/Rauheit variieren leicht), damit grosse
//     Flächen nicht wie Plastik wirken
// Alles prozedural, keine zusätzlichen Texturen nötig.

// 0 = Lack/Kunststoff, 1 = Holz, 2 = Fliesen, 3 = Stoff
uniform int surface_kind = 0;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_texture = false;
uniform bool use_vertex_color = true;
uniform vec2 texture_scale = vec2(1.0);
// Stärke des Reliefs (0 = flach).
uniform float bump_strength : hint_range(0.0, 4.0) = 1.0;
// Wie stark Gebrauchsspuren die Helligkeit verändern.
uniform float wear_strength : hint_range(0.0, 0.3) = 0.07;

varying vec3 world_position;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float sum = 0.0;
	float amplitude = 0.5;
	for (int octave = 0; octave < 3; octave++) {
		sum += value_noise(p) * amplitude;
		p *= 2.03;
		amplitude *= 0.5;
	}
	return sum;
}

vec3 srgb_to_linear(vec3 srgb) {
	vec3 low = srgb / 12.92;
	vec3 high = pow((srgb + vec3(0.055)) / 1.055, vec3(2.4));
	return mix(high, low, vec3(lessThan(srgb, vec3(0.04045))));
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base_color = albedo_color.rgb;
	if (use_vertex_color) {
		// Die gebündelten Level-Meshes speichern sRGB-Farben pro Ecke.
		base_color *= srgb_to_linear(COLOR.rgb);
	}
	float texture_luma = 0.5;
	if (use_albedo_texture) {
		vec3 texel = texture(albedo_texture, UV * texture_scale).rgb;
		base_color *= texel;
		texture_luma = dot(texel, vec3(0.299, 0.587, 0.114));
	}

	// Weltfeste Variation: grossflächig (Gebrauchsspuren) und fein (Mikrostruktur).
	float wear = fbm(world_position * 0.55);
	float grain = value_noise(world_position * 38.0);

	// Höhe für das Relief (in Metern, sehr klein) und Rauheit je Material.
	float height = 0.0;
	float roughness = 0.5;
	float specular = 0.5;
	if (surface_kind == 1) {
		// Holz: Maserung aus der Textur, geölt-seidenmatt.
		height = texture_luma * 0.0012;
		roughness = mix(0.38, 0.62, 1.0 - texture_luma) + wear * 0.08;
	} else if (surface_kind == 2) {
		// Fliesen: glatte, glänzende Platten, raue vertiefte Fugen (dunkle Texturstellen).
		float grout = 1.0 - smoothstep(0.35, 0.6, texture_luma);
		height = (1.0 - grout) * 0.0018;
		roughness = mix(0.14, 0.75, grout) + wear * 0.12;
		specular = 0.55;
	} else if (surface_kind == 3) {
		// Stoff: Webstruktur, sehr matt, kaum Glanz.
		height = texture_luma * 0.0015 + grain * 0.0003;
		roughness = 0.9;
		specular = 0.25;
	} else {
		// Lack/Kunststoff: fast glatt, leichte Orangenhaut.
		height = grain * 0.00012;
		roughness = 0.42 + wear * 0.18;
	}

	// Relief per Bildschirm-Ableitungen (Bump-Mapping ohne Tangenten).
	vec3 dp_dx = dFdx(VERTEX);
	vec3 dp_dy = dFdy(VERTEX);
	vec3 r1 = cross(dp_dy, NORMAL);
	vec3 r2 = cross(NORMAL, dp_dx);
	float det = dot(dp_dx, r1);
	vec3 surface_gradient = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - bump_strength * surface_gradient);

	ALBEDO = base_color * (1.0 - wear_strength * (wear - 0.5) * 2.0);
	ROUGHNESS = clamp(roughness, 0.05, 1.0);
	SPECULAR = specular;
	METALLIC = 0.0;
	if (surface_kind == 3) {
		// Samtiger Glanz am Rand von Polstern.
		RIM = 0.35;
		RIM_TINT = 0.6;
	}
}
