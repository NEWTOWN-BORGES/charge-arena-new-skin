"""As folhas do prólogo e do capítulo 2, com a arrumação automática (folha.py)."""
import json
import sys

import numpy as np
from PIL import Image

from casa import CASA
from folha import caixa, pagina, reparte


def ajusta(chave, w, h, cabecas=(), zona=(0.5, 0.5)):
    """Recorta um quadro à medida da folha e leva atrás o recorte da figura e as cabeças {nome: raio em fração da altura}."""
    q = CASA / "quadros"
    im = Image.open(q / f"{chave}.png").convert("RGB")
    k = max(w / im.width, h / im.height)
    W, H = round(im.width * k), round(im.height * k)
    x, y = round((W - w) * zona[0]), round((H - h) * zona[1])
    im.resize((W, H), Image.LANCZOS).crop((x, y, x + w, y + h)).save(q / f"{chave}@.png")
    f, j = q / f"{chave}_fig.png", CASA / "exr" / f"{chave}.json"
    if not f.exists():
        return f"{chave}@"
    Image.open(f).resize((W, H), Image.LANCZOS).crop((x, y, x + w, y + h)).save(q / f"{chave}@_fig.png")
    info = json.loads(j.read_text())
    pts = info.get("pontos", {})
    info["cabecas"] = {n: [(pts[n][0] * W - x) / w, (pts[n][1] * H - y - r * h * 0.45) / h, r * h] for n, r in dict(cabecas).items() if n in pts}
    (CASA / "exr" / f"{chave}@.json").write_text(json.dumps(info))
    return f"{chave}@"


def faz(cap, pre, n, filas, titulo=None):
    """`filas`: [(altura, coluna, [(quadro, cabeças, zona, resto)])]"""
    pol = reparte([(a, c, [None] * len(ps)) for a, c, ps in filas])
    k, novas = 0, []
    for a, c, ps in filas:
        linha = []
        for nome, cabs, zona, resto in ps:
            _, _, w, h = caixa(pol[k])
            linha.append({"chave": ajusta(f"{pre}-{nome}", w, h, cabs, zona), **resto})
            k += 1
        novas.append((a, c, linha))
    return pagina(cap, n, novas, titulo)


S, T = {"tipo": "sombra"}, {"tipo": "tele"}
M = (0.5, 0.5)


def c00(n):
    if n == 1:
        faz("T1-C00", "c00", 1, [
            (0.36, 0, [("P01Q01", {}, M, {"leg": [("Nos arredores de Voltara, num posto abandonado, há uma única luz acesa.", "be")]})]),
            (0.32, 0, [("P01Q02", {"eclipse": 0.09, "magnus": 0.09}, M, {"falas": [("eclipse", "As inscrições fecham na sexta-feira.", S)]})]),
            (0.32, 0, [("P01Q03", {"eclipse": 0.20}, M, {"falas": [("eclipse", "Antes disso, quero a lista de todos os pilotos.", S)]})])], ("PRÓLOGO", "NAS SOMBRAS"))
    if n == 2:
        faz("T1-C00", "c00", 2, [
            (0.35, 0, [("P02Q01", {"magnus": 0.10}, M, {"falas": [("magnus", "O dirigente aceitou os créditos. A lista chega amanhã.", S)]})]),
            (0.37, 0, [("P02Q02", {"eclipse": 0.11}, M, {"falas": [("eclipse", "Quem entra. Quem treina. Onde guardam as peças.", S)]})]),
            (0.28, 0, [("P02Q03", {}, M, {"falas": [("eclipse", "Quero saber tudo.", {**S, "de": (0.02, 0.62)})]})])])
    if n == 3:
        faz("T1-C00", "c00", 3, [
            (0.29, 0, [("P03Q01", {"magnus": 0.24}, M, {"falas": [("magnus", "E os pilotos que não aceitarem perder?", S)]})]),
            (0.42, 0, [("P03Q02", {"eclipse": 0.10}, M, {"falas": [("eclipse", "Todos perdem.", S), ("eclipse", "Uns na arena… Outros antes de lá chegarem.", S)]})]),
            (0.29, 0, [("P03Q03", {}, M, {"leg": [("Do outro lado da cidade, alguém nem sonhava com o que aí vinha. E ia chegar atrasado.", "be")]})])])


def c02(n):
    b = lambda r: {"bit": r}
    P = {
        1: ([(0.34, 0, [("P01Q01", {}, M, {"leg": [("Casa do BIT, 21:15.", "be")]})]),
             (0.35, 0, [("P01Q02", b(0.10), M, {"falas": [("bit", "Propinas até dia 30. Saldo a zero. Plano… nenhum.")]})]),
             (0.31, 0, [("P01Q03", b(0.24), (0.5, 0.3), {"falas": [("bit", "Se não pagar, perco o curso. Três anos de engenharia… para nada.")]})])], ("CAPÍTULO 2", "UMA CHAMADA")),
        2: ([(0.35, 0, [("P02Q01", b(0.10), M, {"falas": [("bit", "Há uma pessoa que arranja sempre uma solução.")]})]),
             (0.27, 0, [("P02Q02", {}, M, {"falas": [("bit", "Vou ligar à BATIDA.", {"de": (0.30, 1.2)})], "livre": [(0.42, 0.45, 0.16)]})]),
             (0.38, 0, [("P02Q03", b(0.12), M, {"falas": [("tele", "BIT? São nove da noite. Partiste alguma coisa?", {**T, "de": (0.42, 0.86)})], "som": [("TRRR… TRRR…", 0.70, 0.70, 84, -8, "ciano")], "livre": [(0.38, 0.92, 0.17)]})])], None),
        3: ([(0.33, 0, [("P03Q01", b(0.14), M, {"falas": [("bit", "Só a carteira. Paguei uma multa com o dinheiro das propinas.")]})]),
             (0.26, 0, [("P03Q02", {}, M, {"falas": [("tele", "Ai, BIT… Espera. Tens o noticiário ligado?", {**T, "de": (0.70, 0.42)})], "livre": [(0.74, 0.62, 0.14)]})]),
             (0.41, 0, [("P03Q03", b(0.12), M, {"falas": [("tele", "Já te podes inscrever na TAÇA CHARGE ARENA.", {**T, "sem_cauda": 1, "em": (0.62, 0.10)}), ("tele", "O prémio deste ano paga-te o curso todo. E ainda sobra.", {**T, "de": (0.58, 1.02), "em": (0.70, 0.90)})], "livre": [(0.60, 0.40, 0.17)]})])], None),
        4: ([(0.33, 0, [("P04Q01", b(0.13), M, {"falas": [("bit", "A Taça? BATIDA, eu sou um robô de série.")]})]),
             (0.29, 0, [("P04Q02", {}, M, {"falas": [("bit", "Sem blindagem. Sem ultimate.", {"de": (0.16, 1.0)})], "livre": [(0.60, 0.40, 0.14), (0.42, 0.10, 0.18)]})]),
             (0.38, 0, [("P04Q03", b(0.12), M, {"falas": [("bit", "Só tenho um canhão de fábrica e um portátil.")]})])], None),
        5: ([(0.35, 0, [("P05Q01", b(0.12), M, {"falas": [("tele", "Tens cabeça, BIT.", {**T, "sem_cauda": 1, "em": (0.80, 0.12)}), ("tele", "Trabalho na enfermaria do circuito. Já vi campeões perderem só por teimosia.", {**T, "de": (0.40, 0.90), "em": (0.82, 0.58)})], "livre": [(0.36, 0.92, 0.17)]})]),
             (0.35, 0, [("P05Q02", {}, M, {"falas": [("tele", "Na arena, cada tijolo que partes dá-te créditos.", {**T, "sem_cauda": 1, "em": (0.28, 0.13)}), ("tele", "Troca-os por habilidades na LOJA DE PODERES e vais ficando mais forte.", {**T, "sem_cauda": 1, "em": (0.55, 0.86)})], "livre": [(0.22, 0.42, 0.13), (0.70, 0.60, 0.16)]})]),
             (0.30, 0, [("P05Q03", b(0.16), M, {"falas": [("bit", "E se eu fizer figura de parvo à frente do estádio inteiro?")]})])], None),
        6: ([(0.34, 0, [("P06Q01", b(0.11), M, {"falas": [("tele", "Então fazes figura de parvo com as propinas pagas.", {**T, "de": (0.55, 0.86)})], "livre": [(0.56, 0.90, 0.10)]})]),
             (0.34, 0, [("P06Q02", {"bit": 0.09}, M, {"falas": [("tele", "Amanhã, às nove, no Circuito Aurora. Eu treino contigo.", {**T, "de": (0.40, 0.42)})]})]),
             (0.32, 0, [("P06Q03", b(0.15), M, {"falas": [("bit", "…Está bem. Às nove.")]})])], None),
    }
    filas, titulo = P[n]
    faz("T1-C02", "c02", n, filas, titulo)


if __name__ == "__main__":
    for a in sys.argv[1:]:
        {"c00": c00, "c02": c02}[a.split(":")[0]](int(a.split(":")[1]))
    assert np
