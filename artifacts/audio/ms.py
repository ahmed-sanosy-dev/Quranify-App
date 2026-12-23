import re, subprocess, sys

def dump():
    return subprocess.run(["adb", "shell", "dumpsys", "media_session"],
                          capture_output=True, text=True).stdout

def blocks(text):
    """يقسم الـdump لمجموعات، كل مجموعة تبدأ بسطر media-session."""
    out, cur = [], None
    for line in text.splitlines():
        if re.match(r"^\s*media-session\s", line):
            if cur is not None:
                out.append(cur)
            cur = [line]
        elif cur is not None:
            cur.append(line)
    if cur is not None:
        out.append(cur)
    return out

def app_block(text):
    for b in blocks(text):
        if "com.tarteel.app" in b[0]:
            return "\n".join(b)
    return None

if __name__ == "__main__":
    text = dump()
    open(sys.argv[1] if len(sys.argv) > 1 else "/tmp/ms_full.txt", "w").write(text)
    sec = app_block(text)
    if sec is None:
        print("NO_SESSION"); sys.exit(0)
    m = re.search(r"state=PlaybackState \{([^}]*)\}", sec)
    item = re.search(r"active item id=(-?\d+)", sec)
    if not m:
        print("NO_STATE|None|%s" % (item.group(1) if item else "None")); sys.exit(0)
    raw = m.group(1)
    st = re.search(r"state=([A-Z]+)\((\d+)\)", raw)
    pos = re.search(r"position=(\d+)", raw)
    err = re.search(r"error=([^,}]*)", raw)
    print("%s|%s|%s|%s" % (st.group(1) if st else "None",
                           pos.group(1) if pos else "None",
                           item.group(1) if item else "None",
                           (err.group(1).strip() if err else "")))
