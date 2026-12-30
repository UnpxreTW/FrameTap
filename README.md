<picture><source media="(prefers-color-scheme: dark)" srcset="docs/readme/intro-dark.svg"><img alt="FrameTap turns a video into still frames on your Mac, without ffmpeg. 在 Mac 上把影片變成一張張影格，不需要 ffmpeg。" src="docs/readme/intro-light.svg" width="100%" height="290"></picture>

## Install

Requires macOS 13 or later.

Download the binary from [Releases](../../releases) (Apple Silicon only), or build from source:

```bash
git clone https://github.com/UnpxreTW/FrameTap.git
cd FrameTap
swift build -c release
cp .build/release/frametap /usr/local/bin/   # or anywhere on your $PATH
```

需要 macOS 13 以上。

### Shell 自動補完

`frametap --generate-completion-script <shell>` 會把補完檔印到標準輸出，`<shell>` 可填 `zsh`、`bash` 或 `fish`。
影片參數只補 `.mp4`、`.mov` 檔與資料夾，`--out` 只補資料夾。副檔名區分大小寫，`.MOV` 這類大寫的檔名不算符合。
在 zsh，影片參數或 `--out` 找不到符合的項目時，會改列所有檔案，大寫副檔名的影片這時才會出現。

zsh：

```bash
mkdir -p ~/.zfunc
frametap --generate-completion-script zsh > ~/.zfunc/_frametap
```

在 `~/.zshrc` 加上下面兩行，再重開終端機：

```bash
fpath=(~/.zfunc $fpath)
autoload -Uz compinit && compinit
```

bash：

```bash
frametap --generate-completion-script bash > ~/.frametap-completion.bash
```

在 `~/.bash_profile` 加上下面這行，再重開終端機。原本用 `~/.bash_login` 或 `~/.profile` 的，加到原本那個檔，不要另外新增 `~/.bash_profile`：

```bash
source ~/.frametap-completion.bash
```

fish：

```bash
mkdir -p ~/.config/fish/completions
frametap --generate-completion-script fish > ~/.config/fish/completions/frametap.fish
```

## 用法

```bash
frametap clip.mp4   # writes frames to ./clip-frames/
```

Full documentation (in Traditional Chinese): <https://docs.unpxre.me/FrameTap/>

## Development

FrameTap is a plain Swift package: `swift build` builds it and `swift test` runs the tests.
The [development page](https://docs.unpxre.me/FrameTap/documentation/frametap/development/) covers formatting, the documentation site, and CI.

## License

[MIT](LICENSE)
