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
