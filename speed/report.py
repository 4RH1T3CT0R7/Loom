import glob, os, re, subprocess, sys
from collections import Counter

out, scene, part, demangler = sys.argv[1:5]
frames = int(os.environ["FRAMES"]) + (20 if os.environ["TARGET"] == "desktop" else 0)


def load(path):
    names, own, edges, calls, fn, callee, after = {}, Counter(), Counter(), Counter(), None, None, False

    def name(text):
        key, _, full = text.strip().partition(" ")
        if full:
            names[key] = "(code without a name)" if full.startswith("0x") else re.sub(r"'\d+$", "", full)
        return names[key]

    for line in open(path, errors="replace"):
        if line.startswith("fn="):
            fn = name(line[3:])
        elif line.startswith("cfn="):
            callee = name(line[4:])
        elif line.startswith("calls="):
            calls[callee] += int(line[6:].split()[0])
            after = True
        elif fn and line[0] in "0123456789+-*":
            cost = int((line.split() + ["0"])[1])
            if after:
                edges[fn, callee] += cost
            else:
                own[fn] += cost
            after = False
    whole = Counter(own)
    for (caller, callee), cost in edges.items():
        if caller != callee:
            whole[caller] += cost
    return own, whole, calls


def side(which):
    runs = [load(sorted(files)[0]) for folder in sorted(glob.glob(f"{out}/{which}[0-9]*")) if (files := glob.glob(f"{folder}/cg.{part}*"))]
    if not runs:
        sys.exit(f"{scene}: no counts for {which}")
    totals = [sum(own.values()) for own, _, _ in runs]
    mean = sum(totals) / len(totals)
    middle = lambda index: Counter({n: sum(r[index][n] for r in runs) / len(runs) for n in set().union(*(r[index] for r in runs))})
    return mean, (max(totals) - min(totals)) / mean * 100, middle(0), middle(1), middle(2), totals


def readable(names):
    swift = [n for n in names if n.startswith("$s")]
    text = subprocess.run([demangler, "--simplified", "--compact"], input="\n".join(swift), capture_output=True, text=True).stdout.split("\n")
    return dict(zip(swift, text)) if len(text) >= len(swift) else {}


before, after = side("base"), side("head")
known = readable(set(before[3]) | set(after[3]))
show = lambda n: known.get(n, n)[:170]
change = lambda a, b: f"{(b - a) / a * 100:+.2f} %" if a else "new"
mega = 1e6
shown = [round(s[4]["$s11LoomDesktop5BenchC5frameyySdF"]) for s in (before, after)]
painted = f"; frames painted {shown[0]} and {shown[1]} of {frames}" if any(shown) else ""
scope = "main thread" if os.environ["THREADS"] == "yes" else "whole process"
print(f"SPEED| {scene} ({scope}): {before[0] / mega:.3f} -> {after[0] / mega:.3f} M instructions, {change(before[0], after[0])}; per frame {before[0] / mega / frames:.4f} -> {after[0] / mega / frames:.4f} M; "
      f"spread of the runs {before[1]:.3f} % and {after[1]:.3f} %{painted}; {open(out + '/same.txt').read().strip()}")
print("runs before", *before[5], "after", *after[5])


def table(title, index, names, tag):
    print(f"{tag}   {title}")
    for n in names:
        a, b = before[index][n], after[index][n]
        print(f"{tag}   {a / before[0] * 100:6.2f} % {a / mega:10.3f} {b / mega:10.3f} {change(a, b):>10}  {show(n)}")


moved = sorted((n for n in set(before[2]) | set(after[2]) if abs(after[2][n] - before[2][n]) > before[0] * 0.0005), key=lambda n: -abs(after[2][n] - before[2][n]))
table("biggest changes, own instructions: share before, M before, M after", 2, moved[:15], "SPEED|")
largest = lambda index, count: [n for n, _ in (before[index] + after[index]).most_common(count)]
table("largest functions, own instructions", 2, largest(2, 20), "SPEED|")
table("largest functions, own instructions, long list", 2, largest(2, 120), "OWN|")
table("largest functions with everything they call (too high for functions that call themselves again)", 3, largest(3, 250), "ALL|")
