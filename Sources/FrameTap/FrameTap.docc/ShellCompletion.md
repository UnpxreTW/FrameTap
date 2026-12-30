# Shell 自動補完

產生並安裝 zsh、bash 或 fish 的補完檔。

## 概觀

`frametap --generate-completion-script <shell>` 會把補完檔印到標準輸出，`<shell>` 可填 `zsh`、`bash` 或 `fish`。
影片參數只補 `.mp4`、`.mov` 檔與資料夾，`--out` 只補資料夾。副檔名區分大小寫，`.MOV` 這類大寫的檔名不算符合。
在 zsh，影片參數或 `--out` 找不到符合的項目時，會改列所有檔案，大寫副檔名的影片這時才會出現。

### zsh

```bash
mkdir -p ~/.zfunc
frametap --generate-completion-script zsh > ~/.zfunc/_frametap
```

在 `~/.zshrc` 加上下面兩行，再重開終端機：

```bash
fpath=(~/.zfunc $fpath)
autoload -Uz compinit && compinit
```

### bash

```bash
frametap --generate-completion-script bash > ~/.frametap-completion.bash
```

在 `~/.bash_profile` 加上下面這行，再重開終端機。原本用 `~/.bash_login` 或 `~/.profile` 的，加到原本那個檔，不要另外新增 `~/.bash_profile`：

```bash
source ~/.frametap-completion.bash
```

### fish

```bash
mkdir -p ~/.config/fish/completions
frametap --generate-completion-script fish > ~/.config/fish/completions/frametap.fish
```
