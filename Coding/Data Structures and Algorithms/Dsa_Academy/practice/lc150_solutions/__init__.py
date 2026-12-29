from .a_arrays import SOL as A
from .b_hash_stack_list import SOL as B
from .c_trees_graphs import SOL as C
from .d_rest import SOL as D
SOL = {}
for part in (A, B, C, D):
    for k, v in part.items():
        SOL.setdefault(k, []).extend(v)
