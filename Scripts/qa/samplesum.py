#!/usr/bin/env python3
"""samplesum.py <sample.txt> [top] [--from <symbol part>] [--thread <name part>]

Turns one `sample <pid> <seconds> 1 -file sample.txt` report into what the MAIN thread spent its time on
(Performance Guide, section 24: the cause comes from a profile, never from reading the code).

Prints three lists, each as samples and as a share of the main thread's busy samples (a sample taken
while the run loop sat in mach_msg is idle and left out):

  1. self time: the innermost frame of each busy sample, any module;
  2. the app's own frames by inclusive time (a frame counts once per sample however deep it recurses);
  3. the app's own frames by "first app frame from the bottom of the stack", which answers "which of
     OUR functions was the innermost one when the time was spent", library time folded into its caller.

--from keeps only the samples whose stack passes through a frame containing that text (a subtree).
--thread picks another thread by a part of its header line (default: the main thread).
--callers <symbol part> prints, for the samples that pass through a matching frame, the chains of the
app's own frames that led there (who calls it), most common first.
--tree <percent> prints the call tree instead, top down, every branch that holds at least that share
of the busy samples, chains of single callers folded into one line (the way to read time that sits in
SwiftUI or UIKit under no frame of ours).
"""
import re
import sys
import collections

IDLE = ("mach_msg2_trap", "mach_msg_trap", "__CFRunLoopServiceMachPort", "semaphore_wait_trap",
        "__psynch_cvwait", "kevent_id", "__workq_kernreturn", "start_wqthread", "__semwait_signal")
# A Debug build keeps its code in a library beside the launcher.
APP_MODULES = ("iPhone", "iPhone.debug.dylib")


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        sys.exit(1)
    path = args[0]
    top = 30
    only = None
    thread = None
    tree = None
    callers = None
    i = 1
    while i < len(args):
        if args[i] == "--from":
            only = args[i + 1]; i += 2
        elif args[i] == "--thread":
            thread = args[i + 1]; i += 2
        elif args[i] == "--tree":
            tree = float(args[i + 1]); i += 2
        elif args[i] == "--callers":
            callers = args[i + 1]; i += 2
        else:
            top = int(args[i]); i += 1

    lines = open(path, errors="replace").read().split("\n")
    # The call graph section: "    1234 Thread_5678   DispatchQueue_1: com.apple.main-thread  (serial)"
    start = next((n for n, l in enumerate(lines) if l.startswith("Call graph:")), None)
    if start is None:
        print("no call graph in", path); sys.exit(1)
    head = re.compile(r"^\s+(\d+) Thread_\w+")
    row = re.compile(r"^([\s+!:|]*)(\d+) (.+?)(?:  \(in ([^)]+)\))?(?: \+ \d+)?(?:  \[0x[0-9a-f,x ]+\])?(?:  \S+:\d+)?$")
    blocks = []
    current = None
    for l in lines[start + 1:]:
        if l.startswith("Total number in stack") or l.startswith("Sort by top of stack"):
            break
        if head.match(l):
            current = [l]
            blocks.append(current)
        elif current is not None and l.strip():
            current.append(l)
    if not blocks:
        print("no threads"); sys.exit(1)
    if thread:
        block = next((b for b in blocks if thread in b[0]), None)
    else:
        block = next((b for b in blocks if "main-thread" in b[0]), blocks[0])
    if block is None:
        print("no such thread"); sys.exit(1)

    # Rebuild the tree: depth is the width of the prefix; a node's self samples are its count minus its
    # children's counts.
    nodes = []          # (depth, count, name, module)
    for l in block[1:]:
        m = row.match(l)
        if not m:
            continue
        depth = len(m.group(1))
        name = m.group(3).strip()
        module = m.group(4) or ""
        name = re.sub(r"\s+\+ \d+.*$", "", name)
        nodes.append((depth, int(m.group(2)), name, module))

    paths = collections.Counter()
    app_paths = collections.Counter()
    self_time = collections.Counter()
    inclusive = collections.Counter()
    innermost_app = collections.Counter()
    busy = 0
    total = 0
    stack = []          # (depth, name, module)
    for n, (depth, count, name, module) in enumerate(nodes):
        while stack and stack[-1][0] >= depth:
            stack.pop()
        stack.append((depth, name, module))
        children = 0
        # children at the next depth level directly under this node
        k = n + 1
        child_depth = None
        while k < len(nodes) and nodes[k][0] > depth:
            if child_depth is None:
                child_depth = nodes[k][0]
            if nodes[k][0] == child_depth:
                children += nodes[k][1]
            k += 1
        own = count - children
        if own <= 0:
            continue
        total += own
        if any(name.startswith(p) or p in name for p in IDLE):
            continue
        if only and not any(only in s[1] for s in stack):
            continue
        busy += own
        paths[tuple(s_name for _, s_name, _ in stack)] += own
        if callers:
            names = [s_name for _, s_name, s_module in stack if s_module in APP_MODULES and s_name != "main"]
            hit = next((n_ for n_, s_name in enumerate(names) if callers in s_name), None)
            if hit is not None:
                app_paths[" < ".join(reversed(names[max(0, hit - 5):hit + 1]))] += own
        self_time[f"{name}  ({module})"] += own
        seen = set()
        for _, s_name, s_module in stack:
            if s_module in APP_MODULES and s_name not in seen:
                seen.add(s_name)
                inclusive[s_name] += own
        for _, s_name, s_module in reversed(stack):
            if s_module in APP_MODULES:
                innermost_app[s_name] += own
                break
        else:
            innermost_app["(no app frame on the stack)"] += own

    def show(title, counter):
        print(f"\n== {title}")
        for name, c in counter.most_common(top):
            print(f"{c:6d}  {100.0 * c / max(busy, 1):5.1f}%  {name[:170]}")

    print(f"{block[0].strip()[:120]}")
    print(f"samples {total}, busy {busy} ({100.0 * busy / max(total, 1):.1f}%)" + (f", through '{only}'" if only else ""))
    if callers:
        print(f"\n== app frames leading to '{callers}' (innermost first)")
        for chain, c in app_paths.most_common(top):
            print(f"{c:6d}  {chain[:400]}")
        return
    if tree is not None:
        # A trie of the busy stacks; print every node at or over the threshold, folding single chains.
        root = {}
        counts = collections.Counter()
        for path, c in paths.items():
            for depth in range(1, len(path) + 1):
                counts[path[:depth]] += c
        floor = busy * tree / 100.0
        kids = collections.defaultdict(list)
        for path in counts:
            if counts[path] >= floor:
                kids[path[:-1]].append(path)

        def walk(path, indent):
            node = path
            chain = 0
            while len(kids[node]) == 1 and counts[kids[node][0]] >= counts[node] * 0.97:
                node = kids[node][0]
                chain += 1
            c = counts[node]
            label = node[-1][:150]
            folded = f"  (+{chain} callers above)" if chain else ""
            print(f"{c:6d} {100.0 * c / max(busy, 1):5.1f}%  {'  ' * indent}{label}{folded}")
            for child in sorted(kids[node], key=lambda k: -counts[k]):
                walk(child, indent + 1)

        for top_path in sorted(kids[()], key=lambda k: -counts[k]):
            walk(top_path, 0)
        return
    show("self time (innermost frame)", self_time)
    show("app frames, inclusive", inclusive)
    show("innermost app frame (library time folded into its caller)", innermost_app)


if __name__ == "__main__":
    main()
