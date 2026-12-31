# Git 状态

完整克隆，非浅仓库。默认 main 指向 53fc760，另一远端分支 feat/playable-rounds 指向 c50e9e0，本地已建立同名跟踪分支。没有 tag、GitHub Release 或子模块。迁移分支从 main 分出，按来源选择性复制，无远端写入。

两个原始分支没有已跟踪的 LFS 对象。已执行仓库级 git lfs install、pull 和 fsck。迁移 HEAD 跟踪 12 个 LFS 文件，1 地图、8 材质、2 GLB、1 Blender 文件。额外本地克隆从源仓库成功恢复二进制。旧分支历史未改写。

GitHub [普通文件限制](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github) 为超过 100 MiB 阻止提交上传。[LFS 用量文档](https://docs.github.com/en/billing/concepts/product-billing/git-lfs) 列出个人 Free/Pro 的存储和下载各 10 GiB。未取得实际账户计费余量，不能推断可用配额。存储需计入历史版本和同账户其他仓库。未发起远程 LFS 上传。

已排除缓存、Saved、个人本地目录和引擎。发现编辑器自动生成 Android File Server 本地令牌，在暂存前移除并关闭该插件。未把令牌或代理配置写入提交。
