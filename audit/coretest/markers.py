"""Only the upstream marker count is safe to include in launch diagnostics."""
import re


def argument_counts(lines):
    counts = {m.group(1) for line in lines if
              (m := re.search(r"(?:^|: )CheemsHMCL upstream game arguments=([1-9][0-9]{0,3})$", line))}
    return ["CheemsHMCL upstream game arguments=" + n for n in sorted(counts)]
