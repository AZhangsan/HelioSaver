# GitHub 发布资料 · GitHub publishing kit

## 仓库信息 · Repository details

| GitHub field | Suggested value |
| --- | --- |
| Repository name | `HelioSaver` |
| Description | Turn HEIC wallpapers into native macOS screen savers with local daylight changes and per-display cropping. |
| 中文简介 | 把 HEIC 壁纸制作成 macOS 原生屏保，跟随当地日照切换画面，自动适配不同尺寸的显示器。 |
| Topics | `macos` `screensaver` `heic` `dynamic-wallpaper` `core-location` `swift` `objective-c` `multi-monitor` |
| License | [MIT](../LICENSE) |
| Suggested first tag | `v0.1.0` |
| Release notes | [CHANGELOG.md](../CHANGELOG.md) |
| Social preview | [social.png](assets/social.png) · 1280 × 640 |

![HelioSaver social preview](assets/social.png)

## 发布前 · Before publishing

如果使用的是解压后的源码 ZIP，请先进入含有 `HelioSaver.command` 的目录，运行 `git init -b main` 创建独立仓库。已有仓库可跳过此步。

在项目根目录运行 `git rev-parse --show-toplevel`，确认输出目录是 `HelioSaver`。运行 `make verify`，再通过 `git diff --cached --stat` 检查待提交文件。个人图片、安装包、日照缓存和签名密钥应留在本机。

For a source ZIP, enter the folder containing `HelioSaver.command` and run `git init -b main` first. Check the repository root, run `make verify` and review the files to be committed. Keep private HEICs, installed savers, location caches and signing keys out of the repository.

## 首次发布 · First publication

下面的示例使用已登录个人账号的 GitHub CLI。先确认目标账号。第一组命令在本地创建提交，使用 GitHub 的 noreply 地址，不改全局 Git 身份。如果已有首个提交，跳过提交步骤。

These commands assume an authenticated personal GitHub account. Check the active account first. The first block prepares a local commit with the account's GitHub noreply address. Skip the commit if the repository already has one.

```sh
gh auth status
git add -- .github .gitattributes .gitignore LICENSE README.md README.zh-CN.md CONTRIBUTING.md CHANGELOG.md HelioSaver.command Build-DMG.command Makefile src docs examples tests scripts wallpapers/README.md wallpapers/4KBZ/README.md wallpapers/Sydney-Opera-House.heic wallpapers/Leifeng-Pagoda.heic wallpapers/Louvre-Pyramid.heic
git diff --cached --stat
login="$(gh api user --jq .login)"
account_id="$(gh api user --jq .id)"
git -c user.name="$login" -c user.email="$account_id+$login@users.noreply.github.com" commit -m "Introduce HelioSaver for macOS"
```

**以下命令会在 GitHub 公开发布仓库。** 仅在确认账号、内容和可见性之后执行。若远端仓库已经存在，请使用现有仓库的推送流程。

**The next block creates a public GitHub repository and pushes the current commit.** Use it only for a new repository after reviewing visibility, account and contents.

```sh
gh repo create HelioSaver --public --source=. --remote=origin --push \
  --description "Turn HEIC wallpapers into native macOS screen savers with local daylight changes and per-display cropping."
gh repo edit --add-topic macos,screensaver,heic,dynamic-wallpaper,core-location,swift,objective-c,multi-monitor
```

在仓库的 **Settings → General → Social preview** 中上传 [social.png](assets/social.png)。使用 `make dmg` 生成磁盘映像和校验文件。构建默认采用本地临时签名。公开发布时注明目标架构和签名、公证状态。生成的 `.saver` 会内嵌原图。

Upload [social.png](assets/social.png) in the repository's **Settings → General → Social preview** section. Run `make dmg` to produce a disk image and checksum. Record the architecture, signing and notarization status in the release notes. The default build uses ad hoc signing. Generated savers include the original image.

[GitHub CLI · Create](https://cli.github.com/manual/gh_repo_create) · [GitHub CLI · Edit](https://cli.github.com/manual/gh_repo_edit) · [GitHub social preview guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview)
