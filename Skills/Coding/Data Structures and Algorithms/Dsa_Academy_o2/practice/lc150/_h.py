# Small helpers so each problem in practice/lc150/*.py reads like a card.
#
#   P(title, num=.., method=.., sig="nums:int[], k:int", returns="int", statement=.., examples=[E(..)], hidden=[..],
#     reference='''..''', principles=[..], pattern=.., complexity=.., diagram=D(..), gen='''def gen(rng): ..''')
#   P(title, reuse="lc1", principles=[..], diagram=..)    # problem already in practice/problems.json
#
# Diagram types (drawn by www/js/lc_viz.js with D3): array, grid, tree, ntree, list, graph, stack, map, intervals, bits.
# Each has frames; F(note, ...) is one frame. The app shows them with Previous / Next / Play.


def P(title, **kw):
    kw["title"] = title
    return kw


def E(*args, out, note=None):
    d = dict(args=list(args), expected=out)
    if note:
        d["explanation"] = note
    return d


def DE(ops, args, out, note=None):
    """Example for a design problem."""
    d = dict(args={"ops": ops, "args": args}, expected=out)
    if note:
        d["explanation"] = note
    return d


def F(note, **kw):
    kw["note"] = note
    return kw


def D(kind, frames, **data):
    data["type"] = kind
    data["frames"] = frames
    return data


def sig(text):
    out = []
    for part in [p.strip() for p in text.split(",") if p.strip()]:
        name, typ = [x.strip() for x in part.split(":")]
        d = {"name": name, "type": typ}
        if name.startswith("_"):            # argument used only to build another one (e.g. pos of a cycle)
            d["name"], d["pass"] = name[1:], False
        out.append(d)
    return out
