"""Puts the freshly measured rig blocks (rigtmp) into the repo's AnimalRig.luau, replacing or adding, in name order."""
import io
import re
import sys

repo = sys.argv[1]
blk = io.open(sys.argv[2] + "/src/shared/AnimalRig.luau", encoding="utf-8").read()
p = repo + "/src/shared/AnimalRig.luau"
s = io.open(p, encoding="utf-8", newline="").read()
nl = "\r\n" if "\r\n" in s else "\n"
s = s.replace("\r\n", "\n")
pat = r"\t(creature_\w+) = \{\n.*?\n\t\},\n"
new = {m.group(1): m.group(0) for m in re.finditer(pat, blk, re.S)}
have = {m.group(1): m.group(0) for m in re.finditer(pat, s, re.S)}
for name, block in new.items():
    if name in have:
        s = s.replace(have[name], "@@" + name + "@@")
        s = s.replace("@@" + name + "@@", block)
        print("replaced", name)
    else:
        after = min((n for n in have if n > name), default=None)
        if after:
            s = s.replace(have[after], block + have[after])
        else:  # the last by name: before the table's end
            end = "\n} :: { [string]: Model }"
            assert s.count(end) == 1
            s = s.replace(end, "\n" + block.rstrip("\n") + end)
        print("added", name, "before", after)
io.open(p, "w", encoding="utf-8", newline="").write(s.replace("\n", nl))
