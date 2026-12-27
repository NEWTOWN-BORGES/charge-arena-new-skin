"""As folhas da Temporada 1 a partir do roteiro: python3 t1_folhas.py T1-R01-A [T1-R01-D:2 …]"""
import sys

import roteiro_t1 as rt
from folha import pagina


def faz(chave, so=None):
    c = rt.CAPS[chave]
    for n, filas in enumerate(c["paginas"], 1):
        if so and n != so:
            continue
        k, novas = 0, []
        for a, col, ps in filas:
            linha = []
            for q in ps:
                k += 1
                linha.append({"chave": f"{chave}-P{n:02d}Q{k:02d}", **{x: q[x] for x in ("falas", "leg", "som", "livre")}})
            novas.append((a, col, linha))
        abre = n == 1 and c["parte"] in ("", "antes", "licao")
        pagina(chave, n, novas, (c["etiqueta"], c["titulo"], c["tam"]) if abre else None)


if __name__ == "__main__":
    for a in sys.argv[1:]:
        ch, _, n = a.partition(":")
        faz(ch, int(n) if n else None)
