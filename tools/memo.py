"""一行のメモを、今日の日付つきで memo.md の末尾に足す。

使い方: python tools/memo.py "メモの文"
"""

import sys
from datetime import date
from pathlib import Path

# tools の一つ上、この場所の直下に置く
MEMO = Path(__file__).resolve().parent.parent / "memo.md"


def add_memo(text, path=MEMO):
    # 改行や続いた空白は、一つの空白にまとめて一行にする
    line = f"- {date.today().isoformat()} {' '.join(text.split())}\n"

    # 末尾に改行がないときは、前の行とつながらないように足す
    if path.exists():
        old = path.read_text(encoding="utf-8")
        if old and not old.endswith("\n"):
            line = "\n" + line

    with path.open("a", encoding="utf-8") as f:
        f.write(line)


def main():
    text = " ".join(sys.argv[1:])
    if not text.strip():
        sys.exit('使い方: python tools/memo.py "メモの文"')
    add_memo(text)
    print("memo.md に足しました。")


if __name__ == "__main__":
    main()
