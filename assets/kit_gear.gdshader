// Hockey equipment surfaces (breezers, socks, gloves, skates, helmet shell).
// Colour comes from the gear_builder vertex colours (or base_color), detail
// from a procedural tiling normal map applied triplanar in metric object
// space, so it stays glued to the moving piece and needs no UVs. Clearcoat,
// rim sheen and a small fake overhead-light reflection make paint, nylon and
// leather read differently; all of it degrades gracefully in gl_compatibility.
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/kit_detail.gdshaderinc"

uniform vec4 base_color : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform sampler2D detail_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_tiles = 40.0;
uniform float detail_strength = 0.6;
uniform float albedo_variation = 0.1;
uniform float roughness = 0.6;
uniform float specular = 0.4;
uniform float sheen = 0.0;
uniform float clearcoat = 0.0;
// Runner steel: light-grey vertex colours on a skate become polished metal.
uniform bool metal_from_grey = false;
// Helmet: moulded panel grooves on top and a rubber edge trim at the rim.
uniform bool helmet_panels = false;
// Goalie mask paint (own design, no logos): accent racing stripes over the
// dome edged with white pinstripes, and an accent chin with a white edge.
uniform bool mask_paint = false;
uniform vec4 mask_accent : source_color = vec4(0.1, 0.16, 0.29, 1.0);
uniform bool pad_graphics = false;
uniform vec4 pad_team : source_color = vec4(0.08, 0.3, 0.4, 1.0);
uniform vec4 pad_accent : source_color = vec4(0.08, 0.1, 0.14, 1.0);
varying vec3 pad_rest;

// Socks: crisp knitted-in stripes along the unit-length limb shell (t = 0 at
// the knee, 1 at the ankle), matching Gear.sock()'s bands, instead of colours
// interpolated across its coarse rings.
uniform bool sock_stripes = false;
uniform vec4 sock_color : source_color = vec4(0.1, 0.3, 0.4, 1.0);
uniform vec4 sock_stripe : source_color = vec4(0.78, 0.8, 0.81, 1.0);

// Breezer side stripe: UV2.x carries the outward-facing amount of the leg
// surface (1 = straight out to the side), so a band of it is the trim stripe.
uniform bool pants_stripe = false;
uniform vec4 pants_stripe_color : source_color = vec4(0.8, 0.8, 0.8, 1.0);
varying float side_out;

varying vec3 obj_pos;
varying vec3 obj_n;
varying float limb_t;

void vertex() {
	side_out = UV2.x;
	pad_rest = VERTEX;
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	obj_pos = VERTEX * sc;
	obj_n = NORMAL;
	limb_t = -VERTEX.y;
	if (sock_stripes && UV2.y > 0.5) {
		// Skinned sock (skater_visual.gd build_skinned_sock): VERTEX moves with
		// the pose, so ribs and stripes come from UV - round the leg and down
		// the shin (fraction of its length) - on a rest-shaped cylinder.
		float a = UV.x * 6.2831853;
		obj_pos = vec3(cos(a) * 0.075, -UV.y * 0.42, sin(a) * 0.075);
		limb_t = UV.y;
	}
}

// pow() of a negative base is NaN on some drivers (lavapipe/Vulkan here), and
// an interpolated vertex colour can dip a hair below zero at hard edges; a
// NaN pixel then blooms into a white blob in Forward+. Clamp first.
vec3 srgb_to_linear(vec3 c) {
	c = clamp(c, vec3(0.0), vec3(1.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_vertex_color) col *= srgb_to_linear(COLOR.rgb);
	if (pad_graphics) {
		float aa = max(fwidth(pad_rest.x), fwidth(pad_rest.y)) + 0.0005;
		// Pad face graphics (pad space: knee y = 0.035, ankle y = -0.395, break
		// above the knee at y = 0.15): outer rolls in team colour with accent
		// piping, thin accent lines at the knee and boot breaks, a chevron over
		// the shin, and team bands at the break and across the top of the rise.
		float ax = abs(pad_rest.x);
		float rail = smoothstep(0.090 - aa, 0.090 + aa, ax);
		float pipe = smoothstep(0.078 - aa, 0.078 + aa, ax) * (1.0 - rail);
		float chev_y = pad_rest.y + ax * 0.9;
		float chev = smoothstep(-0.165 - aa, -0.165 + aa, chev_y) - smoothstep(-0.105 - aa, -0.105 + aa, chev_y);
		float chev2 = smoothstep(-0.215 - aa, -0.215 + aa, chev_y) - smoothstep(-0.190 - aa, -0.190 + aa, chev_y);
		// Accent bands are thin piping lines (white-dominant pad, as on pro
		// pads), not wide dark blocks.
		float knee = smoothstep(0.022 - aa, 0.022 + aa, pad_rest.y) - smoothstep(0.040 - aa, 0.040 + aa, pad_rest.y);
		float boot = smoothstep(-0.326 - aa, -0.326 + aa, pad_rest.y) - smoothstep(-0.312 - aa, -0.312 + aa, pad_rest.y);
		// Thigh rise: white, with a team-colour band across its top edge and a
		// thin one at the break, instead of a solid team block.
		float thigh = (smoothstep(0.300 - aa, 0.300 + aa, pad_rest.y) + smoothstep(0.172 - aa, 0.172 + aa, pad_rest.y) - smoothstep(0.188 - aa, 0.188 + aa, pad_rest.y)) * (1.0 - smoothstep(0.090 - aa, 0.090 + aa, ax));
		float front = smoothstep(-0.005, 0.018, pad_rest.z);
		float inner = 1.0 - rail;
		col = mix(col, pad_team.rgb, max(max(rail * 0.9, chev * inner), thigh) * front);
		col = mix(col, pad_accent.rgb, max(max(pipe, chev2 * inner), max(knee, boot) * inner) * front);
		// Stitched seams at the knee and boot breaks.
		float seam = 1.0 - smoothstep(0.0, 0.003, min(abs(pad_rest.y - 0.15), abs(pad_rest.y + 0.36)));
		col *= 1.0 - 0.3 * seam * front;
	}
	if (pants_stripe) {
		float aa = fwidth(side_out) * 0.8 + 0.002;
		float band = smoothstep(0.975 - aa, 0.975 + aa, side_out) * 0.8;
		col = mix(col, pants_stripe_color.rgb, band);
	}
	if (sock_stripes) {
		float aa = fwidth(limb_t) * 0.7 + 0.001;
		float s = smoothstep(0.30 - aa, 0.30 + aa, limb_t) - smoothstep(0.40 - aa, 0.40 + aa, limb_t);
		s += smoothstep(0.46 - aa, 0.46 + aa, limb_t) - smoothstep(0.51 - aa, 0.51 + aa, limb_t);
		col = mix(sock_color.rgb, sock_stripe.rgb, s);
	}
	float rough = roughness;
	float metal = 0.0;
	float coat = clearcoat;
	float strength = detail_strength;
	float groove = 0.0;
	if (metal_from_grey) {
		float hi = max(col.r, max(col.g, col.b));
		float lo = min(col.r, min(col.g, col.b));
		// sRGB ~0.6-0.72 neutral grey = runner steel (holder plastic is lighter).
		metal = smoothstep(0.30, 0.34, lo) * (1.0 - smoothstep(0.50, 0.56, hi));
		// Plastic holder: smooth, semi-gloss, no leather grain.
		float holder = smoothstep(0.56, 0.62, hi);
		strength *= (1.0 - metal) * (1.0 - holder * 0.8);
		rough = mix(rough, 0.3, holder);
		coat *= 1.0 - holder;
	}
	if (mask_paint) {
		vec3 q = obj_pos;
		float aq = max(fwidth(q.x), fwidth(q.y)) + 0.0004;
		float ax = abs(q.x);
		float dome = smoothstep(-0.03, 0.0, q.y);
		float stripe = (smoothstep(0.033 - aq, 0.033 + aq, ax) - smoothstep(0.057 - aq, 0.057 + aq, ax)) * dome;
		float pin = ((smoothstep(0.028 - aq, 0.028 + aq, ax) - smoothstep(0.033 - aq, 0.033 + aq, ax))
			+ (smoothstep(0.057 - aq, 0.057 + aq, ax) - smoothstep(0.062 - aq, 0.062 + aq, ax))) * dome;
		float chin = (1.0 - smoothstep(-0.105 - aq, -0.105 + aq, q.y)) * smoothstep(0.0, 0.03, q.z);
		float chin_edge = (smoothstep(-0.111 - aq, -0.111 + aq, q.y) - smoothstep(-0.105 - aq, -0.105 + aq, q.y)) * smoothstep(0.0, 0.03, q.z);
		col = mix(col, mask_accent.rgb, max(stripe, chin));
		col = mix(col, vec3(0.92), max(pin, chin_edge));
	}
	if (helmet_panels) {
		vec3 p = obj_pos;
		// Two moulded ridges/grooves front to back over the crown.
		groove = (1.0 - smoothstep(0.0015, 0.0045, abs(abs(p.x) - 0.045))) * smoothstep(0.05, 0.085, p.y);
		// Seam between the front and back shells above the ears.
		groove = max(groove, (1.0 - smoothstep(0.0015, 0.004, abs(p.z + 0.015 + 0.05 * p.y))) * smoothstep(-0.01, 0.02, p.y) * step(0.06, abs(p.x)));
		col *= 1.0 - 0.45 * groove;
		// Rubber edge trim around the bottom of the shell.
		float trim = 1.0 - smoothstep(-0.026, -0.022, p.y);
		col = mix(col, vec3(0.012), trim);
		rough = mix(rough, 0.75, trim);
		coat *= 1.0 - trim;
		strength = mix(strength, 0.5, trim);
	}
	vec3 on = kit_safe_normalize(obj_n, vec3(0.0, 1.0, 0.0));
	vec4 t = kit_triplanar(detail_tex, obj_pos * detail_tiles, on, strength * kit_detail_fade(VERTEX));
	vec3 n = kit_safe_normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * t.xyz, 0.0)).xyz, VIEW);
	// Supplied normals point outward; light the side facing the camera.
	n = dot(n, VIEW) < -0.15 ? -n : n;
	if (helmet_panels) n = kit_bump(n, VERTEX, -groove * 0.0015);
	NORMAL = n;
	col *= mix(1.0 - albedo_variation, 1.0, t.w);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	col += (col + 0.03) * fres * sheen * 0.3;
	// Overhead arena key: lit tops, darker undersides (reads at distance).
	vec3 wn = kit_safe_normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, vec3(0.0, 1.0, 0.0));
	float over = kit_overhead(wn);
	vec3 alb = mix(col, col * 1.25, metal) * over;
	// Never hand a NaN to the lighting (it would bloom): fall back to the base.
	ALBEDO = any(isnan(alb)) ? base_color.rgb : alb;
	AO = min(over, 1.0);
	METALLIC = metal;
	ROUGHNESS = kit_spec_aa(n, mix(rough, 0.16, metal));
	SPECULAR = specular;
	RIM = sheen * 0.35;
	RIM_TINT = 0.8;
	CLEARCOAT = coat;
	CLEARCOAT_ROUGHNESS = 0.08;
	// Overhead arena lights mirrored in glossy surfaces (paint, steel, coated
	// boots): a soft band where the reflection points up, strongest at grazing.
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float sky = smoothstep(0.35, 0.95, r.y);
	EMISSION = vec3(0.85, 0.9, 1.0) * sky * (0.02 + 0.10 * fres) * (coat * 0.8 + metal * 1.5);
	// Polished steel also mirrors the bright white ice and boards around it.
	float ice = 1.0 - smoothstep(-0.05, 0.35, r.y);
	EMISSION += vec3(0.75, 0.8, 0.85) * metal * (0.25 + 0.35 * ice);
}
