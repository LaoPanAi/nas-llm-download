# nas-llm-download

在 **NAS 本机**用国内镜像下载 Hugging Face 大模型。流量走 NAS 宽带，文件直接落 NAS 硬盘。

默认源是 [hf-mirror.com](https://hf-mirror.com)。下载器用群晖自带的 `wget -c`（断点续传、带速度）。**不要用 `hfd.sh`**：在未装 Aria2 的 DSM 上会长时间无输出。

## 为什么是这套

| 做法 | 结论 |
|---|---|
| Mac 开着 Clash 下到本机 | 能下，但不走 NAS 宽带 |
| Mac 下到已挂载的 SMB | 上网仍是 Mac，镜像和 Clash 会互相踢 |
| NAS SSH + `hfd.sh` | 镜像对，但常卡在列文件 |
| **NAS SSH + 本脚本 / wget -c** | **以后都用这个** |

模型仍然只能在苹果芯片上用（oMLX / MLX）。NAS 只负责下载和存放。要用时再拷回 Mac 的 `~/.omlx/models/`。

不要把模型下到跑邮件正式系统的那台 NAS。

## 在 NAS 上用

把脚本拷到存储盘共享（例如 `/volume1/DAVID/omlx-models`），SSH 登录后：

```sh
cd /volume1/DAVID/omlx-models
chmod a+x nas-llm-download.sh
sh nas-llm-download.sh Jundot/Muse-Glimmer-30B-oQ4e
```

第二个参数可指定目录：

```sh
sh nas-llm-download.sh Jundot/Muse-Glimmer-30B-oQ4e /volume1/DAVID/omlx-models/Jundot/Muse-Glimmer-30B-oQ4e
```

`wget` 会刷进度和速度。中断后再跑同一条命令会续传。

没有脚本时，等价的手工命令：

```sh
mkdir -p /volume1/DAVID/omlx-models/Jundot/Muse-Glimmer-30B-oQ4e
cd /volume1/DAVID/omlx-models/Jundot/Muse-Glimmer-30B-oQ4e
B=https://hf-mirror.com/Jundot/Muse-Glimmer-30B-oQ4e/resolve/main
for f in config.json generation_config.json tokenizer.json tokenizer_config.json \
  processor_config.json chat_template.jinja model.safetensors.index.json \
  oq_imatrix_report.json README.md \
  model-00001-of-00005.safetensors model-00002-of-00005.safetensors \
  model-00003-of-00005.safetensors model-00004-of-00005.safetensors \
  model-00005-of-00005.safetensors
do wget -c "$B/$f"
done
```

## 拷回 Mac（oMLX 才能加载）

在 **Mac 终端**（存储盘已挂载）：

```sh
mkdir -p "$HOME/.omlx/models/Jundot"
rsync -a --progress \
  "/Volumes/DAVID/omlx-models/Jundot/Muse-Glimmer-30B-oQ4e/" \
  "$HOME/.omlx/models/Jundot/Muse-Glimmer-30B-oQ4e/"
```

## 不要做

- 不要在 Mac 上叠 `HF_ENDPOINT=https://hf-mirror.com` 和 Clash：镜像看到代理会跳回官网。
- 不要把 oMLX 的模型目录指到 SMB。
- 不要把密码写进脚本或仓库。SSH 密码只打在你自己的终端里。
- Agent 不要登录 NAS、不要代输密码；只把命令交给用户跑。

## 许可

MIT
