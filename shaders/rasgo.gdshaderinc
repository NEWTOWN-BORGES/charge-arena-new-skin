// A borda rasgada do cartão da ultimate (ult_rasgo.gdshader e ult_robo.gdshader): onde acaba o papel em cima e em baixo, e
// quanto do branco do papel se vê. Tudo em unidades do cartão (720 = a largura do ecrã), com o zero no meio da faixa.
uniform float seed = 1.0;
uniform float tall = 160.0;                 // metade da altura da faixa
uniform float open = 1.0;                   // 0 = um risco; 1 = aberta

float dado(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float onda(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(dado(i), dado(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float dentes(float x, float s) {
	float larga = onda(x * 0.017 + s * 5.3) * 2.0 - 1.0;
	float dente = abs(fract(x * 0.031 + s * 1.7 + onda(x * 0.021 + s) * 1.3) - 0.5) * 4.0 - 1.0;
	float fibra = onda(x * 0.27 + s * 3.1) * 2.0 - 1.0;
	return larga * 0.55 + dente * 0.40 + fibra * 0.17;
}

float borda_cima(float x) {
	return -tall * open + dentes(x, seed) * 17.0 * min(1.0, open * 1.6);
}

float borda_baixo(float x) {
	return tall * open + dentes(x, seed + 11.0) * 17.0 * min(1.0, open * 1.6);
}

// O branco do papel, mais largo aqui e mais estreito ali.
float papel(float x, float s) {
	return (3.0 + 11.0 * onda(x * 0.055 + s * 2.3) + 3.5 * onda(x * 0.41 + s)) * min(1.0, open * 1.4);
}
