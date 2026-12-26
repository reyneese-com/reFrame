#!/usr/bin/env python3
"""reframe-companion: pairs WoW Forever screenshots with reFrame shot-log entries
and writes caption files plus draft X posts into an outbox folder.

It never touches the network and never posts anywhere. A human (or the chat assistant,
on explicit user OK) picks drafts up from the outbox.

Python 3.9+ standard library only. Optional image conversion uses macOS `sips`.
"""
import argparse
import datetime as dt
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

DEFAULT_WOW = "/Applications/World of Warcraft/_forever_"
DEFAULT_OUT = os.path.expanduser("~/development/reframe/outbox")
SHOT_RE = re.compile(r"^WoWScrnShot_(\d{2})(\d{2})(\d{2})_(\d{2})(\d{2})(\d{2})\.(jpg|jpeg|png|tga)$", re.I)
X_LIMIT = 280
X_MAX_EDGE = 4096
BASE_TAGS = ["#WoWForever", "#Warcraft"]
CROP_RATIOS = {"frame169": 16 / 9, "frame45": 4 / 5, "square": 1.0, "cinema": 2.39}


# ---------------------------------------------------------------- Lua SavedVariables parser

class LuaParseError(ValueError):
    pass


def _tokenize(src):
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c in " \t\r\n":
            i += 1
        elif src.startswith("--", i):
            if src.startswith("--[[", i):
                j = src.find("]]", i)
                i = n if j < 0 else j + 2
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j + 1
        elif c == '"' or c == "'":
            q, j, out = c, i + 1, []
            while j < n and src[j] != q:
                if src[j] == "\\":
                    j += 1
                    e = src[j]
                    if e == "n":
                        out.append("\n")
                    elif e == "t":
                        out.append("\t")
                    elif e == "r":
                        out.append("\r")
                    elif e.isdigit():
                        k = j
                        while k < n and k < j + 3 and src[k].isdigit():
                            k += 1
                        out.append(chr(int(src[j:k])))
                        j = k - 1
                    elif e == "\n":
                        out.append("\n")
                    else:
                        out.append(e)
                else:
                    out.append(src[j])
                j += 1
            yield ("str", "".join(out))
            i = j + 1
        elif c in "{}[]=,;":
            yield ("sym", c)
            i += 1
        elif c.isdigit() or (c in "-." and i + 1 < n and (src[i + 1].isdigit() or src[i + 1] == ".")):
            m = re.match(r"-?(0[xX][0-9a-fA-F]+|\d*\.?\d+(?:[eE][-+]?\d+)?)", src[i:])
            if not m:
                raise LuaParseError("bad number at %d" % i)
            text = m.group(0)
            try:
                val = int(text, 0) if re.fullmatch(r"-?(0[xX][0-9a-fA-F]+|\d+)", text) else float(text)
            except ValueError:
                val = float(text)
            yield ("num", val)
            i += len(text)
        elif c.isalpha() or c == "_":
            m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", src[i:])
            word = m.group(0)
            if word == "true":
                yield ("val", True)
            elif word == "false":
                yield ("val", False)
            elif word == "nil":
                yield ("val", None)
            else:
                yield ("name", word)
            i += len(word)
        else:
            raise LuaParseError("unexpected %r at %d" % (c, i))


class _Parser:
    def __init__(self, src):
        self.toks = list(_tokenize(src))
        self.p = 0

    def peek(self, k=0):
        return self.toks[self.p + k] if self.p + k < len(self.toks) else (None, None)

    def take(self):
        t = self.peek()
        self.p += 1
        return t

    def expect(self, sym):
        t = self.take()
        if t != ("sym", sym):
            raise LuaParseError("expected %s got %r" % (sym, t))

    def value(self):
        kind, v = self.take()
        if kind in ("str", "num", "val"):
            return v
        if (kind, v) == ("sym", "{"):
            return self.table()
        raise LuaParseError("unexpected token %r" % ((kind, v),))

    def table(self):
        arr, d = [], {}
        while True:
            if self.peek() == ("sym", "}"):
                self.take()
                break
            if self.peek() == ("sym", "["):
                self.take()
                key = self.value()
                self.expect("]")
                self.expect("=")
                d[key] = self.value()
            elif self.peek()[0] == "name" and self.peek(1) == ("sym", "="):
                key = self.take()[1]
                self.take()
                d[key] = self.value()
            else:
                arr.append(self.value())
            if self.peek() in (("sym", ","), ("sym", ";")):
                self.take()
        if d and not arr:
            ints = [k for k in d if isinstance(k, int)]
            if ints and len(ints) == len(d) and sorted(ints) == list(range(1, len(ints) + 1)):
                return [d[k] for k in sorted(ints)]
            return d
        if arr and not d:
            return arr
        for idx, v in enumerate(arr, 1):
            d[idx] = v
        return d

    def chunk(self):
        out = {}
        while self.p < len(self.toks):
            kind, name = self.take()
            if kind != "name":
                raise LuaParseError("expected global name, got %r" % name)
            self.expect("=")
            out[name] = self.value()
        return out


def parse_saved_variables(text):
    return _Parser(text).chunk()


# ---------------------------------------------------------------- paths

def find_sv_files(wow_dir):
    pats = [os.path.join(wow_dir, "WTF", "Account", "*", "SavedVariables", "reFrame.lua")]
    files = []
    for p in pats:
        files.extend(glob.glob(p))
    return sorted(files, key=os.path.getmtime, reverse=True)


def load_shot_log(wow_dir):
    entries = []
    for f in find_sv_files(wow_dir):
        try:
            with open(f, "r", encoding="utf-8", errors="replace") as fh:
                data = parse_saved_variables(fh.read())
        except (OSError, LuaParseError) as exc:
            print("warn: could not read %s: %s" % (f, exc), file=sys.stderr)
            continue
        db = data.get("reFrameDB") or {}
        log = db.get("log") or []
        if isinstance(log, dict):
            log = [log[k] for k in sorted(log) if isinstance(k, int)]
        for e in log:
            if isinstance(e, dict):
                entries.append(e)
    return entries


def screenshot_time(name):
    m = SHOT_RE.match(name)
    if not m:
        return None
    mm, dd, yy, hh, mi, ss = (int(x) for x in m.groups()[:6])
    try:
        return dt.datetime(2000 + yy, mm, dd, hh, mi, ss)
    except ValueError:
        return None


def entry_time(e):
    s = e.get("date")
    if isinstance(s, str):
        try:
            return dt.datetime.strptime(s, "%Y-%m-%d %H:%M:%S")
        except ValueError:
            pass
    t = e.get("t")
    if isinstance(t, (int, float)):
        return dt.datetime.fromtimestamp(t)
    return None


def list_screenshots(wow_dir):
    d = os.path.join(wow_dir, "Screenshots")
    out = []
    if not os.path.isdir(d):
        return out
    for name in os.listdir(d):
        t = screenshot_time(name)
        if t:
            out.append((t, name, os.path.join(d, name)))
    out.sort()
    return out


def pair(shots, entries, tolerance=8):
    """Greedy nearest match within `tolerance` seconds; each log entry used once."""
    timed = [(entry_time(e), i, e) for i, e in enumerate(entries)]
    timed = [x for x in timed if x[0]]
    used = set()
    result = {}
    for st, name, _path in shots:
        best, best_d = None, None
        for et, i, e in timed:
            if i in used:
                continue
            delta = abs((st - et).total_seconds())
            if delta <= tolerance and (best_d is None or delta < best_d):
                best, best_d = (i, e), delta
        if best:
            used.add(best[0])
            result[name] = best[1]
    return result


# ---------------------------------------------------------------- captions

def _tagify(text):
    if not text:
        return None
    words = re.findall(r"[A-Za-z0-9]+", text.replace("'", ""))
    return "#" + "".join(w[:1].upper() + w[1:] for w in words) if words else None


def build_caption(entry, shot_dt):
    e = entry or {}
    who = e.get("char") or "Reyneese"
    place = ", ".join(x for x in (e.get("subzone"), e.get("zone")) if x)
    phase = e.get("phase")
    emote = e.get("emote")
    lines = []
    if e.get("note"):
        lines.append(str(e["note"]).strip())
    desc = who
    if place:
        desc += " in " + place
    if phase and phase != "unknown":
        desc += " during " + phase
    if emote:
        desc += " (/" + str(emote).lower() + ")"
    lines.append(desc + ".")
    tags = list(BASE_TAGS)
    for extra in (_tagify(e.get("race")), _tagify(e.get("class")), _tagify(e.get("zone"))):
        if extra and extra not in tags:
            tags.append(extra)
    tags.append("#Screenshot")
    body = "\n\n".join(lines)
    tagline = " ".join(tags)
    text = body + "\n\n" + tagline
    while len(text) > X_LIMIT and len(tags) > 2:
        tags.pop()
        tagline = " ".join(tags)
        text = body + "\n\n" + tagline
    if len(text) > X_LIMIT:
        room = X_LIMIT - len(tagline) - 3
        text = body[: max(0, room - 1)].rstrip() + "…" + "\n\n" + tagline
    return {
        "text": text,
        "chars": len(text),
        "hashtags": tags,
        "place": place or None,
        "when_local": shot_dt.strftime("%Y-%m-%d %H:%M:%S"),
        "server_time": e.get("serverTime"),
        "phase": phase,
        "emote": emote,
        "overlay": e.get("overlay"),
        "coords": [e.get("x"), e.get("y")] if e.get("x") is not None else None,
        "matched_log_entry": bool(entry),
    }


# ---------------------------------------------------------------- images (macOS sips)

def _sips():
    return shutil.which("sips")


def image_size(path):
    s = _sips()
    if not s:
        return None
    out = subprocess.run([s, "-g", "pixelWidth", "-g", "pixelHeight", path], capture_output=True, text=True).stdout
    w = re.search(r"pixelWidth:\s*(\d+)", out)
    h = re.search(r"pixelHeight:\s*(\d+)", out)
    return (int(w.group(1)), int(h.group(1))) if w and h else None


def crop_box(w, h, ratio):
    if w / h > ratio:
        return h, int(round(h * ratio))
    return int(round(w / ratio)), w


def export_image(src, dst_dir, overlay, crop, jpg):
    base = os.path.splitext(os.path.basename(src))[0]
    s = _sips()
    if not s or not (crop or jpg):
        dst = os.path.join(dst_dir, os.path.basename(src))
        shutil.copy2(src, dst)
        return dst, "copied"
    dst = os.path.join(dst_dir, base + "_x.jpg")
    cmd = [s, "-s", "format", "jpeg", "-s", "formatOptions", "88", "-Z", str(X_MAX_EDGE)]
    note = "jpeg"
    ratio = CROP_RATIOS.get(overlay or "") if crop else None
    if ratio:
        size = image_size(src)
        if size:
            ch, cw = crop_box(size[0], size[1], ratio)
            cmd += ["-c", str(ch), str(cw)]
            note += ", cropped to %s" % overlay
    cmd += [src, "--out", dst]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        dst = os.path.join(dst_dir, os.path.basename(src))
        shutil.copy2(src, dst)
        return dst, "copied (sips failed)"
    return dst, note


# ---------------------------------------------------------------- state + processing

def load_state(out_dir):
    p = os.path.join(out_dir, ".state.json")
    try:
        with open(p) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return {"done": {}}


def save_state(out_dir, state):
    p = os.path.join(out_dir, ".state.json")
    tmp = p + ".tmp"
    with open(tmp, "w") as fh:
        json.dump(state, fh, indent=1)
    os.replace(tmp, p)


def process(args, quiet=False):
    os.makedirs(args.out, exist_ok=True)
    state = load_state(args.out)
    shots = list_screenshots(args.wow_dir)
    if args.since:
        since = dt.datetime.strptime(args.since, "%Y-%m-%d")
        shots = [s for s in shots if s[0] >= since]
    entries = load_shot_log(args.wow_dir)
    pairs = pair(shots, entries, args.tolerance)
    sv_files = find_sv_files(args.wow_dir)
    sv_mtime = max((os.path.getmtime(f) for f in sv_files), default=0)
    made = 0
    for st, name, path in shots:
        prev = state["done"].get(name)
        entry = pairs.get(name)
        if prev and (prev.get("matched") or not entry):
            continue
        if not entry and not args.include_unmatched:
            # SavedVariables are only written on /reload or logout; wait for them unless told otherwise.
            if os.path.getmtime(path) > sv_mtime:
                continue
            if not args.all_unmatched_after_save:
                continue
        folder = os.path.join(args.out, os.path.splitext(name)[0])
        os.makedirs(folder, exist_ok=True)
        cap = build_caption(entry, st)
        img, how = export_image(path, folder, (entry or {}).get("overlay"), args.crop, args.jpg)
        cap["image"] = os.path.basename(img)
        cap["image_processing"] = how
        cap["source_screenshot"] = path
        cap["status"] = "draft - not posted"
        with open(os.path.join(folder, "post.txt"), "w", encoding="utf-8") as fh:
            fh.write(cap["text"] + "\n")
        with open(os.path.join(folder, "meta.json"), "w", encoding="utf-8") as fh:
            json.dump({"caption": cap, "log_entry": entry}, fh, indent=2, ensure_ascii=False, default=str)
        with open(os.path.join(args.out, "captions.jsonl"), "a", encoding="utf-8") as fh:
            fh.write(json.dumps({"screenshot": name, "folder": os.path.basename(folder), **cap}, ensure_ascii=False) + "\n")
        state["done"][name] = {"matched": bool(entry), "at": time.time(), "folder": os.path.basename(folder)}
        made += 1
        if not quiet:
            print("%s  %s  %s" % ("matched " if entry else "no-log  ", name, cap["place"] or ""))
    save_state(args.out, state)
    write_index(args.out, state)
    return made, len(shots), len(entries)


def write_index(out_dir, state):
    rows = ["# reFrame outbox", "", "Drafts only. Nothing here has been posted.", ""]
    for name, info in sorted(state["done"].items(), reverse=True):
        p = os.path.join(out_dir, info.get("folder", ""), "post.txt")
        if os.path.exists(p):
            with open(p, encoding="utf-8") as fh:
                text = fh.read().strip().replace("\n", " ")
            rows.append("- `%s/` %s" % (info.get("folder"), text))
    with open(os.path.join(out_dir, "captions.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(rows) + "\n")


# ---------------------------------------------------------------- CLI

def cmd_status(args):
    shots = list_screenshots(args.wow_dir)
    entries = load_shot_log(args.wow_dir)
    sv = find_sv_files(args.wow_dir)
    state = load_state(args.out)
    print("wow dir:      %s" % args.wow_dir)
    print("screenshots:  %d" % len(shots))
    print("shot log:     %d entries in %s" % (len(entries), sv[0] if sv else "(no reFrame.lua yet - /reload or log out once)"))
    print("outbox:       %s (%d processed)" % (args.out, len(state.get("done", {}))))
    print("sips:         %s" % (_sips() or "not found (images copied as-is)"))


def cmd_list(args):
    for name, info in sorted(load_state(args.out).get("done", {}).items()):
        print("%s  %s  %s" % ("matched" if info.get("matched") else "no-log ", name, info.get("folder")))


IMAGE_EXT = (".png", ".jpg", ".jpeg", ".tga")
CLIP_TMP = os.path.join(os.environ.get("TMPDIR", "/tmp"), "reframe-clip.png")
LAUNCHD_LABEL = "com.reframe.companion.clipboard"


def latest_image(ss_dir):
    """Newest screenshot image (by mtime) in ss_dir, ignoring dotfiles and non-images."""
    if not os.path.isdir(ss_dir):
        return None
    files = [os.path.join(ss_dir, f) for f in os.listdir(ss_dir)
             if not f.startswith(".") and f.lower().endswith(IMAGE_EXT)]
    return max(files, key=os.path.getmtime) if files else None


def wait_stable(path, checks=3, delay=0.4, sleep=time.sleep):
    """Wait until WoW has finished writing the file (size unchanged over `checks` polls)."""
    last, same = -1, 0
    for _ in range(checks * 10):
        try:
            size = os.path.getsize(path)
        except OSError:
            return False
        same = same + 1 if size == last and size > 0 else 0
        if same >= checks - 1:
            return True
        last = size
        sleep(delay)
    return False


def applescript_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def clipboard_script(png_path):
    return "set the clipboard to (read (POSIX file %s) as «class PNGf»)" % applescript_string(png_path)


def to_png(src, dst=CLIP_TMP, run=subprocess.run):
    """PNG path for the clipboard: PNGs are used as-is; JPG/TGA are converted with sips."""
    if src.lower().endswith(".png"):
        return src
    sips = _sips()
    if not sips:
        return None
    r = run([sips, "-s", "format", "png", src, "--out", dst], capture_output=True, text=True)
    return dst if r.returncode == 0 and os.path.exists(dst) else None


def copy_to_clipboard(image_path, run=subprocess.run):
    """Put the screenshot on the macOS clipboard as image data (PNG, «class PNGf»)."""
    if sys.platform != "darwin" and run is subprocess.run:
        print("clipboard copy needs macOS (osascript + sips).")
        return False
    png = to_png(image_path, run=run)
    if not png:
        print("could not convert %s to PNG (sips missing or failed)." % image_path)
        return False
    r = run(["osascript", "-e", clipboard_script(png)], capture_output=True, text=True)
    if r.returncode != 0:
        print("osascript failed: %s" % (r.stderr or "").strip())
    return r.returncode == 0


def clipboard_info(run=subprocess.run):
    r = run(["osascript", "-e", "clipboard info"], capture_output=True, text=True)
    return (r.stdout or r.stderr or "").strip()


def _watch_wow_dirs(args):
    dirs = [args.wow_dir]
    for d in getattr(args, "extra_wow_dir", None) or []:
        if d and d not in dirs:
            dirs.append(d)
    return dirs


def cmd_watch(args):
    clip = getattr(args, "clipboard", False)
    wow_dirs = _watch_wow_dirs(args)
    ss_dirs = [os.path.join(d, "Screenshots") for d in wow_dirs]
    print("watching %s (Ctrl-C to stop). Drafts go to %s. Nothing is posted." % (", ".join(ss_dirs), args.out))
    if clip:
        print("clipboard:    on - every new screenshot is copied to the macOS clipboard as an image (Cmd-V to paste).")
    print("tip: in game, /reload or log out to flush the reFrame shot log so shots get captions.")
    known = {d: (set(os.listdir(d)) if os.path.isdir(d) else set()) for d in ss_dirs}
    try:
        while True:
            for ss_dir in ss_dirs:
                if os.path.isdir(ss_dir):
                    current = set(os.listdir(ss_dir))
                    new = [f for f in current - known[ss_dir] if not f.startswith(".") and f.lower().endswith(IMAGE_EXT)]
                    if new and clip:
                        newest = max((os.path.join(ss_dir, f) for f in new), key=os.path.getmtime)
                        if wait_stable(newest) and copy_to_clipboard(newest):
                            print("  [clipboard] copied %s" % os.path.basename(newest), flush=True)
                    known[ss_dir] = current
            made, _, _ = process(args)
            if made:
                print("  +%d draft(s)" % made, flush=True)
            time.sleep(args.interval)
    except KeyboardInterrupt:
        print("stopped.")


def cmd_clip(args):
    """Copy the newest screenshot (or --file) to the macOS clipboard as an image."""
    target = getattr(args, "file", None) or latest_image(os.path.join(args.wow_dir, "Screenshots"))
    if not target or not os.path.exists(target):
        print("no screenshot found in %s" % os.path.join(args.wow_dir, "Screenshots"))
        return 1
    if not copy_to_clipboard(target):
        print("failed to copy %s to the clipboard." % target)
        return 1
    print("copied to clipboard: %s" % os.path.basename(target))
    if getattr(args, "verify", False):
        print("clipboard info: %s" % clipboard_info())
    return 0


def launchd_plist(script_path, wow_dir, out_dir, python="/usr/bin/python3", extra_wow_dirs=None):
    """LaunchAgent that keeps `watch --clipboard` running while the user is logged in."""
    log = os.path.expanduser("~/Library/Logs/reframe-companion.log")
    args = [python, script_path, "--wow-dir", wow_dir]
    for d in extra_wow_dirs or []:
        if d and d != wow_dir:
            args.extend(["--extra-wow-dir", d])
    args.extend(["--out", out_dir, "watch", "--clipboard", "--interval", "1.0"])
    items = "\n".join("\t\t<string>%s</string>" % a.replace("&", "&amp;").replace("<", "&lt;") for a in args)
    return """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>%s</string>
	<key>ProgramArguments</key>
	<array>
%s
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>ProcessType</key>
	<string>Background</string>
	<key>StandardOutPath</key>
	<string>%s</string>
	<key>StandardErrorPath</key>
	<string>%s</string>
</dict>
</plist>
""" % (LAUNCHD_LABEL, items, log, log)


def cmd_launchd(args):
    extras = list(getattr(args, "extra_wow_dir", None) or [])
    retail = "/Applications/World of Warcraft/_retail_"
    if os.path.isdir(retail) and retail != args.wow_dir and retail not in extras:
        extras.append(retail)
    plist = launchd_plist(os.path.abspath(__file__), args.wow_dir, args.out, extra_wow_dirs=extras)
    dest = os.path.expanduser("~/Library/LaunchAgents/%s.plist" % LAUNCHD_LABEL)
    if not getattr(args, "write", False):
        print(plist)
        print("# save it with: reframe-companion launchd --write   (writes %s)" % dest)
        return 0
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, "w", encoding="utf-8") as f:
        f.write(plist)
    print("wrote %s" % dest)
    print("start now:  launchctl bootstrap gui/$(id -u) %s" % dest)
    print("stop:       launchctl bootout gui/$(id -u)/%s" % LAUNCHD_LABEL)
    return 0


def build_parser():
    p = argparse.ArgumentParser(prog="reframe-companion", description=__doc__.splitlines()[0])
    p.add_argument("--wow-dir", default=os.environ.get("REFRAME_WOW_DIR", DEFAULT_WOW))
    p.add_argument("--extra-wow-dir", action="append", default=[],
                   help="additional WoW flavor dir(s) to watch for clipboard copy (e.g. _retail_)")
    p.add_argument("--out", default=os.environ.get("REFRAME_OUTBOX", DEFAULT_OUT))
    p.add_argument("--tolerance", type=int, default=8, help="seconds between screenshot and log entry (default 8)")
    p.add_argument("--since", help="only screenshots on/after YYYY-MM-DD")
    p.add_argument("--jpg", action="store_true", help="re-encode as JPEG, longest edge <= 4096 (sips)")
    p.add_argument("--crop", action="store_true", help="crop to the overlay frame used (16:9, 4:5, 1:1, 2.39) (sips)")
    p.add_argument("--include-unmatched", action="store_true", help="draft screenshots even without a log entry")
    p.add_argument("--all-unmatched-after-save", action="store_true",
                   help="draft unmatched shots older than the last SavedVariables write")
    sub = p.add_subparsers(dest="cmd")
    sub.add_parser("scan", help="process new screenshots once")
    w = sub.add_parser("watch", help="poll the Screenshots folder in the foreground")
    w.add_argument("--interval", type=float, default=3.0)
    w.add_argument("--clipboard", action="store_true", help="automatically copy every new capture to macOS clipboard")
    c = sub.add_parser("clip", help="copy the newest screenshot to the macOS clipboard as an image")
    c.add_argument("--file", help="copy this image instead of the newest screenshot")
    c.add_argument("--verify", action="store_true", help="print `clipboard info` afterwards")
    ld = sub.add_parser("launchd", help="print (or --write) a LaunchAgent that runs `watch --clipboard` at login")
    ld.add_argument("--write", action="store_true", help="write ~/Library/LaunchAgents/%s.plist (does not load it)" % LAUNCHD_LABEL)
    sub.add_parser("status", help="show paths and counts")
    sub.add_parser("list", help="list processed screenshots")
    return p


def main(argv=None):
    args = build_parser().parse_args(argv)
    if not hasattr(args, "interval"):
        args.interval = 3.0
    if args.cmd == "watch":
        cmd_watch(args)
    elif args.cmd == "clip":
        return cmd_clip(args)
    elif args.cmd == "launchd":
        return cmd_launchd(args)
    elif args.cmd == "status":
        cmd_status(args)
    elif args.cmd == "list":
        cmd_list(args)
    else:
        made, shots, entries = process(args)
        print("done: %d new draft(s); %d screenshots, %d log entries." % (made, shots, entries))
    return 0


if __name__ == "__main__":
    sys.exit(main())
