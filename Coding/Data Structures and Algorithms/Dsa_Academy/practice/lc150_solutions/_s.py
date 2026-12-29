"""Helpers for the LeetCode 150 solution sets: S(label, title, time, space, idea, code)."""
def S(label, title, time, space, idea, code):
    assert label in ("Your idea", "Standard", "Optimal"), label
    return dict(label=label, title=title, time=time, space=space, idea=idea.strip(), code=code.strip("\n") + "\n")
