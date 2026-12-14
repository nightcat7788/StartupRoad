// v3.0 Opt1 晴空日光白平衡校准：定向中和暖黄/蜂蜜棕/怀旧泛黄像素，完整保留画面中已有的晴空蓝与冷青元素。
shader_type canvas_item;

uniform float u_strength : hint_range(0.0, 1.0) = 0.72;
uniform float u_warm_desat : hint_range(0.0, 1.0) = 0.58;
uniform float u_lift : hint_range(-0.1, 0.15) = 0.03;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	vec3 rgb = tex.rgb;
	// 仅识别偏暖像素（R/G 明显高于 B 的奶油墙、蜂蜜木与怀旧雾），冷蓝色窗景与霓虹不受影响
	float warmth = clamp((rgb.r - rgb.b) * 1.35 + max(rgb.g - rgb.b, 0.0) * 0.30, 0.0, 1.0);
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	// 将过饱和暖黄/褐木拉向晴空雪花石膏白与冷灰橡木
	vec3 porcelain_neutral = vec3(luma) * vec3(0.955, 0.990, 1.055);
	vec3 cooled = mix(rgb, porcelain_neutral, warmth * u_warm_desat);
	// 整体轻度日光白平衡（微微压低过暖红黄，轻提晴空冷蓝通道）
	cooled *= mix(vec3(1.0), vec3(0.955, 0.992, 1.085), 0.35 + 0.65 * warmth);
	// 轻微提亮暗部并保持洁净反差
	cooled = clamp(cooled + vec3(u_lift * (0.45 + 0.55 * warmth)), 0.0, 1.0);
	COLOR = vec4(mix(rgb, cooled, u_strength), tex.a);
}
