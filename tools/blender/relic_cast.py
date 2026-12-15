"""Peças anteriores aos redesenhos. Mantém os nomes do elenco oficial intactos."""

PREFIX = "relic_"


def original_parts(first, current):
    """Nome no kit de cada peça antiga. Só as substituídas precisam de cópia."""
    names = {}
    for name, fn in first.items():
        # O ambiente também tem peças substituídas. Não fazem parte dos robôs.
        old = fn is not current[name] and name.startswith(("gancho2_", "gancho3_", "salvo2_", "salvo3_", "bit2_"))
        names[name] = PREFIX + name if old else name
    return names


def register(part, first, current, heads):
    """Regista as versões tapadas e separa os metadados das caras antigas."""
    names = original_parts(first, current)

    def wrap(name, alias, make):
        def build(piece):
            # Algumas funções escrevem a altura da cara com o nome original fixo.
            previous = heads.get(name)
            try:
                make(piece)
                if name in heads:
                    heads[alias] = heads[name]
            finally:
                if previous is None:
                    heads.pop(name, None)
                else:
                    heads[name] = previous
        return build

    for name, alias in names.items():
        if alias != name:
            part(alias)(wrap(name, alias, first[name]))
    return names


def kit_parts(parts, names):
    """Converte uma receita da galeria nos nomes que o jogo usa, incluindo os pares de pernas."""
    recipe = {}
    for slot, name in parts.items():
        if not name:
            recipe[slot] = ""
        elif slot == "legs" and name + "_l" in names:
            left, right = names[name + "_l"], names[name + "_r"]
            if left[:-2] != right[:-2]:
                raise ValueError(f"Par de pernas incompleto: {name}")
            recipe[slot] = left[:-2]
        else:
            recipe[slot] = names[name]
    return recipe
