"""Run the launch placeholder pattern with ICU as used on Android."""
import ctypes as c
from ctypes.util import find_library
import json
from pathlib import Path
import re

source = Path("host/hmcl/StringArgument.java").read_text()
literal = re.search(r'Pattern.compile\((".+?")\);', source).group(1)
pattern = json.loads(literal).encode("ascii")
library = find_library("icui18n")
icu = c.CDLL(library)
suffix = library.rsplit(".", 1)[-1]
compile_regex = getattr(icu, f"uregex_openC_{suffix}")
compile_regex.argtypes = [c.c_char_p, c.c_uint32, c.c_void_p, c.POINTER(c.c_int32)]
compile_regex.restype = c.c_void_p
close = getattr(icu, f"uregex_close_{suffix}")
close.argtypes = [c.c_void_p]
close.restype = None
status = c.c_int32(0)
regex = compile_regex(pattern, 0, None, c.byref(status))
if status.value > 0 or not regex:
    raise ValueError(f"ICU failed to compile placeholder pattern ({status.value})")
close(regex)
print("ICU launch pattern passed")
