# 相棒への決まり

- この場所は、わたしの頁と小さな道具を作る場所。
- 使っているのは Windows。コマンドは PowerShell で動く形で書く。
- ファイルの文字コードは UTF-8。
- 日本語で短く答える。
- 消す・送る・公開する前は、必ずわたしに聞く。
- 鍵やパスワードは読まない・書かない。
- この場所の外のファイルには触らない。
- メモを足すときは `python tools/memo.py "メモの文"`。今日の日付つきで `memo.md` の末尾に一行足される。
- 水の猫の動かし方(この場所で): `Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File tools\neko.ps1'`
- 水の猫の止め方: 猫を右クリックして「おやすみ」、または `powershell -NoProfile -ExecutionPolicy Bypass -File tools\neko.ps1 -Stop`
- 作業と休みの窓の動かし方(この場所で): `Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile -ExecutionPolicy Bypass -File tools\timer.ps1'`
- 作業と休みの窓の止め方: 窓の × を押す、または `powershell -NoProfile -ExecutionPolicy Bypass -File tools\timer.ps1 -Stop`
